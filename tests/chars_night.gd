extends "res://tests/chars_lineup.gd"
## The captain as the player sees them: from behind at 3 m, by moonlight and by a lantern, plus armed people, wet, bloody and ghost.
func move(m: PersonModel, body: Person, v: Vector3, seconds := 1.5) -> void:
	for i in int(seconds * 60):
		body.velocity = v
		m._skip = 0
		m.update_motion(body, 1.0 / 60)
func actor(o: String, sd: int, at: Vector3, yaw := 0.0) -> Array:
	var b := Person.new()
	b.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(b)
	b.position = at
	b.rotation.y = yaw
	var m := PersonModel.create(o, sd)
	b.add_child(m)
	return [b, m]
func run(p) -> void:
	await stage(p)
	night()
	var c := actor("captain", 1, Vector3.ZERO)
	move(c[1], c[0], Vector3(0, 0, -1.6), 1.35)
	p.camera(Vector3(0.55, 1.95, 3.0), Vector3(0.35, 1.35, -1.0), 65)
	await p.shot("chars_moon_back")
	c[1].hold(Props.make("lantern"), "L")
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4); lamp.light_energy = 1.7; lamp.omni_range = 8
	lamp.position = Vector3(-0.32, 0.95, -0.45)
	c[0].add_child(lamp)
	var n1 := actor("navy", 2, Vector3(-1.3, 0, -2.6), PI * 0.9)
	var n2 := actor("marine", 1, Vector3(1.2, 0, -2.4), PI * 1.15)
	n1[1].hold(Props.make("cutlass")); n1[0].weapon_out = true
	n2[1].hold(Props.make("pistol")); n2[0].weapon_out = true; n2[1].set_pose("aim")
	for a in [c, n1, n2]:
		move(a[1], a[0], Vector3.ZERO, 1.0)
	await p.shot("chars_lamp_back")
	p.camera(Vector3(0.4, 1.7, 0.2), Vector3(0, 1.1, -2.6), 60)
	await p.shot("chars_lamp_guards")
	c[0].visible = false
	lamp.reparent(root)
	var w := actor("pirate", 2, Vector3(-0.6, 0, -1.8), PI); w[1].set_wet(1.0)
	var g := actor("navy", 5, Vector3(0.6, 0, -1.8), PI); g[1].set_ghost(true)
	n1[1].set_bloody(1.0); n1[1].play("attack"); n1[0].position = Vector3(-1.7, 0, -1.9)
	n2[1].play("shoot"); n2[0].position = Vector3(1.6, 0, -1.9)
	move(n1[1], n1[0], Vector3.ZERO, 0.27); move(n2[1], n2[0], Vector3.ZERO, 0.3); move(w[1], w[0], Vector3.ZERO, 1.0)
	p.camera(Vector3(0, 1.5, 1.2), Vector3(0, 1.0, -1.8), 60)
	await p.shot("chars_states")
