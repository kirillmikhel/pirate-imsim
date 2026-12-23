class_name ShipPilot extends RefCounted
## Steers any ship toward a place, legally: her own polar, tacks, room for the keel. Used by ShipCaptain and by any crew at the helm.
## Shallows are avoided when known (chart) or seen. In the dark and without a chart she finds them with her keel.

const CELL := 24.0
var ship: Ship
var knows_reefs := true              ## has the chart: plans a way round
var dare := false:                   ## told to cross shoals she only just clears
	set(v):
		if v != dare:
			_memo.clear()
		dare = v
var blood_up := false                ## chasing hard on sight: no planning, trust the eyes
var see_reef := 150.0                ## metres at which breakers are visible now
var ignore: Ship = null              ## a ship we want to touch
var heading := 0.0                   ## chosen course (yaw)
var sail := 1.0
var _course_t := 0.0
var _goal_cell := Vector2i(9999, 9999)
var _memo := {}                      ## chart cell -> seconds to the goal
var _memo_wind := 0.0
var _beat := 50.0
var _turn := 0.0                     ## committed turn direction while tacking or wearing
static var _grids := {}

func _init(s: Ship) -> void:
	ship = s
	heading = s._yaw

static func dir(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

static func yaw_of(v: Vector3) -> float:
	return atan2(-v.x, -v.z)

## Coarse sea chart for a given keel. Built once per draft and terrain, reefs included only for those who know them.
static func grid(draft: float, reefs: bool, spare := 1.0) -> AStarGrid2D:
	var key := "%d/%s/%s/%s" % [roundi(draft), reefs, spare, Sea.terrain.get_object_id()]
	if _grids.has(key):
		return _grids[key]
	var g := AStarGrid2D.new()
	var half := Vector2i((Sea.WORLD_HALF / CELL).ceil())
	g.region = Rect2i(-half, half * 2 + Vector2i.ONE)
	g.cell_size = Vector2(CELL, CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for x in range(-half.x, half.x + 1):
		for z in range(-half.y, half.y + 1):
			var h := Sea.terrain_height(x * CELL, z * CELL)
			if h > (-(draft + spare) if reefs else -0.3):
				g.set_point_solid(Vector2i(x, z))
	if reefs and draft > 2.4:
		for line in [World.REEF_NORTH, World.REEF_SOUTH]:
			for i in line.size() - 1:
				for k in 12:
					var p: Vector2 = line[i].lerp(line[i + 1], k / 11.0)
					if Sea.terrain_height(p.x, p.y) > -(draft + 1.0) or Sea.depth(p.x, p.y) < 6.0:
						var c := Vector2i((p / CELL).round())
						if g.region.has_point(c):
							g.set_point_solid(c)
	var shallow: Array = []                                      # a cable's width of respect round everything
	for x in range(-half.x, half.x + 1):
		for z in range(-half.y, half.y + 1):
			if g.is_point_solid(Vector2i(x, z)):
				shallow.append(Vector2i(x, z))
	for c in shallow:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if g.region.has_point(c + d) and not g.is_point_solid(c + d):
				g.set_point_weight_scale(c + d, 4.0)           # dear, not forbidden: some passages are only two cells wide
	_grids[key] = g
	return g

## She slides a few degrees to leeward of where she points.
func _leeway(yaw: float) -> float:
	var off := wrapf(yaw - yaw_of(Sea.wind_dir), -PI, PI)        # turn from here toward downwind
	return -signf(off) * 0.09 * sin(absf(off))

## Best angle for working to windward with this hull as she is now.
func beat_angle() -> float:
	var best := 0.0
	var at := ship.no_go() + 8.0
	for a in range(int(ship.no_go()) + 2, 86, 2):
		var made := ship.polar(a) * cos(deg_to_rad(a))
		if made > best:
			best = made
			at = a
	return at

## Seconds to cover a straight displacement, zigzagging if it lies too close to the wind.
func sail_time(v: Vector2) -> float:
	var run := v.length()
	if run < 0.5:
		return 0.0
	var angle := rad_to_deg(Vector3(v.x, 0, v.y).angle_to(-Sea.wind_dir))
	var knots: float = maxf(ship.polar(angle), 0.01)
	if angle < _beat:
		run *= cos(deg_to_rad(angle)) / cos(deg_to_rad(_beat))
		knots = maxf(ship.polar(_beat), 0.01)
	return run / (knots * float(ship.spec.top) * 0.9)

## Estimated seconds from a chart cell to the goal, going round what the chart shows. Remembered per goal.
func _time_from(c: Vector2i) -> float:
	if _memo.has(c):
		return _memo[c]
	var g := grid(ship.draft(), knows_reefs, 0.35 if dare else 1.0)
	var path := g.get_point_path(c, _goal_cell, true)
	var t := 0.0 if path.size() else 9999.0
	var i := 0
	while i < path.size() - 1:
		var j := mini(i + 5, path.size() - 1)
		t += sail_time(path[j] - path[i])
		i = j
	_memo[c] = t
	return t

## Water she wants under her keel: plenty, or on orders just enough.
func _spare() -> float:
	return 0.35 if dare else 0.8

func _open_cell(g: AStarGrid2D, p: Vector3) -> Vector2i:
	var c := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL)).clamp(g.region.position, g.region.end - Vector2i.ONE)
	for r in 9:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == r and g.region.has_point(q) and not g.is_point_solid(q):
					return q
	return c

## Shallow water ahead on this course: 0 clear .. 1 right under the bow. Only what is charted or visible.
func hazard(yaw: float) -> float:
	var f := dir(yaw + _leeway(yaw))
	var side := f.cross(Vector3.UP) * (ship.layout.half_beam_max + 5.0)
	var need := ship.draft() + _spare()
	var bow := ship.layout.length * 0.5
	var worst := 0.0
	var reach := clampf(0.25 / float(ship.spec.turn), 1.0, 1.7)   # slow turners must look farther
	for k in [12.0, 30.0, 50.0, 75.0, 105.0, 140.0]:
		var d: float = k * reach
		var p: Vector3 = ship.global_position + f * (bow + d)
		var h: float = maxf(Sea.terrain_height(p.x + side.x, p.z + side.z), Sea.terrain_height(p.x - side.x, p.z - side.z))
		if h > -need and (d < see_reef or h > 2.0 or (knows_reefs and not blood_up)):
			worst = maxf(worst, 1.0 - k / 170.0)
			break
	for o in Ship.all:
		if o == ship or o == ignore or not is_instance_valid(o) or o.gone or o.layout.length < 10.0:
			continue
		var to := (o.global_position - ship.global_position) * Vector3(1, 0, 1)
		var along := to.dot(f)
		if along > 0.0 and along < 90.0 and (to - f * along).length() < (o.layout.length + ship.layout.length) * 0.35:
			worst = maxf(worst, 0.9 - along / 130.0)
	return worst

## Give orders for one tick. `want_sail` 0..1. Returns the distance left.
func steer_to(dest: Vector3, delta: float, want_sail := 1.0) -> float:
	var left := Vector2(dest.x - ship.global_position.x, dest.z - ship.global_position.z).length()
	_course_t -= delta
	# Half way through the wind: finish the turn. (Not if no course was chosen yet: at anchor she lies head to wind.)
	var stuck := ship.wind_angle() < ship.no_go() and ship.speed < 2.0 and dir(heading).angle_to(-Sea.wind_dir) > deg_to_rad(ship.no_go())
	if _course_t <= 0.0 and not (stuck and hazard(heading) < 0.7):
		_course_t = 0.7
		_choose(dest, blood_up or left < 60.0)
	hold(heading, want_sail)
	return left

## Weigh every course she can hold. By chart: time along it, then on to the goal. By eye: ground made good right now.
func _choose(aim: Vector3, by_eye: bool) -> void:
	var to := (aim - ship.global_position) * Vector3(1, 0, 1)
	if to.length() < 1.0:
		return
	var goal := yaw_of(to)
	var up := yaw_of(-Sea.wind_dir)
	var low := ship.no_go() + 4.0
	_beat = beat_angle()
	var g := grid(ship.draft(), knows_reefs, 0.35 if dare else 1.0)
	if not by_eye:
		var c := _open_cell(g, aim)
		if Vector2(c - _goal_cell).length() > (0.5 if left_cells(c) < 8.0 else 2.5) or absf(wrapf(up - _memo_wind, -PI, PI)) > 0.15:
			_goal_cell = c
			_memo_wind = up
			_memo.clear()
		if left_cells(c) < 2.0:
			by_eye = true
	var tries: Array = [goal, heading]
	for a in [low, _beat, _beat + 9, 75.0, 95.0, 115.0, 135.0, 155.0, 180.0]:
		tries.append(up + deg_to_rad(a))
		tries.append(up - deg_to_rad(a))
	var best := 1e9
	var pick := heading
	var here := Vector2(ship.global_position.x, ship.global_position.z)
	for y in tries:
		var angle := absf(rad_to_deg(wrapf(y - up, -PI, PI)))
		if angle < low - 1.0:
			continue
		var turn := absf(wrapf(y - ship._yaw, -PI, PI))
		var cost := turn / (float(ship.spec.turn) * clampf(ship.speed / (float(ship.spec.top) * 0.38), 0.25, 1.0)) * 0.5
		if turn > 0.3 and signf(wrapf(y - up, -PI, PI)) != signf(wrapf(ship._yaw - up, -PI, PI)):
			cost += 6.0 + 0.6 / float(ship.spec.turn)          # going about costs way
		if absf(wrapf(y - heading, -PI, PI)) < 0.1:
			cost -= 2.0
		var danger := hazard(y)
		if turn > 0.7:                                         # the swing itself needs room
			danger = maxf(danger, 0.8 * hazard(ship._yaw + wrapf(y - ship._yaw, -PI, PI) * 0.5))
		cost += danger * danger * 160.0
		if ship.speed < 2.5 and ship.layout.length > 20.0:      # she slides to leeward until she draws: which side has room?
			for k in [30.0, 60.0]:
				var slid: Vector3 = ship.global_position + Sea.wind_dir * k * 0.7 + dir(y) * (k + 25.0)
				if Sea.terrain_height(slid.x, slid.z) > -(ship.draft() + 0.8):
					cost += 90.0
		if by_eye:
			cost -= ship.polar(angle) * cos(wrapf(y - goal, -PI, PI)) * 40.0
		else:
			cost += _leg_cost(g, here, y, angle, to.length())
			cost += absf(wrapf(y - goal, -PI, PI)) * 12.0      # stay near the straight line: the wind may shift
		if cost < best:
			best = cost
			pick = y
	if absf(wrapf(pick - heading, -PI, PI)) > 0.6:
		_turn = 0.0
	heading = wrapf(pick, -PI, PI)

func left_cells(c: Vector2i) -> float:
	return Vector2(ship.global_position.x / CELL - c.x, ship.global_position.z / CELL - c.y).length()

## Best total time if we hold this course for a while and then go on to the goal.
func _leg_cost(g: AStarGrid2D, here: Vector2, yaw: float, angle: float, left: float) -> float:
	yaw += _leeway(yaw)
	var f := Vector2(-sin(yaw), -cos(yaw))
	var pace: float = maxf(ship.polar(angle), 0.05) * float(ship.spec.top) * 0.9
	var best := 9000.0
	var walked := 0.0
	for leg in [50.0, 110.0, 200.0, 330.0]:
		if leg > left * 1.3 and walked > 0.0:
			break
		while walked < leg:                                      # chart says clear all the way?
			walked += CELL * 0.5
			var c := Vector2i(((here + f * walked) / CELL).round())
			if not g.region.has_point(c) or g.is_point_solid(c) and walked > CELL:
				return best
		var end := Vector2i(((here + f * leg) / CELL).round())
		if g.region.has_point(end) and not g.is_point_solid(end):
			best = minf(best, leg / pace + _time_from(end))
	return best

## Hold a course: rudder with a feel for swing, sail and sheets to match.
func hold(yaw: float, want_sail := 1.0) -> void:
	var off := wrapf(yaw - ship._yaw, -PI, PI)            # positive = turn to port
	if absf(off) > 0.6:
		if _turn == 0.0:
			_turn = signf(off)
			# Too slow to carry through the wind? Wear round the long way instead.
			var up := wrapf(yaw_of(-Sea.wind_dir) - ship._yaw, -PI, PI)
			var crosses := signf(up) == signf(off) and absf(up) < absf(off)
			if crosses and ship.speed < float(ship.spec.top) * 0.33 and absf(off) > 0.9 and ship.wind_angle() > ship.no_go():
				_turn = -_turn
		if signf(off) != _turn:
			off += TAU * _turn
	else:
		_turn = 0.0
	ship.rudder = clampf(-off * 2.4 + ship.yaw_rate * 5.0, -1.0, 1.0)
	ship.sail_set = want_sail
	if ship.hands_ok("sails") > 0.0 or ship.hands_ok("helm") > 0.0:
		ship.sail_trim = move_toward(ship.sail_trim, ShipSailing.best_trim(ship.wind_angle()), 0.01)

## Lie still, sails backed or furled.
func heave_to() -> void:
	ship.sail_set = 0.0
	ship.rudder = 0.0
