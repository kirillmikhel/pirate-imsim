extends RefCounted
func run(p) -> void:
	var n = p.get_tree().current_scene
	var pr: Ship = n.ships.prison
	var c := Game.captain
	await p.wait(1.0)
	c.place(pr.to_global(Vector3(0.0, 3.75, 5.2)))
	await p.wait(0.4)
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, 1))
	for y in [0.2,0.5,0.9,1.0,1.1,1.2,1.3,1.5,1.7]:
		var a := c.global_position+Vector3.UP*y
		var h := c.ray(a, a+pr.global_basis*Vector3(0,0,1.5))
		print(y," ", pr.to_local(h.position) if h else "-")
	for d in [0.42,0.56,0.72,0.9,1.3]:
		var a := c.global_position+pr.global_basis*Vector3(0,0,d)
		var h := c.ray(a+Vector3.UP*1.4, a+Vector3.UP*.28)
		print(d," ", pr.to_local(h.position) if h else "-")
