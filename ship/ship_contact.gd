class_name ShipContact extends RefCounted
## Analytic contact: hull against seabed, hull against hull. No rigid bodies.

const STOP := 0.6                    ## metres of keel in the ground at which nothing moves any more

## How far the keel is into the ground (<= 0 is afloat). `at` in world space.
static func ground_pen(s: Ship, at: Vector3, yaw: float) -> float:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var d := s.draft()
	var hl := s.layout.length
	var worst := -100.0
	for o in [[-0.44, 0.0, 0.9], [-0.22, 0.0, 1.0], [0.0, 0.0, 1.0], [0.22, 0.0, 1.0], [0.44, 0.0, 0.95], [0.0, 1.0, 0.75], [0.0, -1.0, 0.75]]:
		var q: Vector3 = at - f * hl * o[0] + r * s.layout.half_beam_max * o[1]
		worst = maxf(worst, Sea.terrain_height(q.x, q.z) + d * o[2] + 0.06)
	return worst

## Is there anything within a ship's length that could touch the keel in the next moments?
static func shoal_near(s: Ship) -> bool:
	var p := s.global_position
	var r := s.layout.length * 0.5 + 8.0
	for k in [0.0, 0.5, 1.0]:
		for i in (1 if k == 0.0 else 8):
			var a := TAU * i / 8.0
			if Sea.terrain_height(p.x + cos(a) * r * k, p.z + sin(a) * r * k) > -s.draft() - 1.5:
				return true
	return s.aground

## Move from `a` to `b` over the seabed. Returns where the ship really ends up.
static func ground(s: Ship, a: Vector3, b: Vector3, delta: float) -> Vector3:
	var to := ground_pen(s, b, s._yaw)
	if to <= 0.0:
		if s.aground:
			s.aground = false
			s.refloated.emit()
		s.ground_lift = move_toward(s.ground_lift, 0.0, delta * 0.4)
		return b
	var now := ground_pen(s, a, s._yaw)
	s.ground_lift = move_toward(s.ground_lift, clampf(to, 0.0, STOP), delta * 1.5)
	if s.kedge_left > 0.0:
		return b if to < now + 0.02 else a
	if to <= now:                                      # easing off: slow scraping
		s.speed = clampf(s.speed, -0.8, 0.8)
		return b
	if not s.aground:
		s.aground = true
		if Sea.time - s.last_ground > 8.0:
			_strike(s, absf(s.speed) + s.drift.length())
	s.last_ground = Sea.time
	var drag := exp(-delta * (1.0 + 7.0 * to))
	s.speed *= drag
	s.drift *= drag
	if to > STOP or absf(s.speed) + s.drift.length() < 0.35:
		s.speed = 0.0
		s.drift = Vector3.ZERO
		return a
	return b

static func _strike(s: Ship, v: float) -> void:
	s.grounded.emit(Sea.depth(s.global_position.x, s.global_position.z))
	if s.layout_id == "rowboat":                        # a boat scrapes on the sand, no more
		Sim.make_noise(s.global_position, "thud", s, clampf(0.4 + v * 0.2, 0.4, 1.0))
	else:
		Sim.make_noise(s.global_position, "break" if v > 2.0 else "thud", s, 1.0 + v * 0.4)
	if v > 2.0:
		var l := s.layout
		var side := 1.0 if randf() < 0.5 else -1.0
		var z := -l.length * 0.22
		s.breach(s.to_global(Vector3(side * l.half_beam(z) * 0.7, l.keel_y + 0.6, z)), clampf((v - 1.5) / 7.0, 0.1, 1.0) * (1.0 if s.spec.mass < 100.0 else 2.0))
		Stim.emit(Stim.FORCE, s.global_position, l.length * 0.5, v, s, true)

# --- hull against hull ---------------------------------------------------------
static func _outline(l: ShipLayout) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 13:
		var z := lerpf(-0.499, 0.499, i / 12.0) * l.length
		out.append(Vector2(l.half_beam(z), z))
		out.append(Vector2(-l.half_beam(z), z))
	return out

static func _flat_local(s: Ship, w: Vector3) -> Vector2:
	var d := w - s.global_position
	return Vector2(d.dot(s.right_flat()), -d.dot(s.forward_flat()))

static func _flat_world(s: Ship, p: Vector2) -> Vector3:
	return s.global_position + s.right_flat() * p.x - s.forward_flat() * p.y

## {gap, normal (world, pointing from o to s), point (world)}. gap < 0 when overlapping. Only valid near each other.
static func closest(s: Ship, o: Ship) -> Dictionary:
	var best := {"gap": 1e9, "normal": Vector3.ZERO, "point": Vector3.ZERO}
	for flip in [false, true]:
		var a: Ship = o if flip else s       # points of a ...
		var b: Ship = s if flip else o       # ... against hull b
		for q in a.outline():
			var w := _flat_world(a, q)
			var p := _flat_local(b, w)
			var hz := b.layout.length * 0.5
			var dz := absf(p.y) - hz
			var dx := absf(p.x) - b.layout.half_beam(clampf(p.y, -hz + 0.01, hz - 0.01))
			var gap := maxf(dx, dz)
			var n := b.right_flat() * signf(p.x) if dx > dz else -b.forward_flat() * signf(p.y)
			if dx > 0.0 and dz > 0.0:
				gap = Vector2(dx, dz).length()
			if gap < best.gap:
				best = {"gap": gap, "normal": -n if flip else n, "point": w}
	return best

static func hulls(s: Ship, delta: float) -> Vector3:
	var push := Vector3.ZERO
	s.alongside = null
	for o in Ship.all:
		if o == s or not is_instance_valid(o) or o.gone or not o.is_inside_tree() or s.ignores(o) or o.ignores(s):
			continue
		var reach := (s.layout.length + o.layout.length) * 0.5 + 3.0
		if s.global_position.distance_squared_to(o.global_position) > reach * reach:
			continue
		var c := closest(s, o)
		var share := o.hold_mass() / (o.hold_mass() + s.hold_mass())
		var rel := s.velocity_world() - o.velocity_world()
		rel.y = 0.0
		var n: Vector3 = c.normal
		if c.gap < 0.0:
			push += n * minf(-c.gap, 0.5) * share
			var hit := -rel.dot(n)
			if hit > 0.0:
				if hit > 1.2:
					_crash(s, o, hit, c.point)
				s.add_velocity(n * hit * share)
				var arm: Vector3 = c.point - s.global_position
				s.yaw_rate += clampf(arm.cross(n).y * hit * share * 0.0012, -0.06, 0.06)
			s.add_velocity(-(rel - n * rel.dot(n)) * share * minf(1.0, 0.4 * delta))
		var tied: bool = s.grappled == o or o.grappled == s
		if tied and c.gap > 14.0:
			s.cast_off()
		elif tied or (c.gap < 2.6 and rel.length() < 1.0 and absf(s.drive_want) < 1.6 and absf(o.drive_want) < 1.6):
			# Fenders and a line over the rail: match her motion, close the gap, lie parallel.
			s.alongside = o
			var hold := -n * clampf(c.gap - 0.12, -0.5, 1.5) * (0.7 if tied else 0.35)
			s.add_velocity((hold - (s.velocity_world() - o.velocity_world()) * Vector3(1, 0, 1)) * share * minf(1.0, delta * (4.0 if tied else 2.5)))
			var off := wrapf(o._yaw - s._yaw, -PI, PI)
			if absf(off) > PI * 0.5:
				off = wrapf(off + PI, -PI, PI)
			if absf(off) < 0.7:
				s._yaw += clampf(off, -0.05, 0.05) * share * delta * 1.5
	return push

static func _crash(a: Ship, b: Ship, v: float, at: Vector3) -> void:
	if a.get("moored_to") == b or b.get("moored_to") == a or a.get("towed_by") == b or b.get("towed_by") == a:
		return                                     # her own line pulls her in, against fenders
	if Sea.time - a.last_crash < 2.0 or Sea.time - b.last_crash < 2.0:
		return
	a.last_crash = Sea.time
	b.last_crash = Sea.time
	at.y = a.waterline_world_y() + 0.1
	if "rowboat" in [a.layout_id, b.layout_id]:         # a boat knocks against a hull, it does not stave it in
		Sim.make_noise(at, "thud", a if a.layout_id == "rowboat" else b, clampf(0.5 + v * 0.25, 0.5, 1.6))
	else:
		Sim.make_noise(at, "break", a, 1.0 + v * 0.3)
	if v < 3.2 and "rowboat" in [a.layout_id, b.layout_id]:
		return
	Game.fx.emit("splinters", at, clampf(v * 0.3, 0.5, 2.0))
	Stim.emit(Stim.FORCE, at + Vector3.UP * 1.5, 6.0, v * 3.0, a, true)
	for pair in [[a, b], [b, a]]:
		var s: Ship = pair[0]
		var share: float = pair[1].spec.mass / (pair[1].spec.mass + s.spec.mass)
		var force := v * share
		if force > (3.2 if s.layout_id == "rowboat" else 1.0):      # a boat bumps off at rowing speed; run down, she is matchwood
			s.breach(at - Vector3.UP * 0.25, clampf(force / 5.0, 0.15, 1.2))
