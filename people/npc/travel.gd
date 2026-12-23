class_name Travel extends RefCounted
## Getting about: paths on a deck, climbing, swimming, stepping across to another ship, lying down.
const REPATH := 0.5
var n: Npc
var leader: Person
var swim_speed := 1.4
var climb_speed := 1.1
var _points: Array = []                    ## ship-local climb route
var _on: Ship
var _stuck := 0.0
var _last := Vector3.ZERO
var _follow_at := 0.0
var _land := false
var _bed := false
var _locked := false                       ## the path leads through a door that may not open

func _init(owner: Npc) -> void:
	n = owner

func path_to(local_pos: Vector3) -> bool:
	if n.ship == null:
		n._path = PackedVector3Array([local_pos])
		return true
	var here := n.ship.to_local(n.global_position)
	n._path = n.ship.nav.path(here, local_pos)
	# already on the way from the first point to the second (half way up a stair, say): do not go back for it
	while n._path.size() > 1:
		var on := Geometry3D.get_closest_point_to_segment(here, n._path[0], n._path[1])
		if on.distance_to(here) > 0.4 or on.is_equal_approx(n._path[0]) and _flat(n._path[0] - here).length() > 0.24:
			break
		n._path.remove_at(0)
	_stuck = 0.0
	_locked = _through_a_lock(here, local_pos)
	return not n._path.is_empty()

func _through_a_lock(from: Vector3, to: Vector3) -> bool:
	var nav := n.ship.nav
	for id in nav.astar.get_id_path(nav.nearest(from), nav.nearest(to), true):
		if nav.astar.get_point_weight_scale(id) > 10.0:
			return true
	return false

## Nobody is looking closely: slide along the path without asking the physics engine. The walking graph already
## keeps clear of walls. False if this person needs the real thing.
func glide(delta: float) -> bool:
	if _locked or n._path.is_empty() or _stuck > 0.2:
		return false
	var cam := n.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(n.global_position) < 400.0:
		return false
	n.position = n.position.move_toward(n._path[0], n.wish.length() * delta)
	n.velocity = n.wish
	n._footsteps(n.wish.length(), delta)
	return true

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func step(speed: float) -> void:
	if n._path.is_empty():
		return
	var s := n.ship
	var here := s.to_local(n.global_position) if s else n.global_position
	var d := _flat(n._path[0] - here)
	if d.length() < (0.35 if speed > 3.0 else 0.22):
		n._path.remove_at(0)
		if n._path.is_empty():
			return
		d = _flat(n._path[0] - here)
	var pace := speed * (1.0 - 0.45 * n.drunk) * (0.75 if n.health < 35.0 else 1.0)
	var dir := (s.global_basis * d if s else d).normalized()
	if n.drunk > 0.3:
		dir = dir.rotated(Vector3.UP, sin(Sea.time * 1.7 + n.get_index()) * 0.7 * n.drunk)
	if _stuck > 0.35:                          # snagged on a corner: slide round it
		dir = dir.rotated(Vector3.UP, 1.1 if fmod(_stuck, 0.8) < 0.55 else -1.1)
	n.wish = dir * pace + _sidestep()
	n.face(dir, 0.18)
	_stuck = _stuck + 1.0 / 60.0 if here.distance_to(_last) < pace * 0.004 else maxf(0.0, _stuck - 0.02)
	_last = here
	if _stuck > 1.2:                           # a locked door or a barrel: stop and think again
		_stuck = 0.0
		n._path.clear()
		n._repath = Sea.time + 0.8

## People do not walk through each other, but they do squeeze past.
func _sidestep() -> Vector3:
	if (Engine.get_physics_frames() + n.get_index()) % 4 != 0:
		return Vector3.ZERO
	var push := Vector3.ZERO
	for p in Senses.people():
		if p != n and p.ship == n.ship and not p.dead:
			var d := n.global_position - p.global_position
			if d.length_squared() < 0.36 and d.length_squared() > 0.0001:
				push += _flat(d).normalized() * 1.6
	return push

# --- beds ------------------------------------------------------------------------------
func lie_down(at: Vector3) -> void:
	n.asleep = true
	n.wish = Vector3.ZERO
	_bed = true
	n.climbing = true                          # held by the hammock, not by the deck
	n.position = at
	n.reset_physics_interpolation()

func get_up() -> void:
	if not _bed:
		return
	_bed = false
	n.climbing = false
	n.position = n.ship.nav.nearest_pos(n.position - Vector3(0, 1.0, 0)) + Vector3.UP * 0.05
	n.reset_physics_interpolation()

# --- climbing ----------------------------------------------------------------------------
## Points are local to `s`, in travel order.
func climb(s: Ship, points: Array) -> void:
	if n.ship != s:
		n.go_aboard(s)
	_on = s
	_points = points.duplicate()
	n._path.clear()
	n.climbing = true

func climb_tick(delta: float) -> void:
	if _points.is_empty():
		return                                 # a ClimbRoute is carrying us
	if not is_instance_valid(_on):
		n.climbing = false
		return
	var goal := _on.to_global(_points[0])
	n.global_position = n.global_position.move_toward(goal, climb_speed * delta * (3.0 if _land else 1.0) + _on.velocity_world().length() * delta)
	n.face(_on.global_basis * _flat(_points[-1] - _on.to_local(n.global_position)), 0.15)
	if n.global_position.distance_to(goal) < 0.12:
		_points.remove_at(0)
		if _points.is_empty():
			n.climbing = false
			n._vy = 0.0
			_land = false

func _rail_side(s: Ship, p: Vector3) -> float:
	return signf(p.x) if absf(p.x) > 0.2 else (1.0 if randf() < 0.5 else -1.0)

func jump_overboard() -> void:
	var s := n.ship
	if s == null:
		return
	var p := n.position
	var side := _rail_side(s, p)
	var hb := s.layout.half_beam(p.z)
	var top := ShipCollision.rail_top(s.layout, p.z) + 0.15
	climb(s, [Vector3(side * (hb - 0.2), top, p.z), Vector3(side * (hb + 1.1), top + 0.2, p.z)])
	_land = true

# --- swimming -----------------------------------------------------------------------------
func swim_home(delta: float) -> void:
	if n.quiet_for(12.0) and n.faction != "crew":
		n.speak("swim", "shout")
	var s := leader.ship if leader and leader.ship else (n.home if n.home else n.ship)
	if leader and leader.swimming and leader.can_act():
		_swim_toward(leader.global_position, 1.6)
		return
	if s and (s.gone or s.sinking):            # nobody climbs back aboard a wreck: make for any other hull in reach
		s = null
		for o in Ship.all:
			if is_instance_valid(o) and not o.gone and not o.sinking and o.global_position.distance_to(n.global_position) < 150.0 \
					and (s == null or o.global_position.distance_to(n.global_position) < s.global_position.distance_to(n.global_position)):
				s = o
	if s:
		board_from_water(s, delta)

func _swim_toward(at: Vector3, near: float) -> void:
	var d := _flat(at - n.global_position)
	if d.length() > near:
		n.wish = d.normalized() * swim_speed
		n.face(d, 0.1)

## Swim to the nearest ladder of a ship and climb it.
func board_from_water(s: Ship, _delta: float) -> void:
	var route: ClimbRoute = null
	for r: ClimbRoute in n.get_tree().get_nodes_in_group("climb_route"):
		if r.deck == s and not r.needs_hook and r.points[0].y < 0.8 and r.points[-1].y > 0.5 \
				and (route == null or _way(s, r.points[0]) < _way(s, route.points[0])):
			route = r
	if route:
		if _flat(s.to_local(n.global_position) - route.points[0]).length() < 1.2:
			route.interact(n)
		else:
			_swim_toward(s.to_global(_round_the_hull(s, route.points[0])), 0.2)
		return
	var best := Vector3.INF
	for m: String in s.layout.marks:
		if m.begins_with("ladder_") and not m.ends_with("_top"):
			var p: Vector3 = s.layout.marks[m]
			if best == Vector3.INF or s.to_global(p).distance_to(n.global_position) < s.to_global(best).distance_to(n.global_position):
				best = p
	var low := s.layout.wall_top < 1.0          # a boat: haul yourself over the side
	if low:
		best = Vector3(1.0 * _rail_side(s, s.to_local(n.global_position)), 0, 0.5)
	if best == Vector3.INF:
		return
	best.x += signf(best.x) * 0.45
	var here := s.to_local(n.global_position)
	var at := best if low else _round_the_hull(s, best)
	if _flat(here - best).length() < 1.3:
		var top := ShipCollision.rail_top(s.layout, best.z) + 0.1
		var deck := s.nav.nearest_pos(Vector3(best.x * 0.7, s.layout.floors[0].y, best.z))
		climb(s, [Vector3(best.x, top, best.z), Vector3(deck.x, maxf(deck.y, top - 0.9) + 0.1, deck.z), deck])
		return
	_swim_toward(s.to_global(at), 0.2)

func _way(s: Ship, p: Vector3) -> float:
	var here := s.to_local(n.global_position)
	return _flat(here - p).length() + (s.layout.length * 0.5 if signf(here.x) * signf(p.x) < 0.0 else 0.0)

## Next point to swim to so as to pass round a hull, never through it.
func _round_the_hull(s: Ship, goal: Vector3) -> Vector3:
	var here := s.to_local(n.global_position)
	var hb := s.layout.half_beam_max + 0.9
	var end := s.layout.length * 0.5 + 1.2
	if absf(goal.x) < 1.0 or absf(goal.z) > end - 0.5:         # at bow or stern: get past the end first
		if absf(here.z) < end - 0.8 and signf(goal.z) * here.z < end - 0.8:
			return Vector3(signf(here.x if here.x != 0.0 else 1.0) * hb, 0, signf(goal.z) * end)
		return goal
	if signf(here.x) != signf(goal.x):
		if absf(here.z) < end - 0.8:
			return Vector3(signf(here.x) * hb, 0, end if here.z > 0.0 else -end)
		return Vector3(goal.x, 0, end if here.z > 0.0 else -end)
	if absf(here.x) < hb - 0.2 and absf(here.z - goal.z) > 1.5 and absf(here.z) < end - 0.6:
		return Vector3(signf(goal.x) * (hb + 0.3), 0, here.z)
	return goal

# --- following somebody anywhere --------------------------------------------------------------
func follow_tick(_delta: float) -> void:
	if not is_instance_valid(leader) or leader.dead:
		leader = null
		return
	if leader.climbing:
		return
	var pace: float = n.get("follow_speed") if n.get("follow_speed") != null else Npc.RUN
	var d := n.global_position.distance_to(leader.global_position)
	if leader.ship == n.ship:
		if Sea.time > _follow_at:
			_follow_at = Sea.time + REPATH
			if d > 2.2 and (n._path.is_empty() or n._path[-1].distance_to(n.ship.to_local(leader.global_position) if n.ship else leader.global_position) > 0.8):
				path_to(n.ship.to_local(leader.global_position) if n.ship else leader.global_position)
			elif d < 1.6:
				n._path.clear()
		n.sneaking = leader.sneaking
		step(minf(pace, 1.2 if leader.sneaking else (pace if d > 4.0 else maxf(leader.flat_speed(), Npc.WALK))))
		return
	n.sneaking = false
	if leader.swimming and n.ship:
		_go_over(leader.global_position)
	elif leader.ship and n.ship:
		cross_to(leader.ship)
	elif leader.ship and n.ship == null:
		_follow_ashore(leader.global_position, pace)
	else:
		_follow_ashore(leader.global_position, pace)

func _follow_ashore(at: Vector3, pace: float) -> void:
	if n.ship and not leader.on_floor:          # in the air: wait and see where he lands
		return
	if n.ship:                                  # stepping off onto a quay
		var local := n.ship.to_local(at)
		if n.arrived() and Sea.time > _follow_at:
			_follow_at = Sea.time + REPATH
			var edge := n.ship.nav.nearest_pos(Vector3(clampf(local.x, -9, 9), n.ship.layout.floors[0].y, clampf(local.z, -9, 9)))
			if n.position.distance_to(edge) > 0.9:
				path_to(edge)
			elif edge.distance_to(local) < 7.0:
				climb(n.ship, [edge + Vector3.UP * 1.3, n.ship.to_local(at) + Vector3.UP * 0.4])
				_land = true
		step(pace)
		return
	var d := _flat(at - n.global_position)
	if leader.ship and d.length() < 6.0:
		var s := leader.ship
		var deck := s.nav.nearest_pos(s.to_local(n.global_position))
		climb(s, [s.to_local(n.global_position) + Vector3.UP * 1.6, deck + Vector3.UP * 0.9, deck])
		_land = true
	elif d.length() > 2.2:
		n.wish = d.normalized() * minf(pace, 3.4)
		n.face(d, 0.15)

func _go_over(at: Vector3) -> void:
	if not n.on_floor:                          # already on the way down
		return
	var local := n.ship.to_local(at)
	var out := _way_out(at) if n.ship.is_indoors(n.global_position) else null
	if out:
		var sill := n.ship.nav.nearest_pos(out.points[-1])
		if n.position.distance_to(sill) < 1.0:
			n._path.clear()
			out.interact(n)
			return
		if Sea.time > _follow_at and (n._path.is_empty() or n._path[-1].distance_to(sill) > 0.8):
			_follow_at = Sea.time + REPATH
			path_to(sill)
		step(Npc.BRISK)
		return
	if n.ship.is_indoors(n.global_position) or absf(n.position.x) < n.ship.layout.half_beam(n.position.z) - 1.1:
		if n.arrived() and Sea.time > _follow_at:
			_follow_at = Sea.time + REPATH
			path_to(n.ship.nav.nearest_pos(Vector3(signf(local.x) * 9.0, n.ship.layout.floors[0].y, clampf(local.z, -n.ship.layout.length * 0.4, n.ship.layout.length * 0.4))))
		step(Npc.BRISK)
	else:
		jump_overboard()

## The window, gunport or hole that leads out nearest to somebody in the water, if it is worth taking from here.
func _way_out(at: Vector3) -> ClimbRoute:
	var best: ClimbRoute = null
	var least := INF
	for r: ClimbRoute in n.get_tree().get_nodes_in_group("climb_route"):
		if r.deck != n.ship or r.points[0].y > 1.0 or not n.ship.is_indoors(n.ship.to_global(r.points[-1] + Vector3.UP * 0.3)):
			continue
		var cost := n.ship.to_global(r.points[0]).distance_to(at) + n.position.distance_to(r.points[-1])
		if cost < least:
			least = cost
			best = r
	return best

## Step or leap to a vessel lying alongside.
func cross_to(s: Ship) -> void:
	var gap := _gap(n.ship, s)
	if n.arrived() and Sea.time > _follow_at:
		_follow_at = Sea.time + REPATH
		var edge := n.ship.nav.nearest_pos(Vector3(gap.from.x, n.ship.layout.floors[0].y, gap.from.z))
		if n.position.distance_to(edge) > 1.0:
			path_to(edge)
		elif gap.width < 5.0:
			var deck := s.nav.nearest_pos(gap.to)
			var top := s.to_local(n.global_position) + Vector3.UP * 1.4
			climb(s, [top, Vector3(deck.x, maxf(deck.y + 1.1, minf(top.y, deck.y + 1.6)), deck.z), deck + Vector3.UP * 0.1])
			_land = true
	step(Npc.BRISK)

## Swing across, whatever the gap: whoever calls this has already laid the ships together.
func leap(s: Ship) -> void:
	var here := s.to_local(n.global_position)
	var deck := s.nav.nearest_pos(Vector3(signf(here.x) * s.layout.half_beam_max * 0.5, s.layout.floors[0].y, clampf(here.z, -s.layout.length * 0.3, s.layout.length * 0.3)))
	climb(s, [here + Vector3.UP * 1.6, Vector3(deck.x, deck.y + 1.4, deck.z), deck + Vector3.UP * 0.1])
	_land = true

func _gap(a: Ship, b: Ship) -> Dictionary:
	var to_b := b.nav.nearest_pos(b.to_local(n.global_position))
	var from := a.nav.nearest_pos(a.to_local(b.to_global(to_b)))
	to_b = b.nav.nearest_pos(b.to_local(a.to_global(from)))
	return {"from": from, "to": to_b, "width": _flat(a.to_global(from) - b.to_global(to_b)).length()}
