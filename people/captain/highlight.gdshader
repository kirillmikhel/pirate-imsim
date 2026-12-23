shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// A warm rim on whatever the captain would act on.
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.32);
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint * (0.07 + 0.5 * rim) * (0.8 + 0.2 * sin(TIME * 4.0));
}
