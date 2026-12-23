class_name Mood extends RefCounted
## Fear, drink and fire: the things that make people leave a post.
const TEMPTED := {"guard": 1.0, "sailor": 1.0, "sleeper": 1.0, "cook": 1.0, "marine": 0.55, "crew": 0.0, "prisoner": 0.0}

var n: Npc
var superstition := randf_range(0.7, 1.4)
var thirst := -1.0                         ## 0 never drinks on duty .. 1 always
var groggy := 0.0
var panic := 0.0
var told_of_fire := false
var phantom_bell := Vector3.INF            ## a bell nobody was near: this person will look, and not like it
var _tick := randf() * 0.5
var _dark := 0.0
var _swig := 0.0
var _drinking := false
var _lure: Node3D
var _lure_look := 0.0
var _fire: Reactive
var _throws := 0
var _fill := 0.0
var _has_water := false
var _gave_up := false
var _spot := Vector3.INF
var _alone := 0.0

func _init(owner: Npc) -> void:
	n = owner

func tick(dt: float) -> void:
	groggy = maxf(0.0, groggy - dt)
	panic = maxf(0.0, panic - dt)
	if thirst < 0.0:
		thirst = TEMPTED.get(n.role, 0.0)
	_tick -= dt
	if _tick > 0.0:
		return
	_tick += 1.0
	_fear(1.0)
	if phantom_bell != Vector3.INF and n.global_position.distance_to(phantom_bell) < 5.0 and n.perception.saw_nobody_near(phantom_bell):
		phantom_bell = Vector3.INF
		n.fear = minf(1.0, n.fear + 0.3 * superstition)
		n.speak("bell_nobody", "voice", "omen")

## Darkness and being alone wear people down to a level of unease. Sounds, blood and omens do the rest.
func _fear(dt: float) -> void:
	var light := Senses.light_on(n)
	var company := 0
	var officer := false
	for p in Senses.people():
		if p != n and p is Npc and p.faction == n.faction and p.can_act() and p.ship == n.ship and p.global_position.distance_squared_to(n.global_position) < 40.0:
			company += 1
			officer = officer or p.is_officer()
	_dark = 1.0 - clampf(light / 0.25, 0.0, 1.0)
	_alone = 1.0 if company == 0 else 0.0
	var rest := (0.18 * _dark + 0.14 * _alone) * superstition + (0.1 if n.alarm_known else 0.0)
	var rate := 0.012 + 0.02 * (1.0 - _dark) + 0.02 * minf(company, 2.0) + (0.05 if officer else 0.0)
	if n.is_officer():
		rate += 0.03
		if company > 0 and n.awareness.level < 2 and n.quiet_for(20.0):
			_steady()
	if n.fear < rest:
		n.fear = move_toward(n.fear, rest, 0.02 * dt)
	else:
		n.fear = move_toward(n.fear, rest, rate * dt)

## An officer who sees frightened men says something about it.
func _steady() -> void:
	for p in Senses.people():
		if p is Npc and p != n and p.faction == n.faction and p.fear > 0.55 and p.can_act() and p.global_position.distance_squared_to(n.global_position) < 40.0:
			n.speak("officer.calm", "voice", "steady")
			return

## A sound with no known cause. The third one in the dark is worse than the first.
func unexplained(at: Vector3, strength: float) -> void:
	var near := clampf(1.0 - at.distance_to(n.global_position) / 25.0, 0.2, 1.0)
	n.fear = minf(1.0, n.fear + 0.09 * strength * near * superstition * (1.0 + _dark + _alone))

## Too frightened to walk into the dark?
func refuses(place: Vector3) -> bool:
	if n.is_officer() or n.fear < 0.55 or Sim.light_at(place + Vector3.UP) > 0.15:
		return false
	if n.quiet_for(6.0):
		n.speak("fear_dark")
	return true

# --- huddling ------------------------------------------------------------------------
func huddle_tick(_delta: float) -> void:
	if n.arrived() and n.mode_time > 1.0 and Sea.time > n._repath:
		n._repath = Sea.time + 3.0
		var goal := _comfort()
		if goal != Vector3.INF and goal.distance_to(n.position) > 1.8:
			n.travel.path_to(goal)
			if n.quiet_for(15.0):
				n.speak("fear_leave")
		elif n.quiet_for(14.0):
			n.speak("fear_huddle" if _alone == 0.0 else "fear_omen", "voice", "omen" if n.fear > 0.8 else "")
	n.walk(Npc.BRISK)
	if n.fear < 0.45 and n.quiet_for(5.0):
		n.speak("relieved")

## Nearest shipmate or lit lamp, ship-local.
func _comfort() -> Vector3:
	var best := Vector3.INF
	var score := INF
	for p in Senses.people():
		if p != n and p is Npc and p.faction == n.faction and p.can_act() and p.ship == n.ship:
			var d: float = p.position.distance_to(n.position) - (6.0 if p.is_officer() else 0.0)
			if d < score:
				score = d
				best = p.position + Vector3(1.1, 0, 0.4)
	for l in n.get_tree().get_nodes_in_group("lamp"):
		if l.lit and n.ship and n.ship.is_ancestor_of(l):
			var q := n.ship.to_local(l.global_position)
			var d := q.distance_to(n.position)
			if d < score:
				score = d
				best = q
	return best

# --- rum -----------------------------------------------------------------------------
func offered(by: Person) -> void:
	n.give("rum")
	thirst = maxf(thirst, 0.9)
	_drinking = true
	n.perception.accepted[by.get_instance_id()] = Sea.time + 300.0
	if n.quiet_for(2.0):
		n.speak("offered")

func wants_drink() -> bool:
	if _drinking:
		return true
	if thirst < 0.3 or n.drunk > 0.8 or n.alarm_known:
		return false
	if n.items.get("rum", 0) > 0:
		_drinking = _unwatched()
		return _drinking
	if Sea.time < _lure_look:
		return is_instance_valid(_lure)
	_lure_look = Sea.time + 1.0
	_lure = null
	for node in Senses.rum():
		if is_instance_valid(node) and node.global_position.distance_to(n.global_position) < 7.0 and Senses.clear(n.eye(), node.global_position + Vector3.UP * 0.15) and _unwatched():
			_lure = node
	return _lure != null

## No officer looking on.
func _unwatched() -> bool:
	for p in Senses.people():
		if p is Npc and p.faction == n.faction and p.is_officer() and p.can_act() and p.ship == n.ship and p.position.distance_to(n.position) < 9.0 and Senses.sees(p, n):
			return false
	return true

func drink_tick(delta: float) -> void:
	if not _drinking:
		if not is_instance_valid(_lure):
			return
		if n.global_position.distance_to(_lure.global_position) > 1.5:
			if n.arrived() and Sea.time > n._repath:
				n._repath = Sea.time + 1.0
				if n.quiet_for(8.0):
					n.speak("rum_find")
				if not n.travel.path_to(n.home.to_local(_lure.global_position)):
					_lure = null
			n.walk(Npc.WALK)
			return
		if _lure.has_method("take"):
			_lure.take(n)
		n.items.rum = maxi(1, n.items.get("rum", 0))
		_lure = null
		_drinking = true
	_swig += delta
	if _swig > 6.0:
		_swig = 0.0
		n.drunk = minf(1.0, n.drunk + 0.25)
		if n.model:
			n.model.play("drink")
		n.speak("rum_more" if n.drunk < 0.6 else "drunk")
		_share()
		if n.drunk >= 0.85:
			_drinking = false
			n.items.erase("rum")
			thirst = 0.0
			n.say(Barks.pick("drunk_sleep"))
			n.asleep = true
			n._release_job()

## A bottle among friends goes round.
func _share() -> void:
	for p in Senses.people():
		if p is Npc and p != n and p.faction == n.faction and p.can_act() and p.awareness.level == 0 and p.mood.thirst >= 0.5 and p.drunk < 0.5 and p.global_position.distance_squared_to(n.global_position) < 30.0:
			p.drunk = minf(1.0, p.drunk + 0.2)
			if p.model:
				p.model.play("drink")

# --- fire -----------------------------------------------------------------------------
func fire_seen() -> bool:
	if n.faction == "prisoner" and n.bound:
		return false
	if is_instance_valid(_fire) and _fire.burning:
		return not _gave_up
	if _fire:
		_fire = null
		told_of_fire = false
		_gave_up = false
		_throws = 0
		if n.quiet_for(3.0) and not n.alarm_known:
			n.speak("fire_out")
	var best := INF
	for f in Senses.fires():
		if not is_instance_valid(f) or Ship.containing(f.global_position) != n.home or n.home == null:
			continue
		var d: float = f.global_position.distance_to(n.global_position)
		if d < best and (told_of_fire or d < 25.0 and Senses.cone(n, f.global_position) > 0.0 and Senses.clear(n.eye(), f.global_position + Vector3.UP * 0.5)):
			best = d
			_fire = f
	if _fire:
		n.fear = minf(1.0, n.fear + 0.2)
		if not told_of_fire:
			n.speak("fire_shout", "shout", "fire")
		told_of_fire = true
		return true
	return false

## Bucket chain: fetch at the nearest open rail or the pump, throw at the fire. Rum burns on.
func fire_tick(delta: float) -> void:
	if not is_instance_valid(_fire):
		return
	var at := n.home.to_local(_fire.global_position)
	if not _has_water:
		if _spot == Vector3.INF:
			_spot = _water_point(at)
			n.travel.path_to(_spot)
		if n.arrived():
			if n.position.distance_to(_spot) < 1.2 or n.mode_time > 14.0:
				_fill += delta
				if _fill < 1.8:                # hauling a bucket up takes a moment
					return
				_fill = 0.0
				_has_water = true
				_spot = Vector3.INF
				n._repath = 0.0
				Sfx.play("pour", n.global_position)
			else:
				_spot = Vector3.INF
	else:
		if n.position.distance_to(at) < 2.4:
			_has_water = false
			_throws += 1
			n._path.clear()
			if n.model:
				n.model.play("throw")
			if n.quiet_for(3.0):
				n.speak("fire_bucket", "shout")
			Game.fx.emit("splash", _fire.global_position, 0.5)
			Stim.emit(Stim.WATER, _fire.global_position, 1.6, 1.0, n)
			if _throws >= 4 and is_instance_valid(_fire) and _fire.burning:
				_gave_up = true
				n.fear = minf(1.0, n.fear + 0.25)
				n.speak("fire_rum", "shout")
				_run_from(at)
		elif n.arrived() and Sea.time > n._repath:
			n._repath = Sea.time + 0.6
			n.travel.path_to(at + (n.position - at).normalized() * 1.7)
	n.walk(Npc.RUN)

func _water_point(fire_at: Vector3) -> Vector3:
	var best := n.home.nav.nearest_pos(n.position)
	var score := INF
	for name in ["pump", "ladder_top", "cook", "gunport_in", "guard_main_p", "guard_main_s", "gun_p", "gun_s"]:
		if n.home.layout.marks.has(name):
			var p := n.home.nav.nearest_pos(n.home.layout.marks[name])
			var d := p.distance_to(n.position) + p.distance_to(fire_at) + absf(p.y - n.position.y) * 3.0
			if p.distance_to(fire_at) > 2.0 and d < score:
				score = d
				best = p
	return best

func _run_from(at: Vector3) -> void:
	var goal := n.home.nav.nearest_pos(n.position + (n.position - at).normalized() * 9.0 + Vector3.UP)
	n.travel.path_to(goal)

## Flames on the body. The sea is the nearest bucket.
func burned(amount: float) -> void:
	n.fear = minf(1.0, n.fear + 0.1)
	if panic <= 0.0 and (amount > 2.0 or n.health < 70.0):
		n.speak("burning", "shout", "fire")
		panic = 7.0

func panic_tick(_delta: float) -> void:
	if n.ship and not n.ship.is_indoors(n.global_position) and (n.health < 75.0 or n.fear > 0.7):
		n.speak("overboard", "shout")
		panic = 0.0
		n.travel.jump_overboard()
		return
	if n.arrived() and Sea.time > n._repath:
		n._repath = Sea.time + 1.0
		var out := n.position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		if n.ship and n.ship.is_indoors(n.global_position):
			out = n.ship.nav.nearest_pos(Vector3(n.position.x, n.ship.layout.floors[0].y, n.position.z + 3.0))
		n.travel.path_to(out)
	n.walk(Npc.RUN)
