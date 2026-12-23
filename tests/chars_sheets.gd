extends "res://tests/chars_lineup.gd"
## Contact sheets: eight phases of a clip per row, three-quarter view. Pass clip names in SHEET env, e.g. SHEET=walk,run WHO=captain VIEW=side.
func run(p) -> void:
	await stage(p)
	sun.rotation_degrees = Vector3(-35, 30, 0)
	env.ambient_light_energy = 0.9
	var names := OS.get_environment("SHEET").split(",", false)
	if names.is_empty():
		names = PackedStringArray(["walk", "run", "sneak", "swim", "climb", "attack", "fall_0", "getup"])
	var who := OS.get_environment("WHO") if OS.get_environment("WHO") else "captain"
	var view := OS.get_environment("VIEW")
	var step := 1.15
	for k in names.size():
		var c := PersonClips.get_clip(names[k])
		for i in 8:
			var body := Person.new()
			body.process_mode = Node.PROCESS_MODE_DISABLED
			root.add_child(body)
			body.position = Vector3((i - 3.5) * step, -2.35 * (k % 2), -60.0 * (k / 2))
			var m := PersonModel.create(who, 3)
			body.add_child(m)
			body.rotation.y = {"side": -PI / 2, "back": 0.0, "front": PI}.get(view, -PI * 0.72)
			var t := float(i) / (8.0 if c.loop else 7.0)
			if c.stride:
				body.velocity = -body.global_basis.z * {"walk": 1.6, "run": 4.2, "sneak": 1.1}.get(names[k], 0.8)
				for j in 40:
					m._vel = Vector3(0, 0, -body.velocity.length())
					m._yaw_rate = 0.0; m._yaw = body.rotation.y
					m._clip = c; m._clip_name = names[k]; m._fade = 1.0
					m._t = fposmod(t - (39 - j) * 0.02 * body.velocity.length() / c.length, 1.0)
					m._compose(body, 0.02)
			else:
				m.show_clip(names[k], t)
				for j in 30: m._swing_cloth(0.03, false, 0.0, true)
	for k in range(0, names.size(), 2):
		var z := -60.0 * (k / 2)
		p.camera(Vector3(0, 0.2, z + 9.0), Vector3(0, -0.22, z), 31)
		await p.shot("sheet_%d" % (k / 2))
