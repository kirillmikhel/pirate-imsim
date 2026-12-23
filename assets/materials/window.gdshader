shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Leaded stern windows. UV in metres, UV2 = size of the light.
#include "cutaway.gdshaderinc"
uniform float lit = 0.0;
varying vec3 world;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cut_away(world, FRAGCOORD.xy, 1.0)) discard;
	vec2 count = max(vec2(1.0), round(UV2 / vec2(0.21, 0.26)));
	vec2 g = UV / UV2 * count;
	vec2 e = (0.5 - abs(fract(g) - 0.5)) * UV2 / count;
	vec2 fw = fwidth(UV);
	float bar = 1.0 - smoothstep(0.013, 0.013 + max(fw.x, 0.004), min(e.x, e.y));
	float pane = hash(floor(g) + UV2);
	vec2 c = UV / UV2 - 0.5;
	float warm = 1.15 - dot(c, c) * 1.3;
	vec3 glass = mix(vec3(0.03, 0.045, 0.06), vec3(0.05, 0.07, 0.075), pane);
	ALBEDO = mix(glass, vec3(0.16, 0.11, 0.05), bar);
	ROUGHNESS = mix(0.12 + 0.2 * pane, 0.7, bar);
	SPECULAR = 0.6;
	vec3 glow = vec3(1.0, 0.5, 0.17) * (0.75 + 0.5 * pane) * warm * 1.5;
	EMISSION = mix(mix(vec3(0.006, 0.009, 0.014), glow, lit * COLOR.r), vec3(0.0), bar);
}
