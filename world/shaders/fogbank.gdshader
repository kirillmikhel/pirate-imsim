shader_type spatial;
// Large soft cards that make the fog bank visible from outside.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 col_fog;
uniform float strength = 0.0;
uniform float t = 0.0;
varying float near;
varying float id;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 w = o + r * VERTEX.x * sx + vec3(0.0, VERTEX.y * sy, 0.0);
	id = fract(o.x * 0.137 + o.z * 0.071);
	near = smoothstep(15.0, 90.0, distance(o, CAMERA_POSITION_WORLD));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * vec2(0.7, 0.35) + vec2(id + t * 0.0025, id * 3.1)).r;
	float a = smoothstep(1.0, 0.15, length(vec2(q.x, max(-q.y, 0.0) * 1.1 + max(q.y, 0.0) * 0.6)) + (0.5 - n) * 0.75);
	ALPHA = a * strength * near * 0.62;
	ALBEDO = col_fog * (1.05 + 0.25 * (0.5 - UV.y));
}
