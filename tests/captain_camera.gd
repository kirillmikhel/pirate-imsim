extends RefCounted
## The camera must sit still relative to the deck while the ship sails in waves, drawn faster than physics runs.
## Run:  FPS=144 tools/play.sh tests/captain_camera.gd   Measures drawn frames, not physics ticks.
func sample(p, c: Captain, seconds: float, own_ship := true) -> Dictionary:
	var last := Vector3.INF
	var last_v := Vector3.INF
	var worst := 0.0
	var worst_turn := 0.0
	var last_b := Quaternion.IDENTITY
	var last_w := -1.0
	var total := 0.0
	var frames := int(seconds * 144)
	for i in frames:
		await p.get_tree().process_frame
		var ship := c.ship
		var t: Transform3D = c.cam.global_transform
		var f := ship.get_global_transform_interpolated() if own_ship and ship else Transform3D.IDENTITY
		var me := f.affine_inverse() * t.origin - f.affine_inverse() * c.get_global_transform_interpolated().origin
		if last != Vector3.INF:
			var v := me - last
			if last_v != Vector3.INF:
				worst = maxf(worst, (v - last_v).length())
				total += (v - last_v).length()
			last_v = v
			var q := (Basis(Quaternion(last_b)).inverse() * t.basis).get_rotation_quaternion()
			var turned := 2.0 * Vector3(q.x, q.y, q.z).length()      # get_angle() rounds small turns to steps of 0.04 degrees
			if last_w >= 0.0:
				worst_turn = maxf(worst_turn, absf(turned - last_w))
			last_w = turned
		last = me
		last_b = t.basis.get_rotation_quaternion()
	return {"worst": worst * 1000.0, "mean": total / frames * 1000.0, "turn": rad_to_deg(worst_turn)}

func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	var c := Game.captain
	Sea.roughness = 1.6
	s.sail_set = 1.0
	s.rudder = 0.3
	await p.wait(6.0)
	var r: Dictionary = await sample(p, c, 6.0)
	p.check(r.worst < 1.5 and r.turn < 0.02, "standing on a sailing ship: shake %.2f mm worst, %.3f mm mean, turn jerk %.4f deg" % [r.worst, r.mean, r.turn])
	await Drive.turn_to(p, s.global_basis * Vector3(0, 0, -1))
	c.place(s.to_global(Vector3(1.2, 1.45, 6.0)))
	await p.wait(0.4)
	p.hold("forward"); await p.wait(0.8)
	r = await sample(p, c, 2.0)
	p.release("forward")
	p.check(r.worst < 12.0 and r.mean < 0.6 and r.turn < 0.03, "walking on it: shake %.2f mm worst, %.3f mm mean, turn jerk %.4f deg" % [r.worst, r.mean, r.turn])
	# at the helm
	var st := Node3D.new()
	st.name = "helm"
	s.add_child(st)
	st.position = s.layout.marks.helm
	c.place(s.to_global(Vector3(0.5, 1.4, 7.4)))
	c.take_station(st)
	await p.wait(3.0)
	r = await sample(p, c, 6.0)
	p.check(c.cam.mode == "helm" and r.worst < 2.0 and r.turn < 0.02, "at the helm, turning: shake %.2f mm worst, %.3f mm mean, turn jerk %.4f deg" % [r.worst, r.mean, r.turn])
	p.check(c.cam.global_position.distance_to(s.global_position) > 14.0, "pulled back to show the ship (%.1f m)" % c.cam.global_position.distance_to(s.global_position))
	await p.press("interact"); await p.wait(2.0)
	p.check(c.at_station == "" and c.cam.mode == "deck", "E lets go of the wheel")
	# below deck: the model opens itself for the camera, so the lens keeps its distance and stays under the beams
	c.place(s.to_global(Vector3(0.9, -1.0, 6.0)))
	await p.wait(1.5)
	var bad := 0
	for i in 90:
		p.look(26, 0)
		await p.wait(0.03)
		var l := s.to_local(c.cam.global_position)
		if l.y > 1.1 or l.y < -1.1 or c.cam.global_position.distance_to(c.global_position) < 1.8:
			bad += 1
	p.check(bad == 0, "below deck the camera keeps its distance under the beams (%d of 90 bad)" % bad)
