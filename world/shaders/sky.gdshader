shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "sky_common.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float stars = 1.0;
uniform float star_turn = 0.0;
uniform float cover = 0.5;
uniform vec2 cloud_a;            // accumulated drift of the two layers
uniform vec2 cloud_b;
uniform vec3 col_cloud_dark;
uniform vec3 col_cloud_lit;
uniform float haze = 0.0;        // 1 inside a fog bank
uniform vec3 col_fog;
uniform float moon_bright = 1.0;
uniform float t = 0.0;
varying vec3 dir;

void vertex() { dir = VERTEX; }

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 star_layer(vec3 d, float scale, float keep) {
	vec3 p = d * scale;
	vec3 id = floor(p);
	float h = hash(id);
	if (h < keep) return vec3(0.0);
	vec3 o = vec3(hash(id + 7.1), hash(id + 13.7), hash(id + 21.3)) * 0.6 + 0.2;
	float r = length(cross(d, normalize(id + o))) * scale;
	float b = (h - keep) / (1.0 - keep);
	float tw = 0.8 + 0.2 * sin(t * (2.0 + 5.0 * o.x) + 40.0 * o.y);
	vec3 tint = mix(vec3(1.0, 0.82, 0.62), vec3(0.68, 0.82, 1.0), o.z);
	return tint * smoothstep(0.17, 0.02, r) * (0.18 + 1.1 * b * b * b) * tw;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 c = sky_gradient(d);
	float up = max(d.y, 0.0);
	// --- clouds first, so that they can hide stars and moon
	vec2 uv = d.xz / (up + 0.16);
	float c1 = texture(noise_tex, uv * 0.085 + cloud_a).r;
	float c2 = texture(noise_tex, uv * 0.21 + cloud_b).r;
	float f = 0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), front_dir.xz);
	float bank = front * smoothstep(0.62, 0.98, f) * smoothstep(0.62, 0.05, up + 0.16 * (c2 - 0.5));
	float dens = smoothstep(1.0 - cover, 1.32 - cover, c1 * 0.72 + c2 * 0.34 + bank * 0.45);
	dens = max(dens, bank * 0.93);
	dens *= smoothstep(0.0, 0.10, up);
	float md = dot(d, moon_dir);
	if (stars > 0.01 && d.y > 0.0) {
		float ca = cos(star_turn), sa = sin(star_turn);
		vec3 s = vec3(ca * d.x - sa * d.y, sa * d.x + ca * d.y, d.z);
		float band = exp(-pow(dot(s, normalize(vec3(0.55, 0.35, 0.75))) * 4.2, 2.0));
		vec3 st = star_layer(s, 62.0, 0.935) * 1.3 + star_layer(s, 118.0, 0.925 - band * 0.15) * 0.6;
		float mw = texture(noise_tex, s.xy * 0.9 + s.z * 0.37).r;
		st += vec3(0.20, 0.25, 0.40) * band * smoothstep(0.30, 0.85, mw) * 0.34;
		c += st * stars * smoothstep(0.02, 0.28, up) * (1.0 - dens) * (1.0 - 0.75 * smoothstep(0.86, 1.0, md));
	}
	// --- moon: disc with seas, and its halo
	float disc = smoothstep(0.99946, 0.99957, md);
	vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
	vec2 mq = vec2(dot(d, mx), dot(d, cross(moon_dir, mx)));
	float maria = texture(noise_tex, mq * 5.5 + vec2(0.31, 0.62)).r;
	vec3 face = vec3(1.0, 0.97, 0.88) * mix(0.62, 1.05, smoothstep(0.30, 0.62, maria));
	c = mix(c, face * moon_bright, disc * (1.0 - dens * 0.88));
	float halo = pow(max(md, 0.0), 900.0) * 0.30 + pow(max(md, 0.0), 90.0) * 0.17 + pow(max(md, 0.0), 9.0) * 0.075;
	c += col_moon * halo * (1.0 - dens * 0.35);
	// --- cloud light: silver near the moon and on thin edges
	float edge = 1.0 - smoothstep(0.15, 0.95, dens);
	float near = pow(max(md, 0.0), 14.0);
	vec3 cc = mix(col_cloud_dark, col_cloud_lit, clamp(edge * 0.55 + near * (0.35 + edge) + (c2 - 0.45) * 0.5, 0.0, 1.2));
	float ss = 0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), sun_side.xz);
	cc += col_glow * ss * ss * exp(-up * 3.0) * (0.35 + 0.8 * edge);
	cc = mix(cc, col_cloud_dark * 0.62, bank);
	c = mix(c, cc, dens * 0.88);
	c = mix(c, col_fog, haze * exp(-up * mix(9.0, 1.2, haze)));
	if (d.y < 0.0) c = mix(sky_gradient(vec3(d.x, 0.0, d.z)), col_horizon * 0.3, smoothstep(-0.05, -0.25, d.y));
	ALBEDO = c;
}
