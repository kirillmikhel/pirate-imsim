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

func setup(b: Ship, to: Ship, base: Vector3) -> void:
	boat = b
	target = to
	_base = base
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
				_unload()
		ALONGSIDE:
			if not boat.has_method("moor"):
				boat.speed = 0.0
				boat.global_position = boat.global_position.lerp(target.to_global(Vector3(6.4, 0, -1.6)), 0.03)
				boat.set_heading(target.forward())
			if t > LEAVES_SHIP:
				stage = HOME
				if boat.has_method("cast_off_line"):
					boat.call("cast_off_line")
		HOME:
			_row(_base, hands)
			if boat.global_position.distance_to(_base) < 14.0:
				stage = DONE
				boat.speed = 0.0
				boat.anchor_down = true

func _row(to: Vector3, hands: int) -> void:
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

func _unload() -> void:
	for i in 2:
		Barrel.make(target, Vector3(3.6, 3.7, -5.0 + i * 0.8), "rum" if i == 0 else "stores")
