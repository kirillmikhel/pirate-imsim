extends RefCounted
## World rules: depths, reef, channel, anchorages, weather, fog, contrast, collision, load time.
func run(p) -> void:
	var t0 := Time.get_ticks_msec()
	var fresh = ResourceLoader.load("res://world/baked/world_data.res", "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var extra := World.new()
	p.add_child(extra)
	var ms := Time.get_ticks_msec() - t0
	p.check(ms < 3000, "world loads in %d ms" % ms)
	extra.free(); fresh = null
	var w: World = p.get_tree().current_scene.find_children("*", "World", true, false)[0]
	Sea.terrain = w.land_height
	World.it = w
	for k in ["prison_anchor", "frigate_anchor", "player_start", "free_port_harbour", "silver_ship", "fog_bank", "free_port_berth", "cove_west", "cove_east", "channel"]:
		var q: Vector3 = World.PLACES[k]
		var least := 99.0
		var r := 22.0 if k not in ["free_port_berth", "cove_west", "cove_east"] else 3.0
		for i in 16:
			for f in [0.0, 0.5, 1.0]:
				least = minf(least, Sea.depth(q.x + cos(TAU * i / 16.0) * r * f, q.z + sin(TAU * i / 16.0) * r * f))
		p.check(least >= 7.0, "%s: %.1f m or more within %d m" % [k, least, r])
	var berth := 99.0
	for z in range(320, 341):
		for x in [-667.0, -664.6, -661.0]:
			berth = minf(berth, Sea.depth(x, z))
	p.check(berth > 5.0, "berth alongside the quay %.1f m" % berth)
	# the reef has no accidental gap: every crossing line meets water of 3 m or less
	var worst := 0.0
	var clear_runs := 0
	for line in [World.REEF_NORTH, World.REEF_SOUTH]:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var side := (b - a).normalized().orthogonal()
			var n := int(a.distance_to(b) / 3.0)
			for j in range(1, n):
				var c := a.lerp(b, float(j) / n)
				var shallow := 99.0
				for s in range(-30, 31):
					var q := c + side * s
					shallow = minf(shallow, Sea.depth(q.x, q.y))
				worst = maxf(worst, shallow)
				if shallow > 2.3:
					clear_runs += 1
	p.check(worst <= 3.0, "reef: deepest crossing %.2f m" % worst)
	p.check(clear_runs > 60, "reef: %d of the 3 m wide lanes are free of teeth for a light sloop" % clear_runs)
	var ch := 99.0
	for x in range(230, 360, 4):
		for z in range(108, 170, 4):
			ch = minf(ch, Sea.depth(x, z))
	p.check(ch >= 12.0, "channel %.1f m deep over 60 m" % ch)
	var shallow_open := 0
	for i in 400:
		var q := Vector2(-1100 + (i % 20) * 115.0, -800 + int(i / 20.0) * 84.0)
		var far := true
		for k in ["navy_base", "main_port", "free_port", "coves", "wreck_island", "lookout_rock"]:
			far = far and q.distance_to(Vector2(World.PLACES[k].x, World.PLACES[k].z)) > 260.0
		if far and absf(q.x - 330) > 90 and Sea.depth(q.x, q.y) < 15.0:
			shallow_open += 1
	p.check(shallow_open == 0, "open sea is 15 m or deeper")
	# physics agrees with land_height
	await p.wait(0.2)
	var space := w.get_world_3d().direct_space_state
	var worst_hit := 0.0
	var hits := 0
	for q in [Vector2(-715, 380), Vector2(600, -480), Vector2(860, 130), Vector2(20, 480), Vector2(-690, -395), Vector2(-740, 372), Vector2(-88, -94)]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x, 200, q.y), Vector3(q.x, -20, q.y), 1)
		var hit := space.intersect_ray(ray)
		if hit:
			hits += 1
			worst_hit = maxf(worst_hit, absf(hit.position.y - w.land_height(q.x, q.y)))
	p.check(hits == 7 and worst_hit < 1.5, "land is solid where it is drawn (%d hits, %.2f m off)" % [hits, worst_hit])
	for k in World.ASHORE:
		var a: Vector3 = World.ASHORE[k]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.2, a - Vector3.UP * 3.0, 1))
		p.check(not hit.is_empty() and absf(hit.position.y - a.y) < 0.35, "%s: ground %.2f, stated %.2f" % [k, hit.position.y if hit else NAN, a.y])
	# weather
	var got := [false, 0.0]
	Sea.wind_shift_warned.connect(func(_d, s): got[0] = true; got[1] = s)
	var before := Sea.wind_dir
	w.weather.shift(Vector3(1, 0, 0.7), 10.0)
	p.check(got[0] and got[1] == 60.0, "shift is announced 60 s ahead")
	await p.wait(58.0)
	p.check(Sea.wind_dir.is_equal_approx(before) and w.weather.front > 0.9, "wind holds during the warning while the clouds build (%.2f)" % w.weather.front)
	await p.wait(24.0)
	p.check(Sea.wind_dir.angle_to(Vector3(1, 0, 0.7)) < 0.02, "then it turns")
	# fog and contrast
	p.check(w.fog_at(World.PLACES.fog_bank) > 0.4 and w.fog_at(World.PLACES.navy_base) < 0.1, "fog lies on the bank only")
	Sim.hour = 1.5
	p.camera(Vector3(0, 60, 0), Vector3(0, 60, -9))
	await p.wait(0.3)
	var dark := w.contrast(Vector3(-25, 6, 200), Vector3(-25, 4, 440))
	var open := w.contrast(Vector3(-25, 6, 200), Vector3(-25, 4, 0))
	var toward := w.sky.moon_dir * Vector3(1, 0, 1) * 200.0
	var v0 := Vector3(200, 6, -700)
	var lit := w.contrast(v0, v0 + toward)
	p.check(dark < 0.2 and open > 0.35 and lit > open + 0.15, "contrast: against the coves %.2f, open sea %.2f, on the moon road %.2f" % [dark, open, lit])
	var t1 := Time.get_ticks_usec()
	for i in 1000: w.contrast(v0, Vector3(i, 4, 300))
	print("  contrast %.0f us, height %s" % [(Time.get_ticks_usec() - t1) / 1000.0, _time(func(): Sea.height(100, 100))])
func _time(f: Callable) -> String:
	var t := Time.get_ticks_usec()
	for i in 1000: f.call()
	return "%.1f us" % ((Time.get_ticks_usec() - t) / 1000.0)
