extends RefCounted
## tools/play.sh tests/shipart_look.gd tests/shipart_stage.tscn --shots
## Looks at every vessel, deck, room and prop under moon and lamps. SHOTS=a,b in the environment picks a subset.
var p
var n
var only: PackedStringArray
var sun: DirectionalLight3D

func run(probe) -> void:
	p = probe
	n = p.get_tree().current_scene
	only = OS.get_environment("SHOTS").split(",", false)
	_stage()
	var ships := {}
	Game.world = n
	for id in ["sloop", "prison", "frigate", "rowboat"]:
		var s := Ship.new()
		s.layout_id = id
		n.add_child(s)
		s.anchor_down = id in ["prison", "frigate"]
		ships[id] = s
		s.flag = {"sloop": "pirate"}.get(id, "navy")
		s.ship_name = {"sloop": "Wren", "prison": "HMS Penance", "frigate": "HMS Resolute"}.get(id, "")
		var t := Time.get_ticks_usec()
		if not s.has_node("Model"):
			ShipModel.create(s)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		p.check(ms < 600.0, "%s ready in %.0f ms, %d meshes" % [id, ms, s.find_children("*", "MeshInstance3D", true, false).size()])
		s.set_physics_process(false)
		s.global_transform = Transform3D(Basis(), {"sloop": Vector3(0, 0, 0), "prison": Vector3(300, 0, 0), "frigate": Vector3(600, 0, 0), "rowboat": Vector3(30, 0, 5)}[id])
		s.reset_physics_interpolation()
		_lamps(s)
	var cap := Captain.new()
	n.add_child(cap)
	Game.captain = cap
	cap.process_mode = Node.PROCESS_MODE_DISABLED
	await p.wait(0.2)
	var sl: Ship = ships.sloop
	var pr: Ship = ships.prison
	var fr: Ship = ships.frigate
	sl.sail_set = 1.0
	sl.sail_trim = 0.35
	Sea.wind_dir = Vector3(0.9, 0, 0.35).normalized()
	for i in 200: sl.get_node("Model").rig.update(0.1)
	await _out(sl, "sloop_port", Vector3(-17, 3.5, -13), Vector3(0, 4.5, 0))
	await _out(sl, "sloop_stern", Vector3(8, 3.0, 18), Vector3(0, 3.2, 0))
	await _out(sl, "sloop_deck", Vector3(1.0, 3.9, 10.2), Vector3(0, 2.6, 2), 70)
	await _out(sl, "sloop_deck2", Vector3(-1.6, 3.3, 0.4), Vector3(0.6, 1.9, -7), 70)
	await _out(ships.rowboat, "rowboat", Vector3(-2.6, 2.1, 3.2), Vector3(0, 0.2, 0))
	await _out(pr, "prison_star", Vector3(26, 3.5, -22), Vector3(0, 5, -2))
	await _out(pr, "prison_port", Vector3(-15, 1.6, 10), Vector3(-3, 3.0, 0))
	await _out(pr, "prison_stern", Vector3(6, 1.6, 30), Vector3(0, 4.0, 15))
	await _out(pr, "prison_bow", Vector3(-5, 1.5, -29), Vector3(0, 3.2, -16))
	await _out(pr, "prison_open_stern", Vector3(-3, 1.2, 23), Vector3(0, 2.8, 18), 60)
	await _out(pr, "prison_figure", Vector3(-3.2, 4.6, -24), Vector3(0, 4.2, -20.4), 50)
	await _out(sl, "sloop_gun", Vector3(0.2, 2.7, 3.6), Vector3(2.4, 1.6, 1.4), 60)
	await _out(pr, "prison_deck", Vector3(1.6, 6.3, 5.4), Vector3(-0.3, 4.6, -6), 70)
	await _out(pr, "prison_deck2", Vector3(-1.6, 6.2, -10.5), Vector3(0.5, 4.8, 4), 70)
	await _out(pr, "prison_quarter", Vector3(1.5, 7.4, 6.8), Vector3(-0.4, 5.6, 16), 70)
	await _out(fr, "frigate_port", Vector3(-30, 5, -24), Vector3(0, 8, 0))
	fr.sail_set = 1.0
	for i in 200: fr.get_node("Model").rig.update(0.1)
	await _out(fr, "frigate_sails", Vector3(34, 6, -34), Vector3(0, 11, 0))
	await _out(fr, "frigate_deck", Vector3(1.0, 6.9, 8.6), Vector3(0, 5.0, -8), 70)
	for r in [["crew_quarters", Vector3(0.6, 0, -9), 0.3], ["gun_room", Vector3(1.4, 0, 3), 0.4], ["gun_room", Vector3(-3.5, 0, -2.2), 2.4], ["captains_cabin", Vector3(0.3, 0, 12), 3.0], ["captains_cabin", Vector3(-2.5, 0, 14.5), -0.6],
			["cable_store", Vector3(-0.4, 0, -8.6), 0.2], ["cell", Vector3(-0.6, 0, 3.6), -0.5], ["cell", Vector3(-3.4, 0, -4.2), 2.2], ["powder_store", Vector3(0.4, 0, 8), 3.1]]:
		await _in(pr, r[0], r[1], r[2])
	for r in [["hold", Vector3(-1.3, 0, 1.8), 0.4], ["cabin", Vector3(0.4, 0, 5.2), 3.0]]:
		await _in(sl, r[0], r[1], r[2])
	await _props()

func _want(name: String) -> bool:
	return only.is_empty() or Array(only).any(func(o): return name.begins_with(o))

func _stage() -> void:
	var e := WorldEnvironment.new()
	var v := Environment.new()
	v.background_mode = Environment.BG_COLOR
	v.background_color = Color(0.035, 0.05, 0.085)
	v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	v.ambient_light_color = Color(0.36, 0.47, 0.72)
	v.ambient_light_energy = 0.6
	v.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.environment = v
	n.add_child(e)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(0.62, 0.74, 1.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	n.add_child(sun)
	sun.look_at_from_position(Vector3(-14, 16, -9), Vector3.ZERO)
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 800)
	w.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.035, 0.05)
	m.roughness = 0.25
	w.material_override = m
	w.name = "FlatSea"
	n.add_child(w)

func _lamps(s: Ship) -> void:
	for k: String in s.layout.marks:
		if k.begins_with("lamp_"):
			var lamp := Props.make("lantern")
			s.add_child(lamp)
			lamp.position = s.layout.marks[k]
			Props.set_glow(lamp, true)
			var o := OmniLight3D.new()
			o.light_color = Color(1.0, 0.72, 0.44)
			o.light_energy = 1.5
			o.omni_range = 9.0
			o.omni_attenuation = 1.2
			o.position = Vector3(0, 0.15, 0)
			lamp.add_child(o)
	if s.layout_id == "prison":
		s.get_node("Model").set_windows_lit(true)

func _out(s: Ship, name: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if not _want(name): return
	n.get_node("FlatSea").visible = true
	Game.captain.place(s.to_global(Vector3(0, -200, 0)))
	p.camera(s.to_global(from), s.to_global(to), fov)
	await p.shot("sa_" + name)
	print("    draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

var _count := {}
func _in(s: Ship, room: String, at: Vector3, yaw: float) -> void:
	_count[room] = _count.get(room, 0) + 1
	var name := "in_%s%d" % [room, _count[room]]
	if not _want(name): return
	n.get_node("FlatSea").visible = false
	var c: Captain = Game.captain
	var y: float = s.layout.rooms[room].floor
	c.set_physics_process(false)
	c.go_aboard(s)
	await p.wait(0.1)
	c.global_position = s.to_global(Vector3(at.x, y, at.z))
	c.reset_physics_interpolation()
	var body := c.get_node_or_null("Dummy")
	if body == null and c.find_children("*", "MeshInstance3D", true, false).is_empty():
		body = MeshInstance3D.new()
		body.name = "Dummy"
		var cm := CapsuleMesh.new()
		cm.radius = 0.24; cm.height = 1.75
		body.mesh = cm
		body.position.y = 0.875
		c.add_child(body)
	var lamp := OmniLight3D.new()                      # the captain's own shuttered lantern
	lamp.light_color = Color(1.0, 0.72, 0.44); lamp.light_energy = 0.7; lamp.omni_range = 5.0
	c.add_child(lamp)
	lamp.position = Vector3(0.3, 1.0, -0.3)
	var back := Basis(Vector3.UP, yaw) * Vector3(0.45, 0, 2.5)
	var head := Vector3(at.x, y + 1.55, at.z)
	var cam := head + back + Vector3(0, 0.4, 0)
	p.camera(s.to_global(cam), s.to_global(head + Basis(Vector3.UP, yaw) * Vector3(0.3, -0.35, -1.5)), 68)
	var m: ShipModel = s.get_node("Model")
	for i in 30:
		m.set_cutaway(room, s.to_global(cam))
		await p.get_tree().process_frame
	await p.shot("sa_" + name)
	lamp.queue_free()

func _props() -> void:
	if not _want("props"): return
	var root := Node3D.new()
	n.add_child(root)
	root.position = Vector3(0, 0, 300)
	n.get_node("FlatSea").visible = false
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 40)
	floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.12, 0.1, 0.085); floor.material_override = fm
	root.add_child(floor)
	var x := 0.0
	var row := 0
	for i in Props.NAMES.size():
		var name: String = Props.NAMES[i]
		var o := Props.make(name)
		root.add_child(o)
		Props.set_glow(o, true)
		var small := name in ["keys", "signal_book", "bottle", "hook", "cutlass", "pistol", "bucket", "lantern", "transfer_order", "powder", "whistle", "spyglass"]
		o.scale = Vector3.ONE * (2.2 if small else 1.0)
		o.position = Vector3((i % 10) * 2.1, 0.02 if not name in ["hook", "hammock", "cutlass", "pistol", "flag"] else {"flag": 1.8, "hammock": 0.9}.get(name, 0.5), (i / 10) * 3.4)
		o.rotation.y = PI + 0.5
	for i in 5:
		var o := OmniLight3D.new()
		o.light_color = Color(1, 0.75, 0.5); o.omni_range = 14; o.light_energy = 1.6
		root.add_child(o)
		o.position = Vector3(i * 5 - 1, 4, 3)
	for r in 5:
		var c := root.position + Vector3(9.4, 0, r * 3.4)
		for half in 2:
			p.camera(c + Vector3(-5 + half * 10, 2.3, 6.2 if r < 3 else 6.2), c + Vector3(-5 + half * 10, 0.7, 0), 62)
			if r < 3: root.get_children().filter(func(q): return q.position.z > r * 3.4 + 1 and q is Node3D and not q is OmniLight3D).map(func(q): q.visible = false)
			await p.shot("sa_props%d%d" % [r, half])
		for q in root.get_children(): q.visible = true
