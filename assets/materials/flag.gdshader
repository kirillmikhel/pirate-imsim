shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Bunting. The mesh is a unit grid, x 0..1 from hoist to fly.
#include "cutaway.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float design = 0.0;                    // 0 navy, 1 merchant, 2 pirate
uniform vec2 size = vec2(3.0, 1.9);
uniform float wind = 1.0;                      // 0 hangs limp .. 1 streams
uniform float pennant = 0.0;
varying vec3 world;
vec3 shape(vec2 q, float t) {
	float w = q.x * size.x;
	float amp = q.x * (0.1 + 0.05 * size.x);
	float ph = w * 2.6 - t * 6.0 + q.y * 0.9;
	float taper = mix(1.0, 1.0 - q.x * 0.96, pennant);
	vec3 p = vec3(w, -q.y * size.y * taper - pennant * size.y * q.x * 0.5, sin(ph) * amp + sin(ph * 0.47 + 1.0) * amp * 0.7);
	float droop = (1.0 - wind) * 1.35 + 0.12 * sin(t * 1.7) * q.x;
	p.y -= sin(droop) * w;
	p.x = w * cos(droop) * 0.96;
	return p;
}
void vertex() {
	vec2 q = UV;
	vec3 a = shape(q, TIME);
	vec3 b = shape(q + vec2(0.02, 0.0), TIME);
	vec3 c = shape(q + vec2(0.0, 0.02), TIME);
	VERTEX = a;
	NORMAL = normalize(cross(c - a, b - a));
	world = (MODEL_MATRIX * vec4(a, 1.0)).xyz;
}
void fragment() {
	if (cut_away(world, FRAGCOORD.xy, 1.5)) discard;
	vec3 c = texture(atlas, vec2(UV.x * 0.98 + 0.01, (design + clamp(UV.y, 0.01, 0.99)) / 3.0)).rgb;
	if (pennant > 0.5) c = UV.x < 0.18 ? vec3(0.7, 0.62, 0.5) : vec3(0.3, 0.02, 0.015);
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * 0.03;                          // moonlight through thin cloth
}
