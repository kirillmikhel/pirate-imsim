extends RefCounted
## The sloop under sail: hull cut-out, foam and wake, straight and turning.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	Sim.hour = 22.5
	n.find_children("*", "DirectionalLight3D", false, false).map(func(l): l.visible = false)
	s.global_position = Vector3(150, 0, -600); s.set_heading(Vector3(0.2, 0, 1))
	s.anchor_down = false
	s.sail_set = 1.0
	await p.wait(8.0)
	print("speed ", s.speed)
	s.speed = 6.5
	await p.wait(0.3)
	p.camera(s.to_global(Vector3(-9, 9, 24)), s.to_global(Vector3(0, 1, -6)), 65)
	await p.shot("w_wake")
	s.rudder = 0.8; s.speed = 6.5
	await p.wait(4.0)
	p.camera(s.to_global(Vector3(0, 28, 34)), s.to_global(Vector3(0, 0, 8)), 65)
	await p.shot("w_wake_turn")
	World.it.weather.shift(Vector3(1, 0, 0.8), 10.0)
	World.it.weather.front = 1.0
	World.it.weather.mix_b = 0.45
	await p.wait(1.0)
	p.camera(s.to_global(Vector3(0, 9, 0)), s.to_global(Vector3(0, 9, 0)) + Vector3(-1, 0.05, -0.8), 70)
	await p.shot("w_front")
