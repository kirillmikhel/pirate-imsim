class_name Night extends Node3D
## Main scene. Builds the world, the ships, the people and the things aboard, then lets the night run.
## Nothing here scripts an outcome: every part keeps working when the player does something else.
const SIGNAL := "Two white over one"
const PRISONER := "Ambrose Vey"          ## placeholder: the chart-maker who drew the channel under the main fort

var ships := {}                          ## sloop, prison, frigate, rowboat, shore_boat
var crew := {}                           ## pilot, gunner, carpenter, lookout -> Person
var things := {}                         ## name -> mission object on the prison ship and the sloop
var prisoner: Person
var prison_kit: PrisonShip
var schedule: Schedule
var shore_boat: ShoreBoat
var story: Story
var ledger: Ledger
var capture: Capture
var captain: Captain
var world: Node3D
var frigate_captain: Node

func _ready() -> void:
	Game.world = self
	world = load("res://world/world.gd").new()
	world.name = "World"
	add_child(world)
	_build_ships()
	_build_captain()
	_build_people()
	_build_frigate()
	_build_watchers()
	var hud := Kit.cls("Hud")
	if hud:
		add_child(hud.new())

# --- ships ------------------------------------------------------------------------
func _ship(id: String, layout_id: String, ship_name: String, side: String, at: Vector3, heading: Vector3) -> Ship:
	var maker := Kit.cls("Rowboat") if layout_id == "rowboat" else null
	var s: Ship = maker.new() if maker else Ship.new()
	s.name = id.to_pascal_case()
	s.layout_id = layout_id
	s.ship_name = ship_name
	s.faction = side
	add_child(s)
	s.global_position = at
	s.set_heading(heading.normalized())
	ships[id] = s
	ShipModel.create(s)
	return s

func _build_ships() -> void:
	var sloop := _ship("sloop", "sloop", "Sable Wren", "free", World.PLACES.player_start, Vector3(1, 0, 0.7))
	sloop.anchor_down = true
	Game.player_ship = sloop
	var prison := _ship("prison", "prison", "HMS Penance", "navy", World.PLACES.prison_anchor, Vector3(-1, 0, 0))
	prison.anchor_down = true
	prison.hull_paint = "navy"
	_flag(prison, "navy")
	var frigate := _ship("frigate", "frigate", "HMS Resolute", "navy", World.PLACES.frigate_anchor, Vector3(-1, 0, 0))
	frigate.anchor_down = true
	frigate.hull_paint = "navy"
	_flag(frigate, "navy")
	var boat := _ship("rowboat", "rowboat", "the Wren's boat", "free", sloop.to_global(Vector3(0, 0, 14)), Vector3(1, 0, 0.7))
	if boat.has_method("tow_behind"):
		boat.call("tow_behind", sloop)
	var shore := _ship("shore_boat", "rowboat", "the base's boat", "navy", _shore_start(), Vector3(-1, 0, -0.5))
	prison_kit = PrisonShip.fit_out(prison)
	things = prison_kit.things
	_fit_sloop(sloop)
	_lamps(sloop, ["lamp_stern", "lamp_bow"])
	_lamps(prison, ["lamp_main", "lamp_fore", "lamp_stern", "lamp_gun", "lamp_crew", "lamp_cabin", "lamp_cell"])
	# light where the work is, and dark lanes between: the port side of the gun room, both ends of the hold, the ladder head
	for m in [["lamp_gun", 5.6, Vector3(1.9, 3.15, -2.2)], ["lamp_cell", 5.2, Vector3(0.6, 0.4, 1.8)], ["lamp_main", 7.0, Vector3.INF], ["lamp_stern", 6.0, Vector3.INF], ["lamp_crew", 6.0, Vector3.INF]]:
		var l: Node3D = things["prison_" + m[0]]
		l.reach = m[1]
		if m[2] != Vector3.INF:
			l.position = m[2]
	_lamps(frigate, ["lamp_stern", "lamp_main", "lamp_bow"])
	shore_boat = ShoreBoat.new()
	add_child(shore_boat)
	shore_boat.setup(shore, prison, _shore_start())

## Somewhere off the base with enough water for a boat.
func _shore_start() -> Vector3:
	var from: Vector3 = World.PLACES.navy_base
	var to: Vector3 = World.PLACES.prison_anchor
	for i in 40:
		var p := from.lerp(to, i / 60.0)
		if Sea.depth(p.x, p.z) > 1.2:
			return p
	return from.lerp(to, 0.5)

func _flag(s: Ship, f: String) -> void:
	if s.has_method("set_flag"):
		s.call("set_flag", f)
	else:
		s.flag = f

func _lamps(s: Ship, marks: Array) -> void:
	var lamp := Kit.cls("Lamp")
	if lamp == null:
		return
	for m: String in marks:
		var l: Node3D = lamp.new()
		l.name = m
		l.position = s.layout.marks[m]
		s.add_child(l)
		things[s.layout_id + "_" + m] = l

func _fit_sloop(s: Ship) -> void:
	# a full hold: she is slow and deep until the player decides what the cargo is worth
	if "cargo" in s and s.cargo.is_empty() and s.has_method("load_cargo"):
		s.call("load_cargo", 10.0)
	elif not "cargo" in s:
		s.load_tons = 10.0
	for side in ["ladder_p", "ladder_s"]:          # or nobody who swims back gets aboard again
		var foot: Vector3 = s.layout.marks[side]
		things["sloop_" + side] = ClimbRoute.make(s, [foot + Vector3(0, -0.7, 0), Vector3(foot.x, s.layout.floors[0].y, foot.z), Vector3(foot.x * 0.68, s.layout.floors[0].y, foot.z)], "Climb aboard")
	things.sloop_chest = Locker.make(s, Vector3(-1.5, -1.1, 7.2), "your sea chest", {"navy_coat": 1, "transfer_order": 1, "rum": 1})

# --- people -----------------------------------------------------------------------
static func person(role: String, ship: Ship, post, who_name: String) -> Person:
	var at: Vector3 = ship.layout.marks[post] if post is String else post
	var maker := Kit.cls("Npc")
	for m in maker.get_script_method_list():
		if m.name == "make":
			return maker.call("make", role, ship, post, who_name)
	var p := Npc.new()
	p.role = role
	p.person_name = who_name
	p.faction = "navy" if not role in ["crew", "prisoner"] else role
	p.post = at
	ship.add_child(p)
	p.ship = ship
	p.position = ship.nav.nearest_pos(at) + Vector3.UP * 0.05
	return p

func _build_captain() -> void:
	captain = load("res://people/captain/captain.gd").new()
	captain.name = "Captain"
	captain.faction = "crew"
	add_child(captain)
	captain.place(ships.sloop.mark("spawn") + Vector3.UP * 0.1, World.PLACES.prison_anchor - World.PLACES.player_start)

func _build_people() -> void:
	var sloop: Ship = ships.sloop
	var maker := Kit.cls("Crew")
	for id in ["pilot", "gunner", "carpenter", "lookout"]:
		var p: Person
		if maker:
			p = maker.call("make", id, sloop)
		else:
			p = person("crew", sloop, {"pilot": "helm", "gunner": "gun_s", "carpenter": "pump", "lookout": "lookout"}[id], id.capitalize())
		crew[id] = p
	var pm := Kit.cls("Prisoner")
	if pm:
		prisoner = pm.call("make", "prisoner", ships.prison, "prisoner", PRISONER)
	else:
		prisoner = person("prisoner", ships.prison, "prisoner", PRISONER)
	prisoner.bound = true
	prison_kit.man()
	things.cage_door.opened.connect(func(_by): _set_free())
	things.handover = Handover.offer_to(prison_kit.folk["Lieutenant Harrow"], prison_kit)
	things.cage_call = CageCall.make(prison_kit)
	for i in 2:
		var r := person("sailor", ships.shore_boat, Vector3(0, 0, 0.3 - i * 1.1), ["Bosun Quill", "Sailor Dunn"][i])
		shore_boat.rowers.append(r)

func _set_free() -> void:
	prisoner.bound = false
	if "freed" in prisoner:
		prisoner.set("freed", true)

func _build_frigate() -> void:
	var f: Ship = ships.frigate
	for a in [["Captain Thorne", "officer", "officer"], ["Lookout Kerr", "guard", "lookout"], ["Helmsman Ives", "sailor", "helm"],
			["Sailor Poole", "sailor", "sails"], ["Sailor Nash", "sailor", "winch"], ["Gunner Strake", "sailor", "gun_p"], ["Gunner Dow", "sailor", "gun_s"],
			["Marine Hale", "marine", "marine_1"], ["Marine Orr", "marine", "marine_2"], ["Marine Pike", "marine", "marine_3"], ["Marine Lunt", "marine", "marine_4"]]:
		person(a[1], f, a[2], a[0])
	var sc := Kit.cls("ShipCaptain")
	if sc:
		frigate_captain = sc.new()
		if "ship" in frigate_captain:
			frigate_captain.set("ship", f)
		f.add_child(frigate_captain)
		if "expected" in frigate_captain:          # everybody in the squadron knows when she sails
			frigate_captain.expected[ships.prison] = PrisonShip.SAILS

## A lamp message or a missing one reaches the frigate only if a living lookout there can see the prison ship.
func tell_frigate(what: String, about: Vector3) -> bool:
	var f: Ship = ships.frigate
	var eye := false
	for p in Kit.people(f):
		if p.faction == "navy" and Kit.able(p):
			eye = true
	var from: Ship = ships.prison
	if not eye or f.global_position.distance_to(from.global_position) > 700.0 * (1.0 - Sim.fog * 0.7):
		return false
	var a: Awareness = frigate_captain.get("awareness") if frigate_captain else null
	if a == null:
		return false
	match what:
		"alarm": a.force(Awareness.SEARCHING, about)
		"wrong": a.add(1.3, about, Vector3.ZERO, 2.0)
		"silent": a.add(0.8, about, Vector3.ZERO, 1.4)
		"well":                                    # words do not outweigh what her own lookout sees, nor a bell just heard
			if a.level < Awareness.HOSTILE and frigate_captain.state in ["watch", "weigh"] and (a.level < Awareness.SEARCHING or a.since_clue > 20.0):
				frigate_captain.call("stand_down")
	return true

func _build_watchers() -> void:
	schedule = Schedule.new()
	schedule.night = self
	schedule.prison = prison_kit
	schedule.ship = ships.prison
	add_child(schedule)
	things.signal_lamps.sent.connect(func(what: String, by: Person, right: bool):
		tell_frigate("alarm" if what == "alarm" else ("well" if right else "wrong"), by.global_position if by else ships.prison.global_position))
	ledger = Ledger.new()
	ledger.night = self
	add_child(ledger)
	capture = Capture.new()
	capture.night = self
	add_child(capture)
	story = Story.new()
	story.night = self
	add_child(story)
