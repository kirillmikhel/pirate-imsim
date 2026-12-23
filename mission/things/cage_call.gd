class_name CageCall extends Thing
## Shut in the cage you still have a voice. The guard comes to look, once.
var prison: PrisonShip
var _coming: Person
var _tries := 0
var _wait := 0.0

static func make(p: PrisonShip) -> CageCall:
	var c := CageCall.new()
	c.prison = p
	c.reach = 1.5
	c.on(p.ship, Vector3(1.25, -0.5, -1.4))
	return c

func prompt_for(who: Person) -> String:
	if not prison.cage.holds(who) or prison.cage.door.open or _coming or _wait > 0.0:
		return ""
	return "Call the guard: \"He's dying in here!\""

func used_by(who: Person) -> void:
	Game.say(who, "You", "Guard! He's dying in here!", "voice")
	_wait = 25.0
	_tries += 1
	var g := Kit.nearest(ship, "navy", ship.layout.marks.cage_door)
	if g == null or Sim.hearing({"pos": who.global_position, "loud": Sim.LOUD.voice * 1.5, "ship": ship}, g.global_position, ship) <= 0.0:
		return
	if _tries > 1 or Kit.level(g) >= Awareness.SEARCHING:
		Game.say(g, g.person_name, "I'll not fall for that. Let him die quietly.")
		return
	Game.say(g, g.person_name, "What's wrong with him? Stand back from the gate.")
	_coming = g
	Kit.order(g, prison.cage.door.position + Vector3(-0.8, 0, 0))

func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if _coming == null:
		return
	if not Kit.able(_coming) or _wait <= 0.0:
		_coming = null
	elif _coming.position.distance_to(prison.cage.door.position) < 1.4 and _wait < 23.0:
		prison.cage.door.locked = false
		prison.cage.door.set_open(true, _coming)
		Kit.order(_coming, prison.cage.door.position + Vector3(1.0, 0, 0.2))
		_coming = null
