class_name HookLine extends Node3D
## A grappling hook that has bitten into something, with its rope. The rope is an ordinary ClimbRoute.
const REACH := 14.0
var route: ClimbRoute
var edge := Vector3.ZERO                       ## where the hook sits, local to the deck
var _rope: MeshInstance3D
var _hanging: Array = []                       ## the straight-down rope, used once the thrower has let go

## Finds the rail or ledge nearest to where the thrower looks. Returns {} or {deck, edge, start, inside}.
static func aim(who: Captain) -> Dictionary:
	var from := who.sight_eye()
	var eye := who.cam.global_position
	var dir := who.cam.aim_dir()
	var best := {}
	var best_angle := 0.13
	for s in Ship.all:
		if not is_instance_valid(s) or s.global_position.distance_to(from) > s.layout.length * 0.5 + REACH + 2.0:
			continue
		var l := s.layout
		var me := s.to_local(who.global_position)
		var z := -l.length * 0.5 + 0.8
		while z < l.length * 0.5 - 0.4:
			for side in [-1.0, 1.0]:
				var e := Vector3(side * l.half_beam(z), ShipCollision.rail_top(l, z), z)
				var w := s.to_global(e)
				var a := dir.angle_to(w - eye)
				if a > best_angle or w.distance_to(from) > REACH:
					continue
				if who.ship == s and me.y > e.y - 1.6:          # own rail, same height: nothing to climb
					continue
				if absf(me.x) < l.half_beam(me.z) and who.ship != s:
					continue
				if signf(me.x) != side and who.ship != s:        # the far rail
					continue
				if not who.clear_line(from, w + (from - w).normalized() * 0.3 + Vector3.UP * 0.08):
					continue
				best_angle = a
				best = {"deck": s, "edge": e, "side": side}
			z += 0.5
	if best.is_empty():
		best = _aim_land(who, eye, dir, from)
	return best

static func _aim_land(who: Captain, eye: Vector3, dir: Vector3, from: Vector3) -> Dictionary:
	var hit := who.ray(eye, eye + dir * (REACH + 4.0), 1)
	if hit.is_empty() or hit.position.distance_to(from) > REACH:
		return {}
	var n := Vector3(hit.normal.x, 0, hit.normal.z)
	if n.length() < 0.5:
		return {}                                       # a floor, not a wall
	n = n.normalized()
	var top := who.ray(hit.position - n * 0.35 + Vector3.UP * 12.0, hit.position - n * 0.35, 1)
	if top.is_empty() or top.normal.y < 0.6 or top.position.distance_to(from) > REACH or top.position.y < who.global_position.y + 1.0:
		return {}
	return {"deck": who.get_tree().current_scene, "edge": top.position + n * 0.35, "normal": n}

static func fix(who: Captain, a: Dictionary) -> HookLine:
	var h := HookLine.new()
	var deck: Node3D = a.deck
	h.edge = a.edge
	deck.add_child(h)
	h.position = a.edge
	var me := deck.to_local(who.global_position)
	var points: Array
	if a.has("side"):
		var s: Ship = deck
		var out: float = a.side * (s.layout.half_beam(a.edge.z) + 0.34)
		var in_x: float = a.side * maxf(0.0, s.layout.half_beam(a.edge.z) - 1.0)
		var floor_y: float = ShipCollision.rail_top(s.layout, a.edge.z) - 0.95
		var land := Vector3(in_x, floor_y, a.edge.z)
		var low := Vector3(out, minf(-1.0, me.y), a.edge.z)
		h._hanging = [low, land]
		var far := Vector2(me.x - out, me.z - a.edge.z).length() > 1.6 and not who.swimming
		points = [Vector3(me.x, me.y, me.z), Vector3(out, a.edge.y - 0.5, a.edge.z), land] if far else [Vector3(out, me.y, a.edge.z), land]
	else:
		var n: Vector3 = a.normal
		h._hanging = [Vector3(a.edge.x, me.y, a.edge.z) + n * 0.3, a.edge + n * 0.3, a.edge - n * 0.7]
		points = h._hanging
	h.route = ClimbRoute.make(deck, points, "Climb the rope")
	h.route.finished.connect(func(_w, _e): h.hang())
	h._draw()
	Sim.make_noise(h.global_position, "thud", who, 0.7)
	return h

func _ready() -> void:
	add_to_group("visible_thing")
	add_child(Gear.prop("hook"))
	_rope = MeshInstance3D.new()
	_rope.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.42, 0.28)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rope.material_override = m

func hang() -> void:
	route.set_points(_hanging)
	_draw()

func _draw() -> void:
	if _rope.get_parent() == null:
		route.deck.add_child(_rope)
	var im := _rope.mesh as ImmediateMesh
	im.clear_surfaces()
	var pts := [edge]
	for i in range(route.points.size() - 1, -1, -1):
		var p := route.points[i]
		if absf(p.x) >= absf(edge.x) - 0.01 and p.y < edge.y:
			pts.append(p + Vector3.UP * (0.9 if i == 0 else 0.0))
	for i in pts.size() - 1:
		var along: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * 0.018
		var other := along.cross(side).normalized() * 0.018
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in 4:
			var o: Vector3 = [side, other, -side, -other][k]
			var q: Vector3 = [other, -side, -other, side][k]
			for v in [pts[i] + o, pts[i + 1] + o, pts[i] + q, pts[i + 1] + q]:
				im.surface_set_normal((o + q).normalized())
				im.surface_add_vertex(v)
		im.surface_end()

func oddity() -> Dictionary:
	return {"what": "a hook on the rail", "weight": 0.5}

func remove() -> void:
	for n in [_rope, route, self]:
		if is_instance_valid(n):
			n.queue_free()
