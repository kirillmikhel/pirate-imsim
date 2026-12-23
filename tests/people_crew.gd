extends RefCounted
## The four work the sloop by orders alone; the captain never touches a station.
var p
var night
var s: Ship
var t0 := 0.0

func run(probe) -> void:
	p = probe
	night = p.get_tree().current_scene
	s = night.ships.sloop
	night.story.set_physics_process(false)
	night.captain.set_physics_process(true)
	Game.subtitle.connect(func(who: String, text: String, at: Node3D) -> void:
		if at and (at is Crew or who == "You"): print("   %5.1f  %s: %s" % [Sea.time - t0, who, text]))
	await p.wait(3.0)
	var crew := {}
	for q in Senses.people():
		if q is Crew: crew[q.crew_id] = q
	p.check(crew.size() == 4, "four hands: " + ", ".join(crew.values().map(func(c: Crew) -> String: return c.person_name)))
	t0 = Sea.time
	print("--- lights out, two pieces of cargo overboard")
	p.check(Orders.give("douse_lights"), "the order was heard")
	var ok: bool = await p.until(func() -> bool: return not s.is_lit(), 30.0)
	p.check(ok, "she is dark after %.0f s" % (Sea.time - t0))
	if s.cargo.is_empty():
		for k in ["timber", "iron", "rum"]: s.stow(k)
	var tons := s.load_tons
	Orders.give("dump_cargo")
	ok = await p.until(func() -> bool: return s.load_tons < tons - 4.0, 40.0)
	p.check(ok, "lighter: %.1f to %.1f tons after %.0f s" % [tons, s.load_tons, Sea.time - t0])
	print("--- steer: up anchor and beat to windward")
	var goal := s.global_position + Vector3(-150, 0, -40)
	var from := s.global_position
	t0 = Sea.time
	Orders.give("steer", "all", null, goal)
	ok = await p.until(func() -> bool: return s.speed > 2.5, 60.0)
	p.check(ok, "under way after %.0f s, helm %s, sails %s" % [Sea.time - t0, s.crew_jobs.get("helm"), s.crew_jobs.get("sails")])
	ok = await p.until(func() -> bool: return s.global_position.distance_to(goal) < 60.0, 200.0)
	p.check(ok, "there after %.0f s, %.0f m made good against the wind" % [Sea.time - t0, from.distance_to(s.global_position)])
	await p.wait(12.0)
	print("--- fire")
	t0 = Sea.time
	var fired := [0]
	s.gun_fired.connect(func(_g: String) -> void: fired[0] += 1)
	Orders.give("fire_guns", "all", null, s.global_position + s.right_flat() * 200.0)
	ok = await p.until(func() -> bool: return fired[0] >= 2, 60.0)
	p.check(ok, "%d shots in %.0f s" % [fired[0], Sea.time - t0])
	ok = await p.until(func() -> bool: return s.guns.values().all(func(g: Dictionary) -> bool: return g.loaded), 60.0)
	p.check(ok, "all loaded again after %.0f s" % (Sea.time - t0))
	print("--- a hole below the waterline")
	t0 = Sea.time
	s.breach(s.to_global(Vector3(2.6, -0.6, -2.0)), 0.5)
	ok = await p.until(func() -> bool: return s.worst_hole().is_empty(), 60.0)
	p.check(ok, "patched after %.0f s, water %.2f" % [Sea.time - t0, s.flood_total()])
	print("--- standing order: come at my signal. The captain leaves in the boat")
	t0 = Sea.time
	Orders.give("standing_signal")
	await p.wait(3.0)
	var boat: Ship = night.ships.rowboat
	if boat.has_method("cast_off_line"): boat.cast_off_line()
	boat.global_position = s.global_position + Vector3(110, 0, 60)
	night.captain.go_aboard(boat)
	night.captain.place(boat.to_global(Vector3(0, 0.1, 0.3)))
	await p.wait(4.0)
	night.captain.items["lantern"] = 1
	p.check(Orders.give("signal"), "the lantern was seen from %.0f m" % s.global_position.distance_to(boat.global_position))
	ok = await p.until(func() -> bool: return s.global_position.distance_to(boat.global_position) < 40.0, 150.0)
	p.check(ok, "the sloop came: %.0f m after %.0f s" % [s.global_position.distance_to(boat.global_position), Sea.time - t0])
	print("jobs now: ", s.crew_jobs, " duties: ", crew.values().map(func(c: Crew) -> String: return c.crew_id + "=" + c.duty + "/" + c.mode))
