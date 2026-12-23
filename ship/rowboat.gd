class_name Rowboat extends Ship
## Rowed, towed, tied to a hull, or let go. Silent, crosses anything, and a lit one makes a fine decoy.
signal line_changed

const LINE := 6.0                         ## metres of tow line
var towed_by: Ship = null
var moored_to: Ship = null
var moor_local := Vector3.ZERO            ## our place in the other ship's space
var moor_yaw := 0.0
var _stroke := 0.0
var _pull := 0.0
var _steer := 0.0
var _input_age := 10.0

static func create(parent: Node, at: Vector3, heading := Vector3.FORWARD) -> Rowboat:
	var b := Rowboat.new()
	b.layout_id = "rowboat"
	b.ship_name = "rowing boat"
	parent.add_child(b)
	b.global_position = at
	b.set_heading(heading)
	b.reset_physics_interpolation()
	return b

func _init() -> void:
	layout_id = "rowboat"

func _ready() -> void:
	super()
	anchors = 1
	var lamp := Lamp.make(self, layout.marks.lamp_bow, 6.0, false)
	lamp.lamp_name = "boat lantern"
	add_child(Painter.new())
	add_child(Side.new())

func ignores(o: Ship) -> bool:
	return o == towed_by or o == moored_to

## pull -1..1 along the boat, steer -1..1. Call every tick while rowing.
func row(pull: float, steer: float) -> void:
	_pull = clampf(pull, -1.0, 1.0)
	_steer = clampf(steer, -1.0, 1.0)
	_input_age = 0.0
	if absf(pull) > 0.1 and moored_to:
		cast_off_line()
	if absf(pull) > 0.1 and _anchor and not weighing:
		anchor_down = false

func tow_behind(s: Ship) -> void:
	towed_by = s
	moored_to = null
	line_changed.emit()

## Tie up against a hull. Finds the nearest place along her side, or under her bow or stern.
func moor(s: Ship) -> void:
	towed_by = null
	moored_to = s
	var p := s.to_local(global_position)
	var l := s.layout
	var hz := l.length * 0.5
	var gap := layout.half_beam_max + 0.25
	if absf(p.z) > hz - 1.0 and absf(p.x) < l.half_beam(clampf(p.z, -hz + 0.05, hz - 0.05)) + 0.8:
		moor_local = Vector3(clampf(p.x, -1.5, 1.5), 0, signf(p.z) * (hz + gap))
		moor_yaw = PI * 0.5
	else:
		var z := clampf(p.z, -hz + 2.5, hz - 2.0)
		for m: String in ["ladder_side", "ladder_p", "ladder_s"]:      # you tie up at the foot of the ladder, if one is near
			if l.marks.has(m) and signf(l.marks[m].x) == signf(p.x) and absf(l.marks[m].z - z) < 8.0:
				z = l.marks[m].z
		moor_local = Vector3(signf(p.x) * (maxf(l.half_beam(z - 1.8), l.half_beam(z + 1.8)) + gap), 0, z)
		moor_yaw = 0.0 if absf(wrapf(_yaw - s._yaw, -PI, PI)) < PI * 0.5 else PI
	line_changed.emit()

func cast_off_line() -> void:
	towed_by = null
	moored_to = null
	line_changed.emit()

## Push her off empty. She goes where wind and the push take her.
func set_adrift(push := Vector3.ZERO) -> void:
	cast_off_line()
	add_velocity(push)

## Bring a towed boat to the ladder on our lee side, ready to step into.
func haul_alongside(s: Ship) -> void:
	var side := "ladder_s" if s.wind_local().x >= 0.0 else "ladder_p"
	moor(s)
	var at: Vector3 = s.layout.marks.get(side, moor_local)
	moor_local = Vector3(signf(at.x) * (s.layout.half_beam_max + layout.half_beam_max + 0.25), 0, at.z)
	moor_yaw = 0.0

## Nearest hull within reach of a line, or null.
func hull_near(reach := 2.5) -> Ship:
	for o in Ship.all:
		if o != self and is_instance_valid(o) and not o.gone and not (o is Rowboat) \
				and o.global_position.distance_to(global_position) < o.layout.length * 0.5 + 5.0 and ShipContact.closest(self, o).gap < reach:
			return o
	return null

func is_empty() -> bool:
	return people().is_empty()

func _drive(delta: float) -> void:
	_input_age += delta
	for s in [towed_by, moored_to]:
		if s and (not is_instance_valid(s) or s.gone):
			cast_off_line()
	if moored_to:
		var want := moored_to.global_position + moored_to.right_flat() * moor_local.x - moored_to.forward_flat() * moor_local.z
		_follow(want, moored_to.velocity_world(), wrapf(moored_to._yaw + moor_yaw - _yaw, -PI, PI), delta, 3.0)
		return
	if _anchor:
		_follow(global_position, Vector3.ZERO, 0.0, delta, 1.0)
		return
	if towed_by:
		var post: Vector3 = towed_by.global_position - towed_by.forward_flat() * (towed_by.layout.length * 0.5)
		var line := (post - global_position) * Vector3(1, 0, 1)
		var slack := line.length() - LINE
		var turn := wrapf(atan2(-line.x, -line.z) - _yaw, -PI, PI)
		if slack > 0.0:
			_follow(global_position + line.normalized() * slack, towed_by.velocity_world(), turn, delta, 1.6)
		else:
			_follow(global_position, Vector3.ZERO, turn * 0.3, delta, 0.5)
		return
	var working := _input_age < 0.3 and (hands_ok("helm") > 0.0)
	var pull := _pull if working else 0.0
	var steer := _steer if working else 0.0
	# Oars bite in strokes: a surge, then a glide.
	if absf(pull) > 0.1 or absf(steer) > 0.1:
		var was := _stroke
		_stroke = fmod(_stroke + delta / 1.5, 1.0)
		if _stroke < was:
			Sim.make_noise(global_position, "splash", crew_jobs.get("helm"), 0.45)
			Sfx.play("oar", global_position, 0.5)
	var surge := 0.55 + 0.9 * maxf(0.0, sin(_stroke * TAU))
	drive_want = pull * float(spec.top) * (1.0 if pull > 0.0 else 0.6) * surge * load_factor()
	speed += (drive_want - speed) * (1.0 - exp(-delta / (spec.tau_up if absf(pull) > 0.1 else spec.tau_down)))
	yaw_rate = lerpf(yaw_rate, -steer * float(spec.turn), 1.0 - exp(-delta * 2.5))
	_yaw = wrapf(_yaw + yaw_rate * delta, -PI, PI)
	drift = drift.lerp(Sea.wind_dir * Sea.wind_speed * (0.02 if working else 0.07), 1.0 - exp(-delta * 0.6))
	if people().is_empty():
		_yaw += sin(Sea.time * 0.3) * 0.05 * delta

func _follow(at: Vector3, vel: Vector3, turn: float, delta: float, grip: float) -> void:
	var dv := ((at - global_position) * Vector3(1, 0, 1) * grip).limit_length(5.0) + vel * Vector3(1, 0, 1)
	speed = 0.0
	drift = drift.lerp(dv, 1.0 - exp(-delta * 6.0))
	yaw_rate = lerpf(yaw_rate, turn * 1.2, 1.0 - exp(-delta * 3.0))
	_yaw = wrapf(_yaw + yaw_rate * delta, -PI, PI)


## The side of the boat, for whoever is in the water: haul yourself in over the nearer rail.
class Side extends Node3D:
	var boat: Rowboat
	func _ready() -> void:
		boat = get_parent()
		position = Vector3(0, 0.3, 0.4)
		add_to_group("interactable")
	func interact_range() -> float:
		return 2.2
	func interact_at(who: Person) -> Vector3:
		return boat.to_global(Vector3(signf(boat.to_local(who.global_position).x) * 0.7, 0.4, 0.4))
	func interact_prompt(who: Person) -> String:
		return "Climb into the boat" if who.swimming and not boat.gone else ""
	func interact(who: Person) -> void:
		var side := signf(boat.to_local(who.global_position).x)
		who.climb(boat, [Vector3(side * 1.25, -0.9, 0.4), Vector3(side * 1.0, 0.55, 0.4), Vector3(side * 0.3, 0.1, 0.4)])

## The rope at the boat's bow: tie up, or let go. Usable from the boat and from the ship she is tied to.
class Painter extends Node3D:
	var boat: Rowboat
	func _ready() -> void:
		boat = get_parent()
		position = Vector3(0, 0.5, -1.7)
		add_to_group("interactable")
	func interact_range() -> float:
		return 1.9 if boat.towed_by else 3.4
	## Aboard the ship that tows her, the line is made fast at the stern rail.
	func interact_at(who: Person) -> Vector3:
		if boat.towed_by and boat.towed_by == who.ship:
			var l := boat.towed_by.layout
			return boat.towed_by.to_global(Vector3(1.0, l.floors[0].y + 0.8, l.length * 0.5 - 0.7))
		return global_position
	func interact_prompt(who: Person) -> String:
		if boat.gone or boat.crew_jobs.get("helm") == who and absf(boat.speed) > 1.5:
			return ""
		if who.ship == boat:
			var near := boat.hull_near()
			if boat.moored_to:
				return "Cast off"
			return "Tie up here" if near else ""
		if boat.towed_by == who.ship and who.ship:
			return "Haul the boat alongside"
		if boat.moored_to == who.ship and who.ship and who.ship.layout.marks.has("boat_tow"):
			return "Let the boat trail astern"
		return ""
	func interact(who: Person) -> void:
		if who.ship == boat:
			if boat.moored_to:
				boat.cast_off_line()
			else:
				var near := boat.hull_near()
				if near:
					boat.moor(near)
		elif boat.towed_by == who.ship:
			boat.haul_alongside(who.ship)
		else:
			boat.tow_behind(who.ship)
