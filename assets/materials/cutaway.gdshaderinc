// Hides whatever stands between the camera and the captain. ShipModel.set_cutaway() fills these in.
// All positions are in the space of the ship the captain is on.
uniform mat4 cut_inv;                 // world -> that ship
uniform float cut_on = 0.0;           // 0..1, fades in and out
uniform float cut_room = 0.0;         // 0..1, 1 = below deck: open up the whole room
uniform vec3 cut_min;
uniform vec3 cut_max;
uniform vec3 cut_cam;
uniform vec3 cut_focus;

float cut_dither(vec2 frag) {
	return fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
}

// Returns true if this fragment must go. `wide` widens the sight cone (sails use a larger one).
bool cut_away(vec3 world, vec2 frag, float wide) {
	if (cut_on < 0.01) return false;
	vec3 p = (cut_inv * vec4(world, 1.0)).xyz;
	vec3 d = p - cut_cam;
	float keep = 1.0;
	// Anything the view ray meets before it enters the captain's room.
	if (cut_room > 0.01) {
		vec3 inv = 1.0 / (d + vec3(1e-5));
		vec3 a = (cut_min - cut_cam) * inv;
		vec3 b = (cut_max - cut_cam) * inv;
		vec3 lo = min(a, b);
		vec3 hi = max(a, b);
		float t0 = max(lo.x, max(lo.y, lo.z));
		float t1 = min(hi.x, min(hi.y, hi.z));
		if (t0 > 0.0 && t0 < t1 && t0 > 1.0) keep = 1.0 - cut_room;
	}
	// A widening tube from the lens to the captain's chest.
	vec3 axis = cut_focus - cut_cam;
	float len = length(axis);
	float s = dot(d, axis) / max(len * len, 0.01);
	if (s > 0.0 && s < 0.88) {
		float r = length(d - axis * s);
		float radius = (0.34 + 0.3 * s) * wide;
		keep = min(keep, smoothstep(radius * 0.7, radius * 1.25, r) + smoothstep(0.78, 0.88, s));
	}
	// Never let a surface fill the lens.
	keep = min(keep, smoothstep(0.25, 0.75, length(d)));
	keep = mix(1.0, keep, cut_on);
	return keep < 0.995 && keep <= cut_dither(frag);
}
