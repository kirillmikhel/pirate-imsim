class_name PrisonShip extends Node
## Fits out the prison ship: doors, stores, alarm, ways in, and the people with their night.
## Times are hours since 18:00 (see Sim.night_hours): dusk 2.5, midnight 6, small hours 8, all hands 10.3, sails 11.
const SMALL_HOURS := 8.0
const ALL_HANDS := 10.3
const SAILS := 11.0

var ship: Ship
var things := {}
var folk := {}                       ## name -> Npc
var cage: Cage

static func fit_out(s: Ship) -> PrisonShip:
	var p := PrisonShip.new()
	p.name = "PrisonShip"
	p.ship = s
	s.add_child(p)
	p._doors()
	p._stores()
	p._ways_in()
	return p

func _m(n: String) -> Vector3:
	return ship.layout.marks[n]

func _doors() -> void:
	var l := ship.layout
	cage = Cage.make(ship)                # first: it rebuilds the walking graph the doors refer to
	things.cage_door = cage.door
	for w in l.walls:
		for d in w.doors:
			var n: String = d[3]
			things[n] = Door.make_door(ship, Vector3(d[0], w.y0, w.z), n, Vector3(d[1], d[2], 0.1), n == "powder_door")
	for p in l.portals:
		var n: String = p[3]
		if not n.ends_with("_hatch"):
			continue
		for f in l.floors:
			for h: Rect2 in f.holes:
				if absf(f.y - p[2].y) < 0.1 and h.grow(0.3).has_point(Vector2(p[2].x, p[2].z)):
					things[n] = Door.make_hatch(ship, h, f.y, n)
	# how she is left at dusk
	for n in ["powder_door", "cable_cell_door"]:
		things[n].locked = true
		things[n].guarded = true
	things.powder_hatch.guarded = false
	for n in ["main_hatch", "crew_gun_door"]:
		things[n].set_open(true)

func _stores() -> void:
	things.bell = Bell.make(ship, _m("bell"))
	things.signal_lamps = SignalLamps.make(ship, _m("signal_lamps"))
	things.stove = Stove.make(ship, _m("stove"))
	things.rum_1 = Barrel.make(ship, _m("rum_1"), "rum")
	things.rum_2 = Barrel.make(ship, _m("rum_2"), "rum")
	things.tar = Barrel.make(ship, _m("tar"), "tar")
	for i in range(1, 6):
		things["powder_%d" % i] = Barrel.make(ship, _m("powder_%d" % i), "powder")
	things.loose_planks = LoosePlanks.make(ship, _m("loose_planks"), -1.0)
	things.cage_planks = LoosePlanks.make(ship, Vector3(4.1, _m("cell_cage_min").y + 0.5, 1.6), 1.0)
	things.cable_winch = AnchorCable.make(ship, _m("winch") + Vector3(0, 0.6, -0.9))
	things.cable_bow = AnchorCable.make(ship, _m("cable_in") + Vector3(0, 0.8, -0.6))
	_decor("winch", "winch", Vector3(1.6, 0.8, 0.7))
	_decor("pump", "pump", Vector3(0.4, 1.0, 0.4))
	_decor("cable_coil", "coil", Vector3(1.4, 0.5, 1.4))
	_decor("captain_bed", "bed", Vector3(1.0, 0.7, 2.0))
	_decor("captain_desk", "desk", Vector3(1.6, 0.8, 0.8))
	for i in range(1, 9):
		_decor("hammock_%d" % i, "hammock", Vector3(0.7, 0.12, 1.9))
	# what is worth stealing
	things.keys = Loose.make(ship, _m("keys"), "iron_keys", "the iron keys", "keys")
	things.keys.missed_as = "the keys are gone from the desk"
	things.signal_book = SignalBook.new().setup(ship, _m("signal_book"))
	things.orders = Loose.make(ship, _m("keys") + Vector3(0.4, 0, -0.18), "transfer_order", "the prisoner's transfer orders", "transfer_order", 1, Vector3(0.2, 0.01, 0.28))
	things.coat_1 = Loose.make(ship, Vector3(-4.0, _m("cable_in").y + 1.0, -6.4), "navy_coat", "a navy coat", "navy_coat", 1, Vector3(0.45, 0.8, 0.12))
	things.coat_2 = Loose.make(ship, Vector3(3.2, _m("cable_in").y + 1.0, -6.4), "navy_coat", "a navy coat", "navy_coat", 1, Vector3(0.45, 0.8, 0.12))
	things.tool_locker = Locker.make(ship, _m("tool_locker"), "the tool locker", {"navy_coat": 1, "planks": 2, "powder": 1})

func _decor(mark: String, prop_name: String, size: Vector3) -> void:
	var v := Kit.prop(prop_name, size, Color(0.27, 0.2, 0.14))
	v.position += _m(mark)
	ship.add_child(v)

func _ways_in() -> void:
	things.way_ladder = ClimbRoute.make(ship, [_m("ladder_side") + Vector3(0.4, -0.7, 0), _m("ladder_side") + Vector3(0.4, 4.0, 0), _m("ladder_top")], "Climb the side ladder")
	things.way_cable = ClimbRoute.make(ship, [_m("cable_water") + Vector3(0, -0.6, 0), _m("cable_hole"), _m("cable_in")], "Climb the anchor cable")
	things.way_gunport = ClimbRoute.make(ship, [_m("gunport_water") + Vector3(0, -0.6, 0), _m("gunport_in")], "Climb in at the gunport", true)
	things.way_stern = ClimbRoute.make(ship, [_m("stern_water") + Vector3(0, -0.6, 0.2), _m("stern_water") + Vector3(0, 2.1, 0.2), _m("stern_in")], "Climb to the stern windows", true)
	if ship.layout.marks.has("ladder_side"):
		var v := Kit.prop("ladder", Vector3(0.5, 3.8, 0.1))
		v.position += _m("ladder_side") + Vector3(0.12, 0.0, 0)
		v.rotation.y = PI * 0.5
		ship.add_child(v)

	var hiding := Kit.cls("HidingPlace")
	if hiding:
		for h in [["hide_boats", _m("boats"), "Hide under the boat cover"], ["hide_coil", _m("cable_coil") + Vector3(-1.6, 0, 0), "Hide behind the cable"],
				["hide_powder", Vector3(3.4, -1.8, 13.6), "Hide behind the kegs"], ["hide_cabin", Vector3(-3.6, 0.95, 8.0), "Hide behind the captain's coats"]]:
			things[h[0]] = hiding.call("make", ship, h[1], h[2])

# --- the people ----------------------------------------------------------------
func man() -> void:
	var on := func(from: float, to: float, at, what: String, points: Array = [], job := "") -> Dictionary:
		var r := {"from": from, "to": to, "at": at, "do": what, "points": points}
		if job != "":
			r.job = job
		return r
	var end := 14.0
	_hand("Captain Pike", "captain", "captain_desk", [on.call(0.0, 4.6, Vector3(-1.2, 0.95, 11.4), "work"),
		on.call(4.6, ALL_HANDS + 0.2, "captain_bed", "sleep"), on.call(ALL_HANDS + 0.2, end, "officer", "stand")])
	_hand("Lieutenant Harrow", "officer", "officer", [on.call(0.0, ALL_HANDS, "officer", "patrol", ["officer", "signal_lamps", Vector3(-2.6, 4.9, 14.0)]),
		on.call(ALL_HANDS, end, "helm", "man", [], "helm")])
	_hand("Marine Colley", "guard", "cell_guard", [on.call(0.0, SMALL_HOURS, "cell_guard", "patrol", ["cell_guard", Vector3(-1.2, -1.8, 5.0), Vector3(-0.4, -1.8, 0.2)]),
		on.call(SMALL_HOURS, ALL_HANDS, Vector3(0.3, -1.8, 1.6), "sit"), on.call(ALL_HANDS, end, "cell_guard", "stand")])
	_hand("Cook Barrow", "cook", "cook", [on.call(0.0, 7.5, "cook", "cook"), on.call(7.5, ALL_HANDS, "hammock_8", "sleep"), on.call(ALL_HANDS, end, "winch", "work")])
	_hand("Marine Tull", "marine", Vector3(1.6, 0.95, 3.6), [on.call(0.0, SMALL_HOURS, Vector3(1.6, 0.95, 3.6), "patrol", [Vector3(1.6, 0.95, 3.6), Vector3(-1.2, 0.95, -4.4), Vector3(3.0, 0.95, 0.4)]),
		on.call(SMALL_HOURS, ALL_HANDS, Vector3(1.6, 0.95, -1.6), "sit"), on.call(ALL_HANDS, end, "guard_main_p", "stand")])
	var rounds := {"guard_fore": ["guard_fore", Vector3(-2.2, 3.7, -9.0), Vector3(2.2, 3.7, -8.6)],
		"guard_main_p": ["guard_main_p", Vector3(-3.4, 3.7, 3.0)], "guard_main_s": ["guard_main_s", Vector3(3.6, 3.7, -4.6)]}
	var haul := {"guard_fore": "winch", "guard_main_p": Vector3(0.6, 3.7, -13.2), "guard_main_s": Vector3(-0.8, 3.7, -13.2)}
	var by_stove := {"guard_fore": Vector3(2.0, 0.95, -3.4), "guard_main_p": "", "guard_main_s": Vector3(2.2, 0.95, -1.0)}
	var first := ["Sailor Finch", "Sailor Rudd", "Sailor Moss"]
	var second := ["Sailor Tarrant", "Sailor Yeo", "Sailor Bly"]
	var i := 0
	for post: String in rounds:
		# first watch: on deck until midnight, then below. For a few minutes both watches are on deck.
		_hand(first[i], "guard", post, [on.call(0.0, 6.12, post, "patrol", rounds[post]), on.call(6.12, ALL_HANDS, "hammock_%d" % (i + 1), "sleep"), on.call(ALL_HANDS, end, haul[post], "work")])
		var r := [on.call(0.0, 5.85, "hammock_%d" % (i + 4), "sleep"), on.call(5.85, 6.12, Vector3(1.4 - i * 1.2, 3.7, 1.2), "stand")]
		if by_stove[post] is String:
			r.append(on.call(6.12, ALL_HANDS, post, "patrol", rounds[post]))
		else:
			r.append(on.call(6.12, SMALL_HOURS, post, "patrol", rounds[post]))
			r.append(on.call(SMALL_HOURS, ALL_HANDS, by_stove[post], "sit"))
		r.append(on.call(ALL_HANDS, end, ["guard_fore", Vector3(-1.2, 3.7, -5.0), Vector3(1.4, 3.7, -5.0)][i], "work"))
		_hand(second[i], "guard", "hammock_%d" % (i + 4), r)
		i += 1
	_hand("Sailor Pask", "sleeper", "hammock_7", [on.call(0.0, ALL_HANDS, "hammock_7", "sleep"), on.call(ALL_HANDS, end, Vector3(-0.8, 3.7, -5.0), "work")])

func _hand(who_name: String, role: String, post, routine: Array) -> Person:
	var p := Night.person(role, ship, post, who_name)
	p.set("routine", routine)
	folk[who_name] = p
	if role == "guard" and who_name == "Marine Colley":
		Kit.bag(p)["iron_keys"] = 1
		things.guard_keys = KeyRing.hang(p)
	return p

func hands_awake() -> int:
	var n := 0
	for p: Person in folk.values():
		if Kit.able(p) and p.ship == ship:
			n += 1
	return n
