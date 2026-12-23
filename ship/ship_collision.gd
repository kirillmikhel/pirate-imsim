class_name ShipCollision extends RefCounted
## Builds box collision from a ShipLayout. Everything is a box, so it is cheap and exact.

static func build(body: CollisionObject3D, l: ShipLayout) -> void:
	for f in l.floors:
		_floor(body, l, f)
	for w in l.walls:
		_wall(body, l, w)
	_sides(body, l)
	_transom(body, l)
	for s in l.solids:
		_box(body, Transform3D(Basis(), s.get_center()), s.size)
	for s in l.stairs:
		var a: Vector3 = s.bottom
		var b: Vector3 = s.top
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		_box(body, Transform3D(Basis(side, up, -dir), (a + b) * 0.5 - up * 0.08), Vector3(s.width, 0.16, a.distance_to(b)))

static func _box(body: CollisionObject3D, t: Transform3D, size: Vector3) -> void:
	if size.x < 0.02 or size.y < 0.02 or size.z < 0.02:
		return
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.transform = t
	body.add_child(c)

## Cut positions along z: taper steps plus any extra edges.
static func cuts(l: ShipLayout, z0: float, z1: float, extra: Array) -> Array:
	var h := l.length * 0.5
	var zs: Array = [z0, z1]
	var z := -h
	while z < h:
		if z < -h + l.bow_taper or z > h - l.stern_taper:
			zs.append(z)
		z += 1.0
	zs.append(-h + l.bow_taper)
	zs.append(h - l.stern_taper)
	zs.append_array(extra)
	zs = zs.filter(func(v): return v >= z0 - 0.001 and v <= z1 + 0.001)
	zs.sort()
	var out: Array = []
	for v in zs:
		if out.is_empty() or v - out[-1] > 0.03:
			out.append(v)
	return out

static func _floor(body: CollisionObject3D, l: ShipLayout, f: Dictionary) -> void:
	var extra: Array = []
	for h: Rect2 in f.holes:
		extra.append_array([h.position.y, h.end.y])
	var zs := cuts(l, f.z0, f.z1, extra)
	for i in zs.size() - 1:
		var a: float = zs[i]
		var b: float = zs[i + 1]
		var mid := (a + b) * 0.5
		var hb := maxf(l.half_beam(a + 0.01), l.half_beam(b - 0.01))
		var spans := [Vector2(-hb, hb)]
		for h: Rect2 in f.holes:
			if mid > h.position.y and mid < h.end.y:
				var next: Array = []
				for s: Vector2 in spans:
					if h.end.x <= s.x or h.position.x >= s.y:
						next.append(s)
						continue
					if h.position.x > s.x: next.append(Vector2(s.x, h.position.x))
					if h.end.x < s.y: next.append(Vector2(h.end.x, s.y))
				spans = next
		for s: Vector2 in spans:
			_box(body, Transform3D(Basis(), Vector3((s.x + s.y) * 0.5, f.y - 0.075, mid)), Vector3(s.y - s.x, 0.15, b - a))

static func _wall(body: CollisionObject3D, l: ShipLayout, w: Dictionary) -> void:
	var hb := l.half_beam(w.z)
	var x := -hb
	var doors: Array = w.doors.duplicate()
	doors.sort_custom(func(p, q): return p[0] < q[0])
	for d in doors:
		var dx0: float = d[0] - d[1] * 0.5
		var dx1: float = d[0] + d[1] * 0.5
		_box(body, Transform3D(Basis(), Vector3((x + dx0) * 0.5, (w.y0 + w.y1) * 0.5, w.z)), Vector3(dx0 - x, w.y1 - w.y0, 0.14))
		var top: float = w.y0 + d[2]
		_box(body, Transform3D(Basis(), Vector3(d[0], (top + w.y1) * 0.5, w.z)), Vector3(d[1], w.y1 - top, 0.14))
		x = dx1
	_box(body, Transform3D(Basis(), Vector3((x + hb) * 0.5, (w.y0 + w.y1) * 0.5, w.z)), Vector3(hb - x, w.y1 - w.y0, 0.14))

## Height of the top of the bulwark at z.
static func rail_top(l: ShipLayout, z: float) -> float:
	var top := l.wall_top
	for f in l.floors:
		if z >= f.z0 and z <= f.z1:
			top = maxf(top, f.y + 0.95)
	return top

static func _sides(body: CollisionObject3D, l: ShipLayout) -> void:
	var h := l.length * 0.5
	for side in [-1.0, 1.0]:
		var ops: Array = l.hull_openings.filter(func(o): return o[0] == int(side) or o[0] == 2)
		var extra: Array = []
		for o in ops:
			if o[0] == 2:
				extra.append(-h + 1.2)
			else:
				extra.append_array([o[1] - o[4] * 0.5, o[1] + o[4] * 0.5])
		for f in l.floors:
			extra.append(clampf(f.z0, -h, h))
		var zs := cuts(l, -h, h, extra)
		for i in zs.size() - 1:
			var a := Vector3(side * l.half_beam(zs[i]), 0, zs[i])
			var b := Vector3(side * l.half_beam(zs[i + 1]), 0, zs[i + 1])
			var mid := (a + b) * 0.5
			var top := rail_top(l, mid.z)
			var ys := [Vector2(l.keel_y, top)]
			for o in ops:
				var hit: bool = mid.z < -h + 1.2 if o[0] == 2 else absf(mid.z - o[1]) < o[4] * 0.5
				if hit:
					ys = [Vector2(l.keel_y, o[2]), Vector2(o[3], top)]
			var along := (b - a).normalized()
			var basis := Basis(Vector3.UP.cross(along).normalized(), Vector3.UP, along)
			for y: Vector2 in ys:
				_box(body, Transform3D(basis, Vector3(mid.x, (y.x + y.y) * 0.5, mid.z)), Vector3(0.2, y.y - y.x, a.distance_to(b) + 0.05))

static func _transom(body: CollisionObject3D, l: ShipLayout) -> void:
	var z := l.length * 0.5
	var hb := l.half_beam(z)
	var top := rail_top(l, z - 0.1)
	var op: Array = []
	for o in l.hull_openings:
		if o[0] == 0:
			op = o
	if op.is_empty():
		_box(body, Transform3D(Basis(), Vector3(0, (l.keel_y + top) * 0.5, z)), Vector3(hb * 2, top - l.keel_y, 0.2))
		return
	var hw: float = op[4] * 0.5
	_box(body, Transform3D(Basis(), Vector3(0, (l.keel_y + op[2]) * 0.5, z)), Vector3(hb * 2, op[2] - l.keel_y, 0.2))
	_box(body, Transform3D(Basis(), Vector3(0, (op[3] + top) * 0.5, z)), Vector3(hb * 2, top - op[3], 0.2))
	for s in [-1.0, 1.0]:
		_box(body, Transform3D(Basis(), Vector3(s * (hw + hb) * 0.5, (op[2] + op[3]) * 0.5, z)), Vector3(hb - hw, op[3] - op[2], 0.2))
