shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_always;
// Flood water inside a room.
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 2.3 + TIME * 1.7) * 0.012 + sin(VERTEX.z * 1.6 - TIME * 1.3) * 0.015;
	world = VERTEX;
}
void fragment() {
	vec2 a = texture(grain, world.xz * 0.22 + TIME * vec2(0.02, 0.013)).gb;
	vec2 b = texture(grain, world.zx * 0.31 - TIME * vec2(0.017, 0.02)).gb;
	vec3 n = normalize(vec3((a.x - 0.5) * 0.5, 1.0, (b.x - 0.5) * 0.5));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float scum = smoothstep(0.72, 0.95, a.x * 0.6 + b.x * 0.4);
	ALBEDO = mix(vec3(0.012, 0.028, 0.03), vec3(0.16, 0.15, 0.11), scum * 0.7);
	ALPHA = 0.86;
	ROUGHNESS = 0.12 + 0.6 * scum;
	SPECULAR = 0.6;
}
