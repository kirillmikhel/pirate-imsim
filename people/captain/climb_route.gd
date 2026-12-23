class_name ClimbRoute extends Node3D
## Any way up or into something: ladder, anchor cable, gunport, rope. A line of ship-local points for the FEET.
## Works for every Person: the captain climbs it by hand (W/S), others are carried along it at climbing speed.

signal finished(who: Person, at_end: bool)

const SPEED := 1.35
var points := PackedVector3Array()
var prompt := "Climb"
var length := 0.0
var deck: Node3D                              ## the ship (or the world) the points belong to
var needs_hook := false                       ## out of reach without a hook, unless standing in a boat below
var riders := {}                              ## Person -> metres along the route
var _slack := {}                              ## Person -> offset from the line, taken up in the first moments
var _auto := {}                               ## Person -> direction, for those without their own climbing controls

## Points run from outside to inside. Points on the hull line are pushed clear of the planks, and the step over
## the rail or the sill of an opening is added, so callers can pass layout marks as they are.
static func make(ship: Node3D, pts: Array, text := "Climb", hook := false) -> ClimbRoute:
	var r := ClimbRoute.new()
	r.deck = ship
	r.prompt = text
	r.needs_hook = hook
	r.set_points(pts)
	ship.add_child(r)
	return r

func set_points(pts: Array) -> void:
	points = PackedVector3Array()
	for p in pts:
		points.append(_clear_of_hull(p))
	if deck is Ship:
		_step_over()
	length = 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("climb_route")

func _clear_of_hull(p: Vector3) -> Vector3:
	if deck is Ship:
		var l: ShipLayout = deck.layout
		var hb := l.half_beam(p.z)
		if absf(p.z) < l.length * 0.5 and p.y < ShipCollision.rail_top(l, p.z) - 0.1 and absf(p.x) > hb - 0.35 and absf(p.x) < hb + 0.34:
			p.x = signf(p.x) * (hb + 0.34)
	return p

## Where a leg crosses the ship's side, go over the rail, or over the sill if there is an opening there.
func _step_over() -> void:
	var l: ShipLayout = deck.layout
	var out := PackedVector3Array([points[0]])
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var a_out := absf(a.x) > l.half_beam(a.z) + 0.2 and absf(a.z) < l.length * 0.5
		if a_out and absf(b.x) < l.half_beam(b.z) - 0.2:
			var side := signf(a.x)
			var hb := l.half_beam(a.z)
			var y := ShipCollision.rail_top(l, a.z) + 0.05
			for o in l.hull_openings:
				if o[0] == int(side) and absf(o[1] - a.z) < o[4] * 0.5:
					y = o[2] + 0.05
			out.append(Vector3(side * (hb + 0.34), y, a.z))
			out.append(Vector3(side * (hb - 0.45), y, a.z))
		out.append(b)
	points = out

# --- the line ----------------------------------------------------------------
func at(t: float) -> Vector3:
	for i in points.size() - 1:
		var d := points[i].distance_to(points[i + 1])
		if t <= d or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(t / maxf(d, 0.001), 0.0, 1.0))
		t -= d
	return points[0]

func tangent(t: float) -> Vector3:
	for i in points.size() - 1:
		var d := points[i].distance_to(points[i + 1])
		if t <= d or i == points.size() - 2:
			return points[i].direction_to(points[i + 1])
		t -= d
	return Vector3.UP

func nearest_t(local: Vector3) -> float:
	var best := 0.0
	var best_d := INF
	var t := 0.0
	for i in points.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(local, points[i], points[i + 1])
		if q.distance_to(local) < best_d:
			best_d = q.distance_to(local)
			best = t + points[i].distance_to(q)
		t += points[i].distance_to(points[i + 1])
	return best

# --- climbing ----------------------------------------------------------------
func mount(who: Person) -> void:
	var here := deck.to_local(who.global_position)
	riders[who] = clampf(nearest_t(here), 0.0, length)
	_slack[who] = here - at(riders[who])
	who.climbing = true
	var on: Ship = deck as Ship
	if who.ship != on:
		who.go_aboard(on)

## Moves a climber. Returns -1 at the start, 1 at the end, 0 on the way.
func advance(who: Person, metres: float) -> int:
	if absf(tangent(riders[who]).y) < 0.3 and absf(at(riders[who]).x) > 1.5:
		metres *= 1.7                              # swinging a leg over the rail is quick
	var t: float = riders[who] + metres
	riders[who] = clampf(t, 0.0, length)
	_slack[who] = (_slack[who] as Vector3).move_toward(Vector3.ZERO, 0.05)
	who.global_position = deck.to_global(at(riders[who]) + _slack[who])
	var along := tangent(riders[who])
	if absf(along.y) > 0.75 and deck is Ship:       # on a ladder: chest to the hull
		var c := Vector3(-signf(points[0].x), 0, 0) if absf(points[0].x) > 0.5 else Vector3(0, 0, -signf(points[0].z))
		who.face(deck.global_basis * c, 0.15)
	else:
		who.face(deck.global_basis * along * (1.0 if metres >= 0.0 else -1.0), 0.15)
	return 1 if t >= length else (-1 if t <= 0.0 else 0)

func dismount(who: Person) -> void:
	riders.erase(who)
	_slack.erase(who)
	_auto.erase(who)
	who.climbing = false

# --- interactable --------------------------------------------------------------
func interact_at(who: Node3D) -> Vector3:
	return deck.to_global(at(nearest_t(deck.to_local(who.global_position)))) + Vector3.UP * 1.1   # where the hands go

func interact_range() -> float:
	return 2.5

func interact_prompt(who: Person) -> String:
	if who.climbing or who.carrying and not who.carrying is Person:
		return ""
	var inside := nearest_t(deck.to_local(who.global_position)) > length - 1.6
	if needs_hook and not inside and who.ship == null and not ("items" in who and who.items.get("hook", 0) > 0):
		return ""
	if not inside:
		return prompt
	# From the deck only somebody standing at the rail and looking over it wants to climb out.
	var top := deck.to_global(points[-1])
	var out := (deck.to_global(points[0]) - top) * Vector3(1, 0, 1)
	var from := (top - who.global_position) * Vector3(1, 0, 1)
	var look: Vector3 = who.cam.aim_dir() if who is Captain and who.cam else who.facing()      # eyes, not feet
	var turned := maxf((look * Vector3(1, 0, 1)).normalized().dot(out.normalized()), who.facing().dot(out.normalized()))
	if from.length() > 1.3 or from.length() > 0.55 and out.length() > 0.05 and turned < 0.35:
		return ""
	if points[-1].y <= points[0].y + 0.5:
		return "Climb out"
	return "Climb down to the boat" if _boat_below() else "Climb down to the water"

func _boat_below(within := 5.0) -> Rowboat:
	var foot := deck.to_global(points[0])
	for s in Ship.all:
		if is_instance_valid(s) and s is Rowboat and s != deck and not s.gone and s.global_position.distance_to(foot) < within:
			return s
	return null

## At the foot of the climb: a boat lying there is stepped into, not missed.
func step_off(who: Person) -> void:
	var boat := _boat_below(3.2)
	if boat == null:
		return
	var at := boat.to_local(who.global_position)
	at = Vector3(clampf(at.x, -0.35, 0.35), 0.25, clampf(at.z, -1.1, 1.1))
	for p in Senses.people():                      # not onto somebody's knees
		if p != who and p.ship == boat and absf(p.position.z - at.z) < 0.7:
			at.z = p.position.z + (0.9 if p.position.z < 0.0 else -0.9)
	who.go_aboard(boat)
	who.place(boat.to_global(at))

func interact(who: Person) -> void:
	if who.has_method("climb_route"):
		who.climb_route(self)
	else:
		mount(who)
		_auto[who] = -1.0 if riders[who] > length * 0.6 else 1.0

func _physics_process(delta: float) -> void:
	for who in _auto.keys():                 # untyped: somebody may have been freed on the way
		if not is_instance_valid(who) or not who.can_act():
			_auto.erase(who)
			riders.erase(who)
			if is_instance_valid(who):
				who.climbing = false
			continue
		var dir: float = _auto[who]
		if advance(who, dir * SPEED * 0.9 * delta) == int(dir):
			dismount(who)
			if dir < 0.0:
				step_off(who)
			finished.emit(who, dir > 0.0)
