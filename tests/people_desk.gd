extends RefCounted
## From every natural place round the captain's desk, standing or crouching, E picks what the eye rests on.
## And a swimmer under fire: how often do the guards change their minds, and how often do they shout it?
func run(p) -> void:
	var night: Night = p.get_tree().current_scene
	var c := Game.captain
	var s: Ship = night.ships.prison
	Sim.hour = 23.0
	for n: Npc in night.prison_kit.folk.values(): n.set_physics_process(false)
	night.prison_kit.folk["Captain Pike"].position = Vector3(3.0, 0.95, 16.4)
	await p.wait(0.5)
	var bad := []
	for sneak in [false, true]:
		for at in [Vector3(-2.4, 0.95, 10.6), Vector3(-1.9, 0.95, 9.8), Vector3(-1.2, 0.95, 9.8), Vector3(-0.5, 0.95, 9.8), Vector3(0.1, 0.95, 10.6), Vector3(-0.6, 0.95, 11.4), Vector3(-1.2, 0.95, 11.4)]:
			for what in ["keys", "signal_book", "orders"]:
				c.go_aboard(s); c.place(s.to_global(at)); c.sneaking = sneak
				await p.wait(0.15)
				var t: Node3D = night.things[what]
				await Drive.aim_at(p, func() -> Vector3: return t.global_position)
				await p.wait(0.25)
				if c.focus != t: bad.append([what, at, sneak, c.focus_text, snappedf(c.cam.aim_dir().angle_to(t.interact_at(c) - c.cam.global_position), 0.01), snappedf(c.global_position.distance_to(t.global_position), 0.01), c.focus and snappedf(c.cam.aim_dir().angle_to(c.focus.interact_at(c) - c.cam.global_position), 0.01), c.cam.global_position.distance_to(c.global_position)])
	p.check(bad.is_empty(), "desk: %d of 42 fail %s" % [bad.size(), bad.slice(0, 8)])
	c.go_aboard(s); c.place(s.to_global(Vector3(-0.6, 0.95, 9.8))); c.sneaking = false
	for what in ["signal_book", "signal_book", "keys", "orders"]:
		await Drive.aim_at(p, func() -> Vector3: return night.things[what].global_position)
		await p.wait(0.2)
		p.hold("interact"); await p.wait(2.0); p.release("interact"); await p.wait(0.3)
	p.check(c.items.get("iron_keys", 0) > 0 and c.items.get("signal_book", 0) > 0 and c.items.get("transfer_order", 0) > 0 and c.knows.has("signal_tonight"), "all three taken with E")
	for n: Npc in night.prison_kit.folk.values(): n.set_physics_process(true)
	c.place(s.to_global(Vector3(-13.0, -1.3, 0.0)))
	var steps := [0]; var cries := [0]
	for n: Npc in night.prison_kit.folk.values():
		n.awareness.changed.connect(func(l, was): if l == 3 or was == 3: steps[0] += 1)
	Game.subtitle.connect(func(_w, _t, at): if at is Npc and at.home == s: cries[0] += 1)
	for n in ["Sailor Finch", "Sailor Rudd", "Lieutenant Harrow"]: night.prison_kit.folk[n].perception.recognise(c)
	for i in 30:
		c.health = 100.0
		await p.wait(1.0)
	p.check(steps[0] < 30 and cries[0] < 30, "swimmer under fire 30 s: %d hostile flips, %d lines spoken" % [steps[0], cries[0]])
