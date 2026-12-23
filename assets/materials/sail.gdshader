shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Every sail of a ship in one mesh. UV2.x is the sail number; ShipRig sends four corners and a state for each.
#include "cutaway.gdshaderinc"
const int MAX_SAILS = 12;
uniform vec4 corners[48];              // a b (head or foot spar), c d (loose edge)
uniform vec4 states[12];               // set 0..1, belly in metres (signed), luffing 0..1, thickness when furled (negative: lies on top)
uniform float damage = 0.0;
uniform float patched = 0.02;          // share of the cloth that has been mended
uniform float thin = 0.0;              // 1 while the captain is aboard: sails near the lens turn to gauze
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec2 metres;
varying flat vec2 seed;
varying float furled;
varying float belly;

vec3 shape(int s, vec2 q) {
	vec3 a = corners[s * 4].xyz;
	vec3 b = corners[s * 4 + 1].xyz;
	vec3 c = corners[s * 4 + 2].xyz;
	vec3 d = corners[s * 4 + 3].xyz;
	vec4 st = states[s];
	vec3 p = mix(mix(a, b, q.x), mix(d, c, q.x), q.y);
	vec3 along = normalize(b - a + vec3(1e-4));
	vec3 across = (c + d) * 0.5 - (a + b) * 0.5;
	vec3 n = normalize(cross(along, normalize(across + vec3(0.0, 1e-3, 0.0))) + vec3(1e-5));
	float hang = sin(PI * q.x);
	p += across * (-0.07 * hang * q.y * q.y);
	p += n * st.y * pow(max(hang, 0.0), 0.75) * sin(PI * mix(0.1, 0.86, q.y));
	float ph = q.x * 11.0 - TIME * 9.0 + q.y * 4.0 + float(s);
	p += n * st.z * (sin(ph) * 0.16 + sin(ph * 1.9 + 1.0) * 0.07) * (0.25 + q.y) * (0.3 + q.x);
	p += n * sin(q.y * 9.0 + TIME * 1.3 + float(s)) * 0.015;
	float roll = 1.0 - smoothstep(0.03, 0.2, st.x);
	float th = 6.28318 * q.y;
	float r = abs(st.w) * (0.75 + 0.35 * abs(sin(q.x * length(b - a) * 2.6))) * (0.55 + 0.45 * hang);
	vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)) + vec3(1e-5));
	vec3 bundle = mix(a, b, q.x) + vec3(0.0, -sign(st.w), 0.0) * r * (1.0 - cos(th)) * 0.85 + side * r * sin(th);
	return mix(p, bundle, roll);
}

void vertex() {
	int s = int(UV2.x + 0.5);
	vec3 p = shape(s, UV);
	vec3 pu = shape(s, UV + vec2(UV.x > 0.5 ? -0.02 : 0.02, 0.0));
	vec3 pv = shape(s, UV + vec2(0.0, UV.y > 0.5 ? -0.02 : 0.02));
	vec3 n = cross(pu - p, pv - p) * (UV.x > 0.5 ? -1.0 : 1.0) * (UV.y > 0.5 ? -1.0 : 1.0);
	NORMAL = normalize(n + vec3(1e-6));
	VERTEX = p;
	world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	metres = UV * vec2(length(corners[s * 4 + 1].xyz - corners[s * 4].xyz), length(corners[s * 4 + 2].xyz - corners[s * 4 + 1].xyz));
	metres.y = UV.y * UV2.y;
	seed = vec2(UV2.x, UV2.y);
	furled = 1.0 - smoothstep(0.03, 0.2, states[s].x);
	belly = sin(PI * UV.x);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	if (cut_away(world, FRAGCOORD.xy, 3.0)) discard;
	if (thin > 0.01) {
		float near = distance(world, CAMERA_POSITION_WORLD);
		if (mix(1.0, 0.3 + 0.7 * smoothstep(5.0, 15.0, near), thin) <= cut_dither(FRAGCOORD.xy)) discard;
	}
	vec3 g = texture(grain, metres * 0.23).rgb;
	vec3 g2 = texture(grain, metres * 0.07 + seed.x * 0.37).rgb;
	float open = 1.0 - furled;
	float tear = g2.g * 0.75 + g.g * 0.25;
	float limit = damage * 0.62;
	if (open > 0.5 && tear < limit) discard;
	vec3 c = COLOR.rgb;
	c *= 0.8 + 0.28 * g.g + 0.1 * g2.r;
	c = mix(c, c * vec3(0.72, 0.68, 0.6), smoothstep(0.6, 1.0, g2.g) * 0.6);     // water stains
	float fw = max(fwidth(metres.x), 1e-4);
	float cloth = abs(fract(metres.x / 0.62) - 0.5) * 0.62;                       // sewn cloths
	c *= 1.0 - 0.38 * open * (1.0 - smoothstep(0.012, 0.012 + fw, cloth)) * clamp(0.04 / fw, 0.0, 1.0);
	float panel = floor(metres.x / 0.62 + 0.5);
	c *= 0.93 + 0.14 * hash(vec2(panel, seed.x));
	vec2 cell = floor(metres / vec2(1.55, 1.3));                                 // patches
	float has = step(1.0 - patched, hash(cell + seed.x * 7.0)) * open;
	vec2 pl = abs(fract(metres / vec2(1.55, 1.3)) - 0.5) * vec2(1.55, 1.3);
	vec2 half_size = vec2(0.26, 0.2) + 0.16 * hash(cell + 3.0);
	float inside = has * step(pl.x, half_size.x) * step(pl.y, half_size.y);
	float stitch = inside * step(min(half_size.x - pl.x, half_size.y - pl.y), 0.03);
	c = mix(c, c * mix(vec3(0.62, 0.55, 0.5), vec3(1.25, 1.2, 1.1), hash(cell + 9.0)), inside);
	c *= 1.0 - 0.5 * stitch;
	for (int i = 1; i <= 2; i++) {                                               // reef bands and points
		float d = abs(metres.y - float(i) * 0.95);
		c *= 1.0 - 0.2 * open * step(d, 0.09);
		float px = abs(fract(metres.x / 0.62) - 0.5) * 0.62;
		c *= 1.0 - 0.6 * open * step(px, 0.018) * step(metres.y - float(i) * 0.95, 0.42) * step(0.0, metres.y - float(i) * 0.95);
	}
	if (tear < limit + 0.03) c *= 0.4;
	if (furled > 0.5) {                                                          // gaskets around the bundle
		c *= 0.72 + 0.4 * abs(sin(metres.x * 2.6));
		if (fract(metres.x / 1.2) < 0.05) c *= 0.35;
	}
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	BACKLIGHT = c * 0.55 * open;
}
