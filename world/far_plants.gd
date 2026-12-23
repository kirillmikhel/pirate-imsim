class_name FarPlants extends RefCounted
## Trees and rocks as they look from a few hundred metres: the same outline from a tenth of the triangles.
const RANGE := [330.0, 250.0, 330.0, 330.0, 330.0]      ## metres to the middle of a grove, per kind

## Kinds as in the bake: 0 palm, 1 pine, 2 bush, 3 boulder, 4 reef tooth.
static func mesh(kind: int) -> ArrayMesh:
	var k := BakeKit.new()
	match kind:
		0: _palm(k)
		1: _pine(k)
		2: k.rock(Vector3(0.05, 0.3, -0.05), Vector3(1.45, 0.8, 1.2), Color(0.13, 0.23, 0.11, 0), 3, 0)
		3: k.rock(Vector3.ZERO, Vector3.ONE, Color(0.30, 0.29, 0.29, 0), 4, 1)
		4: k.rock(Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), Color(0.09, 0.09, 0.10, 0), 9, 1, 0.85)
	return k.mesh()

static func _palm(k: BakeKit) -> void:
	k.tube(Vector3.ZERO, Vector3(0.45, 4.0, 0.0), 0.26, 0.2, Color(0.38, 0.31, 0.23, 0), 3, false)
	var top := Vector3(1.5, 7.4, -0.19)
	k.tube(Vector3(0.45, 4.0, 0.0), top, 0.2, 0.13, Color(0.38, 0.31, 0.23, 0), 3, false)
	for i in 9:
		var a := TAU * i / 9.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.62
		var high := 1.0 if i % 2 else 0.0
		var mid := top + out * 1.9 + Vector3(0, 0.1 + 0.25 * high, 0)
		var tip := top + out * 3.7 + Vector3(0, -2.6 + 0.6 * high, 0)
		var green := Color(0.17, 0.33, 0.12, 0).lerp(Color(0.32, 0.36, 0.12, 0), fposmod(i * 0.37, 1.0) * 0.6)
		k.tri(top, mid - side, mid + side, green)
		k.tri(mid + side, mid - side, tip, green.darkened(0.12))

static func _pine(k: BakeKit) -> void:
	k.tube(Vector3.ZERO, Vector3(0, 2.4, 0), 0.26, 0.2, Color(0.22, 0.16, 0.12, 0), 3, false)
	_skirts(k, 4, 5, 3.0)

## The pine seen close: every bough once. Its underside is the back of the same leaf, darkened by the shader.
static func near_pine() -> ArrayMesh:
	var k := BakeKit.new()
	k.tube(Vector3.ZERO, Vector3(0, 8.8, 0), 0.26, 0.05, Color(0.22, 0.16, 0.12, 0), 5, false)
	_skirts(k, 7, 9, 0.0)
	return k.mesh()

static func _skirts(k: BakeKit, rings: int, boughs: int, high: float) -> void:
	for r in rings:
		var t := r / (rings - 1.0)
		var y := 1.7 + 6.4 * t
		var wide := lerpf(2.3, 0.5, pow(t, 0.85))
		var hh := high if high > 0.0 else lerpf(1.9, 1.5, t)
		var g := Color(0.08, 0.17, 0.11, 0).lerp(Color(0.13, 0.24, 0.13, 0), t)
		var top := Vector3(0, y + hh, 0)
		k.pivot = Vector3(0, y, 0)
		for i in boughs:
			var a0 := TAU * (i + r * 0.41) / boughs
			var a1 := TAU * (i + 1 + r * 0.41) / boughs
			var am := (a0 + a1) * 0.5
			var rr := wide * (0.85 + 0.3 * fposmod(sin(i * 12.9 + r * 4.1) * 43.7, 1.0))
			var tip := Vector3(cos(am) * rr, y - 0.35, sin(am) * rr)
			var p0 := Vector3(cos(a0) * rr * 0.62, y + 0.12, sin(a0) * rr * 0.62)
			var p1 := Vector3(cos(a1) * rr * 0.62, y + 0.12, sin(a1) * rr * 0.62)
			k.tri(top, p0, tip, g)
			k.tri(top, tip, p1, g.darkened(0.15))
		k.pivot = Vector3.INF
