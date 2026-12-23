class_name Cage extends Node3D
## The iron cage in the cell. You can see, talk and reach through the bars, but not walk through them.
var ship: Ship
var door: Door
var inner: AABB                      ## ship-local

static func make(s: Ship) -> Cage:
	var c := Cage.new()
	c.ship = s
	var a: Vector3 = s.layout.marks.cell_cage_min
	var b: Vector3 = s.layout.marks.cell_cage_max
	c.inner = AABB(a, b - a)
	s.add_child(c)
	c._build(a, b, s.layout.marks.cage_door)
	return c

func holds(who: Person) -> bool:
	return is_instance_valid(who) and who.ship == ship and inner.has_point(who.position + Vector3.UP * 0.2)

func _build(a: Vector3, b: Vector3, gate: Vector3) -> void:
	var h := b.y - a.y
	var gate_w := 1.1
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 8          # bars stop bodies, not eyes
	body.collision_mask = 0
	add_child(body)
	var runs := [[Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, gate.z - gate_w * 0.5)], [Vector3(a.x, a.y, gate.z + gate_w * 0.5), Vector3(a.x, a.y, b.z)],
		[Vector3(a.x, a.y, a.z), Vector3(b.x + 0.2, a.y, a.z)], [Vector3(a.x, a.y, b.z), Vector3(b.x + 0.2, a.y, b.z)]]
	var solids: Array = []
	var bars: Array[Transform3D] = []
	for r in runs:
		var p: Vector3 = r[0]
		var q: Vector3 = r[1]
		var mid := (p + q) * 0.5 + Vector3.UP * h * 0.5
		var size := Vector3(maxf(absf(q.x - p.x), 0.08), h, maxf(absf(q.z - p.z), 0.08))
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = size
		cs.shape = bx
		cs.position = mid
		body.add_child(cs)
		solids.append(AABB(mid - size * 0.5, size))
		var n := int(p.distance_to(q) / 0.17)
		for i in n + 1:
			bars.append(Transform3D(Basis(), p.lerp(q, float(i) / maxi(n, 1)) + Vector3.UP * h * 0.5))
		for y in [0.25, h - 0.25]:
			var rail := Kit.box(Vector3(size.x, 0.05, size.z), Color(0.17, 0.17, 0.18))
			rail.position = Vector3(mid.x, a.y + y, mid.z)
			add_child(rail)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bar := CylinderMesh.new()
	bar.top_radius = 0.018
	bar.bottom_radius = 0.018
	bar.height = h
	bar.radial_segments = 6
	bar.rings = 1
	mm.mesh = bar
	mm.instance_count = bars.size()
	for i in bars.size():
		mm.set_instance_transform(i, bars[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Kit.paint(Color(0.17, 0.17, 0.18))
	add_child(mi)
	# people must walk round the cage and through its gate
	ship.nav = NavGrid.new(ship.layout, solids)
	door = Door.new()
	door.kind = Door.Kind.CAGE
	door.iron = true
	door.locked = true
	door.guarded = true
	door.size = Vector3(gate_w, h, 0.08)
	door.on(ship, gate, PI * 0.5)
