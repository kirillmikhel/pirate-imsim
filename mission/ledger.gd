class_name Ledger extends Node
## Remembers what really happened, by listening, and decides which ending it adds up to.
var night: Night
var over := false
var chased := false
var alarm := false
var _seen := {}                         ## witness -> traits read
var _killed: Array[String] = []
var _stunned: Array[String] = []
var _notes: Array[String] = []
var _tick := 0.0
var _still := 0.0
var _known := {}                        ## person -> true once connected
var _hinted := false

const TITLES := {
	"clean": "Nobody saw a thing", "known": "They know your name", "hunted": "You brought the navy home",
	"alone": "An empty cage would have been better", "prisoner_dead": "The channel dies with him", "fort": "Five o'clock at the fort"}

func note(text: String) -> void:
	if not _notes.has(text):
		_notes.append(text)

func _ready() -> void:
	night.things.bell.rung.connect(func(_by): alarm = true)
	night.things.signal_lamps.sent.connect(func(what, _by, _r): alarm = alarm or what == "alarm")
	night.schedule.delivered.connect(_at_the_fort)
	for id in ["loose_planks", "cage_planks"]:
		night.things[id].broken_out.connect(func(_by): note("Somebody opened the prison ship's hull from the inside."))
	for id in ["cable_winch", "cable_bow"]:
		night.things[id].cut_through.connect(func(_by): note("The prison ship's anchor cable was cut."))

func _watch(p: Person) -> void:
	if _known.has(p):
		return
	_known[p] = true
	p.downed.connect(func(dead: bool, by: Node): _fell(p, dead, by))
	var a = p.get("awareness")
	if p.faction == "navy" and a is Awareness:
		a.changed.connect(func(l: int, before: int): _noticed(p, l, before))

func _fell(p: Person, dead: bool, _by: Node) -> void:
	if p.faction == "navy":
		(_killed if dead else _stunned).append(p.person_name)
	elif dead and p == night.prisoner:
		_prisoner_dead()

func _noticed(p: Person, l: int, before: int) -> void:
	if l < Awareness.SEARCHING or l < before:
		return
	var c := night.captain
	var a: Awareness = p.get("awareness")
	if a.last_seen_pos.distance_to(c.global_position) < 3.0 and p.facing().dot(c.global_position - p.global_position) > 0.0:
		_seen[p] = {"clothes": c.clothes, "weapon": c.weapon_out, "face": p.global_position.distance_to(c.global_position) < 5.0}

func _physics_process(delta: float) -> void:
	_tick += delta
	if over or _tick < 0.5:
		return
	_tick = 0.0
	for n in get_tree().get_nodes_in_group("person"):
		_watch(n)
	var fc := night.frigate_captain
	if fc and Kit.level(fc) >= Awareness.HOSTILE:
		chased = true
	if night.prisoner.dead:
		_prisoner_dead()
	elif not night.capture.busy:
		_harbour()

func with_captain(p: Person) -> bool:
	var c := night.captain
	return not p.dead and (p.ship != null and p.ship == c.ship or p.global_position.distance_to(c.global_position) < 25.0 or in_harbour(p.global_position))

static func in_harbour(at: Vector3, r := 75.0) -> bool:
	return Vector2(at.x, at.z).distance_to(Vector2(World.PLACES.free_port_harbour.x, World.PLACES.free_port_harbour.z)) < r

func navy_behind() -> bool:
	var f: Ship = night.ships.frigate
	return is_instance_valid(f) and in_harbour(f.global_position, 420.0) and night.frigate_captain != null and Kit.level(night.frigate_captain) >= Awareness.SEARCHING

func _harbour() -> void:
	var c := night.captain
	if not in_harbour(c.global_position):
		_still = 0.0
		return
	if with_captain(night.prisoner):
		finish("hunted" if navy_behind() else ("known" if _described() else "clean"))
		return
	# without him the night is only over if you mean it: lie still, or step ashore
	if not _hinted:
		_hinted = true
		Game.hint.emit("%s is not with you. Stop here and the night is over." % night.prisoner.person_name)
	_still = _still + 0.5 if c.ship == null or c.ship.speed < 0.7 else 0.0
	if _still > 9.0:
		finish("alone")

## Does the navy have a description of you: a report that landed, or a living witness who will make one?
func _described() -> bool:
	if not Sim.reports.is_empty():
		return true
	for p in _seen:
		if is_instance_valid(p) and not p.dead:
			return true
	return false

func _prisoner_dead() -> void:
	finish("prisoner_dead")

func _at_the_fort() -> void:
	if night.prisoner.ship == night.ships.prison and not night.prisoner.dead:
		if night.captain.ship == night.ships.prison and night.prison_kit.cage.holds(night.captain):
			note("You were in the next bunk when the fort's boat came for him.")
		finish("fort")

func finish(kind: String) -> void:
	if over:
		return
	over = true
	Game.facts = gather(kind)
	Game.ended.emit(kind, Game.facts)

func gather(kind: String) -> Dictionary:
	var pr := night.prisoner
	var sloop: Ship = night.ships.sloop
	var spared := 0
	for n in get_tree().get_nodes_in_group("person"):
		if n is Person and n.faction == "navy" and not n.dead and (n.get("surrendered") or _stunned.has(n.person_name)):
			spared += 1
	var seen: Array = []
	for p in _seen:
		if is_instance_valid(p):
			seen.append({"who": p.person_name, "traits": _seen[p], "alive": not p.dead})
	var sloop_text := "afloat"
	if not night.capture._afloat(sloop):
		sloop_text = "sunk"
	elif night.capture._navy_aboard(sloop):
		sloop_text = "taken by the navy"
	elif not in_harbour(sloop.global_position, 200.0):
		sloop_text = "left behind"
	var c := night.captain
	var secret := ""
	if pr.get("told_secret") or Kit.knows(c, "silver_secret"):
		secret = "East of the silver ship runs a channel two fathoms deep. The fort's guns cannot bear on it, and it is on no chart, because %s left it off." % pr.person_name
	return {"title": TITLES[kind], "prisoner_name": pr.person_name,
		"prisoner": "dead" if pr.dead else ("fort" if kind == "fort" else ("free" if with_captain(pr) else ("left" if pr.ship == night.ships.prison else "adrift"))),
		"seen_by": seen, "reports": Sim.reports.duplicate(), "killed": _killed.duplicate(), "stunned": _stunned.duplicate(), "spared": spared,
		"crew_state": crew_state(), "promises": promises(), "vessel": c.ship.ship_name if c.ship else "on foot", "sloop": sloop_text,
		"cargo_left": cargo_left(), "time": Sim.hour, "hour_text": Sim.clock_text(), "captures": night.capture.times, "alarm": alarm,
		"chased": chased, "navy_behind": navy_behind(), "secret": secret, "notes": _notes.duplicate()}

func crew_state() -> Dictionary:
	var out := {}
	for id in night.crew:
		var p: Person = night.crew[id]
		var t := "home with you"
		if not is_instance_valid(p) or p.dead:
			t = "dead"
		elif p.bound:
			t = "in navy hands"
		elif p.ship != night.captain.ship and not in_harbour(p.global_position, 200.0):
			t = "left behind"
		out[id] = t
	return out

func cargo_left() -> float:
	var s: Ship = night.ships.sloop
	return clampf(s.load_tons / 10.0, 0.0, 1.0) if night.capture._afloat(s) else 0.0

## Each of the four was promised one thing. These are read off the state of the world, not off the player's choices.
func promises() -> Dictionary:
	var state := crew_state()
	var sloop: Ship = night.ships.sloop
	var home := in_harbour(night.captain.global_position, 200.0)
	return {
		"pilot": {"promise": "a safe way home", "kept": home and not navy_behind() and state.pilot == "home with you"},
		"gunner": {"promise": "a fair share, paid from the cargo", "kept": home and cargo_left() >= 0.5},
		"carpenter": {"promise": "the ship kept afloat", "kept": night.capture._afloat(sloop) and not night.capture._navy_aboard(sloop)},
		"lookout": {"promise": "nobody left behind", "kept": home and not state.values().any(func(t): return t in ["left behind", "in navy hands"])}}
