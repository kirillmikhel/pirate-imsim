shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// One material for a whole person. Vertex data: COLOR = (baked occlusion, shade, cloth relief, 10 * palette slot / 255).
uniform vec4 pal[20];          // linear colour, roughness
uniform float metal[20];
uniform vec3 lining = vec3(0.1, 0.05, 0.04);
uniform sampler2D cloth : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float blood = 0.0;
uniform float edge = 0.012;    // faint sky light along the outline, so dark clothes stay readable at night
varying vec3 v_col;
varying vec4 v_mat;            // roughness, metal, relief, is coat

void vertex() {
	int s = int(COLOR.a * 25.5 + 0.5);
	v_col = pal[s].rgb * COLOR.g;
	v_mat = vec4(pal[s].a, metal[s], COLOR.b, (s == 2 || s == 3) ? 1.0 : 0.0);
}

void fragment() {
	vec3 c = texture(cloth, UV).rgb;
	vec2 n = (c.rg * 2.0 - 1.0) * v_mat.z * 0.75;
	float nz = sqrt(max(0.05, 1.0 - dot(n, n)));
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * nz);
	vec3 col = v_col;
	if (!FRONT_FACING) col = mix(col, lining, v_mat.w) * 0.6;
	col *= mix(1.0, 0.68 + 0.64 * c.b, v_mat.z);
	float ao = COLOR.r;
	// Blood soaks in patches.
	float patches = texture(cloth, UV * 0.31 + 0.2).b + texture(cloth, UV * 1.7).b * 0.35;
	float st = smoothstep(0.96 - 0.17 * blood, 1.0 - 0.17 * blood, patches) * step(0.01, blood);
	col = mix(col, vec3(0.13, 0.006, 0.005), st * 0.9);
	col *= mix(1.0, ao, 0.55) * mix(1.0, 0.58, wet * (1.0 - v_mat.y));
	ALBEDO = col;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	METALLIC = v_mat.y;
	ROUGHNESS = mix(v_mat.x, 0.30, max(wet * 0.7, st * 0.6));
	SPECULAR = mix(0.35, 0.6, wet);
	EMISSION = vec3(0.55, 0.72, 1.0) * edge * ao * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	RIM = 0.35 + wet * 0.3;
	RIM_TINT = 0.4;
}
