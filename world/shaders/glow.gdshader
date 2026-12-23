shader_type spatial;
// Halo of a lamp. Keeps a minimum size on screen, so a light is seen from far away, as the rules demand.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float fog_density = 0.0;
varying float dim;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float size = max(1.7, d * 0.014);
	vec3 toward = normalize(CAMERA_POSITION_WORLD - o);
	o += toward * min(0.8, d * 0.3);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(o, 1.0) + vec4(VERTEX.xy * size, 0.0, 0.0));
	dim = exp(-d * fog_density * 0.55) * smoothstep(0.6, 3.0, d);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = max(1.0 - r, 0.0);
	ALBEDO = (vec3(1.0, 0.55, 0.20) * k * k * (0.28 + 0.4 * k) + vec3(1.0, 0.82, 0.55) * smoothstep(0.24, 0.05, r)) * dim * COLOR.a;
}
