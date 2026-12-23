extends RefCounted
## Every effect beside the sloop. Run with --shots and look at shots/ui_fx_*.jpg.
func run(p) -> void:
	var n = p.get_tree().current_scene
	if p.get_tree().get_nodes_in_group("fx").is_empty():
		n.add_child(Fx.new())
	var s := Game.player_ship
	for l in n.get_children():
		if l is DirectionalLight3D: l.light_energy = 0.25
	if n.find_children("*", "WorldEnvironment", true, false).is_empty():
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0.03, 0.05, 0.08)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color(0.3, 0.38, 0.5)
		e.environment.ambient_light_energy = 0.5
		n.add_child(e)
	Hud.instance().visible = false
	await p.wait(0.5)
	var o := s.global_position + Vector3(0, 4, 0)
	p.camera(o + Vector3(0, 3, 26), o + Vector3(0, 1, 0), 55.0)
	await p.wait(0.2)
	Engine.time_scale = 0.5                     # taking a picture costs three frames
	Game.fx.emit("explosion", o + Vector3(-9, 0, 4), 1.0)
	Game.fx.emit("cannon", o + Vector3(1, -1, 5), 1.0)
	Game.fx.emit("splash", o + Vector3(8, -4, 9), 1.6)
	await p.shot("ui_fx_1")
	Engine.time_scale = 1.0
	await p.wait(0.35)
	await p.shot("ui_fx_2")
	await p.wait(4.0)
	var r := Reactive.new()
	r.mat = Reactive.Mat.WOOD
	r.size = 1.2
	n.add_child(r)
	r.global_position = o + Vector3(-3, 0, 14)
	r.receive_stim("fire", 50.0, r.global_position, null)
	p.camera(o + Vector3(0, 1, 22), o + Vector3(0, 0, 14), 55.0)
	await p.wait(2.0)
	Game.fx.emit("sparks", o + Vector3(-1, 0, 16), 1.0)
	Game.fx.emit("blood", o + Vector3(0.5, 0, 16), 1.0)
	Game.fx.emit("splinters", o + Vector3(2, 0, 16), 1.0)
	Game.fx.emit("muzzle", o + Vector3(3.5, 0, 16), 1.0)
	Engine.time_scale = 0.2
	await p.wait(0.05)
	await p.shot("ui_fx_3")
	Engine.time_scale = 1.0
	if DisplayServer.get_name() != "headless":
		p.check(n.find_children("*", "CPUParticles3D", true, false).size() > 3, "particles alive")
	s.anchor_down = false
	s.speed = 7.0
	s.sail_set = 1.0
	var f := s.forward()
	for i in 24:
		s.speed = 7.0
		await p.wait(0.05)
	p.camera(s.global_position + f * 17 + s.global_basis.x * 7 + Vector3(0, 3, 0), s.global_position + f * 8, 50.0)
	await p.wait(0.6)
	print("speed ", s.speed, " way ", s.position)
	p.camera(s.global_position + f * 17 + s.global_basis.x * 7 + Vector3(0, 3, 0), s.global_position + f * 8, 50.0)
	await p.shot("ui_fx_4")
	p.camera_off()
	Hud.instance().visible = true
