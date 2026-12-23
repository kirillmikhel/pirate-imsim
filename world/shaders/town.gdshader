shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Vertex colour, alpha = glow of lit windows and lanterns.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float flicker = 1.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 c = COLOR.rgb;
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	float n = texture(noise_tex, uv / 5.0).g * 0.6 + (an.y > 0.6 ? texture(noise_tex, uv / 1.7).g : texture(noise_tex, uv * vec2(0.09, 0.5)).a) * 0.5;
	float grime = smoothstep(0.0, 2.2, wp.y);
	ALBEDO = c * mix(0.62, 1.35, n) * mix(0.45, 1.0, grime);
	float e = COLOR.a;
	EMISSION = vec3(1.0, 0.50, 0.16) * e * e * (1.35 + 0.35 * (n - 0.5)) * flicker + vec3(0.5, 0.3, 0.1) * e * e * e;
}
