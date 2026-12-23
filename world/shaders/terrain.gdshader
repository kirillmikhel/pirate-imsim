shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Vertex colour = weights: rock, sand, grass, trodden earth.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 rock : source_color = vec3(0.4);
uniform vec3 sand : source_color = vec3(0.76, 0.68, 0.50);
uniform vec3 grass : source_color = vec3(0.23, 0.31, 0.18);
uniform vec3 earth : source_color = vec3(0.45, 0.37, 0.26);
varying vec3 wp;
varying vec3 wn;

void vertex() { wp = VERTEX; wn = NORMAL; }

void fragment() {
	vec3 an = abs(normalize(wn));
	vec2 side = an.x > an.z ? wp.zy : wp.xy;
	float cliff = texture(noise_tex, side / vec2(31.0, 13.0)).g;
	float strata = texture(noise_tex, vec2(side.x / 47.0, side.y / 8.0 + side.x * 0.02)).g;
	float flat_n = texture(noise_tex, wp.xz / 23.0).g;
	float fine = texture(noise_tex, wp.xz / 4.1).g;
	float n = mix(flat_n * 0.6 + fine * 0.5, cliff * 0.65 + strata * 0.5, smoothstep(0.35, 0.7, 1.0 - an.y));
	vec3 rk = rock * mix(0.62, 1.22, smoothstep(0.2, 0.85, n));
	vec4 w = COLOR;
	w = max(w + (n - 0.5) * 0.7 * step(0.02, w), 0.0);
	vec3 c = rk * w.r + sand * (0.8 + 0.4 * fine) * w.g + grass * mix(0.55, 1.35, flat_n * 0.5 + fine * 0.5) * w.b + earth * (0.75 + 0.5 * fine) * w.a;
	c /= max(w.r + w.g + w.b + w.a, 0.01);
	c *= mix(1.0, 0.45, smoothstep(0.7, 0.05, wp.y + (n - 0.5)));      // wet edge
	c *= mix(1.0, 0.35, smoothstep(0.0, -3.0, wp.y));
	ALBEDO = c;
	vec3 bump = vec3(cliff - 0.5, (strata - 0.5) * 1.3, fine - 0.5) * 0.9 * (0.25 + w.r);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
}
