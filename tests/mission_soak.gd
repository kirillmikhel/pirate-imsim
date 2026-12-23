extends RefCounted
## The whole night with nobody interfering: prints who is where each hour, and must raise no alarm by itself.
func run(p) -> void:
	var h := MissionHelp.new(p)
	var got := {}
	Game.ended.connect(func(k, _f): got.kind = k)
	Game.subtitle.connect(func(s, t, _a): print("      %s %s: %s" % [Sim.clock_text(), s, t]))
	await p.wait(1.0)
	var worst := 0
	var last := -1
	for i in 1700:
		await p.wait(1.0)
		for f: Person in h.n.prison_kit.folk.values():
			if Kit.level(f) > worst:
				worst = Kit.level(f)
				print("   !! ", Sim.clock_text(), " ", f.person_name, " ", Awareness.NAMES[worst], " at ", h.prison.room_at(f.global_position))
		var half := int(Sim.night_hours() * 2)
		if half != last:
			last = half
			var out := {}
			for f: Person in h.n.prison_kit.folk.values():
				var r := h.prison.room_at(f.global_position + Vector3.UP * 0.2) if f.ship == h.prison else ("SEA" if f.ship == null else str(f.ship.name))
				out[r] = out.get(r, []) + [f.person_name.split(" ")[1] + ("(z)" if f.asleep else "") + ("(dead)" if f.dead else "")]
			print(Sim.clock_text(), "  ", out, "  boat ", h.n.shore_boat.stage, " goal: ", Game.goal)
		if got.has("kind"):
			break
	print("ended: ", got, " at ", Sim.clock_text())
	p.check(worst < Awareness.SEARCHING, "a quiet night stays quiet")
	p.check(got.get("kind") == "fort", "left alone, she delivers him")
