class_name PersonClips extends RefCounted
## All motion, written as small pose functions and baked once into frames that every person shares.
## Loops: fn(r, t) with t 0..1. Shots: key poses in time, eased between.

class Clip:
	var frames: Array = []                  ## each: Array[Quaternion], one per bone
	var hip := PackedVector3Array()
	var length := 1.0                       ## seconds; for `stride` clips, metres per cycle
	var stride := false
	var loop := true
	var strike := -1.0                      ## seconds until contact

static var _cache := {}
static var _r := PersonRig.new()
static var _me := PersonClips.new()        ## static functions are looked up by name through an instance
const V := Vector3.ZERO

static func get_clip(name: String) -> Clip:
	if not _cache.has(name):
		_cache[name] = _bake(name)
	return _cache[name]

static func has(name: String) -> bool:
	return LOOPS.has(name) or SHOTS.has(name)

## name: [length, samples, is_stride]
const LOOPS := {
	"idle_a": [8.0, 32, false], "idle_b": [9.0, 32, false], "idle_tense": [5.0, 24, false], "walk": [1.42, 32, true], "run": [2.55, 32, true],
	"sneak_idle": [5.0, 16, false], "sneak": [1.12, 32, true], "tread": [1.8, 24, false], "swim": [1.9, 32, true], "climb": [0.62, 24, true], "climb_idle": [4.0, 8, false],
	"carry_body": [4.0, 8, false], "carry_box": [4.0, 8, false], "carried": [3.0, 8, false], "cower": [1.6, 16, false], "sleep": [4.5, 16, false], "float": [4.0, 16, false],
	"lie_0": [4.0, 4, false], "lie_1": [4.0, 4, false], "bound": [5.0, 16, false], "helm": [1.0, 17, false], "haul": [1.7, 28, false], "pump": [1.25, 24, false],
	"row": [2.3, 32, false], "spyglass": [6.0, 16, false], "lean_rail": [8.0, 24, false], "sit": [7.0, 24, false], "work": [1.1, 24, false], "warm_hands": [3.2, 24, false],
	"guard": [9.0, 32, false], "aim": [4.0, 8, false], "listen": [6.0, 16, false], "sword": [2.6, 16, false], "parry": [2.2, 8, false], "pistol": [4.0, 8, false], "lantern": [4.0, 8, false], "stir": [2.0, 24, false],
}
## name: [length, strike, [[time, pose, ease], ...]]  ease: 0 smooth, 1 fast in the middle of a blow, 2 slows into the pose
const SHOTS := {
	"attack": [0.68, 0.27, [[0.0, "k_guard", 0], [0.17, "k_cut_back", 2], [0.29, "k_cut_hit", 1], [0.40, "k_cut_through", 2], [0.68, "k_guard", 0]]],
	"attack2": [0.66, 0.27, [[0.0, "k_guard", 0], [0.17, "k_back_back", 2], [0.29, "k_back_hit", 1], [0.40, "k_back_through", 2], [0.66, "k_guard", 0]]],
	"block": [0.55, 0.10, [[0.0, "k_guard", 0], [0.10, "k_block", 2], [0.32, "k_block", 0], [0.55, "k_guard", 0]]],
	"shoot": [0.75, 0.22, [[0.0, "k_pistol", 0], [0.20, "k_aim", 2], [0.24, "k_aim", 0], [0.31, "k_kick", 2], [0.55, "k_aim", 0], [0.75, "k_pistol", 0]]],
	"reload": [3.6, 3.2, [[0.0, "k_pistol", 0], [0.35, "k_load_a", 0], [0.8, "k_load_b", 0], [1.15, "k_load_a", 0], [1.5, "k_load_c", 0], [1.8, "k_load_d", 0], [2.05, "k_load_c", 0], [2.3, "k_load_d", 0], [2.6, "k_load_c", 0], [3.0, "k_load_a", 0], [3.2, "k_load_a", 0], [3.6, "k_pistol", 0]]],
	"throw": [0.85, 0.40, [[0.0, "k_stand", 0], [0.28, "k_throw_back", 2], [0.42, "k_throw_go", 1], [0.55, "k_throw_end", 2], [0.85, "k_stand", 0]]],
	"interact": [0.8, 0.35, [[0.0, "k_stand", 0], [0.32, "k_use", 2], [0.46, "k_use", 0], [0.8, "k_stand", 0]]],
	"pickup": [0.95, 0.42, [[0.0, "k_stand", 0], [0.40, "k_floor", 2], [0.50, "k_floor", 0], [0.95, "k_stand", 0]]],
	"takedown": [1.5, 0.35, [[0.0, "k_stand", 0], [0.18, "k_grab_a", 2], [0.35, "k_grab_b", 1], [1.0, "k_grab_c", 0], [1.18, "k_grab_d", 0], [1.5, "k_stand", 0]]],
	"taken": [1.2, 0.35, [[0.0, "k_stand", 0], [0.35, "k_taken_a", 1], [0.6, "k_taken_b", 0], [0.85, "k_taken_a", 0], [1.2, "k_taken_c", 0]]],
	"hit": [0.5, 0.05, [[0.0, "k_stand", 0], [0.08, "k_hurt", 2], [0.5, "k_stand", 0]]],
	"wave": [1.7, 0.3, [[0.0, "k_stand", 0], [0.3, "k_wave_a", 2], [0.55, "k_wave_b", 0], [0.8, "k_wave_a", 0], [1.05, "k_wave_b", 0], [1.3, "k_wave_a", 0], [1.7, "k_stand", 0]]],
	"whistle": [1.4, 0.35, [[0.0, "k_stand", 0], [0.3, "k_whistle", 2], [0.6, "k_whistle_b", 0], [1.05, "k_whistle", 0], [1.4, "k_stand", 0]]],
	"drink": [2.0, 0.8, [[0.0, "k_stand", 0], [0.45, "k_drink_a", 2], [0.8, "k_drink_b", 0], [1.45, "k_drink_b", 0], [2.0, "k_stand", 0]]],
	"salute": [1.4, 0.3, [[0.0, "k_stand", 0], [0.28, "k_salute", 2], [1.0, "k_salute", 0], [1.4, "k_stand", 0]]],
	"point": [1.6, 0.3, [[0.0, "k_stand", 0], [0.28, "k_point", 2], [1.15, "k_point", 0], [1.6, "k_stand", 0]]],
	"shout": [1.3, 0.25, [[0.0, "k_stand", 0], [0.22, "k_shout", 2], [0.95, "k_shout", 0], [1.3, "k_stand", 0]]],
	"row": [2.3, 0.9, []],
	"fall_0": [0.95, 0.6, [[0.0, "k_stand", 0], [0.12, "k_hurt", 2], [0.45, "k_fall_back", 0], [0.72, "k_dead_0", 1], [0.82, "k_dead_0b", 2], [0.95, "k_dead_0", 0]]],
	"fall_1": [1.05, 0.7, [[0.0, "k_stand", 0], [0.40, "k_knees", 0], [0.58, "k_knees_b", 0], [0.85, "k_dead_1", 1], [1.05, "k_dead_1", 0]]],
	"getup": [1.6, 1.0, [[0.0, "k_dead_1", 0], [0.55, "k_allfours", 0], [1.05, "k_knees", 0], [1.6, "k_stand", 0]]],
}

static func _bake(name: String) -> Clip:
	var c := Clip.new()
	if name != "row" and SHOTS.has(name):
		var d: Array = SHOTS[name]
		c.length = d[0]
		c.strike = d[1]
		c.loop = false
		var keys := []
		for k in d[2]:
			_r.clear()
			_me.call(k[1], _r)
			keys.append(_r.copy())
		var n := int(ceil(c.length * 30.0)) + 1
		for i in n:
			var t := c.length * i / (n - 1)
			var k := 0
			while k < d[2].size() - 2 and t > d[2][k + 1][0]:
				k += 1
			var u := clampf((t - d[2][k][0]) / (d[2][k + 1][0] - d[2][k][0]), 0, 1)
			match d[2][k + 1][2]:
				0: u = smoothstep(0, 1, u)
				1: u = u * u * (2.0 - u)
				2: u = 1.0 - pow(1.0 - u, 2.4)
			var fr: Array[Quaternion] = []
			fr.resize(PersonRig.COUNT)
			for b in PersonRig.COUNT:
				fr[b] = (keys[k][0][b] as Quaternion).slerp(keys[k + 1][0][b], u)
			c.frames.append(fr)
			c.hip.append((keys[k][1] as Vector3).lerp(keys[k + 1][1], u))
		return c
	var l: Array = LOOPS[name]
	c.length = l[0]
	c.stride = l[2]
	c.strike = 0.9 if name == "row" else -1.0
	for i in l[1]:
		_r.clear()
		_me.call(name, _r, float(i) / (l[1] - (1 if name == "helm" else 0)))
		c.frames.append(_r.q.duplicate())
		c.hip.append(_r.hip)
	return c

# --- helpers ---------------------------------------------------------------------------
static func w(t: float, n := 1.0, off := 0.0) -> float:
	return sin((t * n + off) * TAU)
static func arms_down(r: PersonRig, b := 0.0) -> void:
	for s: int in [1, -1]:
		r.arm(s, -2.0 + b, 9.0, 16.0, -12.0)
		r.hand(s, 4.0)
		r.grip(s, 0.28)
## Smooth curve through [[t, value], ...], periodic in t.
static func curve(k: Array, t: float) -> float:
	var n := k.size()
	for i in n:
		var a: Array = k[i]
		var b: Array = k[(i + 1) % n]
		var t1: float = b[0] + (1.0 if i == n - 1 else 0.0)
		var tt := t + (1.0 if t < k[0][0] else 0.0)
		if tt >= a[0] and tt < t1:
			var p: Array = k[(i - 1 + n) % n]
			var x: Array = k[(i + 2) % n]
			var u: float = (tt - a[0]) / (t1 - a[0])
			var pt: float = p[0] - (1.0 if i == 0 else 0.0)
			var xt: float = x[0] + (1.0 if i >= n - 2 else 0.0)
			var m0: float = (b[1] - p[1]) / (t1 - pt) * (t1 - a[0])
			var m1: float = (x[1] - a[1]) / (xt - a[0]) * (t1 - a[0])
			return hermite(a[1], m0, b[1], m1, u)
	return k[0][1]
static func hermite(a: float, m0: float, b: float, m1: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * a + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * b + (u3 - u2) * m1

# --- standing ----------------------------------------------------------------------------
static func stand(r: PersonRig, sway: float, b: float, wide := 0.02) -> void:
	r.hips(Vector3(0.026 * sway, -0.012 - 0.004 * absf(sway), 0), 0, 3.0 * sway, 3.2 * sway)
	r.torso(1.0 - b * 1.2, -4.0 * sway, -4.6 * sway)
	r.head(-1.0 + b * 0.6, 0, 1.2 * sway)
	r.plant(1, Vector3(wide, 0, 0.02 + 0.0 * sway), 0, 14)
	r.plant(-1, Vector3(-wide, 0, -0.045), 0, 12)
static func idle_a(r: PersonRig, t: float) -> void:
	var sway := clampf(w(t) * 1.7, -1, 1)
	sway = sway * (1.5 - 0.5 * sway * sway)
	var b := w(t, 2)
	stand(r, sway, b, 0.025)
	for s: int in [1, -1]:
		r.arm(s, -3.0 + 1.5 * b, 10.0 + 1.2 * b + 2.0 * sway * s, 17.0 + 2.0 * b, -14.0)
		r.hand(s, 5.0)
		r.grip(s, 0.25 + 0.06 * w(t, 1, 0.2 * s))
static func idle_b(r: PersonRig, t: float) -> void:   # weight on one leg, one hand on the hip
	var b := w(t, 2)
	var g := smoothstep(0.1, 0.25, t) - smoothstep(0.45, 0.6, t)
	r.hips(Vector3(0.040, -0.016, 0), 0, 5, 5.0 + 0.6 * b)
	r.torso(-1.0 - b, -4 + 4 * g, -7.0)
	r.head(1, 16 * g - 6.0 * (smoothstep(0.65, 0.75, t) - smoothstep(0.85, 0.95, t)), 1.5)
	r.plant(1, Vector3(-0.005, 0, 0.02), 0, 10)
	r.plant(-1, Vector3(-0.055, 0, -0.10), 0, 24)
	r.arm(1, -4 + b, 13, 14, -10)
	r.hand(1, 4)
	r.grip(1, 0.3)
	r.reach(-1, Vector3(-0.205, 1.03 + 0.004 * b, 0.02), Vector3(-1, -0.1, 0.35), Vector3(-0.1, 0.35, 1), Vector3(1, 0.25, 0))
	r.grip(-1, 0.35)
static func idle_tense(r: PersonRig, t: float) -> void:
	var b := w(t, 3)
	r.hips(Vector3(0.012 * w(t), -0.05, 0.01), 4, 0, 1.5 * w(t))
	r.torso(8 + 1.5 * b, 5 * w(t), 0)
	r.head(-6, -12 * w(t, 1, 0.1), 0)
	r.plant(1, Vector3(0.05, 0, 0.09), 0, 18)
	r.plant(-1, Vector3(-0.05, 0, -0.09), 0, 8)
	for s: int in [1, -1]:
		r.arm(s, 14.0 + b, 14.0, 62.0 + 3 * b, -8.0)
		r.hand(s, 6)
		r.grip(s, 0.45)
static func guard(r: PersonRig, t: float) -> void:   # at ease, hands behind the back
	var b := w(t, 3)
	var look := smoothstep(0.08, 0.2, t) - smoothstep(0.36, 0.48, t) - smoothstep(0.58, 0.7, t) + smoothstep(0.86, 0.98, t)
	r.hips(Vector3(0.010 * w(t), -0.012, 0), -1, 0, 1.2 * w(t))
	r.torso(-4.0 - 0.8 * b, 5 * look, -1.2 * w(t))
	r.head(3, 26 * look, 0)
	r.plant(1, Vector3(0.055, 0, 0), 0, 16)
	r.plant(-1, Vector3(-0.055, 0, 0), 0, 16)
	r.reach(1, Vector3(0.055, 0.985, 0.215), Vector3(1, 0, 0.5), Vector3(0.1, 1, 0), Vector3(0, 0.0, 1))
	r.reach(-1, Vector3(-0.045, 0.955, 0.23), Vector3(-1, 0, 0.5), Vector3(-0.1, 1, 0), Vector3(0, 0, 1))
	r.grip(1, 0.5); r.grip(-1, 0.4)

# --- getting about ---------------------------------------------------------------------------
## Stance: the planted foot moves back at exactly body speed, so the ground never slips.
static func _step(r: PersonRig, s: int, u: float, stride: float, duty: float, swing: Array, strike_pitch: float, off_pitch: float, wide: float, out: float, centre := 0.0) -> void:
	var travel := stride * duty
	if u < duty:
		var k := u / duty
		var pitch := strike_pitch * (1.0 - smoothstep(0.0, 0.18, k)) + off_pitch * pow(smoothstep(0.50, 1.0, k), 1.25)
		r.plant(s, Vector3(wide * s, 0, centre - travel * 0.5 + travel * k), pitch, out)
		return
	var k := (u - duty) / (1.0 - duty)
	# leave and arrive with the matching ground speed so the path has no kink
	var slope := travel / duty * (1.0 - duty)
	var z := hermite(travel * 0.5, slope * 0.35, -travel * 0.5, slope * 0.35, k)
	var y := 0.0
	for i in swing.size():                    # [centre, width, height]
		y += swing[i][2] * exp(-pow((k - swing[i][0]) / swing[i][1], 2.0))
	y *= smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.86, 1.0, k))
	var pitch := lerpf(off_pitch, strike_pitch, smoothstep(0.05, 0.85, k))
	r.plant(s, Vector3(wide * s, y, centre + z), pitch, out)

static func walk(r: PersonRig, t: float) -> void:      # t = 0: right heel lands
	var y := -0.030 + 0.019 * cos((t * 2.0 - 0.56) * TAU)
	r.hips(Vector3(0.022 * w(t, 1, 0.02), y, 0), 2.0, 6.5 * cos(t * TAU), 3.6 * w(t, 1, 0.02))
	r.torso(2.0 + 1.2 * cos(t * 2.0 * TAU), -13.0 * cos((t - 0.03) * TAU), -4.6 * w(t, 1, 0.0))
	r.head(-3.0 - 1.0 * cos((t * 2.0 - 0.1) * TAU), 5.0 * cos((t - 0.03) * TAU), 0.8 * w(t))
	for s: int in [1, -1]:
		_step(r, s, fposmod(t + (0.0 if s > 0 else 0.5), 1.0), 1.42, 0.60, [[0.30, 0.26, 0.085], [0.8, 0.2, 0.012]], 20, -50, -0.030, 7)
		var c: float = cos((t - 0.04) * TAU) * -s        # arms oppose the legs
		var c2: float = cos((t - 0.10) * TAU) * -s
		r.arm(s, 3.0 + 25.0 * c, 8.0 + 2.0 * c, 20.0 + 13.0 * c2, -14.0 + 6.0 * c)
		r.hand(s, 5.0, 0, 6.0 * cos((t - 0.18) * TAU) * -s)
		r.grip(s, 0.32)

static func run(r: PersonRig, t: float) -> void:
	var y := -0.055 - 0.040 * cos((t * 2.0 - 0.30) * TAU)
	r.hips(Vector3(0.012 * w(t, 1, 0.07), y, -0.02), 9.0, 9.0 * cos((t - 0.02) * TAU), 4.0 * w(t, 1, 0.07))
	r.torso(9.0 + 2.5 * cos((t * 2.0 - 0.2) * TAU), -22.0 * cos((t - 0.03) * TAU), -5.0 * w(t, 1, 0.06))
	r.head(-13.0, 10.0 * cos((t - 0.03) * TAU), 0)
	for s: int in [1, -1]:
		_step(r, s, fposmod(t + (0.0 if s > 0 else 0.5), 1.0), 2.55, 0.34, [[0.30, 0.26, 0.36], [0.66, 0.24, 0.20]], 6, -58, -0.045, 4, -0.03)
		var c: float = cos((t - 0.03) * TAU) * -s
		r.arm(s, 4.0 + 44.0 * c, 13.0 - 5.0 * c, 88.0 + 16.0 * c, -4.0 - 14.0 * c)
		r.hand(s, 4.0)
		r.grip(s, 0.75)

static func _crouch(r: PersonRig, bob: float, sway: float) -> void:
	r.hips(Vector3(0.03 * sway, -0.27 + bob, 0.10), 17, 0, 2.5 * sway)
	r.torso(27, 0, -3.0 * sway)
	r.head(-36, 0, 0)
static func sneak_idle(r: PersonRig, t: float) -> void:
	var b := w(t, 2)
	_crouch(r, 0.006 * b, 0.4 * w(t))
	r.q[PersonRig.HEAD] = r.q[PersonRig.HEAD] * PersonRig.rot(0, 14 * w(t))
	r.plant(1, Vector3(0.045, 0, 0.15), -14, 16)
	r.plant(-1, Vector3(-0.045, 0, -0.16), 0, 8)
	for s: int in [1, -1]:
		r.arm(s, 34.0 + b, 14.0, 62.0, -6.0)
		r.hand(s, 6.0, 14.0)
		r.grip(s, 0.2)
static func sneak(r: PersonRig, t: float) -> void:
	_crouch(r, -0.012 + 0.016 * cos((t * 2.0 - 0.6) * TAU), 1.1 * w(t, 1, 0.0))
	r.q[PersonRig.HIPS] = PersonRig.rot(-17, 7.0 * cos(t * TAU), 3.0 * w(t))
	r.q[PersonRig.CHEST] = r.q[PersonRig.CHEST] * PersonRig.rot(0, -11.0 * cos((t - 0.03) * TAU))
	for s: int in [1, -1]:
		_step(r, s, fposmod(t + (0.0 if s > 0 else 0.5), 1.0), 1.12, 0.64, [[0.42, 0.30, 0.13]], -10, -42, -0.012, 9)
		var c: float = cos((t - 0.05) * TAU) * -s
		r.arm(s, 32.0 + 13.0 * c, 15.0, 62.0 + 8.0 * c, -6.0)
		r.hand(s, 6.0, 14.0)
		r.grip(s, 0.2)

static func tread(r: PersonRig, t: float) -> void:
	r.hips(Vector3(0, 0.02 * w(t, 2) - 0.02, 0.05), 14)
	r.torso(4, 5 * w(t), 0)
	r.head(-14)
	for s: int in [1, -1]:
		var u := t + (0.0 if s > 0 else 0.5)
		r.foot(s, Vector3(0.10 * s + 0.07 * s * w(u), 0.20 + 0.10 * cos(u * TAU), 0.10 * w(u, 1, 0.25)), -25, 25)
		r.reach(s, Vector3(s * (0.42 + 0.13 * w(t, 2, 0.25)), 1.22 + 0.035 * w(t, 2), -0.28), Vector3(s, -0.6, 0.6), Vector3(-0.2 * s, 0.3 * w(t, 2), -1), Vector3(0.35 * w(t, 2, 0.25) * s, -1, 0))
		r.grip(s, 0.08)
static func swim(r: PersonRig, t: float) -> void:     # breaststroke, face out of the water
	var glide := curve([[0.0, 0.0], [0.35, 1.0], [0.6, 0.3], [0.8, 0.0]], t)      # 0 arms ahead, 1 pulled in
	var kick := curve([[0.0, 0.0], [0.35, 0.3], [0.58, 1.0], [0.74, 0.35], [0.86, 0.0]], t)
	r.hips(Vector3(0, 0.20 + 0.03 * glide, 0.30), 72 - 8 * glide)
	r.torso(-4 - 14 * glide)
	r.head(-46 + 6 * glide)
	for s: int in [1, -1]:
		r.leg(s, 4 + 62 * kick, 5 + 26 * kick, 8 + 96 * kick, -40 + 45 * kick, 10 * kick)
		var pull := curve([[0.0, 0.0], [0.22, 0.5], [0.42, 1.0], [0.62, 0.85], [0.84, 0.0]], t)
		var wide := curve([[0.0, 0.0], [0.24, 1.0], [0.42, 0.35], [0.62, 0.0], [0.84, 0.0]], t)
		r.reach(s, Vector3(s * (0.10 + 0.42 * wide), 1.20 - 0.10 * pull, -0.92 + 0.42 * pull), Vector3(s, 0.35, 0.3), Vector3(-0.8 * s, 0, -0.6), Vector3(0.35 * s, -1, 0.5 * pull))
		r.grip(s, 0.02)
static func float(r: PersonRig, t: float) -> void:    # face down, slack
	r.hips(Vector3(0, 0.33 + 0.02 * w(t), 0), 84, 0, 5 * w(t))
	r.torso(14); r.head(20, 10)
	for s: int in [1, -1]:
		r.leg(s, 28 + 4 * w(t, 1, 0.2 * s), 14, 24, -40)
		r.arm(s, 62 + 5 * w(t, 1, 0.3 * s), 34, 30); r.grip(s, 0.2)
static func climb(r: PersonRig, t: float) -> void:    # t goes up with height, one rung per side per cycle
	r.hips(Vector3(0.030 * w(t), 0.0, 0.10), 5, 4 * w(t), 6 * w(t))
	r.torso(3, -5 * w(t), -8 * w(t)); r.head(-24, 0, 2 * w(t))
	for s: int in [1, -1]:
		var u := fposmod(t + (0.0 if s > 0 else 0.5), 1.0)
		var hold := u < 0.62
		var h := lerpf(0.31, -0.31 * 0.24, u / 0.62) if hold else lerpf(-0.31 * 0.24, 0.31, smoothstep(0, 1, (u - 0.62) / 0.38))
		var off := 0.0 if hold else sin((u - 0.62) / 0.38 * PI)
		r.reach(s, Vector3(s * 0.17, 1.42 + h, -0.27 + 0.10 * off), Vector3(s * 0.8, -1, 0.3), Vector3(-s, 0.1, 0), Vector3(0, -0.15, -1))
		r.grip(s, 0.85 - 0.6 * off)
		var u2 := fposmod(u + 0.5, 1.0)
		hold = u2 < 0.62
		h = lerpf(0.31, -0.31 * 0.24, u2 / 0.62) if hold else lerpf(-0.31 * 0.24, 0.31, smoothstep(0, 1, (u2 - 0.62) / 0.38))
		off = 0.0 if hold else sin((u2 - 0.62) / 0.38 * PI)
		r.foot(s, Vector3(0.0, 0.20 + h, -0.13 + 0.10 * off), 8 - 24 * off, 16)
static func climb_idle(r: PersonRig, t: float) -> void:
	climb(r, 0.16)
	r.hip.y += 0.004 * w(t)

# --- burdens ------------------------------------------------------------------------------------
static func carry_body(r: PersonRig, t: float) -> void:   # someone over the right shoulder
	r.hips(Vector3(-0.03, -0.045, 0), 6, 0, 3)
	r.torso(9 + w(t), -4, 6); r.head(-9, 6, 5)
	r.plant(1, Vector3(0.05, 0, 0.05), 0, 14); r.plant(-1, Vector3(-0.05, 0, -0.05), 0, 14)
	r.reach(1, Vector3(0.24, 1.22, -0.36), Vector3(1, -0.8, 0), Vector3(-1, 0.25, 0), Vector3(0, 0.1, 1))
	r.arm(-1, 14, 16, 36, -10)
	r.grip(1, 0.55); r.grip(-1, 0.5)
static func carried(r: PersonRig, t: float) -> void:      # hips on the carrier's shoulder, head down their back
	r.hip = Vector3(0.17, 1.60, -0.02) - PersonRig.REST[0]
	r.q[0] = Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)).get_rotation_quaternion() * PersonRig.rot(-20)
	r.torso(58, 0, 3 * w(t)); r.head(16, 8)
	for s: int in [1, -1]:
		r.leg(s, 74 + 3 * w(t, 1, 0.1 * s), 3, 22 + 8 * s, -28)
		r.arm(s, 118 + 5 * w(t, 1, 0.25 * s), 10, 16); r.grip(s, 0.2)
static func carry_box(r: PersonRig, t: float) -> void:
	r.hips(Vector3(0, -0.03, 0.02), 2)
	r.torso(-6 + w(t) * 0.8); r.head(4)
	r.plant(1, Vector3(0.05, 0, 0.03), 0, 14); r.plant(-1, Vector3(-0.05, 0, -0.03), 0, 14)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.235 * s, 0.965, -0.30), Vector3(s, -0.7, 0.8), Vector3(-0.15 * s, 0.25, -1), Vector3(-s, 0.55, 0)); r.grip(s, 0.18)
static func lantern(r: PersonRig, t: float) -> void:      # only the lantern arm is used
	r.reach(1, Vector3(0.31, 1.16 + 0.004 * w(t), -0.33), Vector3(0.8, -1, 0.3), Vector3(-0.25, 0.1, -1), Vector3(-0.35, -1, 0)); r.grip(1, 0.85)
	r.reach(-1, Vector3(-0.31, 1.16, -0.33), Vector3(-0.8, -1, 0.3), Vector3(0.25, 0.1, -1), Vector3(0.35, -1, 0)); r.grip(-1, 0.85)

# --- resting, hurt, frightened ----------------------------------------------------------------------
static func cower(r: PersonRig, t: float) -> void:
	var sh := 0.006 * w(t, 8)
	r.hips(Vector3(sh, -0.50, 0.14), 20)
	r.torso(44 + 1.5 * w(t, 2)); r.head(24, 5 * w(t))
	r.plant(1, Vector3(0.03, 0, 0.12), -34, 14); r.plant(-1, Vector3(-0.03, 0, -0.10), 0, 10)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.10 * s + sh, 1.14, -0.30), Vector3(s * 0.9, -0.6, -0.8), Vector3(-0.3 * s, 0.7, 0.4), Vector3(-0.5 * s, -0.2, 1)); r.grip(s, 0.25)
static func _on_back(r: PersonRig, y: float) -> void:
	r.hip = Vector3(0, y, 0) - PersonRig.REST[0]
	r.q[0] = PersonRig.rot(90)
static func sleep(r: PersonRig, t: float) -> void:        # sagging in a hammock
	var b := w(t)
	_on_back(r, 0.13)
	r.torso(13 - 1.6 * b); r.head(16, 24, 4)
	r.leg(1, 14, 3, 6, -25, 10); r.leg(-1, 17, 4, 16, -25, 12)
	r.arm(1, 24 + 1.5 * b, 13, 84, 48); r.arm(-1, 16, 15, 60, 40); r.hand(1, 14); r.grip(1, 0.3); r.grip(-1, 0.3)
static func lie_0(r: PersonRig, _t: float) -> void: k_dead_0(r)
static func lie_1(r: PersonRig, _t: float) -> void: k_dead_1(r)
static func bound(r: PersonRig, t: float) -> void:        # on the floor, back to a post, hands tied behind
	r.hip = Vector3(0, 0.115, 0.06) - PersonRig.REST[0]
	r.q[0] = PersonRig.rot(12)
	r.torso(24 + 1.3 * w(t, 2), 0, 2 * w(t)); r.head(22 - 4 * w(t), 10 * w(t, 1, 0.3))
	r.foot(1, Vector3(0.01, 0.0, -0.44), 0, 8, Vector3(0.12, 1, -0.4)); r.foot(-1, Vector3(-0.01, 0.0, -0.36), 0, 8, Vector3(-0.12, 1, -0.4))
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.045 * s, 0.20, 0.27), Vector3(s, 0.1, 0.5), Vector3(0, 1, 0.2), Vector3(0, 0, 1)); r.grip(s, 0.6)
static func sit(r: PersonRig, t: float) -> void:
	var b := w(t, 2)
	r.hip = Vector3(0, 0.555, 0.03) - PersonRig.REST[0]
	r.q[0] = PersonRig.rot(-3)
	r.torso(15 + b, 4 * w(t), 0); r.head(-5, 12 * w(t, 1, 0.2), 0)
	r.foot(1, Vector3(0.06, 0, -0.40), 0, 14, Vector3(0.2, 1, -1)); r.foot(-1, Vector3(-0.06, 0, -0.30), 0, 14, Vector3(-0.2, 1, -1))
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.15 * s, 0.70, -0.27), Vector3(s, 0, 0.5), Vector3(-0.6 * s, 0.1, -1), Vector3(0, -1, 0)); r.grip(s, 0.3)

# --- jobs ------------------------------------------------------------------------------------------------
const WHEEL := Vector3(0, 1.12, -0.58)          ## hub of the wheel seen from someone at the helm; spokes end 0.6 m out
static func helm(r: PersonRig, t: float) -> void:     # t is the wheel: 0 hard left, 1 hard right
	var k := t * 2.0 - 1.0
	r.hips(Vector3(0.05 * k, -0.045 - 0.02 * absf(k), 0.0), 3, -6 * k, -4 * k)
	r.torso(11, -11 * k, -9 * k); r.head(-8, 9 * k, 5 * k)
	r.plant(1, Vector3(0.09, 0, 0.09), 0, 18); r.plant(-1, Vector3(-0.09, 0, -0.06), 0, 14)
	for s: int in [1, -1]:
		var a := deg_to_rad(90.0 - s * 66.0 - k * 40.0)
		var d := Vector3(cos(a), sin(a), 0)
		var at := WHEEL + d * 0.46
		r.reach(s, at + Vector3(0, -0.015, 0.085), Vector3(s * 0.9, -1, 0.4), d, Vector3(0, -0.25, -1)); r.grip(s, 0.85)
static func haul(r: PersonRig, t: float) -> void:     # hand over hand on a hanging rope
	var pull := cos(t * 2 * TAU)
	r.hips(Vector3(0, -0.10 + 0.035 * pull, 0.08), 2 - 3 * pull)
	r.torso(4 - 6 * pull, 10 * w(t), 4 * w(t)); r.head(-22 + 4 * pull)
	r.plant(1, Vector3(0.07, 0, 0.17), 0, 20); r.plant(-1, Vector3(-0.07, 0, -0.17), 0, 10)
	for s: int in [1, -1]:
		var u := fposmod(t + (0.0 if s > 0 else 0.5), 1.0)
		var h := lerpf(1.78, 1.02, smoothstep(0, 1, u / 0.58)) if u < 0.58 else lerpf(1.02, 1.78, smoothstep(0, 1, (u - 0.58) / 0.42))
		var off := 0.0 if u < 0.58 else sin((u - 0.58) / 0.42 * PI)
		r.reach(s, Vector3(0.035 * s + 0.07 * s * off, h, -0.36 + 0.10 * off), Vector3(s, -0.7, 0.4), Vector3(0, 1, 0), Vector3(-s, 0, -0.4)); r.grip(s, 0.95 - 0.6 * off)
static func pump(r: PersonRig, t: float) -> void:
	var c: float = cos(t * TAU)
	r.hips(Vector3(0, -0.09 + 0.055 * c, 0.05), 12 - 8 * c)
	r.torso(18 - 13 * c); r.head(-14 + 5 * c)
	r.plant(1, Vector3(0.07, 0, 0.12), 0, 18); r.plant(-1, Vector3(-0.07, 0, -0.14), 0, 10)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.10 * s, 0.93 + 0.24 * c, -0.47), Vector3(s, -0.3, 0.6), Vector3(-s, 0, 0), Vector3(0, -1, -0.2)); r.grip(s, 0.9)
static func row(r: PersonRig, t: float) -> void:      # facing backwards as rowers do is up to the owner
	var reachf := curve([[0.0, 1.0], [0.42, 0.0], [0.55, 0.0], [0.90, 1.0]], t)        # 1 = leaning to the catch
	var lift := curve([[0.0, 0.0], [0.40, 0.0], [0.52, 1.0], [0.88, 1.0]], t)
	r.hip = Vector3(0, 0.555, 0.03) - PersonRig.REST[0]
	r.q[0] = PersonRig.rot(-10 * reachf + 5)
	r.torso(-6 + 42 * reachf); r.head(-22 * reachf + 2)
	for s: int in [1, -1]:
		r.foot(s, Vector3(0.05 * s, 0.05, -0.56), 14, 10, Vector3(0.25 * s, 1, -0.4))
		r.reach(s, Vector3(0.13 * s, 0.86 - 0.09 * lift, lerpf(-0.30, -0.74, reachf)), Vector3(s, -0.8, 0.6), Vector3(-s, 0, 0), Vector3(0, -1, -0.3)); r.grip(s, 0.95)
static func spyglass(r: PersonRig, t: float) -> void:
	r.hips(Vector3(0, -0.015, 0), 0, -10); r.torso(-3 + 0.6 * w(t, 2), 0); r.head(1, 8 + 5 * w(t), -5)
	r.plant(1, Vector3(0.05, 0, 0.09), 0, 24); r.plant(-1, Vector3(-0.04, 0, -0.08), 0, 6)
	r.reach(1, Vector3(0.075, 1.575, -0.21), Vector3(1, -0.25, 0.1), Vector3(-0.1, 0.05, -1), Vector3(-0.9, 0.3, 0))
	r.reach(-1, Vector3(-0.02, 1.545, -0.43), Vector3(-0.7, -1, 0.1), Vector3(0.25, 0, -1), Vector3(0.6, 0.9, 0)); r.grip(1, 0.6); r.grip(-1, 0.6)
static func lean_rail(r: PersonRig, t: float) -> void:   # forearms on a rail 1 m high, 0.35 m ahead
	r.hips(Vector3(0.02, -0.055, 0.17), 22, 0, 4); r.torso(20 + w(t, 2), 3 * w(t), -4); r.head(-24, 18 * w(t, 1, 0.1))
	r.plant(1, Vector3(0.01, 0, 0.16), 0, 12); r.plant(-1, Vector3(0.05, 0.0, 0.02), -30, 10)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.05 * s, 1.055, -0.44), Vector3(s, -0.6, 0.2), Vector3(-0.8 * s, 0.4, -0.7), Vector3(0, -1, 0.1)); r.grip(s, 0.4)
static func work(r: PersonRig, t: float) -> void:        # kneeling, hammering
	var up := curve([[0.0, 0.0], [0.45, 1.0], [0.62, 0.85], [0.80, 0.0], [0.9, 0.08]], t)
	r.hip = Vector3(0, 0.50, 0.12) - PersonRig.REST[0]
	r.q[0] = PersonRig.rot(-14, 8)
	r.torso(26 - 8 * up, -10 + 14 * up * -1.0); r.head(8 + 4 * up)
	r.foot(1, Vector3(0.05, 0.035, 0.40), -62, 6, Vector3(0.1, -1, -0.8)); r.foot(-1, Vector3(-0.06, 0, -0.25), 0, 8, Vector3(-0.1, 1, -1))
	r.reach(1, Vector3(0.20 + 0.06 * up, 0.52 + 0.42 * up, -0.38 + 0.20 * up), Vector3(1, -0.3, 0.5), Vector3(-0.2, 0.15 + 1.1 * up, -1), Vector3(-1, -0.2, 0)); r.grip(1, 0.95)
	r.reach(-1, Vector3(-0.10, 0.36, -0.42), Vector3(-1, 0, 0.4), Vector3(0.6, 0, -1), Vector3(0.2, -1, 0)); r.grip(-1, 0.4)
static func stir(r: PersonRig, t: float) -> void:
	r.hips(Vector3(0.01 * w(t), -0.02, 0), 4, 0, 2); r.torso(12, -4 + 3 * w(t)); r.head(14, 6 * w(t, 1, 0.2))
	r.plant(1, Vector3(0.04, 0, 0.04), 0, 14); r.plant(-1, Vector3(-0.04, 0, -0.03), 0, 14)
	r.reach(1, Vector3(0.10 + 0.07 * w(t), 1.16, -0.42 + 0.06 * cos(t * TAU)), Vector3(1, -0.2, 0.4), Vector3(-0.3, 1, 0), Vector3(-0.3, -0.3, -1)); r.grip(1, 0.9)
	r.reach(-1, Vector3(-0.205, 1.03, 0.02), Vector3(-1, -0.1, 0.35), Vector3(-0.1, 0.35, 1), Vector3(1, 0.25, 0)); r.grip(-1, 0.35)
static func warm_hands(r: PersonRig, t: float) -> void:
	r.hips(Vector3(0.012 * w(t), -0.05, 0.03), 7, 0, 1.5 * w(t)); r.torso(15 + w(t, 2)); r.head(4)
	r.plant(1, Vector3(0.03, 0, 0.03), 0, 14); r.plant(-1, Vector3(-0.03, 0, -0.03), 0, 14)
	var rub := smoothstep(0.55, 0.65, t) - smoothstep(0.9, 1.0, t)
	for s: int in [1, -1]:
		r.reach(s, Vector3(lerpf(0.12, 0.045, rub) * s, 1.05, -0.40 + 0.03 * rub * s * w(t, 5)), Vector3(s, -0.7, 0.4), Vector3(-0.5 * s, 0.9, 0).lerp(Vector3(0, 1, -0.3), rub), Vector3(0, -0.25, -1).lerp(Vector3(-s, 0, 0), rub)); r.grip(s, 0.05)
static func listen(r: PersonRig, t: float) -> void:      # ear to a door in front
	r.hips(Vector3(0, -0.14, 0.02), 8, -32); r.torso(12, -14, -6 + w(t, 2)); r.head(2, -22, -10)
	r.plant(1, Vector3(0.04, 0, 0.16), -8, 24); r.plant(-1, Vector3(-0.02, 0, -0.12), 0, -4)
	r.reach(-1, Vector3(-0.20, 1.30, -0.44), Vector3(-1, -0.8, 0), Vector3(0.3, 1, 0), Vector3(0, 0, -1)); r.grip(-1, 0.05)
	r.arm(1, 24, 14, 70); r.grip(1, 0.3)

# --- weapons --------------------------------------------------------------------------------------------------
static func _fight_legs(r: PersonRig, z := 0.0, turn := -20.0, low := -0.085) -> void:
	r.hips(Vector3(0, low, z), 4, turn)
	r.plant(1, Vector3(0.02, 0, -0.22), 0, 0); r.plant(-1, Vector3(-0.07, 0, 0.17), 0, 52)
static func sword(r: PersonRig, t: float) -> void:
	k_guard(r); r.hip.y += 0.008 * w(t); r.q[2] = r.q[2] * PersonRig.rot(1.2 * w(t, 1, 0.2))
static func k_guard(r: PersonRig) -> void:
	_fight_legs(r, 0.0, 32); r.torso(6, -12); r.head(-4, -18)
	r.reach(1, Vector3(0.25, 1.10, -0.40), Vector3(1, -1, 0.5), Vector3(-0.28, 0.80, -0.72), Vector3(-1, -0.2, 0)); r.grip(1, 0.95)
	r.reach(-1, Vector3(-0.34, 1.16, 0.10), Vector3(-1, -0.6, 0.5), Vector3(0.3, 0.8, -0.8), Vector3(1, -0.2, 0)); r.grip(-1, 0.4)
static func k_cut_back(r: PersonRig) -> void:
	_fight_legs(r, 0.06, 6); r.torso(-6, -30, -4); r.head(0, 22)
	r.reach(1, Vector3(0.36, 1.66, 0.10), Vector3(1, -0.1, 0.4), Vector3(0.25, 0.75, 0.75), Vector3(-0.8, 0, -0.6)); r.grip(1, 1)
	r.reach(-1, Vector3(-0.30, 1.22, -0.30), Vector3(-1, -0.6, 0.3), Vector3(0.3, 0.8, -0.8), Vector3(1, 0, -0.3)); r.grip(-1, 0.4)
static func k_cut_hit(r: PersonRig) -> void:
	_fight_legs(r, -0.12, 34, -0.12); r.torso(14, 6, 4); r.head(-10, -26)
	r.reach(1, Vector3(0.12, 1.24, -0.60), Vector3(1, -0.7, 0.2), Vector3(-0.35, 0.10, -1), Vector3(-0.7, -0.8, 0)); r.grip(1, 1)
	r.arm(-1, -30, 34, 40); r.grip(-1, 0.5)
static func k_cut_through(r: PersonRig) -> void:
	_fight_legs(r, -0.12, 46, -0.13); r.torso(18, 22, 6); r.head(-12, -44)
	r.reach(1, Vector3(-0.20, 0.96, -0.46), Vector3(0.9, -0.2, -0.3), Vector3(-0.9, -0.5, -0.1), Vector3(-0.2, -0.6, 0.6)); r.grip(1, 1)
	r.arm(-1, -42, 36, 44); r.grip(-1, 0.5)
static func k_back_back(r: PersonRig) -> void:
	_fight_legs(r, 0.05, 46); r.torso(4, 26, 4); r.head(0, -50)
	r.reach(1, Vector3(-0.18, 1.42, -0.30), Vector3(0.9, -0.1, -0.6), Vector3(-0.6, 0.65, 0.5), Vector3(0.0, -0.4, 1)); r.grip(1, 1)
	r.arm(-1, -20, 30, 50); r.grip(-1, 0.5)
static func k_back_hit(r: PersonRig) -> void:
	_fight_legs(r, -0.12, 20, -0.12); r.torso(10, -8, -3); r.head(-8, 0)
	r.reach(1, Vector3(0.22, 1.20, -0.60), Vector3(1, -0.7, 0.2), Vector3(-0.10, 0.05, -1), Vector3(0.7, -0.6, 0)); r.grip(1, 1)
	r.arm(-1, 10, 34, 50); r.grip(-1, 0.5)
static func k_back_through(r: PersonRig) -> void:
	_fight_legs(r, -0.10, 0, -0.11); r.torso(6, -30, -4); r.head(-6, 28)
	r.reach(1, Vector3(0.62, 1.12, -0.16), Vector3(0.4, -1, 0.6), Vector3(0.95, 0.1, 0.1), Vector3(0.0, -0.5, 1)); r.grip(1, 1)
	r.reach(-1, Vector3(-0.28, 1.20, -0.34), Vector3(-1, -0.6, 0.3), Vector3(0.3, 0.8, -0.8), Vector3(1, 0, -0.3)); r.grip(-1, 0.4)
static func k_block(r: PersonRig) -> void:
	_fight_legs(r, 0.06, 16, -0.13); r.torso(-3, 0); r.head(-2, -14)
	r.reach(1, Vector3(0.30, 1.46, -0.40), Vector3(1, -0.9, 0), Vector3(-1, 0.35, -0.12), Vector3(0, -0.4, -1)); r.grip(1, 1)
	r.reach(-1, Vector3(-0.24, 1.26, -0.28), Vector3(-1, -0.6, 0.3), Vector3(0, 1, 0), Vector3(0, 0, -1)); r.grip(-1, 0.3)
static func parry(r: PersonRig, t: float) -> void:       # holds the blade across, ready to take a blow
	k_block(r); r.hip.y += 0.006 * w(t); r.q[2] = r.q[2] * PersonRig.rot(1.0 * w(t, 1, 0.2))
static func pistol(r: PersonRig, _t: float) -> void: k_pistol(r)
static func k_pistol(r: PersonRig) -> void:              # held ready, muzzle up
	r.hips(Vector3(0, -0.03, 0), 1, 16); r.plant(1, Vector3(0.03, 0, -0.10), 0, 6); r.plant(-1, Vector3(-0.05, 0, 0.10), 0, 34)
	r.torso(2, -8); r.head(-1, -6)
	r.reach(1, Vector3(0.24, 1.24, -0.26), Vector3(0.7, -1, 0.3), Vector3(-0.15, 0.95, -0.40), Vector3(-1, 0, 0)); r.grip(1, 0.85)
	r.arm(-1, 6, 14, 30, -8); r.grip(-1, 0.35)
static func aim(r: PersonRig, _t: float) -> void: k_aim(r)
static func k_aim(r: PersonRig) -> void:
	r.hips(Vector3(0, -0.03, -0.01), 1, 38); r.plant(1, Vector3(0.0, 0, -0.14), 0, -4); r.plant(-1, Vector3(-0.05, 0, 0.13), 0, 50)
	r.torso(1, 2); r.head(1, -38, -3)
	r.reach(1, Vector3(0.10, 1.475, -0.60), Vector3(0.7, -1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)); r.grip(1, 0.8)
	r.arm(-1, -14, 20, 26, 0); r.grip(-1, 0.4)
static func k_kick(r: PersonRig) -> void:
	k_aim(r); r.torso(-7, 2); r.reach(1, Vector3(0.14, 1.66, -0.46), Vector3(0.8, -1, 0), Vector3(0, 0.75, -0.7), Vector3(-1, 0, 0))
static func _load(r: PersonRig) -> void:
	r.hips(Vector3(0, -0.02, 0), 1); r.plant(1, Vector3(0.03, 0, 0.03), 0, 14); r.plant(-1, Vector3(-0.03, 0, -0.05), 0, 14)
	r.torso(8); r.head(24, -4)
	r.reach(1, Vector3(0.10, 1.10, -0.30), Vector3(1, -0.8, 0.3), Vector3(-0.55, 0.75, -0.3), Vector3(-0.8, -0.4, 0.2)); r.grip(1, 0.85)
static func k_load_a(r: PersonRig) -> void:
	_load(r); r.reach(-1, Vector3(-0.08, 1.16, -0.32), Vector3(-1, -0.6, 0.3), Vector3(0.4, 0.5, -0.6), Vector3(0.7, -0.6, 0)); r.grip(-1, 0.6)
static func k_load_b(r: PersonRig) -> void:              # reaches for the cartridge box
	_load(r); r.head(20, 14); r.reach(-1, Vector3(-0.20, 0.94, -0.06), Vector3(-1, 0.2, 0.4), Vector3(0.3, 0, -1), Vector3(0.8, -0.6, 0)); r.grip(-1, 0.6)
static func k_load_c(r: PersonRig) -> void:              # ramrod up
	_load(r); r.reach(-1, Vector3(-0.10, 1.40, -0.40), Vector3(-1, -0.4, 0.3), Vector3(-0.4, 0.8, -0.3), Vector3(0.6, -0.2, 0.4)); r.grip(-1, 0.7)
static func k_load_d(r: PersonRig) -> void:              # ramrod down
	_load(r); r.torso(10); r.reach(-1, Vector3(-0.06, 1.26, -0.36), Vector3(-1, -0.4, 0.3), Vector3(-0.4, 0.8, -0.3), Vector3(0.6, -0.2, 0.4)); r.grip(-1, 0.7)

# --- gestures ------------------------------------------------------------------------------------------------
static func k_stand(r: PersonRig) -> void:
	stand(r, 0.0, 0.0); arms_down(r)
static func k_throw_back(r: PersonRig) -> void:
	r.hips(Vector3(0.03, -0.06, 0.09), -2, -20); r.plant(1, Vector3(0.05, 0, 0.18), 0, 34); r.plant(-1, Vector3(-0.03, 0, -0.18), 8, 4)
	r.torso(-10, -28, -6); r.head(-2, 40)
	r.reach(1, Vector3(0.42, 1.56, 0.24), Vector3(1, -0.4, 0.4), Vector3(-0.3, 0.9, 0.4), Vector3(0, 0.3, -1)); r.grip(1, 0.7); r.arm(-1, 62, 16, 26); r.grip(-1, 0.2)
static func k_throw_go(r: PersonRig) -> void:
	r.hips(Vector3(-0.02, -0.07, -0.10), 6, 16); r.plant(1, Vector3(0.05, 0, 0.18), -34, 14); r.plant(-1, Vector3(-0.03, 0, -0.20), 0, 6)
	r.torso(12, 14, 4); r.head(-10, -22)
	r.reach(1, Vector3(0.22, 1.66, -0.52), Vector3(1, -0.4, 0), Vector3(-0.8, 0.5, -0.2), Vector3(0, -0.4, -1)); r.grip(1, 0.1); r.arm(-1, -10, 22, 40); r.grip(-1, 0.4)
static func k_throw_end(r: PersonRig) -> void:
	k_throw_go(r); r.torso(22, 26, 6); r.reach(1, Vector3(-0.08, 1.02, -0.52), Vector3(1, -0.2, 0), Vector3(-1, 0, 0), Vector3(0, -1, 0)); r.arm(-1, -26, 22, 44)
static func k_use(r: PersonRig) -> void:
	stand(r, 0, 0); r.hips(Vector3(0, -0.04, -0.03), 5, 6); r.torso(9, 8); r.head(6, -8); arms_down(r)
	r.plant(1, Vector3(0.03, 0, 0.03), 0, 12); r.plant(-1, Vector3(-0.03, 0, -0.05), 0, 12)
	r.reach(1, Vector3(0.13, 1.13, -0.50), Vector3(1, -0.8, 0.2), Vector3(-0.7, 0.7, -0.2), Vector3(0, -0.5, -1)); r.grip(1, 0.35)
static func k_floor(r: PersonRig) -> void:
	r.hips(Vector3(0, -0.42, 0.13), 30); r.torso(34); r.head(-14)
	r.plant(1, Vector3(0.04, 0, 0.14), -30, 14); r.plant(-1, Vector3(-0.04, 0, -0.14), 0, 12)
	r.reach(1, Vector3(0.14, 0.20, -0.40), Vector3(1, 0.4, 0.4), Vector3(-0.6, 0, -1), Vector3(-0.3, -1, 0)); r.grip(1, 0.6); r.arm(-1, 30, 14, 60); r.grip(-1, 0.3)
static func k_grab_a(r: PersonRig) -> void:              # arm round the neck of someone 0.45 m ahead
	r.hips(Vector3(0, -0.05, -0.06), 7); r.torso(8, -8); r.head(-6)
	r.plant(1, Vector3(0.04, 0, 0.16), -16, 14); r.plant(-1, Vector3(-0.03, 0, -0.16), 0, 8)
	r.reach(1, Vector3(0.24, 1.46, -0.52), Vector3(1, -0.2, 0), Vector3(-0.6, 0.4, -0.8), Vector3(-1, 0, 0.2)); r.reach(-1, Vector3(-0.24, 1.46, -0.50), Vector3(-1, -0.2, 0), Vector3(0.6, 0.4, -0.8), Vector3(1, 0, 0.2)); r.grip(1, 0.1); r.grip(-1, 0.1)
static func k_grab_b(r: PersonRig) -> void:
	r.hips(Vector3(0, -0.07, 0.03), 0); r.torso(-2, 6); r.head(6, -14, 6)
	r.plant(1, Vector3(0.06, 0, 0.18), 0, 24); r.plant(-1, Vector3(-0.05, 0, -0.10), 0, 8)
	r.reach(1, Vector3(-0.12, 1.42, -0.42), Vector3(0.7, -0.5, -0.8), Vector3(-1, 0.2, 0.2), Vector3(0, -0.2, 1)); r.reach(-1, Vector3(-0.10, 1.54, -0.30), Vector3(-1, -0.3, -0.3), Vector3(0.5, 0.8, -0.3), Vector3(0.6, 0, -0.7)); r.grip(1, 0.8); r.grip(-1, 0.6)
static func k_grab_c(r: PersonRig) -> void:
	k_grab_b(r); r.hips(Vector3(0, -0.12, 0.09), -3); r.torso(-7, 9); r.plant(1, Vector3(0.06, 0, 0.18), 0, 24); r.plant(-1, Vector3(-0.05, 0, -0.10), 6, 8)
static func k_grab_d(r: PersonRig) -> void:              # lets the body down
	r.hips(Vector3(0, -0.30, 0.10), 24); r.torso(30); r.head(-6); r.plant(1, Vector3(0.05, 0, 0.18), -24, 16); r.plant(-1, Vector3(-0.05, 0, -0.10), 0, 10)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.15 * s, 0.72, -0.46), Vector3(s, 0, 0.3), Vector3(-0.3 * s, 0.2, -1), Vector3(-0.6 * s, 0.8, 0)); r.grip(s, 0.4)
static func k_taken_a(r: PersonRig) -> void:             # held from behind, hands at the arm round the neck
	r.hips(Vector3(0, -0.05, 0.10), -10); r.torso(-14); r.head(-16, 8); r.plant(1, Vector3(0.05, 0, -0.02), 10, 14); r.plant(-1, Vector3(-0.05, 0, -0.14), 16, 14)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.09 * s, 1.44, -0.10), Vector3(s, -0.5, -0.5), Vector3(-0.6 * s, 0.7, 0), Vector3(0, 0, 1)); r.grip(s, 0.6)
static func k_taken_b(r: PersonRig) -> void:
	k_taken_a(r); r.torso(-10, 12, 6); r.head(-12, -10); r.plant(1, Vector3(0.09, 0.05, -0.20), 20, 14)
static func k_taken_c(r: PersonRig) -> void:
	r.hips(Vector3(0, -0.34, 0.06), 0); r.torso(16); r.head(28, 10, 8); r.plant(1, Vector3(0.06, 0, -0.10), 0, 20); r.plant(-1, Vector3(-0.06, 0, -0.26), 10, 16)
	for s: int in [1, -1]:
		r.arm(s, 8, 12, 16); r.grip(s, 0.2)
static func k_hurt(r: PersonRig) -> void:
	r.hips(Vector3(-0.02, -0.09, 0.07), 4, -10); r.torso(22, -20, -8); r.head(12, 14, -8); r.plant(1, Vector3(0.03, 0, 0.13), 0, 20); r.plant(-1, Vector3(-0.04, 0, -0.07), 0, 14)
	r.reach(1, Vector3(-0.02, 1.16, -0.25), Vector3(1, -0.3, -0.3), Vector3(-0.8, 0.4, 0), Vector3(0, 0, 1)); r.arm(-1, 34, 32, 60); r.grip(1, 0.3); r.grip(-1, 0.3)
static func _wave(r: PersonRig, k: float) -> void:
	stand(r, 0.3, 0); r.torso(-2, 0, 5); r.head(-4, 0, -3); arms_down(r)
	r.reach(1, Vector3(0.40 + 0.13 * k, 1.90 - 0.03 * absf(k), -0.06), Vector3(1, -0.4, 0), Vector3(-1, 0.45 * k, 0), Vector3(0, 0, -1)); r.grip(1, 0.0)
static func k_wave_a(r: PersonRig) -> void: _wave(r, 1.0)
static func k_wave_b(r: PersonRig) -> void: _wave(r, -0.7)
static func k_whistle(r: PersonRig) -> void:
	stand(r, 0, 0); r.torso(-4); r.head(-6); arms_down(r); r.reach(1, Vector3(0.075, 1.475, -0.185), Vector3(1, -0.7, -0.2), Vector3(-0.5, 0.9, 0.3), Vector3(-0.5, 0, 1)); r.grip(1, 0.7)
static func k_whistle_b(r: PersonRig) -> void:
	k_whistle(r); r.torso(4); r.head(-2)
static func k_drink_a(r: PersonRig) -> void:
	stand(r, 0.3, 0); r.head(2); arms_down(r); r.reach(1, Vector3(0.13, 1.36, -0.25), Vector3(1, -0.7, 0), Vector3(-0.2, 1, -0.1), Vector3(-1, 0, 0)); r.grip(1, 0.8)
static func k_drink_b(r: PersonRig) -> void:
	stand(r, 0.3, 0); r.torso(-9); r.head(-24); arms_down(r); r.reach(1, Vector3(0.13, 1.60, -0.17), Vector3(1, -0.1, -0.2), Vector3(-0.35, 0.25, 0.9), Vector3(-1, 0, 0)); r.grip(1, 0.8)
static func k_salute(r: PersonRig) -> void:
	stand(r, 0, 0, -0.01); r.torso(-5); r.head(1); arms_down(r); r.reach(1, Vector3(0.20, 1.635, -0.13), Vector3(1, -0.2, 0.1), Vector3(-0.1, 0.2, 1), Vector3(-0.25, -1, -0.3)); r.grip(1, 0.0)
static func k_point(r: PersonRig) -> void:
	stand(r, 0.4, 0); r.hips(Vector3(0.0, -0.03, -0.03), 3, 10); r.plant(1, Vector3(0.02, 0, -0.10), 0, 8); r.plant(-1, Vector3(-0.03, 0, 0.09), 0, 26)
	r.torso(4, 14); r.head(-2, -20); arms_down(r); r.reach(1, Vector3(0.12, 1.46, -0.66), Vector3(0.8, -1, 0), Vector3(-0.35, 1, 0), Vector3(-1, -0.3, 0)); r.grip(1, 0.22)
static func k_shout(r: PersonRig) -> void:               # hands cupped at the mouth
	stand(r, 0, 0); r.torso(3); r.head(-12)
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.115 * s, 1.545, -0.195), Vector3(s, -0.5, -0.1), Vector3(0.1 * s, 0.75, 0.6), Vector3(-1.0 * s, 0, 0.15)); r.grip(s, 0.15)

# --- going down -----------------------------------------------------------------------------------------------
static func k_fall_back(r: PersonRig) -> void:
	r.hip = Vector3(0, 0.42, 0.12) - PersonRig.REST[0]; r.q[0] = PersonRig.rot(42); r.torso(18); r.head(14)
	r.foot(1, Vector3(0.05, 0.02, -0.10), 6, 16); r.foot(-1, Vector3(-0.05, 0.04, -0.22), 16, 16)
	r.arm(1, 40, 42, 40); r.arm(-1, 30, 48, 30)
static func k_dead_0(r: PersonRig) -> void:              # on the back
	_on_back(r, 0.125); r.torso(-3, 6, 4); r.head(-2, 34, 6)
	r.leg(1, 4, 13, 14, -42, 22); r.leg(-1, 22, 16, 48, -34, 34); r.arm(1, 10, 58, 34, -40); r.arm(-1, 6, 30, 22, 30); r.grip(1, 0.35); r.grip(-1, 0.3)
static func k_dead_0b(r: PersonRig) -> void:
	k_dead_0(r); r.hip.y += 0.03; r.head(10, 30); r.arm(1, 20, 54, 40, -40); r.leg(-1, 30, 16, 60, -34, 34)
static func k_dead_1(r: PersonRig) -> void:              # face down
	r.hip = Vector3(0, 0.125, 0.05) - PersonRig.REST[0]; r.q[0] = PersonRig.rot(-90, 0, 0)
	r.torso(-3, -5, 5); r.head(-10, 52, 0); r.leg(1, 1, 10, 8, -58, -16); r.leg(-1, 10, 26, 42, -56, -10)
	r.arm(1, 8, 118, 62, -90); r.arm(-1, -6, 26, 14, 20); r.grip(1, 0.3); r.grip(-1, 0.3)
static func k_knees(r: PersonRig) -> void:
	r.hip = Vector3(0, 0.53, 0.02) - PersonRig.REST[0]; r.q[0] = PersonRig.rot(-2); r.torso(16, 5); r.head(26, 8, 6)
	r.foot(1, Vector3(0.02, 0.03, 0.42), -68, 6, Vector3(0.08, -0.6, -1)); r.foot(-1, Vector3(-0.02, 0.03, 0.42), -68, 6, Vector3(-0.08, -0.6, -1)); r.arm(1, 8, 12, 24); r.arm(-1, 6, 14, 18); r.grip(1, 0.3); r.grip(-1, 0.3)
static func k_knees_b(r: PersonRig) -> void:
	k_knees(r); r.torso(26, 5); r.q[0] = PersonRig.rot(-14); r.foot(1, Vector3(0.02, 0.03, 0.42), -68, 6, Vector3(0.08, -0.6, -1)); r.foot(-1, Vector3(-0.02, 0.03, 0.42), -68, 6, Vector3(-0.08, -0.6, -1)); r.arm(1, 24, 12, 24); r.arm(-1, 20, 14, 18)
static func k_allfours(r: PersonRig) -> void:
	r.hip = Vector3(0, 0.50, 0.10) - PersonRig.REST[0]; r.q[0] = PersonRig.rot(-62); r.torso(4); r.head(8)
	r.foot(1, Vector3(0.02, 0.03, 0.56), -68, 6, Vector3(0.05, -1, -0.5)); r.foot(-1, Vector3(-0.02, 0.03, 0.40), -68, 6, Vector3(-0.05, -1, -0.5))
	for s: int in [1, -1]:
		r.reach(s, Vector3(0.22 * s, 0.10, -0.38), Vector3(s, 0, 1), Vector3(-0.9 * s, 0, -0.5), Vector3(0, -1, 0)); r.grip(s, 0.05)
