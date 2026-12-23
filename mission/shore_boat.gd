class_name ShoreBoat extends Node
## The supply boat from the navy base: comes out at dusk, unloads, and goes home. Driven by its two rowers:
## knock them out and it drifts. Also an ordinary rowing boat, so anybody may steal it.
const LEAVES_BASE := 2.75
const LEAVES_SHIP := 4.6
const SPEED := 2.3
enum { WAITING, OUT, ALONGSIDE, HOME, DONE }
var stage := WAITING
var boat: Ship
var target: Ship
var rowers: Array[Person] = []
var _base: Vector3
var _hailed := false

var tarp: Node3D                      ## a HidingPlace among the barrels; whoever is under it goes up with the last load
var _hoist := -1.0
var _load := 0

func setup(b: Ship, to: Ship, base: Vector3) -> void:
	boat = b
	target = to
	_base = base
	var hiding := Kit.cls("HidingPlace")
	if hiding:
		tarp = hiding.call("make", b, Vector3(0, 0.05, -1.0), "Hide under the tarpaulin among the barrels")
		tarp.add_child(Kit.prop("tarpaulin", Vector3(1.0, 0.7, 1.2), Color(0.3, 0.29, 0.24)))
	process_physics_priority = -60       # the oars set speed and heading before the hull moves

func _physics_process(_delta: float) -> void:
	var t := Sim.night_hours()
	if stage == DONE or stage == WAITING and t < LEAVES_BASE:
		return
	var hands := 0
	for r in rowers:
		if Kit.able(r) and r.ship == boat and Kit.level(r) < Awareness.HOSTILE:
			hands += 1
	if hands == 0 or Game.captain and Game.captain.ship == boat and Game.captain.at_station != "":
		return
	match stage:
		WAITING:
			stage = OUT
		OUT:
			var berth := target.to_global(Vector3(6.4, 0, -1.6))
			_row(berth, hands)
			var d := boat.global_position.distance_to(berth)
			if d < 28.0 and not _hailed:
				_hailed = true
				_hail()
			if d < 2.2:
				stage = ALONGSIDE
				if boat.has_method("moor"):
					boat.call("moor", target)
		ALONGSIDE:
			if not boat.has_method("moor"):
				boat.speed = 0.0
				boat.global_position = boat.global_position.lerp(target.to_global(Vector3(6.4, 0, -1.6)), 0.03)
				boat.set_heading(target.forward())
			_unload(t)
			if t > LEAVES_SHIP and _hoist < 0.0:
				stage = HOME
				if boat.has_method("cast_off_line"):
					boat.call("cast_off_line")
		HOME:
			_row(_base, hands)
			if boat.global_position.distance_to(_base) < 14.0:
				stage = DONE
				boat.speed = 0.0
				boat.anchor_down = true

## Round the big hull, never into it.
func _clear(to: Vector3) -> Vector3:
	var here := target.to_local(boat.global_position)
	var there := target.to_local(to)
	var wide := target.layout.half_beam_max + 1.0
	var long := target.layout.length * 0.5 + 2.5
	var meets := false
	for i in range(1, 24):
		var q := here.lerp(there, i / 24.0)
		if absf(q.x) < wide and absf(q.z) < long:
			meets = true
	if not meets:
		return to
	var end := signf(there.z) if absf(there.z) > 1.0 else 1.0
	if absf(here.z) < long + 1.0:                          # alongside: out and past the end first
		return target.to_global(Vector3(signf(here.x) * (wide + 5.0), 0, end * (long + 5.0)))
	return target.to_global(Vector3(signf(there.x) * (wide + 5.0), 0, signf(here.z) * (long + 5.0)))

func _row(to: Vector3, hands: int) -> void:
	to = _clear(to)
	var want := to - boat.global_position
	want.y = 0.0
	var d := want.length()
	if boat.has_method("row"):
		boat.crew_jobs["helm"] = rowers[0] if Kit.able(rowers[0]) else rowers[1]
		var off := -boat.forward().signed_angle_to(want, Vector3.UP)
		boat.call("row", clampf(d * 0.25, 0.25, 1.0) * (1.0 if hands > 1 else 0.6) if absf(off) < 0.8 else 0.1, clampf(off * 1.5, -1.0, 1.0))
		return
	var dir := boat.forward()
	dir.y = 0.0
	dir = dir.normalized().slerp(want.normalized(), 0.02) if dir.dot(want) > -0.98 * d else want.normalized()
	boat.set_heading(dir)
	boat.speed = minf(SPEED * (1.0 if hands > 1 else 0.6), d * 0.5 + 0.2)

## The challenge is spoken aloud across the water, so anyone near enough hears tonight's signal.
func _hail() -> void:
	var guard := Kit.nearest(target, "navy", Vector3(4, 3.7, -1))
	if guard == null:
		return
	Game.say(guard, guard.person_name, "Boat there! Give the signal!", "shout")
	await get_tree().create_timer(3.0, true, true).timeout
	if rowers.is_empty() or not Kit.able(rowers[0]):
		return
	Game.say(rowers[0], rowers[0].person_name, Night.SIGNAL + ". Supplies from the base!", "shout")
	var me := Game.captain
	if me and Sim.hearing({"pos": boat.global_position, "loud": Sim.LOUD.shout, "ship": boat}, me.global_position, me.ship) > 0.05:
		Kit.learn(me, "signal_tonight")
		Game.hint.emit("You heard tonight's signal: %s." % Night.SIGNAL)

## Three loads go up by the yard, the last one with the tarpaulin still over it.
func _unload(t: float) -> void:
	if _hoist >= 0.0:
		_swing_up()
		return
	var due := LEAVES_BASE + 1.1 + _load * 0.3
	if _load < 3 and t > minf(due, LEAVES_SHIP - 0.1 * (3 - _load)):
		if Kit.nearest(target, "navy", Vector3(3, 3.7, -3)) == null:
			return                        # nobody on deck to haul
		_load += 1
		if _load < 3:
			Barrel.make(target, Vector3(3.5, 3.7, -5.4 + _load * 0.8), "rum" if _load == 1 else "stores")
			Sim.make_noise(target.to_global(Vector3(3.5, 3.7, -4.6)), "thud", rowers[0])
		elif tarp:
			_hoist = 0.0

func _swing_up() -> void:
	_hoist += 1.0 / Engine.physics_ticks_per_second
	var a := boat.global_position + Vector3.UP * 0.1
	var top := target.to_global(Vector3(5.6, 6.2, -4.0))
	var b := target.to_global(Vector3(3.2, 3.75, -3.2))
	var u := _hoist / 7.0
	tarp.global_position = a.lerp(top, u / 0.7) if u < 0.7 else top.lerp(b, (u - 0.7) / 0.3)
	var rider: Person = tarp.get("inside")
	if u >= 1.0:
		_hoist = -1.0
		tarp.reparent(target)
		if rider:
			rider.go_aboard(target)
	if rider:
		rider.global_position = tarp.global_position
