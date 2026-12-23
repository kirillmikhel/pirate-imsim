extends RefCounted
## Run with tests/shipsim_sea.tscn. Load, reef, grounding, contact, flooding, sinking, guns, rowboat, lamps, anchors, hands.
const Lib = preload("res://tests/shipsim_lib.gd")
var n: Node3D
func run(p) -> void:
	n = Lib.clear(p)
	seed(7)
	Sim.set_physics_process(false)
	await reef(p)
	await contact(p)
	await water(p)
	await guns(p)
	await boat(p)
	await hands(p)

func reef(p) -> void:
	print("-- load and reef")
	for tons in [0.0, 5.0, 10.0, 12.5]:
		var s := Lib.ship(n, "sloop", Vector3(380, 0, -200), Vector3(-0.8, 0, 0.6))
		s.load_cargo(tons)
		s.speed = 6.0; s._sail = 1.0; s.sail_set = 1.0
		var hits := [0]
		s.grounded.connect(func(_d): hits[0] += 1)
		var pilot := ShipPilot.new(s)
		var y := s._yaw
		var over: bool = await p.until(func(): pilot.hold(y); return s.global_position.x < 290.0, 40.0)
		print("   %.1f t: draft %.2f %s, load factor %.2f, over %s, groundings %d, holes %d" % [tons, s.draft(), s.load_state(), s.load_factor(), over, hits[0], s.holes.size()])
		p.check(over == (tons < 5.0), "%.1f t %s the reef" % [tons, "crosses" if over else "sticks on"])
		if tons == 10.0:
			p.check(s.aground and s.speed == 0.0, "she sits still on the reef")
			var before := n.get_tree().get_nodes_in_group("floating_cargo").size()
			p.check(s.jettison(4) == 4 and s.load_state() == "light", "cargo over the side, draft %.2f" % s.draft())
			print("   floating: ", n.get_tree().get_nodes_in_group("floating_cargo").size() - before)
			p.check(await p.until(func(): pilot.hold(y); return not s.aground, 30.0), "lightened, she floats free")
		if tons == 12.5:
			s.sail_set = 0.0
			s.kedge()
			p.check(await p.until(func(): return not s.aground, 45.0), "hauled off with the kedge")
		s.free()

func contact(p) -> void:
	print("-- contact")
	var big := Lib.ship(n, "prison", Vector3(0, 0, -600), Vector3(-1, 0, 0), "navy")
	big.anchor_down = true
	var s := Lib.ship(n, "sloop", Vector3(6, 0, -590), Vector3(-1, 0, 0))
	s.anchor_down = false
	s.speed = 0.6
	s.drift = Vector3(0, 0, -0.7)
	await p.wait(12.0)
	var c := ShipContact.closest(s, big)
	p.check(s.alongside == big and s.holes.is_empty(), "comes gently alongside and holds, gap %.2f, moves %.2f m/s" % [c.gap, s.velocity_world().length()])
	var npc := Lib.hand(s, "spawn", "crew")
	await p.wait(0.5)
	var at := s.to_local(big.global_position)
	await p.wait(20.0)
	p.check(s.to_local(big.global_position).distance_to(at) < 1.0, "lies steady for 20 s (%.2f m)" % s.to_local(big.global_position).distance_to(at))
	ShipCaptain.cross(npc, big)
	await p.wait(3.0)
	p.check(npc.ship == big, "a person swings across to the higher deck")
	s.free()
	var r := Lib.ship(n, "sloop", Vector3(30, 0, -555), Vector3(-0.35, 0, -1))
	r.speed = 8.0
	r.sail_set = 1.0; r._sail = 1.0
	await p.wait(10.0)
	p.check(r.holes.size() > 0 and r.speed < 3.0 and ShipContact.closest(r, big).gap > -0.4, "ramming at speed holes her (%d), speed %.1f, overlap %.2f" % [r.holes.size(), r.speed, ShipContact.closest(r, big).gap])
	r.free(); big.free()

func water(p) -> void:
	print("-- water")
	# one shot hole under the waterline, nobody pumping
	for case in ["alone", "pump", "patch", "hatch"]:
		var s := Lib.ship(n, "sloop", Vector3(0, 0, -600), Vector3(1, 0, 0))
		var wet := [0]
		s.add_child(_Wet.new(wet))
		if case != "pump":
			s.assume_hands = false
		if case == "hatch":
			s.set_portal("cabin_door", false)
		s.breach(s.to_global(Vector3(2.3, -0.7, 5.5 if case == "hatch" else 1.0)), 1.0)
		if case == "patch":
			await p.wait(30.0)
			p.check(s.patch(s.worst_hole()), "patched after 30 s, flood %.2f" % s.flood_total())
		var gone := [false]
		s.sunk.connect(func(): gone[0] = true)
		var t0 := Sea.time
		await p.until(func(): return gone[0], 330.0)
		var line := "%s: sunk %s after %.0f s, flood %.2f draft %.2f heel %.1f, rooms %s, soaked props %d" % [case, gone[0], Sea.time - t0, s.flood_total(), s.draft(), rad_to_deg(s.heel), s.flood.keys().map(func(k): return "%s %.2f" % [k, s.flood[k]]), wet[0]]
		p.check(gone[0] == (case == "alone"), line)
		if case == "alone":
			p.check(wet[0] > 0, "things in the flooded hold got wet")
			p.check(s.room_water_y("hold") > 0.5, "room water height %.2f" % s.room_water_y("hold"))
		s.free()
	# a hole above the water is harmless until she is loaded
	var s := Lib.ship(n, "sloop", Vector3(0, 0, -600), Vector3(1, 0, 0))
	s.assume_hands = false
	s.breach(s.to_global(Vector3(2.3, 0.55, 1.0)), 1.0)
	await p.wait(30.0)
	p.check(s.flood_total() == 0.0, "hole above the water is dry when light")
	s.load_cargo(10.0)
	await p.wait(15.0)
	p.check(s.flood_total() > 0.0, "and leaks when laden")
	s.jettison(4)
	await p.wait(2.0)
	var f := s.flood_total()
	await p.wait(15.0)
	p.check(s.flood_total() <= f + 0.02, "dumping weight lifts it clear")
	# someone aboard when she goes
	var man := Lib.hand(s, "spawn", "crew")
	for i in 4:
		s.breach(s.to_global(Vector3(2.0, -0.8, 1.0)), 2.0)
	p.check(await p.until(func(): return s.gone, 200.0), "badly holed she goes down")
	await p.wait(4.0)
	p.check(man.ship == null and man.swimming and not man.dead, "her man is swimming (ship %s, swimming %s, dead %s, climbing %s, mode %s, %s)" % [man.ship, man.swimming, man.dead, man.climbing, man.get("mode"), s.to_local(man.global_position)])
	p.check(n.get_tree().get_nodes_in_group("floating_cargo").size() > 0, "flotsam floats")
	s.free(); man.free()

class _Wet extends Node3D:
	var count: Array
	func _init(c: Array) -> void: count = c
	func _ready() -> void:
		position = Vector3(1.0, -1.0, 1.0)
		add_to_group("reactive")
	func receive_stim(kind: String, _a: float, _f: Vector3, _s: Node) -> void:
		if kind == Stim.WATER: count[0] += 1

func guns(p) -> void:
	print("-- guns")
	var a := Lib.ship(n, "sloop", Vector3(-400, 0, -650), Vector3(-1, 0, 0))
	a.anchor_down = true
	for d in [60.0, 120.0, 200.0]:
		var hull := 0
		var sails := 0
		var t := Lib.ship(n, "frigate", Vector3(-400, 0, -650 + d), Vector3(-1, 0, 0), "navy")
		t.anchor_down = true
		t.sail_set = 1.0                       # canvas spread, or a high ball may pass between bare masts
		for i in 12:
			var h := t.holes.size()
			var sd := t.sail_damage
			a.guns["gun_p"].loaded = true; a.powder = 6
			a.fire_gun("gun_p", t.global_position + Vector3.UP * (1.5 if i % 2 == 0 else 8.0))
			await p.wait(4.0)
			hull += t.holes.size() - h
			sails += 1 if t.sail_damage > sd else 0
		print("   at %.0f m, 12 shots: %d in the hull, %d through the rigging" % [d, hull, sails])
		if d < 100.0:
			p.check(hull + sails >= 8, "a gun hits at 60 m")
		t.free()
	a.guns["gun_p"].loaded = false; a.guns["gun_p"].t = 24.0
	var t0 := Sea.time
	await p.until(func(): return a.guns["gun_p"].loaded, 60.0)
	p.check(absf(Sea.time - t0 - 24.0) < 2.0, "reloads in %.0f s" % (Sea.time - t0))
	a.assume_hands = false
	a.guns["gun_p"].loaded = true
	p.check(not a.fire_gun("gun_p", a.global_position + Vector3(0, 0, 100)), "nobody at the gun, no shot")
	a.free()

func boat(p) -> void:
	print("-- rowing boat, lamp")
	var s := Lib.ship(n, "sloop", Vector3(-400, 0, -650), Vector3(-0.6, 0, 1))
	var b := Rowboat.create(n, s.mark("boat_tow"), Vector3(-0.6, 0, 1))
	b.tow_behind(s)
	s.sail_set = 1.0
	await p.wait(25.0)
	var d := b.global_position.distance_to(s.global_position)
	p.check(d < 20.0 and s.speed > 5.0, "towed at %.1f m/s, %.1f m behind the middle" % [s.speed, d])
	s.sail_set = 0.0
	b.haul_alongside(s)
	await p.wait(6.0)
	var l := s.to_local(b.global_position)
	p.check(absf(absf(l.x) - 3.9) < 0.6 and absf(l.z - 3.0) < 0.8, "hauled alongside at %s" % l.snapped(Vector3.ONE * 0.1))
	await p.until(func(): return s.speed < 0.5, 60.0)
	b.cast_off_line()
	var man := Lib.hand(b, "helm", "crew")
	b.man("helm", man)
	var from := b.global_position
	var t0 := Sea.time
	while Sea.time - t0 < 30.0:
		b.row(1.0, 0.0)
		await p.get_tree().physics_frame
	p.check(from.distance_to(b.global_position) / 30.0 > 1.6, "rowed at %.1f m/s" % (from.distance_to(b.global_position) / 30.0))
	p.check(man.ship == b and man.on_floor, "the rower stays aboard")
	man.free()
	var lamp: Lamp = b.get_children().filter(func(c): return c is Lamp)[0]
	lamp.set_lit(true)
	b.set_adrift(Vector3(1, 0, 0))
	from = b.global_position
	await p.wait(30.0)
	p.check(b.is_lit() and from.distance_to(b.global_position) > 8.0, "a lit boat drifts off (%.0f m in 30 s)" % from.distance_to(b.global_position))
	lamp.receive_stim(Stim.FORCE, 40.0, Vector3.ZERO, null)
	p.check(not lamp.lit and lamp.broken, "a broken lamp is dark")
	b.free(); s.free()

func hands(p) -> void:
	print("-- hands and anchors")
	var s := Lib.ship(n, "prison", Vector3(0, 0, -600), Vector3(0.3, 0, 1), "navy")
	s.anchor_down = true
	var crew := []
	for m in ["helm", "sails", "lookout", "bell", "guard_main_p"]:
		crew.append(Lib.hand(s, m))
	await p.wait(1.0)
	s.anchor_down = false
	var t0 := Sea.time
	await p.until(func(): return not s.anchor_down, 200.0)
	print("   prison ship weighs in %.0f s with 5 hands" % (Sea.time - t0))
	s.muster(["helm", "sails"], "navy")
	await p.wait(1.0)
	p.check(s.hands_ok("helm") == 1.0 and s.hands_ok("sails") == 1.0, "posts filled")
	var pilot := ShipPilot.new(s)
	var t1 := Sea.time
	while Sea.time - t1 < 80.0:
		pilot.hold(ShipPilot.yaw_of(Vector3(0.3, 0, 1)))
		await p.get_tree().physics_frame
	p.check(s.speed > 4.0, "the prison ship sails: %.1f m/s" % s.speed)
	crew[0].asleep = true
	p.check(s.hands_ok("helm") == 0.0, "a sleeping helmsman does not steer")
	for c in crew.slice(1): c.knock_out(999, null)
	crew[0].asleep = false
	await p.wait(1.0)
	var station: ShipStation = s.get_node("Station_helm")
	station.interact(crew[0])
	p.check(s.crew_jobs.helm == crew[0], "one man takes the helm")
	print("   alone he can carry %.0f%% sail" % (100 * clampf(0.2 + 1.6 * s.crew_factor(), 0, 1)))
	s.sail_set = 0.0
	s.speed = 0.0; s._sail = 0.0
	s.anchor_down = true
	s.cut_cable()
	var from := s.global_position
	await p.wait(60.0)
	p.check(from.distance_to(s.global_position) > 15.0 and not s.drop_second_anchor(), "cut loose she drifts %.0f m in a minute, one man cannot stop her" % from.distance_to(s.global_position))
	for c in crew: c.unconscious = 0.0
	p.check(s.drop_second_anchor() and s.anchor_down, "five hands drop the second anchor")
	s.free()
