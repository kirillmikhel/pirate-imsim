extends RefCounted
## Pictures of the night as the player meets it.
func run(p) -> void:
	var h := MissionHelp.new(p)
	await p.wait(2.5)
	await p.shot("night_open")
	for v in [["night_main_deck", Vector3(1.5, 3.7, 4.6), Vector3(0, 0, -1)], ["night_gun", Vector3(-1.0, 0.95, 3.0), Vector3(0.6, 0, -1)],
			["night_cell", Vector3(-1.2, -1.8, -1.8), Vector3(1, 0, 0.5)], ["night_cabin", Vector3(0.4, 0.95, 13.4), Vector3(-0.4, 0, -1)], ["night_cable", Vector3(-1.0, -1.8, -7.6), Vector3(-0.8, 0, -1)], ["night_powder", Vector3(-1.0, -1.8, 12.4), Vector3(0.6, 0, -1)]]:
		h.quiet()
		h.c.go_aboard(h.prison)
		await p.wait(0.1)
		h.c.place(h.prison.to_global(v[1] + Vector3.UP * 0.05), h.prison.global_basis * v[2])
		if h.c.cam.has_method("snap"):
			h.c.cam.snap()
		await p.wait(1.2)
		await p.shot(v[0])
