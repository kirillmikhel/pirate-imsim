extends RefCounted
## Out of the water into the rowboat, with the keys, from both sides. The prisoner follows.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var c := Game.captain
	var b: Ship = n.ships.rowboat
	var v: Prisoner = n.prisoner
	await p.wait(2.0)
	n._set_free()
	v.calm = true
	v.fear = 0.1
	v._guide = c
	v.following = true
	for side in [1.0, -1.0]:
		for q: Person in [c, v]:
			q.go_aboard(null)
			q.global_position = b.to_global(Vector3(side * (2.2 if q == c else 4.5), -1.0, 0.4))
			q.reset_physics_interpolation()
		await p.wait(1.0)
		await Drive.aim_at(p, func() -> Vector3: return b.to_global(Vector3(side * 0.7, 0.4, 0.4)))
		p.hold("forward")
		await p.until(func() -> bool: return c.focus_text == "Climb into the boat", 5.0)
		p.release("forward")
		p.check(c.focus_text == "Climb into the boat", "the boat is offered (focus '%s')" % c.focus_text)
		await p.press("interact")
		p.hold("forward")
		var ok: bool = await p.until(func() -> bool: return c.ship == b and not c.climbing, 8.0)
		p.release("forward")
		await p.wait(1.0)
		p.check(ok and c.ship == b, "the captain is in the boat (%s)" % b.to_local(c.global_position).snapped(Vector3.ONE * 0.1))
		ok = await p.until(func() -> bool: return v.ship == b and not v.climbing, 25.0)
		p.check(ok, "the prisoner follows into the boat (%s)" % b.to_local(v.global_position).snapped(Vector3.ONE * 0.1))
