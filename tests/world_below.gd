extends RefCounted
## No sea water inside dry hulls, and the player's first view.
func run(p) -> void:
	var n = p.get_tree().current_scene
	await p.wait(0.5)
	await p.shot("w_first_view")
	var s: Ship = n.ships.sloop
	p.camera(s.to_global(Vector3(0.3, 0.6, 3.2)), s.to_global(Vector3(0, -0.6, -5)), 75)
	await p.wait(1.2)
	await p.shot("w_hold")
	var pr: Ship = n.ships.prison
	p.camera(pr.to_global(Vector3(-3, 0.2, 4.5)), pr.to_global(Vector3(2, -1.0, -4)), 75)
	await p.wait(1.2)
	await p.shot("w_cell")
	p.camera(pr.to_global(Vector3(-22, 4, -30)), pr.to_global(Vector3(0, 6, 0)), 60)
	await p.shot("w_prison_bow")
