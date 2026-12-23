extends RefCounted
## Builds every ship once and bakes contact shadow (COLOR.a) and sky visibility (UV2.y) by casting rays.
const RAYS := 28
const NEAR := 1.3
const FAR := 14.0

func run(p) -> void:
	var root := Node3D.new()
	p.add_child(root)
	root.position = Vector3(0, 5000, 0)
	var only := OS.get_environment("SHIPS").split(",", false)
	for id in ["rowboat", "sloop", "prison", "frigate"]:
		if not only.is_empty() and not only.has(id):
			continue
		var l := Layouts.get_layout(id)
		var kits := ShipBuilder.new(l).build()
		var body := StaticBody3D.new()
		body.collision_layer = 1 << 20
		root.add_child(body)
		var faces := PackedVector3Array()
		for c: String in kits:
			if c in ["shadow", "sails", "boom", "gaff", "cable"] or c.begins_with("yards"):
				continue
			var k: MeshKit = kits[c]
			for i in k.idx:
				faces.append(k.pos[i])
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		await p.get_tree().physics_frame
		await p.get_tree().physics_frame
		var space := root.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.new()
		q.collision_mask = 1 << 20
		q.hit_back_faces = true
		var out := {}
		var verts := 0
		for c: String in kits:
			var k: MeshKit = kits[c]
			if c not in ["shadow", "sails", "boom", "gaff", "cable", "rig", "glass"] and not c.begins_with("yards"):
				_bake(k, space, q, root.position)
			out[c] = k.mesh() if c in ["shadow", "sails", "glass"] else Lods.add(k.mesh())
			verts += k.pos.size()
		var r := Resource.new()
		r.set_meta("fingerprint", ShipModel.fingerprint(l))
		r.set_meta("chunks", out)
		var err := ResourceSaver.save(r, ShipModel.BAKED % id, ResourceSaver.FLAG_COMPRESS)
		p.check(err == OK, "baked %s: %d vertices, %d triangles, %d chunks, %d KB" % [id, verts, faces.size() / 3, out.size(), FileAccess.get_file_as_bytes(ShipModel.BAKED % id).size() / 1024])
		body.queue_free()

func _bake(k: MeshKit, space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, off: Vector3) -> void:
	var dirs: Array[Vector3] = []                  # cosine weighted, golden spiral
	for i in RAYS:
		var r := sqrt((i + 0.5) / RAYS)
		var a := i * 2.399963
		dirs.append(Vector3(r * cos(a), r * sin(a), sqrt(1.0 - r * r)))
	var seen := {}
	for v in k.pos.size():
		var key := [k.pos[v].snapped(Vector3.ONE * 0.04), k.nrm[v].snapped(Vector3.ONE * 0.25)]
		if not seen.has(key):
			var n := k.nrm[v]
			var b := MeshKit.frame(n)
			q.from = off + k.pos[v] + n * 0.035
			var near := 0.0
			var sky := 0.0
			for d in dirs:
				q.to = q.from + (b.x * d.x + b.z * d.y + n * d.z) * FAR
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					near += 1.0
					sky += 1.0
				else:
					near += clampf(q.from.distance_to(hit.position) / NEAR, 0.0, 1.0)
			seen[key] = Vector2(near / RAYS, sky / RAYS)
		k.col[v].a = clampf(seen[key].x * 1.12, 0.0, 1.0)
		k.uv2[v].y = clampf(seen[key].y * 1.1 + 0.08, 0.0, 1.0)
