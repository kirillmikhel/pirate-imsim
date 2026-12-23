shader_type canvas_item;
// Laid paper: fibres, faint chain lines, stains toward the deckled edge. Unlit by itself; `light` is the lamp.
uniform float light : hint_range(0.0, 1.0) = 1.0;
uniform vec2 size = vec2(1000.0, 640.0);
uniform vec2 lamp = vec2(0.5, 0.4);
uniform float seed = 0.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.03) * 0.25 + n(p * 4.1) * 0.15 + n(p * 8.3) * 0.1; }
void fragment() {
	vec2 px = UV * size;
	vec2 e = min(px, size - px);
	float edge = min(e.x, e.y) - 3.0 - 6.0 * n(px * 0.045 + seed) - 2.0 * n(px * 0.3);
	float mask = smoothstep(0.0, 1.4, edge);
	float stain = fbm(px * 0.006 + seed);
	vec3 c = mix(vec3(0.905, 0.845, 0.725), vec3(0.83, 0.745, 0.60), smoothstep(0.42, 0.78, stain));
	c *= 0.965 + 0.05 * n(px * vec2(0.9, 0.12)) + 0.03 * n(px * 0.8);
	c *= 0.992 + 0.012 * sin(px.x * 0.24);
	c *= mix(0.72, 1.0, smoothstep(0.0, 70.0, edge + 22.0 * stain));
	float d = distance(px, lamp * size) / size.x;
	float lit = mix(0.17, 1.0, light) * mix(1.0 - 0.6 * smoothstep(0.1, 0.75, d) * (1.0 - light * 0.75), 1.0, light * light);
	c *= mix(vec3(0.55, 0.62, 0.85), vec3(1.0, 0.985, 0.95), light) * lit;
	COLOR = vec4(c, mask * COLOR.a);
}
