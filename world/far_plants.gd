class_name FarPlants extends RefCounted
## Trees and rocks as they look from a few hundred metres: the same outline from a tenth of the triangles.
const RANGE := 330.0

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
	for r in 4:
		var t := r / 3.0
		var y := 1.45 + 5.9 * t
		var wide := lerpf(2.25, 0.75, pow(t, 0.85))
		var g := Color(0.08, 0.17, 0.11, 0).lerp(Color(0.13, 0.24, 0.13, 0), t)
		k.pivot = Vector3(0, y, 0)
		for i in 5:
			var p: Array[Vector3] = []
			for j in 2:
				var a := TAU * (i + j + r * 0.41) / 5.0
				var rr := wide * (0.8 + 0.4 * fposmod(sin((i + j) % 5 * 12.9 + r * 4.1) * 43.7, 1.0))
				p.append(Vector3(cos(a) * rr, y + 0.4 * sin((i + j) % 5 * 2.4), sin(a) * rr))
			k.tri(Vector3(0, y + 3.0, 0), p[0], p[1], g.darkened(0.15 * (i % 2)))
		k.pivot = Vector3.INF
