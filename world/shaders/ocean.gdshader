shader_type spatial;
// Vertex waves equal Sea.height(). Change one, change both (tests/world_waves.gd compares them).
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
#include "sky_common.gdshaderinc"
const int SHIPS = 6;
const int LAMPS = 10;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 map;                 // origin x, z, 1 / extent x, 1 / extent z (texel centres handled on the CPU)
uniform vec4 waves[4];            // k * dir, phase, amplitude
uniform float t = 0.0;
uniform vec4 wind_a;              // direction xz, drift metres, weight
uniform vec4 wind_b;
uniform vec4 ship_a[SHIPS];       // x, z, cos yaw, sin yaw
uniform vec4 ship_b[SHIPS];       // half length, half beam, bow taper, stern taper
uniform vec4 ship_c[SHIPS];       // stern beam, height of deck edge, speed, path curvature
uniform int ship_count = 0;
uniform vec4 lamp[LAMPS];         // position, strength
uniform int lamp_count = 0;
uniform vec3 col_deep;
uniform vec3 col_shallow;
uniform vec3 col_foam;
uniform vec3 col_fog;
uniform float fog_density = 0.0006;
uniform float haze = 0.0;
const float HULL_INSET = 0.0;     // the cut runs inside the planking, which is 0.2 m thick
varying vec3 wp;

float ground(vec2 p) { return textureLod(height_tex, (p - map.xy) * map.zw, 0.0).r; }

void vertex() {
	vec2 p = VERTEX.xz;
	float s = clamp(-ground(p) / 9.0, 0.25, 1.0);
	float h = 0.0;
	for (int i = 0; i < 4; i++) h += waves[i].w * sin(dot(waves[i].xy, p) - waves[i].z);
	VERTEX.y = h * s;
	wp = VERTEX;
}

float hull(vec4 b, float stern, float z) {
	float w = b.y;
	if (z < -b.x + b.z) {
		float q = clamp((z + b.x) / b.z, 0.0, 1.0);
		w *= sqrt(1.0 - (1.0 - q) * (1.0 - q)) * 0.94 + 0.06;
	} else if (z > b.x - b.w) w *= mix(1.0, stern, clamp((z - b.x + b.w) / b.w, 0.0, 1.0));
	return w;
}

// Light column on the water: narrow sideways, long toward the viewer, broken up by ripples.
float column(vec3 v, vec3 l, vec3 n, float across, float along) {
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	vec2 rh = normalize(r.xz), lh = normalize(l.xz);
	float da = (rh.x * lh.y - rh.y * lh.x) / across;
	float de = (r.y - l.y) / along;
	return dot(rh, lh) > 0.0 ? exp(-da * da - de * de) : 0.0;
}

void fragment() {
	vec2 p = wp.xz;
	float foam = 0.0;
	for (int i = 0; i < ship_count; i++) {
		vec2 d = p - ship_a[i].xy;
		vec4 b = ship_b[i];
		if (dot(d, d) > 8100.0) continue;
		vec2 q = vec2(d.x * ship_a[i].z - d.y * ship_a[i].w, d.x * ship_a[i].w + d.y * ship_a[i].z);
		float hb = hull(b, ship_c[i].x, q.y);
		float side = abs(q.x) - hb;
		if (side < -HULL_INSET && abs(q.y) < b.x - 0.05 && wp.y < ship_c[i].y) discard;
		float sp = clamp(ship_c[i].z / 6.0, 0.0, 1.2);
		float size = clamp(b.y / 2.8, 0.35, 1.5);
		if (abs(q.y) < b.x + 0.4) foam += smoothstep(0.75 * size, 0.0, side) * (0.22 + 0.9 * sp);
		float back = q.y - b.x;
		if (back > -1.0) {
			float c = q.x - 0.5 * ship_c[i].w * back * back;
			float w = b.y * 0.75 + max(back, 0.0) * 0.055;
			foam += smoothstep(w, w * 0.25, abs(c)) * exp(-max(back, 0.0) / (22.0 * size)) * sp * 0.82;
		}
		float a = q.y + b.x;
		if (a > 0.0) {
			float c = q.x - 0.5 * ship_c[i].w * a * a;
			float arm = abs(abs(c) - (0.4 * b.y + a * 0.30));
			foam += smoothstep(0.55 + a * 0.05, 0.0, arm) * exp(-a / (20.0 * size)) * sp * 0.72;
		}
	}
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 v = (wp - CAMERA_POSITION_WORLD) / dist;
	float g = ground(p);
	float depth = max(wp.y - g, 0.0);
	float s = clamp(-g / 9.0, 0.25, 1.0);
	vec2 grad = vec2(0.0);
	for (int i = 0; i < 4; i++) grad += waves[i].xy * (waves[i].w * cos(dot(waves[i].xy, p) - waves[i].z));
	grad *= s;

	// --- wind: moving dark cat's-paws and fine streaks that run with it
	vec2 pa = vec2(dot(p, wind_a.xy), dot(p, vec2(-wind_a.y, wind_a.x)));
	vec2 pb = vec2(dot(p, wind_b.xy), dot(p, vec2(-wind_b.y, wind_b.x)));
	vec2 ga = vec2(texture(noise_tex, vec2(pa.x * 0.55 - wind_a.z, pa.y) / 330.0).r, texture(noise_tex, vec2(pa.x - wind_a.z * 0.55, pa.y) / 46.0).a);
	vec2 gb = wind_b.w > 0.01 ? vec2(texture(noise_tex, vec2(pb.x * 0.55 - wind_b.z, pb.y) / 330.0 + 0.37).r, texture(noise_tex, vec2(pb.x - wind_b.z * 0.55, pb.y) / 46.0).a) : vec2(0.0);
	float gust = max(smoothstep(0.50, 0.70, ga.x) * wind_a.w, smoothstep(0.42, 0.62, gb.x) * wind_b.w);
	float streak = max(smoothstep(0.60, 0.86, ga.y) * wind_a.w, smoothstep(0.60, 0.86, gb.y) * wind_b.w);

	// --- ripples, fading into a broader shine with distance
	vec2 wd = wind_a.xy * wind_a.w + wind_b.xy * wind_b.w;
	vec2 r1 = texture(ripple_tex, (p - wd * t * 1.5) / 11.0).rg - 0.5;
	vec2 r2 = texture(ripple_tex, (vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6) + wd.yx * vec2(-1.0, 1.0) * t * 0.6 - wd * t * 0.8) / 4.3).rg - 0.5;
	vec2 r3 = texture(ripple_tex, (p - wd * t * 2.2) / 37.0).rg - 0.5;
	float calm = mix(0.35, 1.0, s);
	float fade = 1.0 / (1.0 + dist * 0.006);
	vec2 rip = (r1 * 0.30 + r2 * 0.22 * fade + r3 * 0.26) * calm * (0.75 + 0.75 * gust);
	vec3 n = normalize(vec3(-grad.x - rip.x, 1.0, -grad.y - rip.y));
	vec3 nf = normalize(vec3(-grad.x - rip.x * 0.55, 1.0, -grad.y - rip.y * 0.55));
	if (!FRONT_FACING) { n = -n; nf = -nf; }

	// --- body colour, sky reflection
	float nv = max(dot(nf, -v), 0.0);
	float fres = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	fres = mix(fres, min(fres, 0.62), smoothstep(30.0, 400.0, dist));
	vec3 r = reflect(v, nf);
	r.y = abs(r.y) + 0.03;
	vec3 sky = sky_gradient(normalize(r));
	vec3 body = mix(col_shallow, col_deep, 1.0 - exp(-depth * 0.24));
	float crest = clamp(wp.y * 0.9 + 0.4, 0.0, 1.0);
	body += col_shallow * 0.35 * crest * (1.0 - fade * 0.3);
	vec3 c = mix(body, sky, fres);
	c *= 1.0 - 0.26 * gust;
	c += sky * streak * smoothstep(0.35, 0.65, r1.x * 1.5 + 0.5) * (0.04 + 0.12 * gust) * fade;

	// --- moon road
	float spark = clamp((r1.x + r2.y + r3.x) * 2.2 + 0.55, 0.0, 1.6);
	float road = column(v, moon_dir, n, 0.17, 0.34);
	float core = column(v, moon_dir, n, 0.06, 0.16);
	c += col_moon * (road * (0.10 + 0.62 * spark * spark) + core * 1.1 * spark * spark) * (1.0 - 0.25 * gust);
	// --- lamps
	for (int i = 0; i < lamp_count; i++) {
		vec3 l = lamp[i].xyz - wp;
		float dl = length(l);
		float k = column(v, l / dl, nf, 0.045 + 0.5 / (dl + 2.0), 0.26);
		c += vec3(1.0, 0.52, 0.17) * k * lamp[i].w * (0.25 + spark * 0.75) * 7.0 / (7.0 + dl * 0.16);
		c += vec3(1.0, 0.50, 0.18) * 0.10 * lamp[i].w * exp(-dl * 0.22);
	}

	// --- foam
	vec2 fu = p - wd * t * 0.25 + grad * 3.0;
	float bubbles = texture(noise_tex, fu / 9.0).b * 0.65 + texture(noise_tex, fu / 3.7 + 0.3).b * 0.5;
	float patchy = texture(noise_tex, p / 61.0 + vec2(t * 0.004, 0.0)).g;
	float shore = smoothstep(1.5, 0.1, depth) * (0.55 + 0.45 * sin(depth * 4.2 + t * 0.9 + patchy * 9.0));
	// breakers: broken white lines that roll over the shoal with the swell
	float roll = pow(0.5 + 0.5 * sin(dot(waves[2].xy, p) * 1.15 - waves[2].z + patchy * 7.0), 3.0);
	float broken = texture(noise_tex, vec2(p.x, p.y + t * 0.8) / 27.0).g;
	float reef = smoothstep(4.4, 2.9, depth) * smoothstep(0.48, 0.80, broken * 0.62 + patchy * 0.25 + roll * 0.33) * 1.05;
	float sea_foam = smoothstep(0.90, 1.12, patchy * 0.62 + broken * 0.30 + crest * 0.38 + gust * 0.16) * 0.6 * fade;
	foam += max(shore, max(reef, sea_foam));
	float cover = clamp(foam, 0.0, 1.3);
	float white = smoothstep(1.02 - cover, 1.5 - cover * 0.95, bubbles + 0.32) * smoothstep(0.02, 0.35, cover);
	white = mix(white, cover * cover * 0.6, smoothstep(60.0, 260.0, dist));
	c = mix(c, col_foam, clamp(white, 0.0, 0.92));

	float a = 1.0 - exp(-depth * 1.3);
	a = min(a, mix(0.93, 1.0, smoothstep(15.0, 60.0, dist)));
	ALPHA = clamp(max(a, white * smoothstep(0.0, 0.25, depth)), 0.0, 1.0);
	// fog takes the colour of the sky right behind it, so there is no seam at the horizon
	vec3 fc = mix(sky_gradient(vec3(v.x, 0.004, v.z)), col_fog, haze);
	ALBEDO = mix(fc, c, exp(-dist * fog_density));
}
