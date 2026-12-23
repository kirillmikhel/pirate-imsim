class_name ShipWatch extends RefCounted
## Law six in human voices: each of the four says what they can tell about the ship and the sea around her.
## The lookout calls ships, the pilot water and wind, the carpenter the hull, the gunner the guns.

var c: Crew
var studying := false
var eyes: ShipLookout
var _next := randf()
var _known := {}                           ## Ship -> {t, moving, seen, d, turned}
var _said := {}                            ## key -> time
var _was := {}
var _connected: Ship
var _away := 0.0

func _init(owner: Crew) -> void:
	c = owner
	Sea.wind_shift_warned.connect(func(_d: Vector3, _s: float) -> void: if _aboard() and c.crew_id == "pilot": _call("wind_shift", 40.0))

func _aboard() -> bool:
	return is_instance_valid(c) and c.can_act() and c.ship == c.home and c.ship != null and not c.ship.is_indoors(c.global_position)

func _call(key: String, every := 25.0, kind := "voice") -> void:
	if Sea.time - _said.get(key, -999.0) < every or not c.quiet_for(1.0):
		return
	_said[key] = Sea.time
	c.speak(key, kind)

func _tell(key: String, text: String, every := 20.0) -> void:
	if Sea.time - _said.get(key, -999.0) < every:
		return
	_said[key] = Sea.time
	c.say(text, "voice")

func think() -> void:
	if Sea.time < _next or not c.can_act() or c.home == null:
		return
	_next = Sea.time + 1.0
	if c.ship and c.ship != _connected and c.ship == c.home:
		_connected = c.ship
		if c.crew_id == "carpenter":
			c.ship.struck.connect(_on_struck)
			c.ship.breached.connect(_on_breach)
		eyes = ShipLookout.new(c.ship)
	if not c.ship or c.ship != c.home:
		return
	Counsel.think(c)
	match c.crew_id:
		"pilot": _pilot(c.ship)
		"carpenter": _carpenter(c.ship)
		"gunner": _gunner(c.ship)
		"lookout": _lookout(c.ship)

func _pilot(s: Ship) -> void:
	var m := s.manoeuvre_state()
	if s.aground:
		_call("aground", 60.0, "shout")
		return
	if s.anchor_down:
		return
	if m.in_irons:
		_call("irons", 25.0, "shout")
	elif m.luffing and s.speed > 0.5:
		_call("luffing", 30.0)
	var ahead := s.global_position + s.forward() * clampf(s.speed * 9.0, 15.0, 70.0)
	var depth := Sea.depth(ahead.x, ahead.z)
	if s.speed > 1.0 and depth < s.draft() + 0.6:
		_call("shoal" if depth < s.draft() + (0.0 if c.bill.pilot.dare else 0.1) else "shoal_ok", 14.0, "shout")
	elif s.speed > 1.0 and depth < 4.0 and s.draft() > 2.5:
		_call("too_deep", 45.0)

func _on_struck(what: String) -> void:
	if _aboard() and what in ["rudder", "mast", "sails"]:
		_call(what, 12.0, "shout")
		if what == "mast":
			c.promise_broken(0.1)

func _on_breach(at: Vector3) -> void:
	if not c.can_act() or c.ship == null:
		return
	c.promise_broken(0.06)
	var room := c.ship.room_at(at)
	_tell("hole", CrewLines.LINES.hole.pick_random() % ("In the " + room.replace("_", " ") if room and c.ship.is_indoors(at) else "At the waterline"), 5.0)

func _carpenter(s: Ship) -> void:
	var f := s.flood_total()
	if f > 0.45:
		_call("flood_bad", 40.0, "shout")
	elif f > 0.15:
		_call("flood_some", 50.0)
	var state := s.load_state()
	if state == "light" and _was.get("load", state) != "light":
		_call("light_load", 60.0)
	_was.load = state
	if s.strain > 0.35:
		_call("strain", 25.0, "shout")
	if not s.worst_hole().is_empty() and s.planks <= 0:
		_call("no_planks", 60.0)

func _gunner(s: Ship) -> void:
	for g: String in s.guns:
		var now: bool = s.guns[g].loaded
		if now and _was.get(g, true) == false:
			_call("loaded", 3.0)
		_was[g] = now
	if s.powder <= 0 and _was.get("powder", 1) > 0:
		_call("no_powder", 600.0)
	_was.powder = s.powder

## Everything afloat that a pair of eyes at the bow can make out, called once and again when it changes.
func _lookout(s: Ship) -> void:
	studying = false
	_captain_comes_and_goes(s)
	if c.duty != "lookout" or c.drunk > 0.75:
		return
	if c.bill.standing != "" and s.is_lit() and c.bill.lights_want == 0:
		_call("lit_hiding", 40.0)
	var seen_now := {}
	for x in eyes.look():
		var o: Ship = x.ship
		seen_now[o] = true
		if o.faction == "navy" and o.speed > 1.0 and not o is Rowboat and not o.anchor_down:
			c.bill.threat = {"ship": o, "pos": o.global_position, "t": Sea.time}
		if o.get("towed_by") == s or o.get("moored_to") == s or o.layout_id == "rowboat" and x.d > 90.0:
			continue
		var moving := o.speed > 0.8
		var k: Dictionary = _known.get(o, {})
		if k.has("gone"):
			if k.get("called", false):
				k.called = false
				var where := Bearings.of(s, o.global_position)
				_tell("found", CrewLines.LINES.found_again.pick_random() % (where[0].to_upper() + where.substr(1)), 12.0)
				studying = true
			k.erase("gone")
		var bow := rad_to_deg(o.forward().angle_to(s.global_position - o.global_position))
		if k.is_empty():
			_known[o] = {"t": Sea.time, "moving": moving, "d": x.d, "facing": bow < 25.0, "full": x.traits.has("flag")}
			_tell("sight" + str(o.get_instance_id()), Bearings.report(s, o, x), 30.0)
			studying = true
			return
		if o.faction == "navy" or not x.traits.has("flag"):
			if moving and not k.moving:
				_tell("move", CrewLines.LINES.she_moves.pick_random(), 15.0)
			elif moving and bow < 25.0 and not k.facing and x.d < 450.0:
				_tell("turn", CrewLines.LINES.she_turns.pick_random(), 25.0)
			elif moving and x.d > k.d + 60.0 and x.d > 150.0 and not c.bill.under_fire():
				_tell("falls", CrewLines.LINES.she_falls.pick_random(), 40.0)
				k.d = x.d
			elif x.traits.has("flag") and not k.full or moving and Sea.time - k.t > 45.0 and x.d < 500.0:
				k.t = Sea.time
				k.full = true
				_tell("again", Bearings.report(s, o, x), 20.0)
		k.moving = moving
		k.facing = bow < 25.0
		k.d = minf(k.d, x.d)
	for o in _known.keys():
		if not is_instance_valid(o) or not seen_now.has(o):
			if not is_instance_valid(o):
				_known.erase(o)
				continue
			# A sail comes and goes at the edge of sight. She is lost only when she stays away.
			var k: Dictionary = _known[o]
			k.gone = k.get("gone", Sea.time)
			if k.moving and Sea.time - k.gone > 12.0 and not k.get("called", false):
				k.called = true
				_tell("lost", CrewLines.LINES.lost_for_good.pick_random(), 45.0)
			elif Sea.time - k.gone > 150.0:
				_known.erase(o)

func _captain_comes_and_goes(s: Ship) -> void:
	var cap := Game.captain
	if cap == null:
		return
	var aboard: bool = cap.ship == s
	if aboard and _was.get("cap", true) == false:
		_call("captain_back", 20.0)
	elif not aboard and _was.get("cap", true):
		_call("overboard" if cap.swimming else "captain_away", 20.0, "shout" if cap.swimming else "voice")
	_was.cap = aboard
	# left to himself with a hold full of rum
	_away = 0.0 if aboard else _away + 1.0
	c.mood.thirst = 1.0 if _away > 75.0 or c.bill.at_ease else 0.0
	if c.mood.thirst > 0.0 and c.drunk < 0.3 and _away > 90.0 and s.cargo.any(func(x: Dictionary) -> bool: return x.kind == "rum") and not _was.get("tapped", false):
		_was.tapped = true
		c.give("rum")

## A slow sweep of the horizon, or a long look at whatever moves.
func look_about() -> void:
	var s := c.home
	for o in _known:
		if is_instance_valid(o) and _known[o].moving:
			c.face(o.global_position - c.global_position, 0.05)
			return
	c.face(s.global_basis * Vector3(sin(Sea.time * 0.17) * 0.9, 0, -1), 0.05)
