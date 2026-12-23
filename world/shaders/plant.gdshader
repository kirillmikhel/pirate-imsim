shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform float t = 0.0;
uniform float sway = 0.02;         // 0 for rocks
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = sway * VERTEX.y * VERTEX.y * 0.12;
	float r = length(VERTEX.xz);
	vec3 w = wind * k * (0.7 + 0.6 * sin(t * 1.3 + o.x * 0.21 + o.z * 0.17)) + vec3(0.0, sway * r * 1.2 * sin(t * 3.1 + VERTEX.x * 2.0 + o.z), 0.0);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * w);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= mix(1.0, 0.65, step(0.001, sway));
	}
	BACKLIGHT = ALBEDO * 0.5 * step(0.001, sway);
}
