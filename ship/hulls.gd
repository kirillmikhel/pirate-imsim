class_name Hulls extends RefCounted
## Handling numbers per vessel. Shape lives in Layouts; behaviour lives here.
## polar: angle off the wind (deg), share of top speed. Below the first angle the sails do not draw.
const SPEC := {
	"sloop": {"top": 10.0, "polar": [32, 0.0, 42, 0.62, 48, 0.72, 60, 0.85, 95, 1.0, 140, 0.87, 180, 0.72],
		"turn": 0.25, "tau_up": 7.0, "tau_down": 13.0, "heel": 0.105, "leeway": 0.06, "windage": 0.055, "fall_off": 0.10,
		"mass": 40.0, "sink_per_ton": 0.1, "sink_laden": 1.0, "reserve": 2.4, "hands": 2, "sail_time": 5.0, "weigh": 8.0,
		"powder": 6, "reload": 24.0, "planks": 5, "pump": 0.5, "size": 1.0, "sail_hp": 0.08},
	"frigate": {"top": 10.0, "polar": [52, 0.0, 62, 0.81, 72, 0.89, 95, 0.98, 140, 1.0, 180, 0.83],
		"turn": 0.135, "tau_up": 13.0, "tau_down": 26.0, "heel": 0.06, "leeway": 0.06, "windage": 0.05, "fall_off": 0.075,
		"mass": 420.0, "sink_per_ton": 0.02, "sink_laden": 1.0, "reserve": 9.0, "hands": 12, "sail_time": 11.0, "weigh": 65.0,
		"powder": 40, "reload": 32.0, "planks": 20, "pump": 1.0, "size": 1.6, "sail_hp": 0.05},
	"prison": {"top": 8.0, "polar": [55, 0.0, 66, 0.62, 80, 0.85, 100, 0.95, 140, 1.0, 180, 0.85],
		"turn": 0.115, "tau_up": 15.0, "tau_down": 28.0, "heel": 0.05, "leeway": 0.08, "windage": 0.07, "fall_off": 0.045,
		"mass": 320.0, "sink_per_ton": 0.025, "sink_laden": 1.0, "reserve": 7.0, "hands": 5, "sail_time": 13.0, "weigh": 70.0,
		"powder": 12, "reload": 32.0, "planks": 10, "pump": 0.8, "size": 1.5, "sail_hp": 0.06},
	"rowboat": {"top": 2.8, "polar": [0, 1.0, 180, 1.0],
		"turn": 0.8, "tau_up": 1.6, "tau_down": 3.0, "heel": 0.0, "leeway": 0.0, "windage": 0.07, "fall_off": 0.0,
		"mass": 0.5, "sink_per_ton": 0.35, "sink_laden": 0.2, "reserve": 0.9, "hands": 1, "sail_time": 1.0, "weigh": 1.0,
		"powder": 0, "reload": 1.0, "planks": 0, "pump": 0.05, "size": 0.3, "sail_hp": 1.0},
}

static func spec(id: String) -> Dictionary:
	return SPEC.get(id, SPEC.sloop)

static func polar(pts: Array, angle: float) -> float:
	if angle <= pts[0]:
		return pts[1] if pts[0] == 0 else 0.0
	for i in range(0, pts.size() - 2, 2):
		if angle <= pts[i + 2]:
			return lerpf(pts[i + 1], pts[i + 3], (angle - pts[i]) / float(pts[i + 2] - pts[i]))
	return pts[-1]
