extends RefCounted
## Run with tests/shipsim_sea.tscn. Polar, momentum, tacking, irons, and the beat from the prison ship to the free port with a scripted helmsman.
const Lib = preload("res://tests/shipsim_lib.gd")
func run(p) -> void:
	var n := Lib.clear(p)
	Sea.terrain = func(_x, _z): return -30.0
	Sim.set_physics_process(false)
	var steady := {}
	for id in ["sloop", "frigate", "prison"]:
		var line := ""
		for a in [35, 45, 55, 65, 75, 95, 140, 180]:
			var s := Lib.ship(n, id, Vector3(0, 0, 0), Lib.off_wind(a))
			s.sail_set = 1.0
			s._sail = 1.0
			s.speed = 5.0
			var pilot := ShipPilot.new(s)
			var yaw := s._yaw
			for i in 60 * 60:
				pilot.hold(yaw)
				s.global_position = Vector3(0, s.global_position.y, 0)
				await p.get_tree().physics_frame
			steady[id + str(a)] = s.speed
			line += "%d:%.1f(lee %.1f heel %.0f) " % [a, s.speed, s.drift.length(), rad_to_deg(s.heel)]
			s.free()
		print(id, " ", line)
	p.check(steady.sloop45 > 4.5 and steady.frigate45 < 1.0, "sloop holds 45 degrees, frigate cannot")
	p.check(absf(steady.frigate95 / steady.sloop95 - 1.0) < 0.06, "equal across the wind")
	p.check(steady.frigate180 / steady.sloop180 > 1.1, "frigate faster before it (%.2f, %.2f at 140)" % [steady.frigate180 / steady.sloop180, steady.frigate140 / steady.sloop140])
	# tack through the wind
	for id in ["sloop", "frigate"]:
		var a := 48.0 if id == "sloop" else 66.0
		var s := Lib.ship(n, id, Vector3.ZERO, Lib.off_wind(a))
		s.sail_set = 1.0; s._sail = 1.0
		s.speed = steady["sloop45" if id == "sloop" else "frigate65"]
		var v0 := s.speed
		var t0 := Sea.time
		var low := v0
		s.rudder = -signf(Vector3.UP.dot(s.forward_flat().cross(-Sea.wind_dir)))
		while Sea.time - t0 < 90.0 and not (s.wind_angle() > a and Sea.time - t0 > 3.0):
			low = minf(low, s.speed)
			await p.get_tree().physics_frame
		p.check(Sea.time - t0 < (15.0 if id == "sloop" else 45.0), "%s tacks in %.1f s, %.1f -> %.1f m/s" % [id, Sea.time - t0, v0, low])
		# head to wind, dead stop: must be recoverable
		s.speed = 0.0; s.set_heading(-Sea.wind_dir); s.rudder = 1.0
		t0 = Sea.time
		await p.until(func(): return s.wind_angle() > s.no_go() + 6.0, 90.0)
		var out := Sea.time - t0
		s.rudder = 0.0
		var pilot := ShipPilot.new(s)
		var y := s._yaw + 0.0
		var ok: bool = await p.until(func(): pilot.hold(y); return s.speed > 3.0, 60.0)
		p.check(ok and Sea.time - t0 < 60.0, "%s out of irons in %.0f s, sailing after %.0f s" % [id, out, Sea.time - t0])
		s.free()
	# trim forgives
	print("trim off by .15/.3/.6: ", [0.15, 0.3, 0.6].map(func(d): return snappedf(ShipSailing.trim_factor(95, ShipSailing.best_trim(95) + d), 0.01)))
	# open-water beat of 1 km to windward: how much does the frigate lose?
	var times := {}
	for id in ["sloop", "frigate"]:
		var s := Lib.ship(n, id, Vector3(500, 0, 0), Lib.off_wind(60))
		s.speed = 5.0
		var pilot := ShipPilot.new(s)
		var t0 := Sea.time
		await p.until(func(): pilot.steer_to(Vector3(-900, 0, 0), 1.0 / 60.0); return s.global_position.x < -500, 600.0)
		times[id] = Sea.time - t0
		s.free()
	p.check(times.frigate / times.sloop > 1.15 and times.frigate / times.sloop < 1.5, "1 km dead upwind: sloop %.0f s, frigate %.0f s (%.0f%% slower)" % [times.sloop, times.frigate, 100 - 100 * times.sloop / times.frigate])
	# the crossing, light, upwind and back
	Lib.clear(p)
	for leg in [["sloop", World.PLACES.prison_anchor, World.PLACES.free_port_harbour, 0.0], ["frigate", World.PLACES.frigate_anchor, World.PLACES.free_port_harbour, 0.0],
			["sloop", World.PLACES.free_port_harbour, World.PLACES.prison_anchor, 0.0], ["sloop", World.PLACES.prison_anchor, World.PLACES.free_port_harbour, 10.0]]:
		var s := Lib.ship(n, leg[0], leg[1], Vector3(-0.5, 0, 0.8))
		s.load_tons = leg[3]
		var pilot := ShipPilot.new(s)
		var tacks := [0, 0.0]
		var t0 := Sea.time
		var ground := [0]
		s.grounded.connect(func(_d): ground[0] += 1)
		var there: bool = await p.until(func():
			var side := signf(s.wind_local().x)
			if side != tacks[1] and tacks[1] != 0.0: tacks[0] += 1
			tacks[1] = side
			if OS.has_environment("TRACE") and Engine.get_physics_frames() % 1800 == 0:
				print("   %d pos %s ang %d spd %.1f want %d aground %s" % [Sea.time - t0, s.global_position.snapped(Vector3.ONE), s.wind_angle(), s.speed, rad_to_deg(pilot.heading), s.aground])
			return pilot.steer_to(leg[2], 1.0 / 60.0) < 70.0, 700.0)
		var t := Sea.time - t0
		p.check(there and ground[0] == 0, "%s %s, load %.0f t: %.0f s (%d:%02d), %d tacks, groundings %d" % [leg[0], "to port" if leg[2].x < 0 else "from port", leg[3], t, int(t) / 60, int(t) % 60, tacks[0], ground[0]])
		if leg[0] == "sloop" and leg[2].x < 0 and leg[3] == 0.0:
			p.check(t > 200 and t < 310, "the beat home takes 3.5 to 5 minutes")
		s.free()
