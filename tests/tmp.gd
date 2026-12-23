extends RefCounted
func run(p) -> void:
	var n = p.get_tree().current_scene
	var pr: Ship = n.ships.prison
	var c := Game.captain
	await p.wait(1.0)
	c.place(pr.to_global(Vector3(4.2, 3.75, 2.6)))
	await Drive.turn_to(p, pr.global_basis * Vector3(1, 0, 0))
	print(pr.to_local(c.global_position), pr.global_basis.inverse()*c.cam.flat_forward())
	await p.press("jump")
	for i in 20:
		await p.wait(0.15); print(pr.to_local(c.global_position), c.velocity, c.climbing, c.swimming, c.ship, c.on_floor)
