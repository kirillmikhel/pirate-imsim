extends RefCounted
## The real night: the alarm reaches the frigate, her real crew weighs anchor, and the Wren beats for home.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var f: Ship = n.ships.frigate
	var s: Ship = n.ships.sloop
	var c: ShipCaptain = f.get_children().filter(func(x): return x is ShipCaptain)[0]
	await p.wait(4.0)
	print("   frigate: hands ", snappedf(f.crew_factor(), 0.01), " jobs ", f.crew_jobs.keys(), " lookout ", f.hands_ok("lookout"), " sees sloop at ", snappedf(c.eyes.range_to(s), 1.0), " m, contrast ", snappedf(c.eyes.contrast(s.global_position), 0.01), ", now ", snappedf(f.global_position.distance_to(s.global_position), 1.0), " m, ", Awareness.NAMES[c.awareness.level])
	var before := Time.get_ticks_msec()
	ShipPilot._grids.clear()
	ShipPilot.grid(5.0, true)
	print("   chart built in ", Time.get_ticks_msec() - before, " ms")
	p.check(f.hands_ok("lookout") > 0.0, "a living lookout is on watch")
	# leave before anyone is after us
	s.load_tons = 0.0; s.cargo.clear()
	var pilot := ShipPilot.new(s)
	s.man("helm", Game.captain)
	Game.captain.place(s.mark("helm") + Vector3.UP * 0.1)
	s.anchor_down = false
	Game.fx.emit("cannon", n.ships.prison.global_position, 1.0)
	Sim.make_noise(n.ships.prison.mark("bell"), "bell", null)
	var t0 := Sea.time
	var up: bool = await p.until(func(): return not f.anchor_down, 150.0)
	p.check(up and Sea.time - t0 > 55.0 and Sea.time - t0 < 95.0, "the bell is heard; anchor up after %.0f s with her real crew" % (Sea.time - t0))
	t0 = Sea.time
	var next := 0.0
	var worst := 0
	while Sea.time - t0 < float(OS.get_environment("SECS") if OS.has_environment("SECS") else "240"):
		s.crew_jobs["sails"] = s.crew_jobs.get("sails", Game.captain)
		pilot.steer_to(World.PLACES.free_port_harbour, 1.0 / 60.0)
		await p.get_tree().physics_frame
		worst = maxi(worst, c.awareness.level)
		if Sea.time - t0 >= next:
			next += 30.0
			print("     %3d s  gap %4d m  %s/%s  frigate %s %.1f m/s %d deg%s  sloop %s %.1f m/s%s" % [Sea.time - t0, f.global_position.distance_to(s.global_position), c.state, Awareness.NAMES[c.awareness.level], Vector2(f.global_position.x, f.global_position.z).round(), f.speed, f.wind_angle(), " AGROUND" if f.aground else "", Vector2(s.global_position.x, s.global_position.z).round(), s.speed, " AGROUND" if s.aground else ""])
	p.check(f.global_position.distance_to(World.PLACES.frigate_anchor) > 100.0, "she came out to look (%s)" % Awareness.NAMES[worst])
