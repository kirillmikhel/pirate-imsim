class_name ShipFlooding extends RefCounted
## Water in rooms. Rooms trade water through open doors and hatches; holes and openings let the sea in.
## Heights are ship-local y. The sea's surface is a tilted plane in ship space, so heel decides which holes matter.

const HOLE_AREA := 0.1              ## m2 of effective hole per size 1
const G2 := 19.62

static func volume(s: Ship, room: String) -> float:
	var b: AABB = s.rooms_below()[room]
	return b.size.x * 0.82 * b.size.y * b.size.z

static func sea_depth_at(s: Ship, p: Vector3) -> float:
	var up := s.global_basis.inverse() * Vector3.UP
	return (Vector3(0, s.waterline(), 0) - p).dot(up)

static func room_for(s: Ship, p: Vector3) -> String:
	if p.y > s.weather_deck() + 0.05:
		return ""
	var best := ""
	var near := 1e9
	var rooms := s.rooms_below()
	for r in rooms:
		var b: AABB = rooms[r]
		var d := p.distance_to(p.clamp(b.position, b.end))
		if d < near:
			near = d
			best = r
	return best

static func step(s: Ship, delta: float) -> void:
	var rooms := s.rooms_below()
	if s.holes.is_empty() and s.flood.is_empty() and s.waterline() < s.lowest_opening():
		return
	var flow := {}                                      # room -> m3 this step
	for h in s.holes:
		if not h.has("room"):                              # added by hand, without breach()
			h.merge({"room": room_for(s, h.pos), "patch_left": 300.0})
		var d := sea_depth_at(s, h.pos)
		h.wet = d > 0.0 and h.room != ""
		if h.room == "":
			continue
		var leak := 1.0
		if h.patched:
			h.patch_left -= delta
			leak = 0.06 if h.patch_left > 0.0 else 0.4
		var inside: float = _water_y(s, rooms, h.room) - h.pos.y
		var head: float = d - maxf(0.0, inside)
		if head > 0.0:
			flow[h.room] = flow.get(h.room, 0.0) + HOLE_AREA * h.size * leak * sqrt(G2 * head) * delta
		h.flowing = head > 0.0
	for o in s.sea_openings():
		var d := sea_depth_at(s, o.pos)
		if d > 0.0 and s.portal_open.get(o.name, true):
			flow[o.room] = flow.get(o.room, 0.0) + o.width * d * 1.2 * delta
	for p in s.layout.portals:
		var pass_through := 1.0 if s.portal_open.get(p[3], true) else 0.015
		var a_in: bool = rooms.has(p[0])
		var b_in: bool = rooms.has(p[1])
		if a_in and b_in:
			var ya := _water_y(s, rooms, p[0])
			var yb := _water_y(s, rooms, p[1])
			var sill: float = p[2].y
			var over := maxf(ya, sill) - maxf(yb, sill)
			if absf(over) > 0.004:
				var q := signf(over) * sqrt(absf(over)) * 1.6 * pass_through * delta
				var src: String = p[0] if q > 0.0 else p[1]
				var dst: String = p[1] if q > 0.0 else p[0]
				var amount: float = minf(absf(q), 0.25 * absf(over) * minf(volume(s, src) / rooms[src].size.y, volume(s, dst) / rooms[dst].size.y))
				flow[src] = flow.get(src, 0.0) - amount
				flow[dst] = flow.get(dst, 0.0) + amount
		elif a_in or b_in:
			var d := sea_depth_at(s, p[2] - Vector3.UP * 0.2)
			if d > 0.0:
				var r: String = p[0] if a_in else p[1]
				flow[r] = flow.get(r, 0.0) + d * 3.0 * pass_through * delta
	var pump := s.hands_ok("pump") * float(s.spec.pump) * delta
	if pump > 0.0:
		var worst := ""
		for r in s.flood:
			if s.flood[r] > 0.0 and (worst == "" or rooms[r].position.y < rooms[worst].position.y - 0.1 or (is_equal_approx(rooms[r].position.y, rooms[worst].position.y) and s.flood[r] > s.flood[worst])):
				worst = r
		if worst != "":
			flow[worst] = flow.get(worst, 0.0) - pump
	for r in flow:
		s.flood[r] = clampf(s.flood.get(r, 0.0) + flow[r] / volume(s, r), 0.0, 1.0)
	for r in s.flood.keys():
		if s.flood[r] <= 0.0:
			s.flood.erase(r)

static func _water_y(s: Ship, rooms: Dictionary, room: String) -> float:
	var b: AABB = rooms[room]
	return b.position.y + b.size.y * s.flood.get(room, 0.0)

## Everything lying in the water gets wet; heads under water run out of air. Called about once a second.
static func soak(s: Ship, every: float) -> void:
	if s.flood.is_empty():
		s.air.clear()
		return
	var rooms := s.rooms_below()
	for n in s.get_tree().get_nodes_in_group("reactive"):
		if not (n is Node3D) or not s.is_ancestor_of(n):
			continue
		var p := s.to_local(n.global_position)
		var room := s.room_local(p)
		if not rooms.has(room) or not s.flood.has(room):
			continue
		var y := _water_y(s, rooms, room)
		if p.y < y - 0.05:
			n.receive_stim(Stim.WATER, 1.0, n.global_position, s)
		if n is Person and not n.dead:
			var mouth: float = p.y + (0.35 if n.unconscious > 0.0 or n.asleep else 1.5)
			if y > mouth:
				s.air[n] = s.air.get(n, 14.0) - every
				if s.air[n] <= 0.0:
					n.damage(9.0 * every, s)
			else:
				s.air.erase(n)
