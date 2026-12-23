extends RefCounted
## Pictures for judging the framing: on deck, below, at the helm, sneaking, aiming, climbing. Run with --shots.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	var pr: Ship = n.ships.prison
	var c := Game.captain
	s.anchor_down = false
	s.sail_set = 0.8
	await p.wait(2.0)
	await Drive.turn_to(p, s.global_basis * Vector3(0.1, 0, -1), -0.16)
	p.hold("forward"); await p.wait(0.8)
	await p.shot("cap_deck"); p.release("forward")
	await p.press("tool_4"); await p.press("lantern"); await p.press("sneak"); await p.wait(0.8)
	await p.shot("cap_sneak_lantern")
	await p.press("lantern"); await p.press("sneak"); await p.press("tool_4")
	c.place(s.mark("helm") + Vector3(0, 0.1, 0))
	await p.wait(0.2)
	var st := Node3D.new(); st.name = "helm"; s.add_child(st); st.position = s.layout.marks.helm
	c.take_station(st); await p.wait(2.5)
	await p.shot("cap_helm")
	p.look(500, -60); await p.wait(0.4)
	await p.shot("cap_helm_side")
	c.leave_station()
	c.place(s.to_global(Vector3(0.6, -1.0, 6.6))); await p.wait(0.8)
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, -1), -0.15); await p.wait(0.5)
	await p.shot("cap_cabin")
	c.place(pr.to_global(Vector3(-1.0, 1.0, 4.5))); await p.wait(0.5)
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1), -0.12); await p.wait(0.8)
	await p.shot("cap_gunroom")
	await p.press("sneak"); await p.press("tool_5"); p.hold("aim"); await p.wait(0.8)
	await p.shot("cap_aim"); p.release("aim"); await p.press("tool_5"); await p.press("sneak")
	# looking back across a small room, with the camera beyond the bulkhead
	c.place(s.to_global(Vector3(0.6, -1.0, 4.4))); await p.wait(0.5)
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, 1), -0.15); await p.wait(0.5)
	await p.shot("cap_cabin_back")
	# hold stairs, half way
	c.place(s.to_global(Vector3(0.0, 0.3, 0.2))); await p.wait(0.4)
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, 1), -0.2); await p.wait(0.5)
	await p.shot("cap_stairs")
	# on a ladder, head over the rail
	var r := ClimbRoute.make(pr, [pr.layout.marks.ladder_side, pr.layout.marks.ladder_top])
	c.place(pr.to_global(r.points[0] + Vector3(0.5, -1.2, 0))); await p.wait(0.3)
	await Drive.turn_to(p, pr.global_basis * Vector3(-1, 0, -0.4), -0.1)
	await p.press("interact"); p.hold("forward"); await p.wait(2.9); p.release("forward"); await p.wait(0.8)
	await p.shot("cap_ladder")
