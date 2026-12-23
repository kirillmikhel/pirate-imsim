shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque, shadows_disabled, fog_disabled;
// A last known place: pale edges, nothing inside.
uniform vec4 tint : source_color = vec4(0.62, 0.78, 0.95, 0.75);
void fragment() {
	float e = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (0.07 + 0.9 * e);
}
