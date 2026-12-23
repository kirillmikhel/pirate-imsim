extends RefCounted
## What the people cost per physics tick on a full, awake prison ship.
func run(p) -> void:
	var night = p.get_tree().current_scene
	var s: Ship = night.ships.prison
	Sim.hour = 20.6
	await p.wait(3.0)
	for n: Npc in night.prison_kit.folk.values():
		n.routine = [{"from": 0.0, "to": 24.0, "at": n.post, "do": "patrol", "points": [n.post, s.nav.nearest_pos(Vector3(randf_range(-3, 3), 3.7, randf_range(-14, 4)))]}]
		n.asleep = false
		n.travel.get_up()
	for state in ["routine", "search", "hunting an intruder"]:
		var npcs: Array = Senses.people().filter(func(q: Person) -> bool: return q is Npc and q.can_act())
		if state != "routine":
			for n: Npc in npcs:
				if n.faction == "navy" and n.ship == s: n.learn({"what": "intruder", "place": Vector3(0, 3.7, 0), "traits": {}}, null)
		if state.begins_with("hunt"):
			Game.captain.go_aboard(s)
			Game.captain.place(s.to_global(Vector3(2.5, 3.8, -9.0)))
		await p.wait(2.0)
		var saved := []
		for n: Npc in npcs:
			n.set_physics_process(false)
		var t := 0
		var all := []
		for i in 300:
			await p.get_tree().physics_frame
			var a := Time.get_ticks_usec()
			for n: Npc in npcs:
				if is_instance_valid(n): n._physics_process(1.0 / 60.0)
			var d := Time.get_ticks_usec() - a
			t += d
			all.append(d)
		for n: Npc in npcs:
			if is_instance_valid(n): n.set_physics_process(true)
		all.sort()
		print("   %-20s %d people: median %.2f ms, mean %.2f, 95%% under %.2f ms per tick (machine load %s)" % [state, npcs.size(), all[150] / 1000.0, t / 300000.0, all[285] / 1000.0, FileAccess.open("/proc/loadavg", FileAccess.READ).get_line().get_slice(" ", 0)])
		if state == "routine":
			p.check(all[150] / 1000.0 < 2.0, "under 2 ms in the ordinary run of things")
		saved.clear()
