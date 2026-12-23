class_name ShipGuns extends RefCounted
## Loading, aiming and firing. A gun is any layout mark named gun_* or chaser.

const SPEED := 85.0                  ## m/s. Slow enough to see the ball coming.
const GRAVITY := 9.81
const RANGE := 420.0

static func setup(s: Ship) -> void:
	if s.spec.powder <= 0:
		return
	for m in s.layout.marks:
		if m.begins_with("gun_") and not m.begins_with("gun_water") or m == "chaser":
			s.guns[m] = {"loaded": true, "t": 0.0}

static func side(gun: String) -> String:
	return "chaser" if gun == "chaser" else gun.substr(4, 1)

static func out_dir(s: Ship, gun: String) -> Vector3:
	match side(gun):
		"p": return -s.right_flat()
		"s": return s.right_flat()
	return s.forward_flat()

## Someone posted at this gun or its neighbour, or any idle hand, badly.
static func hands(s: Ship, gun: String) -> float:
	var best := s.hands_ok(gun)
	for j in s.crew_jobs:
		if j != gun and s.guns.has(j) and side(j) == side(gun):
			best = maxf(best, 0.9 * s.hands_ok(j))
	if best <= 0.0 and s.free_hands() > 0:
		best = 0.55
	return best

static func bears(s: Ship, gun: String, target: Vector3) -> bool:
	var to := (target - s.global_position) * Vector3(1, 0, 1)
	return to.length() < RANGE and rad_to_deg(to.angle_to(out_dir(s, gun))) < (25.0 if gun == "chaser" else 42.0)

static func step(s: Ship, delta: float) -> void:
	for g in s.guns:
		var gun: Dictionary = s.guns[g]
		if gun.loaded or s.powder <= 0:
			continue
		gun.t -= delta * hands(s, g)
		if gun.t <= 0.0:
			gun.loaded = true
			Sim.make_noise(s.mark(g), "thud", s)

static func fire(s: Ship, side_or_gun: Variant, target: Vector3) -> bool:
	var want: String = str(side_or_gun)
	if side_or_gun is int or side_or_gun is float:
		want = "p" if side_or_gun < 0 else "s"
	for g in s.guns:
		if g != want and side(g) != want:
			continue
		var skill := hands(s, g)
		if not s.guns[g].loaded or s.powder <= 0 or skill <= 0.0 or not bears(s, g, target):
			continue
		_shoot(s, g, target, skill)
		return true
	return false

static func _shoot(s: Ship, g: String, target: Vector3, skill: float) -> void:
	s.guns[g].loaded = false
	s.guns[g].t = s.spec.reload
	s.powder -= 1
	s.flash = 2.5
	var out := out_dir(s, g)
	var from := s.mark(g)
	var edge := s.layout.half_beam(s.layout.marks[g].z)
	from += out * ((edge - absf(s.layout.marks[g].x) + 0.6) if g != "chaser" else absf(s.layout.marks[g].z + s.layout.length * 0.5) + 0.6) + Vector3.UP * 1.1
	var spread := deg_to_rad(0.95 / skill)
	var dir := solve(from, target)
	dir = dir.rotated(Vector3.UP, randfn(0.0, spread)).rotated(out.cross(Vector3.UP).normalized(), randfn(0.0, spread * 0.45))
	Cannonball.launch(s, from, dir * SPEED)
	Sim.make_noise(from, "cannon", s)
	Game.fx.emit("muzzle", from, 1.0)
	Game.fx.emit("cannon", from, 1.0)
	s.gun_fired.emit(g)

## Flat firing solution. Points straight at 45 degrees when out of reach.
static func solve(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	var flat := Vector3(d.x, 0, d.z)
	var x := maxf(flat.length(), 0.1)
	var v2 := SPEED * SPEED
	var disc := v2 * v2 - GRAVITY * (GRAVITY * x * x + 2.0 * d.y * v2)
	var tan_a := (v2 - sqrt(disc)) / (GRAVITY * x) if disc > 0.0 else 1.0
	return (flat / x + Vector3.UP * tan_a).normalized()

static func flight_time(distance: float) -> float:
	return distance / SPEED
