extends RefCounted
## The three views everyone sees first, with what they cost to draw. Run with --shots, look at shots/look_*.jpg.
## Set TAG=before to keep two sets side by side, CENSUS=1 to list what the triangles are spent on, CENSUS=calls for the draw calls.
var p
func run(probe) -> void:
	p = probe
	p.get_viewport().scaling_3d_scale = 1.0
	await p.wait(1.0)
	var c := Game.captain
	var s := Game.player_ship
	await _look("start")
	c.place(s.mark("helm") + Vector3.UP * 0.1, -s.global_basis.z)
	await p.wait(1.0)
	await _look("helm")
	var q: Ship = Game.world.ships.prison
	p.camera(s.to_global(Vector3(14, 6, 26)), s.to_global(Vector3(0, 3, 0)))
	await p.wait(0.3)
	await _look("outside")
	p.camera_off()
	c.go_aboard(q)
	await p.wait(0.15)
	c.place(q.to_global(Vector3(-0.4, -1.7, 3.6)), q.global_basis.x)
	await p.wait(1.2)
	await _look("cell")
	c.place(q.to_global(Vector3(1.4, 1.05, 3.0)), -q.global_basis.z)
	await p.wait(1.2)
	await _look("gunroom")
	c.place(q.to_global(Vector3(3.0, 3.8, 3.0)), -q.global_basis.z)
	await p.wait(1.2)
	await _look("prison_deck")
	p.camera(s.to_global(Vector3(1, 5, -8)), q.to_global(Vector3(0, 5, 0)), 7.0)
	await p.wait(0.5)
	await _look("spyglass")
	p.camera(World.ASHORE.quay + Vector3(6, 3, 12), World.ASHORE.tavern_door + Vector3(0, 2, 0))
	await p.wait(0.5)
	await _look("quay")

func _look(n: String) -> void:
	await p.shot("look_" + OS.get_environment("TAG") + n)
	var v: RID = p.get_viewport().get_viewport_rid()
	var out := n + ":"
	for t in [[RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, "seen"], [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, "shadow"]]:
		out += "  %s %d calls %d k tris" % [t[1], RenderingServer.viewport_get_render_info(v, t[0], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(v, t[0], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000]
	print(out)
	if OS.has_environment("CENSUS"):
		_census()

## Everything inside the view cone, whether or not a wall hides it.
func _census() -> void:
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	var planes := cam.get_frustum()
	var sums := {}
	for m in Game.world.find_children("*", "GeometryInstance3D", true, false):
		if not m.is_visible_in_tree() or m.layers == 0:
			continue
		var tris := 0
		var surf := 1
		var mesh: Mesh = m.mesh if m is MeshInstance3D else (m.multimesh.mesh if m is MultiMeshInstance3D and m.multimesh else null)
		if mesh:
			surf = mesh.get_surface_count()
			for i in surf:
				var ix: int = mesh.surface_get_array_index_len(i) if mesh is ArrayMesh else 0
				tris += (ix if ix > 0 else (mesh.surface_get_array_len(i) if mesh is ArrayMesh else 36)) / 3
			if m is MultiMeshInstance3D:
				tris *= m.multimesh.instance_count
		var dist: float = cam.global_position.distance_to(m.global_transform * m.get_aabb().get_center())
		if m.visibility_range_end > 0 and dist > m.visibility_range_end or m.visibility_range_begin > dist:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		var seen := true
		for pl in planes:
			if pl.distance_to(box.get_support(-pl.normal)) > 0:
				seen = false
		var key := "%-40s %s" % [_path(m), "" if seen else "(outside)"]
		var g: Array = sums.get_or_add(key, [0, 0, 0])
		g[0] += tris; g[1] += surf; g[2] += 1 if m.cast_shadow else 0
	var keys := sums.keys()
	var by := 1 if OS.get_environment("CENSUS") == "calls" else 0
	keys.sort_custom(func(a, b): return sums[a][by] > sums[b][by])
	for k in keys.slice(0, 45):
		print("   %7d tris %4d surf %4d shadow  %s" % [sums[k][0], sums[k][1], sums[k][2], k])

func _path(m: Node) -> String:
	var parts := []
	var n := m
	while n and n != Game.world:
		var nm := String(n.name)
		parts.push_front("#" + (n.get_script().get_global_name() if n.get_script() else n.get_class()) if nm.begins_with("@") else nm)
		n = n.get_parent()
	return "/".join(parts.slice(0, 4 if OS.get_environment("CENSUS") != "calls" else 3))
