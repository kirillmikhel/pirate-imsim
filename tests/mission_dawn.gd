extends RefCounted
## All hands at 04:20, sails at 05:00, arrives at the fort. With too few hands awake she stays. People and objects ride along.
func run(p) -> void:
	var h := MissionHelp.new(p)
	await p.wait(0.5)
	var got := {}
	Game.ended.connect(func(k, f): got.kind = k; got.facts = f)
	h.n.ships.sloop.global_position.x -= 400.0
	h.quiet()
	Sim.hour = 4.99
	await p.wait(6.0)
	p.check(not h.n.schedule.sailing and h.prison.anchor_down, "with nobody awake the anchor stays down")
	for f: Person in h.n.prison_kit.folk.values():
		f.unconscious = 0.0
	Sim.hour = 4.95
	var from := h.prison.global_position
	p.check(await p.until(func(): return h.n.schedule.sailing, 60.0), "she sails at five (%s)" % Sim.clock_text())
	p.check(await p.until(func(): return h.prison.global_position.distance_to(from) > 60.0, 90.0), "she is under way")
	await h.at(h.prison, Vector3(-1.2, -1.8, 0.2))
	p.check(h.room() == "cell", "you can still be aboard while she sails")
	print("    goal: ", Game.goal)
	Engine.time_scale = 1.0
	var ok: bool = await p.until(func(): return got.has("kind"), 420.0)
	print("    at ", h.prison.global_position.snapped(Vector3.ONE), " ", Sim.clock_text())
	p.check(ok and got.kind == "fort", "reaching the fort ends the night")
