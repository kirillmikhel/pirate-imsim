extends RefCounted
## The ships as the player really sees them: the captain's own camera, the night's own lights.
## ROOMS=gun_room,cell picks a subset.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var c: Captain = Game.captain
	await p.wait(1.0)
	var out := OS.get_environment("OUT").split(",", false)
	Game.ui_open = false
	for v in [["sloop", "wake", Vector3(9, 3.2, 17), Vector3(0, 3.5, 0)], ["sloop", "bow", Vector3(-13, 2.6, -17), Vector3(0, 4.2, 0)],
			["prison", "swim_bow", Vector3(-7, 0.9, -30), Vector3(0, 3.0, -15)], ["prison", "swim_side", Vector3(12, 0.9, -9), Vector3(4, 2.6, 0)], ["prison", "swim_port", Vector3(-11, 0.9, 9), Vector3(-4, 2.6, 0)],
			["prison", "swim_stern", Vector3(-5, 0.9, 27), Vector3(0, 3.4, 17)], ["prison", "far", Vector3(-60, 2.5, 30), Vector3(0, 7, 0)], ["frigate", "beam", Vector3(-34, 3.5, -26), Vector3(0, 9, 0)]]:
		if out.is_empty() and not OS.get_environment("ROOMS").is_empty() or not out.is_empty() and not out.has(v[1]):
			continue
		var s: Ship = n.ships[v[0]]
		if v[1] == "beam":
			s.sail_set = 1.0
			await p.wait(6.0)
		p.camera(s.to_global(v[2]), s.to_global(v[3]), 55.0)
		await p.shot("sg_%s_%s" % [v[0], v[1]])
	p.camera_off()
	if not out.is_empty():
		return
	var only := OS.get_environment("ROOMS").split(",", false)
	for v in [["sloop", "deck", Vector3(0.9, 1.4, 4.8)], ["sloop", "hold", Vector3(1.4, -1.0, -2.0)], ["sloop", "cabin", Vector3(0.6, -1.0, 6.0)],
			["prison", "main_deck", Vector3(1.5, 3.8, 1.0)], ["prison", "crew_quarters", Vector3(0.8, 1.05, -8.6)], ["prison", "gun_room", Vector3(1.4, 1.05, 3.0)], ["prison", "captains_cabin", Vector3(0, 1.05, 12.5)],
			["prison", "cable_store", Vector3(0, -1.7, -9.0)], ["prison", "cell", Vector3(-0.4, -1.7, 3.6)], ["prison", "powder_store", Vector3(0.4, -1.7, 9.0)]]:
		if not only.is_empty() and not only.has(v[1]):
			continue
		var s: Ship = n.ships[v[0]]
		c.go_aboard(s)
		await p.wait(0.15)
		c.place(s.to_global(v[2]), -s.global_basis.z if v[1] != "captains_cabin" else s.global_basis.z)
		await p.wait(1.2)
		p.check(s.room_at(c.global_position) == v[1], "%s: captain stands in %s" % [v[0], v[1]])
		await p.shot("sg_%s_%s" % [v[0], v[1]])
