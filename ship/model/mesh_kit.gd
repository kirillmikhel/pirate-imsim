class_name MeshKit extends RefCounted
## Small modelling kit. Everything it makes shares one vertex format, so a whole deck can be one draw call:
## COLOR.rgb tint, COLOR.a contact shadow, UV grain/plank coordinates, UV2 (material class, sky visibility).
## The classes are read by assets/materials/ship.gdshader.
enum { PLANK, WOOD, IRON, BRASS, ROPE, CLOTH, PAINT, GRATE, GLOW, PLAIN, GILT }

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var xf := Transform3D()                    ## applied to everything added
var cls := WOOD                            ## material class for what follows
var tint := Color(0.5, 0.35, 0.2)

func use(c: int, t: Color) -> MeshKit:
	cls = c
	tint = t
	return self

func vert(p: Vector3, n: Vector3, u: float, v: float, shade := 1.0) -> int:
	pos.append(xf * p)
	nrm.append((xf.basis * n).normalized())
	col.append(Color(tint.r, tint.g, tint.b, shade))
	uv.append(Vector2(u, v))
	uv2.append(Vector2(cls, 1.0))
	return pos.size() - 1

## Triangle wound to face the average of its vertex normals.
func tri(a: int, b: int, c: int) -> void:
	var f := (pos[c] - pos[a]).cross(pos[b] - pos[a])
	if f.dot(nrm[a] + nrm[b] + nrm[c]) < 0.0:
		idx.append_array([a, c, b])
	else:
		idx.append_array([a, b, c])

func quad_i(a: int, b: int, c: int, d: int) -> void:
	tri(a, b, c)
	tri(a, c, d)

## Flat quad. UV: u along a->b in metres, v along a->d divided by plank width.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, plank := 1.0) -> void:
	var u := a.distance_to(b)
	var v := a.distance_to(d) / plank
	quad_i(vert(a, n, 0, 0), vert(b, n, u, 0), vert(c, n, u, v), vert(d, n, 0, v))

## Box with chamfered edges. Chamfers share vertices with the faces, so light rolls over the edge.
func box(t: Transform3D, size: Vector3, bevel := 0.02, plank := 1.0) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.7)
	var long := size.max_axis_index()
	var start := pos.size()
	# vertex id for corner (sx,sy,sz) on the face with axis k: start + corner*3 + k
	for c in 8:
		var s := Vector3(1 if c & 1 else -1, 1 if c & 2 else -1, 1 if c & 4 else -1)
		for k in 3:
			var p := Vector3.ZERO
			for a in 3:
				p[a] = s[a] * (h[a] if a == k else h[a] - b)
			var n := Vector3.ZERO
			n[k] = s[k]
			var ua := long if long != k else (k + 1) % 3
			var va := 3 - ua - k
			vert(t * p, t.basis * n, p[ua] + t.origin[ua] * 0.7, p[va] / plank + 0.5 * size[va] / plank)
	for k in 3:                                  # faces
		var a := (k + 1) % 3
		var d := (k + 2) % 3
		for s in 2:
			var base := (1 << k) * s
			quad_i(start + base * 3 + k, start + (base | 1 << a) * 3 + k, start + (base | 1 << a | 1 << d) * 3 + k, start + (base | 1 << d) * 3 + k)
	if b < 0.004:
		return
	for k in 3:                                  # edges running along axis k
		var a := (k + 1) % 3
		var d := (k + 2) % 3
		for sa in 2:
			for sd in 2:
				var c0 := (1 << a) * sa | (1 << d) * sd
				var c1 := c0 | 1 << k
				quad_i(start + c0 * 3 + a, start + c1 * 3 + a, start + c1 * 3 + d, start + c0 * 3 + d)
	for c in 8:
		tri(start + c * 3, start + c * 3 + 1, start + c * 3 + 2)

func block(center: Vector3, size: Vector3, bevel := 0.02, plank := 1.0) -> void:
	box(Transform3D(Basis(), center), size, bevel, plank)

## Box beam from a to b. `up` orients its height.
func beam(a: Vector3, b: Vector3, w: float, h: float, up := Vector3.UP, bevel := 0.02) -> void:
	var z := (b - a).normalized()
	var x := up.cross(z)
	x = Vector3.RIGHT if x.length() < 0.01 else x.normalized()
	box(Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(w, h, a.distance_to(b)), bevel)

static func frame(dir: Vector3) -> Basis:       ## basis with Y along dir
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

func cyl(a: Vector3, b: Vector3, r0: float, r1: float, sides := 8, caps := true) -> void:
	var l := a.distance_to(b)
	lathe(Transform3D(frame(b - a), a), [Vector2(r0, 0), Vector2(r1, l)], sides, caps)

## Surface of revolution around Y. profile = [Vector2(radius, y)...]. Repeat a point for a hard edge.
func lathe(t: Transform3D, profile: Array, sides := 12, caps := false) -> void:
	var rows: Array = []
	var n_at: Array = []
	for i in profile.size():
		var p: Vector2 = profile[i]
		var a: Vector2 = profile[i - 1] if i > 0 and profile[i - 1] != p else p
		var b: Vector2 = profile[i + 1] if i < profile.size() - 1 and profile[i + 1] != p else p
		var d := (b - a).normalized()
		n_at.append(Vector2(d.y, -d.x))
	var run := 0.0
	for i in profile.size():
		var p: Vector2 = profile[i]
		if i > 0:
			run += p.distance_to(profile[i - 1])
		var row: Array = []
		for s in sides + 1:
			var g := TAU * s / sides
			var o := Vector3(cos(g), 0, sin(g))
			var n: Vector2 = n_at[i]
			row.append(vert(t * (o * p.x + Vector3.UP * p.y), t.basis * (o * n.x + Vector3.UP * n.y), run, float(s) / sides * (TAU * 0.5 * maxf(p.x, 0.05) if cls != ROPE else 1.0)))
		rows.append(row)
	for i in rows.size() - 1:
		if profile[i] == profile[i + 1]:
			continue
		for s in sides:
			quad_i(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s])
	if caps:
		disc(t * Transform3D(Basis(), Vector3.UP * profile[-1].y), profile[-1].x, sides, 1.0)
		disc(t * Transform3D(Basis(), Vector3.UP * profile[0].y), profile[0].x, sides, -1.0)

func disc(t: Transform3D, r: float, sides: int, dir: float) -> void:
	if r < 0.004:
		return
	var n := t.basis.y * dir
	var c := vert(t.origin, n, 0, 0)
	var ring: Array = []
	for s in sides:
		var g := TAU * s / sides
		ring.append(vert(t * Vector3(cos(g) * r, 0, sin(g) * r), n, cos(g) * r, sin(g) * r))
	for s in sides:
		tri(c, ring[s], ring[(s + 1) % sides])

## Tube through points (rope, bent iron).
func tube(points: Array, r: float, sides := 5, closed := false) -> void:
	var rows: Array = []
	var run := 0.0
	var m := points.size()
	var x := Vector3.ZERO
	for i in m + (1 if closed else 0):
		var p: Vector3 = points[i % m]
		var prev: Vector3 = points[(i - 1 + m) % m] if closed or i > 0 else p
		var next: Vector3 = points[(i + 1) % m] if closed or i < m - 1 else p
		var y := (next - prev).normalized()
		x = frame(y).x if x == Vector3.ZERO else (x - y * x.dot(y)).normalized()   # carried along so it never twists
		var z := x.cross(y)
		if i > 0:
			run += p.distance_to(points[i - 1])
		var row: Array = []
		for s in sides + 1:
			var g := TAU * s / sides
			var n := x * cos(g) + z * sin(g)
			row.append(vert(p + n * r, n, run, float(s) / sides))
		rows.append(row)
	for i in rows.size() - 1:
		for s in sides:
			quad_i(rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s])

## Tapered limb: a smooth tube with its own radius at every point. Carving, horns, bodies.
func limb(points: Array, radii: Array, sides := 9) -> void:
	var cp := PackedVector3Array(points)
	var pts: Array = []
	var rs: Array = []
	var m := cp.size()
	for i in m - 1:
		for j in 4:
			var t := j / 4.0
			pts.append(cp[i].cubic_interpolate(cp[i + 1], cp[maxi(i - 1, 0)], cp[mini(i + 2, m - 1)], t))
			rs.append(lerpf(radii[i], radii[i + 1], t))
	pts.append(cp[m - 1])
	rs.append(radii[m - 1])
	var first := pos.size()
	tube(pts, 1.0, sides)
	for i in range(first, pos.size()):
		var row := (i - first) / (sides + 1)
		var c: Vector3 = xf * pts[row]
		pos[i] = c + (pos[i] - c) * rs[row]

func ring(t: Transform3D, radius: float, r: float, seg := 14, sides := 5) -> void:
	var pts: Array = []
	for i in seg:
		pts.append(t * Vector3(cos(TAU * i / seg) * radius, 0, sin(TAU * i / seg) * radius))
	tube(pts, r, sides, true)

## Rope hanging between two points.
func sag_rope(a: Vector3, b: Vector3, r: float, sag: float, seg := 8, sides := 4) -> void:
	var pts: Array = []
	for i in seg + 1:
		var t := float(i) / seg
		pts.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	tube(pts, r, sides)

## Flat coil of rope lying on the deck.
func coil(at: Vector3, r: float, thick: float, turns := 3, layers := 2) -> void:
	use(ROPE, Color(0.52, 0.42, 0.27))
	for y in layers:
		var pts: Array = []
		var n := turns * 11
		for i in n + 1:
			var g := TAU * i / 11.0 + y
			var rr := r - thick * 1.9 * turns * (float(i) / n) * (0.85 if y else 1.0)
			pts.append(at + Vector3(cos(g) * rr, thick * (1.0 + 1.7 * y), sin(g) * rr))
		tube(pts, thick, 5)

## Box section swept along a path that lies roughly level (rails, wales, mouldings).
func sweep(points: Array, w: float, h: float, bevel := 0.015) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := (b - a).normalized() * w * 0.12
		beam(a - d, b + d, w, h, Vector3.UP, bevel)

func is_empty() -> bool:
	return idx.is_empty()

func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	return a

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if not idx.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	return m
