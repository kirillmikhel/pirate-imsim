class_name Lods extends RefCounted
## Coarser versions of a baked mesh, which the renderer swaps in by itself when the thing is small on the screen.
## Editor builds only (exported games cannot make them), so this belongs in the bake tools.
static func add(m: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		im.add_surface(m.surface_get_primitive_type(i), m.surface_get_arrays(i), [], {}, m.surface_get_material(i), m.surface_get_name(i), m.surface_get_format(i) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	im.generate_lods(25.0, 60.0, [])
	for i in im.get_surface_count():
		var s := "%d" % (im.get_surface_arrays(i)[Mesh.ARRAY_INDEX].size() / 3)
		for j in im.get_surface_lod_count(i):
			s += " > %d (%.2f m)" % [im.get_surface_lod_indices(i, j).size() / 3, im.get_surface_lod_size(i, j)]
		print("    ", s)
	return im.get_mesh()
