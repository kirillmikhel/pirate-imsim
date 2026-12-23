extends RefCounted
func run(p):
	var s: Ship = p.get_tree().current_scene.ships.prison
	await p.wait(1.0)
	for hh in [20.5, 23.0, 2.0]:
		if hh != 20.5: Sim.hour = hh
		await p.wait(2.0)
		print("hour ", Sim.hour, " ambient ", Sim.ambient_light)
		for y in [4.4, 5.6, 1.65, -1.1]:
			for x in [-3.4, 0.0, 3.4]:
				var l := ""
				for z in range(-16, 18, 2):
					l += " %.2f" % Sim.light_at(s.to_global(Vector3(x, y, z)))
				print("y %.1f x %.1f:%s" % [y, x, l])
	for q in p.get_tree().get_nodes_in_group("lamp"):
		print(q.name, " ", q.get_parent().name, " ", q.lit, " ", q.reach, " ", s.to_local(q.global_position).round())
