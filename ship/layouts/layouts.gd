class_name Layouts extends RefCounted

static func get_layout(id: String) -> ShipLayout:
	match id:
		"sloop": return sloop()
		"prison": return prison()
		"frigate": return frigate()
		"rowboat": return rowboat()
	push_error("no layout " + id)
	return sloop()

static func _room(l: ShipLayout, n: String, x: float, y0: float, y1: float, z0: float, z1: float, indoors: bool) -> void:
	l.rooms[n] = {"aabb": AABB(Vector3(-x, y0, z0), Vector3(2 * x, y1 - y0, z1 - z0)), "indoors": indoors, "floor": y0}

## The player's sloop. 18 m, one hold, one small cabin aft.
static func sloop() -> ShipLayout:
	var l := ShipLayout.new()
	l.id = "sloop"
	l.length = 18.0; l.half_beam_max = 2.8; l.bow_taper = 7.0; l.stern_taper = 5.0
	l.keel_y = -2.0; l.wall_top = 2.15
	var deck := 1.35; var hold := -1.1
	l.floors = [
		{"y": deck, "z0": -9.0, "z1": 9.0, "holes": [Rect2(-0.7, -1.2, 1.4, 2.4)]},
		{"y": hold, "z0": -6.0, "z1": 8.0, "holes": []}]
	l.walls = [{"z": 3.6, "y0": hold, "y1": deck, "doors": [[0.0, 1.1, 2.0, "cabin_door"]]},
		{"z": -6.0, "y0": hold, "y1": deck, "doors": []}, {"z": 8.0, "y0": hold, "y1": deck, "doors": []}]
	_room(l, "deck", 2.9, deck, 9.0, -9.0, 9.0, false)
	_room(l, "hold", 2.8, hold, deck, -6.0, 3.6, true)
	_room(l, "cabin", 2.6, hold, deck, 3.6, 8.0, true)
	l.stairs = [{"name": "hold_stairs", "top": Vector3(0, deck, -1.2), "bottom": Vector3(0, hold, 1.2), "width": 1.3}]
	l.portals = [["deck", "hold", Vector3(0, deck, 0), "hold_hatch"], ["hold", "cabin", Vector3(0, hold, 3.6), "cabin_door"]]
	l.marks = {"helm": Vector3(0, deck, 6.6), "sails": Vector3(-1.2, deck, -3.4), "pump": Vector3(1.5, deck, 2.4),
		"lookout": Vector3(0, deck, -7.2), "gun_p": Vector3(-1.7, deck, 1.6), "gun_s": Vector3(1.7, deck, 1.6),
		"gun_p2": Vector3(-1.8, deck, -1.8), "gun_s2": Vector3(1.8, deck, -1.8), "anchor": Vector3(0.9, deck, -6.4),
		"lamp_stern": Vector3(0, 3.0, 8.7), "lamp_bow": Vector3(0, 2.5, -8.4), "flag": Vector3(0, 13.0, 8.6),
		"spawn": Vector3(0.9, deck, 4.8), "idle_1": Vector3(-1.4, deck, 4.0), "idle_2": Vector3(1.4, deck, -4.6),
		"chart": Vector3(1.2, hold, 6.8), "cargo_1": Vector3(-1.3, hold, -3.0), "cargo_2": Vector3(1.3, hold, -3.0),
		"cargo_3": Vector3(-1.5, hold, 1.8), "cargo_4": Vector3(1.5, hold, 1.8), "prisoner": Vector3(-1.2, hold, 6.0),
		"ladder_p": Vector3(-2.75, 0.0, 3.0), "ladder_s": Vector3(2.75, 0.0, 3.0), "boat_tow": Vector3(0, 0, 13.0)}
	l.solids = [AABB(Vector3(-0.22, deck, -2.3), Vector3(0.44, 9, 0.44)), AABB(Vector3(-0.18, hold, -2.3), Vector3(0.36, 2.4, 0.36)),
		AABB(Vector3(-0.35, deck, 5.7), Vector3(0.7, 1.1, 0.35)),
		AABB(Vector3(-2.7, hold, 4.2), Vector3(0.9, 0.55, 1.9))]                       # bunk in the cabin
	for g in ["gun_p", "gun_s", "gun_p2", "gun_s2"]:
		var m: Vector3 = l.marks[g]
		l.solids.append(AABB(Vector3(m.x + (0.08 if m.x > 0 else -1.08), deck, m.z - 0.28), Vector3(1.0, 0.55, 0.56)))
	return l

## The navy prison ship. 9 rooms on 3 decks. Bow -18, stern +18. Bulkheads at z = -6 and z = +6.
static func prison() -> ShipLayout:
	var l := ShipLayout.new()
	l.id = "prison"
	l.length = 36.0; l.half_beam_max = 4.8; l.bow_taper = 10.0; l.stern_taper = 8.0; l.stern_beam = 0.78
	l.keel_y = -2.9; l.wall_top = 4.75
	var d1 := 3.7; var d2 := 0.95; var d3 := -1.8; var q := 4.9
	l.floors = [
		{"y": d1, "z0": -18.0, "z1": 6.0, "holes": [Rect2(-0.8, -12.2, 1.6, 2.6), Rect2(-0.8, -1.3, 1.6, 2.6)]},
		{"y": q, "z0": 6.0, "z1": 18.0, "holes": [Rect2(1.4, 8.0, 1.3, 3.6)]},
		{"y": d2, "z0": -16.0, "z1": 18.0, "holes": [Rect2(1.5, -10.2, 1.4, 2.6), Rect2(-3.3, -1.3, 1.4, 2.6), Rect2(-3.4, 11.6, 1.2, 2.6)]},
		{"y": d3, "z0": -14.0, "z1": 15.0, "holes": []}]
	l.walls = [
		{"z": -6.0, "y0": d2, "y1": d1, "doors": [[-1.8, 1.1, 2.1, "crew_gun_door"]]},
		{"z": 6.0, "y0": d2, "y1": q - 0.3, "doors": [[0.0, 1.1, 2.1, "cabin_door"]]},
		{"z": -6.0, "y0": d3, "y1": d2, "doors": [[1.6, 1.1, 2.1, "cable_cell_door"]]},
		{"z": 6.0, "y0": d3, "y1": d2, "doors": [[1.6, 1.1, 2.1, "powder_door"]]},
		{"z": -16.0, "y0": d2, "y1": d1, "doors": []}, {"z": -14.0, "y0": d3, "y1": d2, "doors": []},
		{"z": 15.0, "y0": d3, "y1": d2, "doors": []}]
	_room(l, "foredeck", 5, d1, 14.0, -18, -6, false)
	_room(l, "main_deck", 5, d1, 14.0, -6, 6, false)
	_room(l, "quarterdeck", 5, q, 14.0, 6, 18, false)
	_room(l, "crew_quarters", 5, d2, d1, -16, -6, true)
	_room(l, "gun_room", 5, d2, d1, -6, 6, true)
	_room(l, "captains_cabin", 5, d2, q, 6, 18, true)
	_room(l, "cable_store", 5, d3, d2, -14, -6, true)
	_room(l, "cell", 5, d3, d2, -6, 6, true)
	_room(l, "powder_store", 5, d3, d2, 6, 15, true)
	l.stairs = [
		{"name": "fore_stairs", "top": Vector3(0, d1, -12.2), "bottom": Vector3(0, d2, -9.6), "width": 1.4},
		{"name": "main_stairs", "top": Vector3(0, d1, -1.3), "bottom": Vector3(0, d2, 1.3), "width": 1.4},
		{"name": "cabin_stairs", "top": Vector3(2.05, q, 8.0), "bottom": Vector3(2.05, d2, 11.6), "width": 1.1},
		{"name": "cable_stairs", "top": Vector3(2.2, d2, -10.2), "bottom": Vector3(2.2, d3, -7.6), "width": 1.2},
		{"name": "cell_stairs", "top": Vector3(-2.6, d2, -1.3), "bottom": Vector3(-2.6, d3, 1.3), "width": 1.2},
		{"name": "powder_stairs", "top": Vector3(-2.8, d2, 11.6), "bottom": Vector3(-2.8, d3, 13.9), "width": 1.0},
		{"name": "quarter_steps_p", "top": Vector3(-3.2, q, 6.0), "bottom": Vector3(-3.2, d1, 4.4), "width": 1.2},
		{"name": "quarter_steps_s", "top": Vector3(3.2, q, 6.0), "bottom": Vector3(3.2, d1, 4.4), "width": 1.2}]
	l.portals = [["foredeck", "main_deck", Vector3(0, d1, -6), ""], ["main_deck", "quarterdeck", Vector3(-3.2, d1, 5.2), ""],
		["foredeck", "crew_quarters", Vector3(0, d1, -11), "fore_hatch"], ["main_deck", "gun_room", Vector3(0, d1, 0), "main_hatch"],
		["quarterdeck", "captains_cabin", Vector3(2.05, q, 9.8), "cabin_hatch"],
		["crew_quarters", "gun_room", Vector3(-1.8, d2, -6), "crew_gun_door"], ["gun_room", "captains_cabin", Vector3(0, d2, 6), "cabin_door"],
		["crew_quarters", "cable_store", Vector3(2.2, d2, -9), "cable_hatch"], ["gun_room", "cell", Vector3(-2.6, d2, 0), "cell_hatch"],
		["captains_cabin", "powder_store", Vector3(-2.8, d2, 12.9), "powder_hatch"],
		["cable_store", "cell", Vector3(1.6, d3, -6), "cable_cell_door"], ["cell", "powder_store", Vector3(1.6, d3, 6), "powder_door"]]
	# four ways in from the water: side ladder, anchor cable hole, open gunport, stern windows
	l.hull_openings = [[2, 0.0, 1.5, 3.0, 1.5, "cable_hole"], [-1, 2.6, 1.6, 2.9, 1.5, "gunport"], [0, 0.0, 2.0, 3.6, 2.6, "stern_windows"]]
	l.marks = {"helm": Vector3(0, q, 9.0), "officer": Vector3(-1.4, q, 10.4), "signal_lamps": Vector3(3.0, q, 15.6),
		"bell": Vector3(0, d1, 3.6), "guard_main_p": Vector3(-3.6, d1, -2.5), "guard_main_s": Vector3(3.6, d1, 2.0),
		"guard_fore": Vector3(1.5, d1, -14.6), "winch": Vector3(0, d1, -14.4), "boats": Vector3(2.6, d1, -4.0),
		"ladder_side": Vector3(4.75, 0, -1.0), "ladder_top": Vector3(4.2, d1, -1.0),
		"cable_water": Vector3(0, 0, -24.0), "cable_hole": Vector3(0, 1.5, -17.6), "cable_in": Vector3(0, d2, -14.8),
		"gunport_water": Vector3(-5.2, 0, 2.6), "gunport_in": Vector3(-3.9, d2, 2.6),
		"stern_water": Vector3(0, 0, 18.8), "stern_in": Vector3(0, d2, 16.0),
		"stove": Vector3(3.2, d2, -2.6), "cook": Vector3(2.2, d2, -1.7), "rum_1": Vector3(3.9, d2, -4.4), "rum_2": Vector3(3.9, d2, -5.2),
		"captain_bed": Vector3(3.0, d2, 14.6), "captain_desk": Vector3(-1.2, d2, 10.6), "keys": Vector3(-1.75, d2 + 0.85, 10.82),
		"signal_book": Vector3(-0.65, d2 + 0.85, 10.82), "tool_locker": Vector3(3.6, d2, 7.0),
		"hammock_1": Vector3(-3.2, d2 + 1.1, -13.0), "hammock_2": Vector3(-1.9, d2 + 1.1, -13.6), "hammock_3": Vector3(1.9, d2 + 1.1, -13.6),
		"hammock_4": Vector3(-3.6, d2 + 1.1, -10.6), "hammock_5": Vector3(-2.4, d2 + 1.1, -10.6), "hammock_6": Vector3(-3.6, d2 + 1.1, -7.8),
		"hammock_7": Vector3(3.9, d2 + 1.1, -10.6), "hammock_8": Vector3(3.9, d2 + 1.1, -7.6),
		"cable_coil": Vector3(-1.8, d3, -10.6), "tar": Vector3(-2.9, d3, -8.0), "pump": Vector3(0.4, d3, -8.2), "loose_planks": Vector3(-3.6, d3 + 0.5, -10.0),
		"cell_cage_min": Vector3(1.0, d3, -2.2), "cell_cage_max": Vector3(4.6, d2, 2.6), "cage_door": Vector3(1.0, d3, 0.2),
		"prisoner": Vector3(3.0, d3, 0.4), "cell_guard": Vector3(-1.2, d3, 3.2),
		"powder_1": Vector3(3.2, d3, 8.6), "powder_2": Vector3(3.2, d3, 9.8), "powder_3": Vector3(2.2, d3, 9.2), "powder_4": Vector3(-2.8, d3, 8.6), "powder_5": Vector3(-1.8, d3, 8.6),
		"sails": Vector3(-2.0, d1, -4.6), "lookout": Vector3(-1.6, d1, -15.4), "lamp_main": Vector3(1.6, d1 + 2.2, 3.4), "lamp_fore": Vector3(-1.2, d1 + 2.0, -8.4), "lamp_stern": Vector3(0, q + 2.0, 17.6),
		"lamp_gun": Vector3(-1.2, d2 + 2.2, -3.0), "lamp_crew": Vector3(0.4, d2 + 2.2, -7.2), "lamp_cabin": Vector3(-0.6, d2 + 2.6, 9.6), "lamp_cell": Vector3(-0.6, d3 + 2.2, 2.6),
		"spawn": Vector3(-1.5, d1, 2.6), "flag": Vector3(0, 22, 17.0)}
	l.solids = [AABB(Vector3(2.7, d2, -3.2), Vector3(1.1, 1.0, 1.1)), AABB(Vector3(-2.0, d2, 10.2), Vector3(1.6, 0.8, 0.8)),
		AABB(Vector3(-0.8, d1, -15.0), Vector3(1.6, 0.8, 0.7)),
		AABB(Vector3(-0.3, d1, -7.4), Vector3(0.6, 12, 0.6)), AABB(Vector3(-0.3, d1, 2.2), Vector3(0.6, 12, 0.6)), AABB(Vector3(-0.25, q, 12.6), Vector3(0.5, 10, 0.5)),
		AABB(Vector3(-0.3, d2, -7.4), Vector3(0.6, 2.7, 0.6)), AABB(Vector3(-0.3, d2, 2.2), Vector3(0.6, 2.7, 0.6)),
		AABB(Vector3(2.4, d2, 13.8), Vector3(1.0, 0.7, 2.0)), AABB(Vector3(-0.35, q, 8.0), Vector3(0.7, 1.2, 0.35)),
		# guns in the gun room, window seat, skylight, balustrade at the break of the quarterdeck
		AABB(Vector3(-4.7, d2, -4.6), Vector3(1.75, 0.7, 0.8)), AABB(Vector3(2.95, d2, -1.2), Vector3(1.75, 0.7, 0.8)), AABB(Vector3(2.95, d2, 2.2), Vector3(1.75, 0.7, 0.8)),
		# crates stacked against the sides of the gun room
		AABB(Vector3(-4.6, d2, 3.9), Vector3(1.0, 1.15, 1.5)), AABB(Vector3(-4.6, d2, -3.3), Vector3(0.9, 1.15, 1.4)), AABB(Vector3(3.6, d2, 4.2), Vector3(1.0, 1.15, 1.4)),
		AABB(Vector3(-3.3, d2, 17.2), Vector3(6.6, 0.55, 0.7)), AABB(Vector3(-1.75, q, 14.25), Vector3(1.1, 0.5, 0.9)), AABB(Vector3(-2.5, q, 5.95), Vector3(5.0, 0.95, 0.18))]
	return l

## The guard frigate. Walkable weather deck, sealed below.
static func frigate() -> ShipLayout:
	var l := ShipLayout.new()
	l.id = "frigate"
	l.length = 42.0; l.half_beam_max = 5.4; l.bow_taper = 11.0; l.stern_taper = 9.0; l.stern_beam = 0.78
	l.keel_y = -5.0; l.wall_top = 5.2
	var d := 4.2; var q := 5.4
	l.floors = [{"y": d, "z0": -21.0, "z1": 9.0, "holes": []}, {"y": q, "z0": 9.0, "z1": 21.0, "holes": []}]
	l.walls = [{"z": 9.0, "y0": d, "y1": q - 0.3, "doors": []}]
	_room(l, "deck", 5.6, d, 16, -21, 9, false)
	_room(l, "quarterdeck", 5.6, q, 16, 9, 21, false)
	l.stairs = [{"name": "steps_p", "top": Vector3(-3.6, q, 9), "bottom": Vector3(-3.6, d, 7.4), "width": 1.2}, {"name": "steps_s", "top": Vector3(3.6, q, 9), "bottom": Vector3(3.6, d, 7.4), "width": 1.2}]
	l.portals = [["deck", "quarterdeck", Vector3(-3.6, d, 8.2), ""]]
	l.marks = {"helm": Vector3(0, q, 12), "officer": Vector3(-1.6, q, 13.4), "lookout": Vector3(0, d, -17.5), "sails": Vector3(-3, d, -2),
		"winch": Vector3(0, d, -15.5), "gun_p": Vector3(-4, d, -6), "gun_p2": Vector3(-4, d, 0), "gun_p3": Vector3(-4, d, 5), "gun_s": Vector3(4, d, -6), "gun_s2": Vector3(4, d, 0), "gun_s3": Vector3(4, d, 5),
		"chaser": Vector3(1.6, d, -17.0), "ladder_side": Vector3(5.35, 0, 2), "ladder_top": Vector3(4.6, d, 2), "lamp_stern": Vector3(0, q + 2, 20.6), "lamp_main": Vector3(-1.4, d + 2.2, 4), "lamp_bow": Vector3(0.0, d + 2.0, -18.6),
		"marine_1": Vector3(-2.5, d, 3), "marine_2": Vector3(2.5, d, 3), "marine_3": Vector3(-2.5, d, -4), "marine_4": Vector3(2.5, d, -4), "flag": Vector3(0, 26, 20), "spawn": Vector3(1, d, 1)}
	l.solids = [AABB(Vector3(-0.35, d, -10.0), Vector3(0.7, 14, 0.7)), AABB(Vector3(-0.35, d, 2.0), Vector3(0.7, 14, 0.7)), AABB(Vector3(-0.3, q, 15.4), Vector3(0.6, 11, 0.6)), AABB(Vector3(-0.35, q, 11), Vector3(0.7, 1.2, 0.35)), AABB(Vector3(-0.8, d, -16.2), Vector3(1.6, 0.8, 0.7)),
		AABB(Vector3(-0.55, q, 13.55), Vector3(1.1, 0.5, 0.9)), AABB(Vector3(-2.9, q, 8.95), Vector3(5.8, 0.95, 0.18))]
	for g in ["gun_p", "gun_p2", "gun_p3", "gun_s", "gun_s2", "gun_s3"]:
		var m: Vector3 = l.marks[g]
		l.solids.append(AABB(Vector3(m.x + (0.1 if m.x > 0 else -1.5), d, m.z - 0.4), Vector3(1.4, 0.7, 0.8)))
	return l

static func rowboat() -> ShipLayout:
	var l := ShipLayout.new()
	l.id = "rowboat"
	l.length = 4.6; l.half_beam_max = 0.85; l.bow_taper = 2.0; l.stern_taper = 1.0
	l.keel_y = -0.3; l.wall_top = 0.5
	l.floors = [{"y": 0.0, "z0": -1.9, "z1": 2.1, "holes": []}]
	_room(l, "deck", 0.9, 0.0, 3.0, -2.3, 2.3, false)
	l.marks = {"helm": Vector3(0, 0, 0.3), "spawn": Vector3(0, 0, 0.3), "passenger": Vector3(0, 0, 1.5), "lamp_bow": Vector3(0, 0.8, -1.9), "flag": Vector3(0, 1, 2)}
	return l
