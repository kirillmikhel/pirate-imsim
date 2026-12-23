class_name NavGrid extends RefCounted
## Walking graph for one vessel in SHIP-LOCAL space, so it never needs updating while the ship moves.
const CELL := 0.4
var astar := AStar3D.new()
var _ids := {}                 ## Vector3i(ix, floor_index, iz) -> id
var _layout: ShipLayout
var _stairs: Array = []        ## [bottom id, top id, half width]
var _door_cells := {}          ## portal name -> [ids]

func _init(l: ShipLayout, extra_solids: Array = []) -> void:
	_layout = l
	var next := 0
	var solids: Array = l.solids + extra_solids
	for fi in l.floors.size():
		var f: Dictionary = l.floors[fi]
		for iz in range(int(floor(f.z0 / CELL)), int(ceil(f.z1 / CELL)) + 1):
			for ix in range(int(-l.half_beam_max / CELL) - 1, int(l.half_beam_max / CELL) + 2):
				var p := Vector3(ix * CELL, f.y, iz * CELL)
				if _free(p, f, solids):
					astar.add_point(next, p)
					_ids[Vector3i(ix, fi, iz)] = next
					next += 1
	for k: Vector3i in _ids:
		for d in [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 0, -1)]:
			if not _ids.has(k + d):
				continue
			if d.x != 0 and d.z != 0 and not (_ids.has(k + Vector3i(d.x, 0, 0)) and _ids.has(k + Vector3i(0, 0, d.z))):
				continue
			astar.connect_points(_ids[k], _ids[k + d])
	for s in l.stairs:
		var out: Vector3 = (s.top - s.bottom)
		out.y = 0
		out = out.normalized()
		var a := next; var b := next + 1
		next += 2
		astar.add_point(a, s.bottom - out * 0.1)
		astar.add_point(b, s.top + out * 0.15)
		astar.connect_points(a, b)
		_stairs.append([a, b, s.width * 0.5 + 0.1])
		_link(a, s.bottom - out * 0.5)
		_link(b, s.top + out * 0.6)

func _link(id: int, near: Vector3) -> void:
	var p := astar.get_point_position(id)
	var found := []
	for k in _ids:
		var q := astar.get_point_position(_ids[k])
		if absf(q.y - p.y) < 0.3 and q.distance_to(near) < 0.75:
			found.append(_ids[k])
	for f in found:
		astar.connect_points(id, f)

func _free(p: Vector3, f: Dictionary, solids: Array) -> bool:
	if p.z < f.z0 + 0.3 or p.z > f.z1 - 0.3:
		return false
	if absf(p.x) > _layout.half_beam(p.z) - 0.42 or absf(p.x) > minf(_layout.half_beam(p.z - 0.4), _layout.half_beam(p.z + 0.4)) - 0.3:
		return false
	for h: Rect2 in f.holes:
		if h.grow(0.22).has_point(Vector2(p.x, p.z)):
			return false
	for s: AABB in solids:
		if s.position.y < f.y + 1.6 and s.end.y > f.y + 0.2 and s.grow(0.25).has_point(Vector3(p.x, clampf(f.y + 0.5, s.position.y, s.end.y), p.z)):
			return false
	for st in _layout.stairs:          # no walking underneath or through a staircase
		if absf(st.bottom.y - f.y) < 0.1:
			var r := Rect2(minf(st.bottom.x, st.top.x) - st.width * 0.5, minf(st.bottom.z, st.top.z), st.width, absf(st.top.z - st.bottom.z))
			if r.grow_individual(0.25, 0.1, 0.25, 0.1).has_point(Vector2(p.x, p.z)):
				return false
	for w in _layout.walls:
		if f.y > w.y0 - 0.3 and f.y < w.y1 - 0.5 and absf(p.z - w.z) < 0.32:
			var through := false
			for d in w.doors:
				if absf(p.x - d[0]) < d[1] * 0.5 - 0.22:
					through = true
			if not through:
				return false
	return true

## Path in ship-local space. Empty if unreachable.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	for st in _stairs:                 # half way up a stair the only ways on are its two ends
		var low := astar.get_point_position(st[0])
		var high := astar.get_point_position(st[1])
		var on := Geometry3D.get_closest_point_to_segment(from, low, high)
		if absf(on.y - from.y) < 0.5 and Vector2(on.x - from.x, on.z - from.z).length() < st[2] and from.y > low.y + 0.35 and from.y < high.y - 0.35:
			var goal := nearest(to)
			var down := astar.get_point_path(st[0], goal, true)
			var up := astar.get_point_path(st[1], goal, true)
			return down if _length(from, down) < _length(from, up) else up
	var a := nearest(from)
	var b := nearest(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	return astar.get_point_path(a, b, true)

static func _length(from: Vector3, way: PackedVector3Array) -> float:
	if way.is_empty():
		return INF
	var sum := from.distance_to(way[0])
	for i in way.size() - 1:
		sum += way[i].distance_to(way[i + 1])
	return sum

## Nearest walkable point on the same deck.
func nearest(p: Vector3) -> int:
	return astar.get_closest_point(p + Vector3(0, 0.2, 0)) if astar.get_point_count() else -1

func nearest_pos(p: Vector3) -> Vector3:
	var i := nearest(p)
	return astar.get_point_position(i) if i >= 0 else p
