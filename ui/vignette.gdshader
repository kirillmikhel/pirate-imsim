shader_type canvas_item;
uniform float hurt = 0.0;    // 0..1 blood at the edges
uniform float dark = 0.0;    // 0..1 losing consciousness
uniform float dazzle = 0.0;  // 0..1 a lantern in the eyes
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.15, 1.0) * 2.0;
	float r = length(p);
	float a = smoothstep(1.25 - 0.55 * hurt, 1.75 - 0.35 * hurt, r) * hurt * 0.8;
	vec3 c = mix(vec3(0.22, 0.02, 0.015), vec3(0.05, 0.0, 0.0), smoothstep(1.2, 1.7, r));
	float k = clamp(dark * 1.35 - 0.35 * (1.4 - r), 0.0, 1.0) * step(0.001, dark);
	c = mix(c, vec3(0.01, 0.012, 0.02), k / max(k + a * (1.0 - k), 0.001)); a = k + a * (1.0 - k);
	c = mix(c, vec3(1.0, 0.93, 0.78), dazzle); a = max(a, dazzle * 0.92);
	COLOR = vec4(c, a);
}
