class_name Schedule extends Node
## What the prison ship does with her hours, beyond each person's own routine: the hourly lamp to the frigate,
## answering a cut cable, and sailing for the fort at five. Every step needs hands, so every step can be stopped.
signal sailed
signal delivered
const COURSE := [Vector3(445, 0, -360), Vector3(440, 0, -160), Vector3(440, 0, 60), Vector3(470, 0, 125)]
var night: Node
var prison: PrisonShip
var ship: Ship
var sailing := false
var _hour := -1
var _leg := 0
var _adrift := 0.0
var _second := false
var _tick := 0.0
var _missed := 0
var _called := false

func _physics_process(delta: float) -> void:
	_tick += delta
	if sailing:
		_steer()
	if _tick < 0.5:
		return
	_tick = 0.0
	var t := Sim.night_hours()
	_hourly_lamp(t)
	_mind_the_cable(t)
	if not sailing and t >= PrisonShip.ALL_HANDS and not _called:
		_called = true
		var o := _officer()
		if o:
			Game.say(o, o.person_name, "All hands! All hands to the anchor! We sail for the fort at five!", "shout")
	if not sailing and t >= PrisonShip.SAILS and t < 13.0:
		_try_to_sail()

func _officer() -> Person:
	for n in ["Lieutenant Harrow", "Captain Pike"]:
		var p: Person = prison.folk.get(n)
		if Kit.able(p) and p.ship == ship:
			return p
	return null

func _hourly_lamp(t: float) -> void:
	var lamps: SignalLamps = prison.things.signal_lamps
	if int(t) == _hour:
		return
	var first := _hour < 0
	_hour = int(t)
	if first or t > PrisonShip.SAILS:
		return
	var o := _officer()
	if o and not o.asleep and not lamps.broken and Kit.level(o) < Awareness.SEARCHING and ship.room_at(o.global_position) == "quarterdeck":
		lamps.send("well", o)
	elif Sea.time - lamps.last_well > 90.0:
		_missed += 1
		night.tell_frigate("silent", ship.global_position)

## Cut loose, she drifts. If someone aboard notices and three free hands reach the bow, the second anchor goes down.
func _mind_the_cable(_t: float) -> void:
	if sailing or ship.anchor_down or _second:
		_adrift = 0.0
		return
	_adrift += 0.5
	if _adrift < 14.0:
		return
	var o := _officer()
	if o == null:
		return
	if _adrift < 14.6:
		Game.say(o, o.person_name, "We're adrift! Three hands to the second anchor!", "shout")
	var sent := 0
	var there := 0
	for p: Person in prison.folk.values():
		if sent < 3 and Kit.able(p) and p.ship == ship and Kit.gist(p) in ["guard", "sleeper", "cook"] and Kit.level(p) < Awareness.HOSTILE:
			sent += 1
			if p.position.distance_to(ship.layout.marks.winch) < 2.6:
				there += 1
			elif fmod(_adrift, 6.0) < 0.5:
				Kit.order(p, ship.layout.marks.winch, "work")
	if there >= 3:
		_second = true
		if ship.has_method("drop_second_anchor"):
			ship.call("drop_second_anchor")
		else:
			ship.anchor_down = true
		Game.say(o, o.person_name, "She holds! Who cut that cable?", "shout")

func _try_to_sail() -> void:
	var hands := prison.hands_awake()
	var o := _officer()
	if hands < 4 or o == null:
		return                            # nobody to raise the anchor: she stays where she is
	sailing = true
	ship.anchor_down = false
	Game.say(o, o.person_name, "Anchor's up! Make sail for the fort!", "shout")
	sailed.emit()

func _steer() -> void:
	ship.muster(["helm", "sails"], "navy")
	if ship.get("aground"):
		ship.sail_set = 0.0
		return
	var o := _officer()
	if o == null or prison.hands_awake() < 3:
		ship.sail_set = move_toward(ship.sail_set, 0.0, 0.01)
		return
	var goal: Vector3 = COURSE[_leg]
	var to := goal - ship.global_position
	to.y = 0
	if to.length() < 45.0:
		if _leg == COURSE.size() - 1:
			ship.sail_set = 0.0
			ship.anchor_down = true
			sailing = false
			delivered.emit()
			set_physics_process(false)
			return
		_leg += 1
	ship.sail_set = 0.75
	var f := ship.forward()
	ship.rudder = clampf(-f.signed_angle_to(to, Vector3.UP) * 1.6, -1.0, 1.0)
