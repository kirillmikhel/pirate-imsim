class_name Counsel extends RefCounted
## What a good crew says while they are hunted: not what to do, but what could be done, and only when it is true.
## Each remark is spoken by the one who would know, one at a time, and never when it has been done already.

const GAP := 13.0                          ## seconds between two remarks, whoever makes them
const AGAIN := 90.0
const ONCE := 300.0                        ## a standing idea is not repeated like a parrot
const IDEAS := ["lighten", "reef_if", "decoy_idea", "reef_can", "our_lamps", "point"]
const URGENT := ["rocket", "cloud"]

static func think(c: Crew) -> void:
	var b := c.bill
	var s := c.ship
	if b.threat.is_empty() or Sea.time - float(b.threat.t) > 100.0 or s.anchor_down or not is_instance_valid(b.threat.ship):
		b.hush = false
		return
	var o: Ship = b.threat.ship
	var d: float = s.global_position.distance_to(b.threat.pos)
	var lit := s.is_lit()
	var fresh: bool = Sea.time - float(b.threat.t) < 4.0
	var lamp := SearchLight.all.any(func(l: SearchLight) -> bool: return l.ship == o)
	b.hush = not lit and lamp and d < 260.0 and not b.under_fire()
	var key := pick(c.crew_id, s, o, d, lit, fresh, lamp, b)
	if key == "" or told(b, key) or not c.quiet_for(1.5) or Sea.time < b.next_word and not key in URGENT:
		return
	b.told[key] = Sea.time
	b.next_word = Sea.time + GAP
	c.say(CrewLines.LINES[key].pick_random(), "voice")

static func told(b: Watchbill, key: String) -> bool:
	return Sea.time - float(b.told.get(key, -999.0)) < (ONCE if key in IDEAS else AGAIN)

static func pick(who: String, s: Ship, o: Ship, d: float, lit: bool, fresh: bool, lamp: bool, b: Watchbill) -> String:
	var w: Weather = World.it.weather if World.it else null
	var said := func(k: String) -> bool: return told(b, k)
	match who:
		"lookout":
			if not Flare.burning.is_empty() and not said.call("rocket"):
				return "rocket" if Flare.light_on(s.global_position) > 0.2 else "rocket_wide"
			if b.hush and not said.call("quiet"):
				return "quiet"
			if lamp and not said.call("beam"):
				return "beam"
			if w and w.cloud_in > 0.0 and not said.call("cloud"):
				return "cloud" if lit else "cloud_dark"
			if w and w.veil > 0.6 and not lit and not b.under_fire() and not said.call("moon_gone"):
				return "moon_gone"
			if lit and d > 260.0 and Sim.ambient_light < 0.4:
				return "our_lamps"
		"pilot":
			var r := reef_near(s.global_position, 330.0)
			if r != Vector3.INF and s.draft() < 2.4 and not said.call("reef_can"):
				return "reef_can"
			if fresh and reef_between(s.global_position, o.global_position) and s.draft() < 2.4 and d < 450.0 and not said.call("reef_blind"):
				return "reef_blind"
			if w:
				if fresh and w.lee(o.global_position) > 0.5 and d > 120.0 and not said.call("her_lee"):
					return "her_lee"
				if w.lee(s.global_position + s.forward() * 90.0) > 0.5 and w.lee(s.global_position) < 0.3 and not said.call("lee_ahead"):
					return "lee_ahead"
				if w.local(s.global_position - Sea.wind_dir * 45.0) > w.local(s.global_position) + 0.2 and s.wind_angle() < 150.0 and not said.call("gust"):
					return "gust"
			if fresh and s.wind_angle() > 62.0 and d < 380.0 and not said.call("point"):
				return "point"
			if not lit and not fresh and not said.call("turn_now"):
				return "turn_now"
		"carpenter":
			if s.draft() >= 2.4 and not s.cargo.is_empty() and reef_near(s.global_position, 380.0) != Vector3.INF and not said.call("reef_if"):
				return "reef_if"
			if not said.call("lighten") and s.load_state() != "light" and not s.cargo.is_empty() and d < 420.0:
				return "lighten"
		"gunner":
			if Ship.all.any(func(x: Ship) -> bool: return x is Rowboat and x.towed_by == s and x.is_empty()) and d > 180.0 and not said.call("decoy_idea"):
				return "decoy_idea"
			if s.powder > 0 and fresh and d < 200.0 and not b.hush:
				return "shoot_back"
	return ""

static func reef_near(at: Vector3, within: float) -> Vector3:
	var p := Vector2(at.x, at.z)
	var best := Vector3.INF
	for line in [World.REEF_NORTH, World.REEF_SOUTH]:
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			if q.distance_to(p) < within:
				within = q.distance_to(p)
				best = Vector3(q.x, 0, q.y)
	return best

static func reef_between(a: Vector3, b: Vector3) -> bool:
	for line in [World.REEF_NORTH, World.REEF_SOUTH]:
		for i in line.size() - 1:
			if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), line[i], line[i + 1]) != null:
				return true
	return false
