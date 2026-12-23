extends RefCounted
## Every effect beside the sloop. Run with --shots and look at shots/ui_fx_*.jpg.
func run(p) -> void:
	var n = p.get_tree().current_scene
	if p.get_tree().get_nodes_in_group("fx").is_empty():
		n.add_child(Fx.new())
	var s := Game.player_ship
	for l in n.get_children():
		if l is DirectionalLight3D: l.light_energy = 0.25
	Game.ui_open = true
	await p.wait(0.5)
	var o := s.global_position + Vector3(0, 4, 0)
	p.camera(o + Vector3(0, 3, 26), o + Vector3(0, 1, 0), 55.0)
	await p.wait(0.2)
	Game.fx.emit("explosion", o + Vector3(-9, 0, 0), 1.0)
	Game.fx.emit("cannon", o + Vector3(1, 0, 0), 1.0)
	Game.fx.emit("splash", o + Vector3(10, -4, 0), 1.6)
	await p.wait(0.25)
	await p.shot("ui_fx_1")
	await p.wait(1.0)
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
	await p.wait(0.15)
	await p.shot("ui_fx_3")
	p.check(n.find_children("*", "CPUParticles3D", true, false).size() > 3, "particles alive")
	s.anchor_down = false
	s.speed = 7.0
	s.sail_set = 1.0
	var f := s.forward()
	await p.wait(1.0)
	p.camera(s.global_position + f * 20 + s.global_basis.x * 9 + Vector3(0, 4, 0), s.global_position + f * 6, 50.0)
	await p.wait(1.5)
	p.camera(s.global_position + f * 20 + s.global_basis.x * 9 + Vector3(0, 4, 0), s.global_position + f * 6, 50.0)
	await p.shot("ui_fx_4")
	p.camera_off()
	Game.ui_open = false
