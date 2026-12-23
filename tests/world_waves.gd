extends RefCounted
## CPU and GPU waves: striped poles stand in the sea with a red ring drawn exactly at Sea.height(). In the
## picture the ring must sit on the water line. Checked by eye and by counting ring pixels hidden or floating.
func run(p) -> void:
	var w := World.it
	Ship.all.map(func(s): s.anchor_down = true)
	w.weather.auto = false
	Sea.roughness = 1.45; w.weather.next_speed = 14.0; Sea.wind_speed = 14.0
	for spot in [["deep", Vector3(150, 0, -300)], ["reef", Vector3(333, 0, -200)], ["shore", Vector3(-690, 0, -334)]]:
		var o: Vector3 = spot[1]
		var disks: Array = []
		for i in 7:
			var m := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.35; c.bottom_radius = 0.35; c.height = 0.02
			m.mesh = c
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.albedo_color = Color.RED
			m.material_override = sm
			m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			p.add_child(m)
			disks.append(m)
		p.camera(o + Vector3(0, 9.0, 9.0), o)
		var seen := {}
		for lift in [0.06, -0.06]:              # just above: fully visible. just below: tinted by the water over it
			for f in 6:
				await p.get_tree().process_frame
			var t := Ocean.draw_time()
			for i in 7:
				var q := o + Vector3((i - 3) * 2.2, 0, sin(i * 2.0) * 2.0)
				q.y = _height_at(q.x, q.z, t) + lift
				disks[i].global_position = q
			w.set_process(false); w.ocean.update(p._cam.global_position, PackedVector3Array(), 0.0)
			p.get_tree().paused = true
			await RenderingServer.frame_post_draw
			await p.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = p.get_viewport().get_texture().get_image()
			img.save_jpg(ProjectSettings.globalize_path("res://shots/w_wave_%s_%s.jpg" % [spot[0], "over" if lift > 0 else "under"]))
			var n := 0
			for i in 7:
				var s: Vector2 = p._cam.unproject_position(disks[i].global_position) * Vector2(img.get_size()) / p.get_viewport().get_visible_rect().size
				var px := img.get_pixelv(Vector2i(s))
				if px.r > 0.95 and px.g < 0.1:
					n += 1
			seen[lift] = n
			p.get_tree().paused = false
			w.set_process(true)
		p.check(seen[0.06] == 7 and seen[-0.06] == 0, "%s: marker 6 cm above the CPU surface shows %d/7, 6 cm below shows %d/7" % [spot[0], seen[0.06], seen[-0.06]])
		disks.map(func(m): m.free())
func _height_at(x: float, z: float, t: float) -> float:
	var keep := Sea.time
	Sea.time = t
	var h := Sea.height(x, z)
	Sea.time = keep
	return h
