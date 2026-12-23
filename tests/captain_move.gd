extends RefCounted
## Walking, sneaking, stairs, jumping, mantling, swimming, climbing onto a moving ship. Real input only.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	var c := Game.captain
	await p.wait(1.0)
	s.sail_set = 1.0
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, -1))
	c.place(s.to_global(Vector3(1.6, 1.4, 4.5)))
	await p.wait(0.5)
	var a := s.to_local(c.global_position)
	p.hold("forward")
	await p.wait(0.15)
	var early := c.velocity.length()
	await p.wait(0.6)
	p.check(early > 0.6 and early < 2.4 and absf(c.velocity.length() - 2.6) < 0.1, "walk builds up to 2.6 m/s (%.2f after 0.15 s, then %.2f)" % [early, c.velocity.length()])
	p.hold("run"); await p.wait(0.6)
	p.check(absf(c.velocity.length() - 4.6) < 0.2, "run %.2f m/s" % c.velocity.length())
	p.release("run"); p.release("forward"); await p.wait(0.4)
	var b := s.to_local(c.global_position)
	p.check(b.z < a.z - 2.5 and absf(b.x - a.x) < 0.25 and c.velocity.length() < 0.05, "walked along the deck and stopped (%s -> %s)" % [a.snapped(Vector3.ONE * .1), b.snapped(Vector3.ONE * .1)])
	await p.press("sneak"); p.hold("back"); await p.wait(0.6)
	p.check(c.sneaking and absf(c.velocity.length() - 1.3) < 0.1, "sneak %.2f m/s" % c.velocity.length())
	p.release("back"); await p.press("sneak"); await p.wait(0.3)
	var y0 := s.to_local(c.global_position).y
	var top := [0.0]
	p.hold("jump")
	for i in 60:
		top[0] = maxf(top[0], s.to_local(c.global_position).y - y0)
		await p.wait(0.02)
	p.release("jump")
	p.check(top[0] > 0.7 and top[0] < 1.2 and c.on_floor, "jump %.2f m high, lands on the moving deck" % top[0])

	# down the hold stairs and up again
	c.place(s.to_global(Vector3(0.0, 1.4, -1.5)))
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, 1))
	p.hold("forward")
	await p.wait(1.6)
	p.release("forward"); await p.wait(0.2)
	p.check(s.room_at(c.global_position) == "hold", "down the stairs into the " + s.room_at(c.global_position))
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, -1))
	p.hold("forward"); await p.wait(3.2); p.release("forward"); await p.wait(0.2)
	p.check(s.room_at(c.global_position) == "deck", "and up again to the " + s.room_at(c.global_position))

	# mantle onto a crate 1.25 m high, standing on the prison ship's main deck
	var pr: Ship = n.ships.prison
	var crate := StaticBody3D.new()
	crate.collision_layer = 8
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(1.4, 1.25, 1.4)
	crate.add_child(cs)
	pr.add_child(crate)
	crate.position = Vector3(2.6, 3.7 + 0.625, -4.0)
	c.place(pr.to_global(Vector3(2.6, 3.75, -2.75)))
	await p.wait(0.4)
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1))
	await p.press("jump"); await p.wait(1.2)
	p.check(c.on_floor and absf(pr.to_local(c.global_position).y - 4.95) < 0.06, "mantle onto a crate 1.25 m high (%s)" % pr.to_local(c.global_position).snapped(Vector3.ONE * .1))
	crate.queue_free()
	# sneaking stops at a hatch
	c.place(pr.to_global(Vector3(2.0, 3.75, 0.0)))
	await p.wait(0.3)
	await p.press("sneak")
	await Drive.turn_to(p, pr.global_basis * Vector3(-1, 0, 0))
	p.hold("forward"); await p.wait(2.0); p.release("forward")
	p.check(pr.room_at(c.global_position) == "main_deck", "sneaking stops at the edge of a hatch")
	await p.press("sneak")

	# overboard: vault the rail, swim, dive
	c.place(pr.to_global(Vector3(4.2, 3.75, 2.6)))
	await Drive.turn_to(p, pr.global_basis * Vector3(1, 0, 0))
	await p.press("jump"); await p.wait(2.5)
	p.check(c.swimming and c.ship == null, "over the rail and into the water")
	p.hold("sneak"); await p.wait(3.0)
	p.check(c.dive > 0.9 and c.exposure() < 0.02 and Sea.height(c.global_position.x, c.global_position.z) - c.eye().y > 0.6, "dives out of sight (head %.1f m under)" % (Sea.height(c.global_position.x, c.global_position.z) - c.eye().y))
	await p.wait(13.5)
	p.check(c.dive < 0.5, "comes up for air")
	p.release("sneak"); await p.wait(2.0)

	# a ladder on a moving ship
	var r := ClimbRoute.make(s, [Vector3(2.75, -0.6, 3.0), Vector3(2.0, 1.4, 3.0)], "Climb")
	s.speed = 1.0; s.sail_set = 0.2
	c.place(s.to_global(Vector3(3.7, -1.35, 2.0)))
	await p.wait(0.2)
	await Drive.turn_to(p, s.global_basis * Vector3(-1, 0, 0.3))
	var ok: bool = await p.until(func(): return c.focus == r, 1.0)
	p.check(ok, "the route is offered from the water: '%s'" % c.focus_text)
	await p.press("interact"); await p.wait(0.2)
	p.check(c.climbing, "climbing")
	p.hold("forward"); await p.wait(1.0); p.release("forward")
	var hang := s.to_local(c.global_position)
	await p.wait(1.0)
	p.check(c.climbing and s.to_local(c.global_position).distance_to(hang) < 0.05, "can stop half way while the ship sails (%.1f m/s)" % s.speed)
	p.check(c.peeking_over or hang.y < 0.2, "looks over the rail near the top")
	p.hold("forward"); await p.until(func(): return not c.climbing, 6.0); p.release("forward"); await p.wait(0.5)
	p.check(c.ship == s and c.on_floor and s.room_at(c.global_position) == "deck", "on deck at %s" % s.to_local(c.global_position).snapped(Vector3.ONE * .1))
	# and back down, dropping off
	await Drive.turn_to(p, s.global_basis * Vector3(1, 0, 0))
	await p.wait(0.2)
	p.check(c.focus == r, "the way down is offered: '%s'" % c.focus_text)
	await p.press("interact"); p.hold("back"); await p.wait(1.6); p.release("back")
	await p.press("drop"); await p.wait(1.5)
	p.check(c.swimming, "drops into the sea")
	# up through the prison ship's gunport and cable hole
	for w in [["gunport", [pr.layout.marks.gunport_water, pr.layout.marks.gunport_in], "gun_room"], ["cable", [pr.layout.marks.cable_water, pr.layout.marks.cable_hole, pr.layout.marks.cable_in], "crew_quarters"], ["side", [pr.layout.marks.ladder_side, pr.layout.marks.ladder_top], "main_deck"], ["stern", [pr.layout.marks.stern_water, pr.layout.marks.stern_in], "captains_cabin"]]:
		var q := ClimbRoute.make(pr, w[1], "Climb")
		c.place(pr.to_global(q.points[0] + Vector3(signf(q.points[0].x) * 0.5, -1.2, 0)))
		await p.wait(0.3)
		await Drive.turn_to(p, (pr.to_global(q.points[-1]) - c.global_position) * Vector3(1, 0, 1))
		await p.wait(0.2)
		await p.press("interact")
		p.hold("forward")
		await p.until(func(): return not c.climbing, 12.0); p.release("forward"); await p.wait(0.4)
		p.check(pr.room_at(c.global_position) == w[2] and c.on_floor, "%s leads into %s (%s)" % [w[0], w[2], pr.to_local(c.global_position).snapped(Vector3.ONE * .1)])
