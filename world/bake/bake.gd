extends SceneTree
## Step 2 of the world bake. godot --script world/bake/bake.gd -- <dir with heights.py output>
var dir := ""
var meta: Dictionary
var H: PackedFloat32Array
var W: PackedByteArray
var isle: PackedByteArray
var nx: int
var nz: int

func bytes(n: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(dir + "/" + n)

func ground(x: float, z: float) -> float:
	var fx := clampf((x - meta.x0) / meta.cell, 0, nx - 1.01)
	var fz := clampf((z - meta.z0) / meta.cell, 0, nz - 1.01)
	var i := int(fx); var j := int(fz)
	fx -= i; fz -= j
	var k := j * nx + i
	return lerpf(lerpf(H[k], H[k + 1], fx), lerpf(H[k + nx], H[k + nx + 1], fx), fz)

func _init() -> void:
	dir = OS.get_cmdline_user_args()[0]
	seed(5)
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "/meta.json"))
	nx = int(meta.nx); nz = int(meta.nz)
	H = bytes("height.f32").to_float32_array(); W = bytes("weights.u8"); isle = bytes("isle.u8")
	var d := WorldData.new()
	var img := Image.create_from_data(nx, nz, false, Image.FORMAT_RF, H.to_byte_array())
	img.convert(Image.FORMAT_RH)
	d.height_image = img
	# read back the rounded values so meshes, physics and shader agree
	var back := img.duplicate() as Image
	back.convert(Image.FORMAT_RF)
	H = back.get_data().to_float32_array()
	d.origin = Vector2(meta.x0, meta.z0); d.cell = meta.cell
	for q in [["noise", "noise.u8"], ["ripple", "ripple.u8"]]:
		var t := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, bytes(q[1]))
		t.generate_mipmaps()
		d.set(q[0], t)
	var names := ["", "navy_base", "main_port", "free_port", "coves", "wreck_island", "lookout_rock"]
	var tint := [0, Color(0.36, 0.35, 0.34), Color(0.42, 0.37, 0.32), Color(0.40, 0.34, 0.29), Color(0.17, 0.17, 0.19), Color(0.44, 0.39, 0.32), Color(0.24, 0.23, 0.24)]
	for i in range(1, 7):
		d.islands.append(island(i, names[i], tint[i]))
	d.islands.append(island(7, "reef", Color(0.13, 0.13, 0.14)))
	var bp := BakePlaces.new()
	bp.ground = ground
	for t in [["free_port", bp.free_port()], ["navy_base", bp.navy_base()], ["main_port", bp.main_port()], ["silver_ship", bp.silver_ship()], ["wreck", bp.wreck()], ["lookout", bp.lookout()]]:
		var m: ArrayMesh = t[1].mesh()
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(t[1].v)
		d.towns.append({"name": t[0], "mesh": m, "shape": sh})
		print(t[0], " tris ", t[1].v.size() / 3)
	d.lamps = bp.lamps
	d.glows = bp.glows
	plants(d)
	DirAccess.make_dir_recursive_absolute("res://world/baked")
	for q in d.islands + d.towns:
		q.mesh = Lods.add(q.mesh)
	print("save ", ResourceSaver.save(d, "res://world/baked/world_data.res", ResourceSaver.FLAG_COMPRESS))
	quit()

## Terrain mesh for one island (with LODs) from the shared height grid.
func island(id: int, n: String, rock: Color) -> Dictionary:
	var i0 := nx; var i1 := 0; var j0 := nz; var j1 := 0
	for j in nz:
		for i in nx:
			if isle[j * nx + i] == id and H[j * nx + i] > -9.0:
				i0 = mini(i0, i); i1 = maxi(i1, i); j0 = mini(j0, j); j1 = maxi(j1, j)
	i0 -= 2; j0 -= 2; i1 += 2; j1 += 2
	var idx := {}
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var c := PackedColorArray(); var tri := PackedInt32Array()
	var c2: float = meta.cell
	var vert := func(i: int, j: int) -> int:
		var k := j * nx + i
		if idx.has(k): return idx[k]
		idx[k] = v.size()
		v.append(Vector3(meta.x0 + i * c2, H[k], meta.z0 + j * c2))
		nn.append(Vector3(H[k - 1] - H[k + 1], 2 * c2, H[k - nx] - H[k + nx]).normalized())
		c.append(Color8(W[k * 4], W[k * 4 + 1], W[k * 4 + 2], W[k * 4 + 3]))
		return idx[k]
	for j in range(j0, j1):
		for i in range(i0, i1):
			var k := j * nx + i
			if maxf(maxf(H[k], H[k + 1]), maxf(H[k + nx], H[k + nx + 1])) < -8.5 or isle[k] != id and isle[k + nx + 1] != id:
				continue
			var a: int = vert.call(i, j); var b: int = vert.call(i + 1, j); var e: int = vert.call(i, j + 1); var f: int = vert.call(i + 1, j + 1)
			tri.append_array([a, b, f, a, f, e])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = tri
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60, 25, [])
	var size := maxi(i1 - i0, j1 - j0) + 1
	size += size % 2
	print(n, " tris ", tri.size() / 3, " lods ", im.get_surface_lod_count(0), " heightfield ", size)
	return {"name": n, "mesh": im.get_mesh(), "rock": rock, "size": size, "corner": Vector2i(i0, j0)}

func plants(d: WorldData) -> void:
	var kinds := [palm(), pine(), bush(), boulder(), tooth()]
	var groups := {}
	for t in meta.trees:
		var kind := 0 if int(t[5]) == 9 else int(t[5])
		var p := Vector3(t[0], t[1], t[2])
		if int(t[5]) == 9 and near_house(p, d):
			continue
		var s: float = t[3]
		var b := Basis(Vector3.UP, t[4])
		if kind == 3:
			b = Basis.from_euler(Vector3(t[4] * 2.0, t[4], t[4] * 3.0)).scaled(Vector3(s, s * 0.75, s))
			if s > 1.0: d.solids.append({"pos": p, "radius": s * 0.8, "height": 0.0})
		elif kind == 4:                                # tooth: y is the top, radius in scale
			d.teeth.append(p)
			b = b.scaled(Vector3(s * 0.75, (p.y + 4.0) / 3.0, s * 0.75))
			d.solids.append({"pos": p, "radius": s * 0.6, "height": p.y + 4.0})
			p.y = -4.0
		else:
			b = b.scaled(Vector3.ONE * s)
			if kind != 2 and p.x < -600.0 and p.z > 0.0:
				d.solids.append({"pos": p + Vector3(0, 1.5, 0), "radius": 0.28, "height": 3.0})
		var cell := Vector2i(floori(p.x / 260.0), floori(p.z / 260.0))
		var key := [kind, cell]
		if not groups.has(key): groups[key] = []
		groups[key].append(Transform3D(b, p))
	for key in groups:
		var g: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[key[0]]
		var c := Vector3.ZERO
		for t in g: c += t.origin / g.size()
		mm.instance_count = g.size()
		for i in g.size():
			mm.set_instance_transform(i, Transform3D(g[i].basis, g[i].origin - c))
		d.plants.append({"multimesh": mm, "kind": key[0], "center": c})
	print("plant groups ", groups.size())

func near_house(p: Vector3, d: WorldData) -> bool:
	for t in d.towns:
		if t.name in ["free_port", "main_port"]:
			var f: PackedVector3Array = t.shape.get_faces()
			for i in range(0, f.size(), 6):
				if absf(f[i].x - p.x) < 2.6 and absf(f[i].z - p.z) < 2.6:
					return true
	return false

func palm() -> ArrayMesh:
	var k := BakeKit.new()
	var bark := Color(0.38, 0.31, 0.23, 0)
	var prev := Vector3.ZERO
	for i in 7:
		var t := (i + 1) / 7.0
		var p := Vector3(1.5 * t * t, 7.4 * t, 0.25 * sin(t * 4.0))
		k.tube(prev, p, 0.24 - 0.10 * (t - 1.0 / 7.0), 0.21 - 0.10 * t, bark, 6, false)
		prev = p
	for i in 13:
		var a := TAU * i / 13.0 + 0.3 * sin(i * 7.0)
		var lift := 0.75 if i % 2 else 0.25
		var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a))
		var at := prev
		var green := Color(0.17, 0.33, 0.12, 0).lerp(Color(0.32, 0.36, 0.12, 0), fposmod(i * 0.37, 1.0) * 0.6)
		var wide := 0.12
		for s in 6:
			var t := (s + 1) / 6.0
			var nx2 := prev + out * (3.7 * t) + Vector3(0, lift * 2.4 * t - 3.6 * t * t * (0.75 if i % 2 else 1.0), 0)
			var w2 := 0.62 * sin(minf(t + 0.12, 1.0) * PI) + 0.04
			var droop := Vector3(0, -0.42 * w2 * 1.6, 0); var droop0 := Vector3(0, -0.42 * wide * 1.6, 0)
			for sg in [1.0, -1.0]:
				# ragged edge: each step narrows at its end, so fronds look cut into leaflets
				var o0: Vector3 = at + side * wide * sg * 1.5 + droop0 - out * 0.12
				var o1: Vector3 = nx2 + side * w2 * sg * 0.75 + droop
				k.quad(at, nx2, o1, o0, green); k.quad(o0, o1, nx2, at, green.darkened(0.25))
			at = nx2; wide = w2
	for i in 4:
		k.rock(prev + Vector3(cos(i * 1.7) * 0.25, -0.25, sin(i * 1.7) * 0.25), Vector3.ONE * 0.16, bark, i, 0)
	return k.mesh()

func pine() -> ArrayMesh:
	var k := BakeKit.new()
	k.tube(Vector3.ZERO, Vector3(0, 8.8, 0), 0.26, 0.05, Color(0.22, 0.16, 0.12, 0), 5, false)
	for r in 7:
		var t := r / 6.0
		var y := 1.7 + 6.4 * t; var R := lerpf(2.3, 0.5, pow(t, 0.85)); var hh := lerpf(1.9, 1.5, t)
		var g := Color(0.08, 0.17, 0.11, 0).lerp(Color(0.13, 0.24, 0.13, 0), t)
		var cnt := 9
		for i in cnt:
			var a0 := TAU * (i + r * 0.41) / cnt; var a1 := TAU * (i + 1 + r * 0.41) / cnt; var am := (a0 + a1) * 0.5
			var rr := R * (0.85 + 0.3 * fposmod(sin(i * 12.9 + r * 4.1) * 43.7, 1.0))
			var tip := Vector3(cos(am) * rr, y - 0.35, sin(am) * rr)
			var p0 := Vector3(cos(a0) * rr * 0.62, y + 0.12, sin(a0) * rr * 0.62); var p1 := Vector3(cos(a1) * rr * 0.62, y + 0.12, sin(a1) * rr * 0.62)
			var top := Vector3(0, y + hh, 0)
			k.pivot = Vector3(0, y, 0)
			k.tri(top, p0, tip, g); k.tri(top, tip, p1, g.darkened(0.15)); k.tri(tip, p0, Vector3(0, y + 0.3, 0), g.darkened(0.4)); k.tri(tip, Vector3(0, y + 0.3, 0), p1, g.darkened(0.4))
			k.pivot = Vector3.INF
	return k.mesh()

func bush() -> ArrayMesh:
	var k := BakeKit.new()
	for q in [Vector4(0, 0.35, 0, 1.0), Vector4(0.8, 0.25, 0.3, 0.7), Vector4(-0.6, 0.25, -0.55, 0.75)]:
		k.rock(Vector3(q.x, q.y, q.z), Vector3(1, 0.75, 1) * q.w, Color(0.13, 0.23, 0.11, 0), int(q.x * 10) + 3, 1)
	return k.mesh()

func boulder() -> ArrayMesh:
	var k := BakeKit.new()
	k.rock(Vector3.ZERO, Vector3.ONE, Color(0.30, 0.29, 0.29, 0), 4, 2)
	return k.mesh()

func tooth() -> ArrayMesh:
	var k := BakeKit.new()
	k.rock(Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), Color(0.09, 0.09, 0.10, 0), 9, 2, 0.85)
	return k.mesh()
