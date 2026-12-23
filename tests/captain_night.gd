extends RefCounted
## The captain in the real night: among the crew, in the water, behind a real guard. With --shots for the eye.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	var pr: Ship = n.ships.prison
	var c := Game.captain
	await p.wait(3.0)
	await p.shot("night_deck")
	var last := s.to_local(c.global_position)
	var stuck := 0
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, -1), -0.12)
	p.hold("forward")
	for i in 10:
		await p.wait(0.2)
		if s.to_local(c.global_position).distance_to(last) < 0.2: stuck += 1
		last = s.to_local(c.global_position)
	p.release("forward")
	p.check(stuck <= 2, "walks forward along the crowded deck (stuck %d of 10, now at %s)" % [stuck, last.snapped(Vector3.ONE * .1)])
	await p.shot("night_walk")
	# in the water, off the dark side
	c.place(pr.to_global(Vector3(-11, -1.4, 6)))
	await p.wait(1.0)
	await Drive.turn_to(p, pr.global_basis * Vector3(1, 0, -0.4), 0.05)
	p.hold("forward"); await p.wait(1.2); p.release("forward")
	await p.shot("night_swim")
	p.check(c.swimming and c.visibility < 0.12, "a head in black water is nearly invisible (%.2f)" % c.visibility)
	await p.press("spyglass")
	# a real guard on the foredeck
	var g: Person = null
	var was := {}
	var moved := {}
	var was_at := {}
	for tries in 120:                                  # they patrol, so wait for one who has only just stopped
		for q in pr.get_children():
			if q is Person and q.faction == "navy" and q.can_act() and not pr.is_indoors(q.chest()) and was.has(q) and Sea.time - moved.get(q, -9.0) < 2.0 \
					and q.position.distance_to(was[q].origin) < 0.01 and q.basis.z.dot(was[q].basis.z) > 0.999 and c.ray(q.chest(), q.chest() - q.facing() * 2.8).is_empty():
				g = q
		if g: break
		was.clear()
		for q in pr.get_children():
			if q is Person:
				if was_at.has(q) and q.position.distance_to(was_at[q]) > 0.05: moved[q] = Sea.time
				was_at[q] = q.position
				was[q] = q.transform
		await p.wait(0.5)
	p.check(g != null, "found a guard: " + (g.person_name if g else "none"))
	if g == null: return
	c.place(pr.to_global(Vector3(0, 0.95, 5.0)))
	await p.press("sneak")
	c.place(g.global_position - g.facing() * 2.6 + Vector3.UP * 0.1, g.facing())
	c.wet = 0.0                                        # dried off: wet shoes are heard further
	g.awareness.changed.connect(func(l, b): print("  guard ", b, " -> ", l, " because ", g.perception.reason, " at ", c.global_position.distance_to(g.global_position)))
	await Drive.turn_to(p, g.facing(), -0.15)
	if not c.sneaking: await p.press("sneak")
	await p.wait(0.1)
	await p.shot("night_behind")
	var ok: bool = await Drive.walk_to(p, func(): return g.global_position, 1.0, 8.0)
	await p.wait(0.15)
	print("facing dot ", g.facing().dot((c.global_position - g.global_position).normalized()), " dist ", c.global_position.distance_to(g.global_position), " mode ", g.mode)
	print("focus ", c.focus_text, " level ", g.awareness.level, " watched by ", c.watched_by())
	p.hold("interact"); await p.wait(1.0)
	await p.shot("night_takedown")
	await p.wait(0.4); p.release("interact"); await p.wait(1.2)
	p.check(ok and g.unconscious > 100.0, "a real guard taken down from behind")
	await p.shot("night_down")
	p.hold("interact"); await p.wait(1.0); p.release("interact"); await p.wait(0.4)
	p.hold("interact"); await p.wait(0.8); p.release("interact"); await p.wait(0.8)
	p.check(c.carrying == g, "and lifted")
	await p.shot("night_carry")
	c.put_down()
	c.place(pr.to_global(Vector3(-1.0, 1.0, 4.4)), pr.global_basis * Vector3(0, 0, -1))
	await Drive.turn_to(p, pr.global_basis * Vector3(0.2, 0, -1), -0.12); await p.wait(0.8)
	await p.shot("night_gunroom")
