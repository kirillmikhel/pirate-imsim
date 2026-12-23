class_name BakeKit extends RefCounted
## Tiny modelling kit used by the world bake. Flat shaded, coloured per vertex. Colour alpha = glow (0 none, 1 lamp-bright).
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var xf := Transform3D.IDENTITY             ## applied to everything added

var pivot := Vector3.INF                   ## when set, faces are turned to look away from this point

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
	if pivot != Vector3.INF and (d - a).cross(b - a).dot((a + b + d) / 3.0 - pivot) < 0.0:
		var t := b
		b = d; d = t
	a = xf * a; b = xf * b; d = xf * d
	var nn := (d - a).cross(b - a)
	if nn.length_squared() < 1e-9:
		return
	nn = nn.normalized()
	for p in [a, b, d]:
		v.append(p); n.append(nn); c.append(col)

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:   ## clockwise seen from outside
	tri(a, b, d, col); tri(a, d, e, col)

func no_glow(col: Color) -> Color:
	return Color(col.r, col.g, col.b, 0.0)

## Box with its bottom centre at `at`.
func box(at: Vector3, size: Vector3, col: Color, yaw := 0.0, taper := 1.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y in [0.0, size.y]:
		var k := 1.0 if y == 0.0 else taper
		for q in [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]:
			p.append(at + b * Vector3(q.x * k, y, q.y * k))
	pivot = at + Vector3(0, size.y * 0.5, 0)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[j], p[i], p[i + 4], p[j + 4], col)
	quad(p[4], p[7], p[6], p[5], col)
	quad(p[0], p[1], p[2], p[3], col)
	pivot = Vector3.INF

## Pitched roof sitting on a wall box of size (w, d); ridge along local x.
func roof(at: Vector3, w: float, d: float, h: float, col: Color, yaw := 0.0, over := 0.5) -> void:
	var b := Basis(Vector3.UP, yaw)
	var x := w * 0.5 + over
	var z := d * 0.5 + over
	var lo := -over * h / (d * 0.5)
	var f := func(q: Vector3) -> Vector3: return at + b * q
	var a1: Vector3 = f.call(Vector3(-x, lo, z)); var a2: Vector3 = f.call(Vector3(x, lo, z))
	var b1: Vector3 = f.call(Vector3(-x, lo, -z)); var b2: Vector3 = f.call(Vector3(x, lo, -z))
	var r1: Vector3 = f.call(Vector3(-x, h, 0)); var r2: Vector3 = f.call(Vector3(x, h, 0))
	pivot = at
	quad(a1, r1, r2, a2, col); quad(b2, r2, r1, b1, col)
	var t := Vector3(0, 0.22, 0)
	pivot = at + Vector3(0, 50, 0)
	quad(a1 - t, a2 - t, r2 - t, r1 - t, col.darkened(0.3)); quad(b2 - t, b1 - t, r1 - t, r2 - t, col.darkened(0.3))
	pivot = at
	quad(a1 - t, a1, a2, a2 - t, col.darkened(0.2)); quad(b2 - t, b2, b1, b1 - t, col.darkened(0.2))
	var w1: Vector3 = f.call(Vector3(-w * 0.5, 0, d * 0.5)); var w2: Vector3 = f.call(Vector3(-w * 0.5, 0, -d * 0.5)); var w3: Vector3 = f.call(Vector3(-w * 0.5, h, 0))
	var e1: Vector3 = f.call(Vector3(w * 0.5, 0, d * 0.5)); var e2: Vector3 = f.call(Vector3(w * 0.5, 0, -d * 0.5)); var e3: Vector3 = f.call(Vector3(w * 0.5, h, 0))
	tri(w2, w3, w1, col.lightened(0.25)); tri(e1, e3, e2, col.lightened(0.25))
	pivot = Vector3.INF

## Tapered tube between two points.
func tube(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 6, caps := true) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var w := d.cross(u)
	pivot = (a + b) * 0.5
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var o0 := u * cos(t0) + w * sin(t0)
		var o1 := u * cos(t1) + w * sin(t1)
		quad(a + o0 * ra, b + o0 * rb, b + o1 * rb, a + o1 * ra, col)
		if caps:
			tri(b, b + o1 * rb, b + o0 * rb, col); tri(a, a + o0 * ra, a + o1 * ra, col)
	pivot = Vector3.INF

## Rough rock from a deformed icosphere.
func rock(at: Vector3, size: Vector3, col: Color, sd: int, sub := 2, spike := 0.0) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = []
	for q in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		p.append(q.normalized())
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var fl := FastNoiseLite.new()
	fl.seed = sd; fl.frequency = 0.9; fl.fractal_octaves = 3
	var tris: Array = []
	for i in range(0, f.size(), 3):
		tris.append([p[f[i]], p[f[i + 1]], p[f[i + 2]]])
	for s in sub:
		var nx: Array = []
		for q in tris:
			var ab: Vector3 = (q[0] + q[1]).normalized(); var bc: Vector3 = (q[1] + q[2]).normalized(); var ca: Vector3 = (q[2] + q[0]).normalized()
			nx.append_array([[q[0], ab, ca], [q[1], bc, ab], [q[2], ca, bc], [ab, bc, ca]])
		tris = nx
	var bend := func(q: Vector3) -> Vector3:
		var r := 1.0 + fl.get_noise_3dv(q) * 0.9
		var o := q * r
		o.y += spike * pow(maxf(q.y, 0.0), 2.0) * (1.0 + fl.get_noise_2d(q.x * 3.0, q.z * 3.0))
		return at + o * size
	pivot = at
	for q in tris:
		tri(bend.call(q[0]), bend.call(q[2]), bend.call(q[1]), col.lerp(col.darkened(0.35), randf()))
	pivot = Vector3.INF

## Ship or boat hull, bow toward -Z, origin midships at the waterline. `ribs` > 0 leaves planks off ahead of that z.
func hull(length: float, beam: float, keel: float, deck: float, sheer: float, col: Color, stripe: Color, stations := 14, ribs := INF) -> void:
	var ring := func(t: float) -> Array:       # t 0 bow .. 1 stern, starboard side from keel to rail
		var z := (t - 0.5) * length
		var w := beam * 0.5 * (pow(sin(minf(t / 0.55, 1.0) * PI * 0.5), 0.7) if t < 0.55 else lerpf(1.0, 0.72, pow((t - 0.55) / 0.45, 2.0)))
		var up := deck + sheer * pow(absf(t - 0.45) * 2.0, 2.2)
		var kz := z + (length * 0.10 * (1.0 - t / 0.2) if t < 0.2 else 0.0)
		return [Vector3(0.0, -keel, kz), Vector3(w * 0.62, -keel * 0.62, z * 0.99), Vector3(w * 0.98, 0.1, z), Vector3(w, up * 0.55, z), Vector3(w * 0.97, up * 0.72, z), Vector3(w * 0.93, up, z)]
	for i in stations:
		var a: Array = ring.call(float(i) / stations)
		var b: Array = ring.call(float(i + 1) / stations)
		var skip: bool = a[3].z < ribs and ribs != INF
		for s in [1.0, -1.0]:
			for k in 5:
				if skip and k > 0:
					continue
				var m := Vector3(s, 1, 1)
				var cc := stripe if k == 3 else col
				var q := [a[k] * m, a[k + 1] * m, b[k + 1] * m, b[k] * m]
				if s < 0: q.reverse()
				quad(q[0], q[3], q[2], q[1], cc)
				quad(q[0], q[1], q[2], q[3], cc.darkened(0.35))
			if skip:
				for k in 5:
					tube(a[k] * Vector3(s, 1, 1), a[k + 1] * Vector3(s, 1, 1), 0.16, 0.13, col.darkened(0.2), 4, false)
		if not skip:                               # deck
			var y := -0.9 if deck > 2.0 else -0.35
			quad(a[5] * Vector3(-1, 1, 1) + Vector3(0, y, 0), b[5] * Vector3(-1, 1, 1) + Vector3(0, y, 0), b[5] + Vector3(0, y, 0), a[5] + Vector3(0, y, 0), col.lightened(0.15))
	var st: Array = ring.call(1.0)
	for k in 5:                                    # transom
		quad(st[k], st[k + 1], st[k + 1] * Vector3(-1, 1, 1), st[k] * Vector3(-1, 1, 1), col)
		quad(st[k] * Vector3(-1, 1, 1), st[k + 1] * Vector3(-1, 1, 1), st[k + 1], st[k], col.darkened(0.35))

func mesh(smooth := false) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	if smooth:
		st.set_smooth_group(0); st.generate_normals()
	st.index()
	return st.commit()
