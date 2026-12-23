class_name Brawler extends RefCounted
## Fighting for people who want to live. Every blow is announced by a wind-up; opponents take turns, so two are
## dangerous but readable.

const REACH := 1.9
const GAP := 0.85                          ## least time between two blows landing on the same person
const WIND := {"officer": 0.5, "captain": 0.6, "marine": 0.6, "cook": 0.85, "crew": 0.55}
const DAMAGE := {"officer": 28.0, "marine": 25.0, "cook": 16.0}

static var _turns := {}                    ## foe id -> {who, until, last}

var n: Npc
var loaded := true
var phase := ""                            ## "", wind, aim
var _t := 0.0
var _rest := 0.0
var _reload := 0.0
var _side := 1.0
var _moved := 0.0
var _broken := false
var _nerve_at := 0.0
var _guard := 0.0

func _init(owner: Npc) -> void:
	n = owner
	_side = 1.0 if randf() < 0.5 else -1.0

func has_gun() -> bool:
	return n.weapon == "musket" or n.weapon == "pistol"

## Friends and foes who are up and near. Decides between standing, running and giving in.
func wants_out() -> bool:
	if Sea.time < _nerve_at:
		return _broken
	_nerve_at = Sea.time + 0.6
	var friends := 0
	var foes := 0
	for p in Senses.people():
		if p == n or not p.can_act() or p.global_position.distance_squared_to(n.global_position) > 140.0:
			continue
		if Identity.knows(n, p):
			friends += 1 if p is Npc and p.weapon != "none" else 0
		elif p == n.foe or p.weapon_out and n.perception.saw(p, 3.0):
			foes += 1
	var heart := n.nerve + 0.22 * clampi(friends + 1 - foes, -2, 2) - 0.75 * (1.0 - n.health / 100.0) - 0.35 * n.fear + 0.3 * n.drunk
	if n.weapon == "none":
		heart -= 0.6
	_broken = heart < (0.25 if _broken else 0.0)
	if _broken and n.global_position.distance_to(n.foe.global_position) < 3.2 and (n.health < 55.0 or friends == 0 and n.weapon == "none"):
		n.errands.give_in()
	return _broken

func flee_tick(_delta: float) -> void:
	if n.quiet_for(6.0):
		n.speak("flee" if n.mode_time < 1.0 else "help", "shout", "help")
	if n.arrived() and Sea.time > n._repath and n.ship:
		n._repath = Sea.time + 0.8
		var goal := n.post
		var far := -INF
		for p in Senses.people():                 # run to friends if there are any, away if not
			if p is Npc and p != n and p.faction == n.faction and p.can_act() and p.ship == n.ship:
				var s: float = p.global_position.distance_to(n.foe.global_position) - 0.5 * p.position.distance_to(n.position)
				if s > far:
					far = s
					goal = p.position
		if far == -INF:
			var away := n.position + (n.global_position - n.foe.global_position).normalized() * 9.0
			goal = n.ship.nav.nearest_pos(away)
		n.travel.path_to(goal)
	n.walk(Npc.RUN)

func tick(delta: float) -> void:
	var foe := n.foe
	if not is_instance_valid(foe):
		return
	n.weapon_out = n.weapon != "none"
	_rest = maxf(0.0, _rest - delta)
	_guard = maxf(0.0, _guard - delta)
	if not loaded and has_gun():
		_reload += delta * (1.0 if n.flat_speed() < 0.3 else 0.0)
		if _reload > 8.0:
			loaded = true
			_reload = 0.0
	if n.staggered > 0.0 or n.dazzled > 0.0:
		_cancel()
		return
	var d := n.global_position.distance_to(foe.global_position)
	var visible := n.perception.saw(foe, 0.3)
	if visible:
		n.set_clue(foe.global_position)
	if phase == "wind":
		_wind(delta, foe, d)
		return
	if phase == "aim":
		_aim(delta, foe, d, visible)
		return
	if has_gun() and loaded and visible and d > 2.6 and d < 45.0 and _rest <= 0.0 and _clear_shot(foe):
		phase = "aim"
		_t = 0.0
		n._path.clear()
		n.speak("aim")
		if n.model:
			n.model.set_pose("aim")
		return
	if foe.ship != n.ship:
		_across(foe, d)
		return
	if d < REACH + 0.2 and absf(foe.global_position.y - n.global_position.y) < 1.2:
		n._path.clear()
		n.face(foe.global_position - n.global_position, 0.2)
		_defend(foe)
		if _rest <= 0.0 and _guard <= 0.0 and _take_turn(foe):
			phase = "wind"
			_t = 0.0
			if n.model:
				n.model.play("attack")
			if n.quiet_for(5.0):
				n.speak("attack")
		elif d < 1.2:
			n.wish = (n.global_position - foe.global_position).normalized() * 1.2
		return
	# close in, or circle while someone else has the turn
	var goal := n.home_local() if n.ship != n.home else n.position
	if _others_turn(foe) and d < 3.6 and visible:
		var out := (n.global_position - foe.global_position).normalized()
		n.wish = out.cross(Vector3.UP) * _side * 0.9 + out * (2.8 - d) * 0.8
		n.face(-out, 0.2)
		if randf() < 0.01:
			_side = -_side
		return
	if (n.arrived() or Sea.time > _moved) and n.ship:
		_moved = Sea.time + 0.45
		goal = n.ship.to_local(foe.global_position) if visible else n.clue
		n.travel.path_to(goal)
	if n.arrived() and visible and d < 3.0:
		n.wish = (foe.global_position - n.global_position).normalized() * 2.0
	n.walk(Npc.RUN if d > 4.0 else 2.6)

func _cancel() -> void:
	phase = ""
	n.wind_up = 0.0
	_rest = maxf(_rest, 0.5)

func _wind(delta: float, foe: Person, d: float) -> void:
	var length: float = WIND.get(n.role, 0.65) * (1.0 + 0.6 * n.drunk)
	_t += delta
	n.wind_up = clampf(_t / length, 0.0, 1.0)
	n.face(foe.global_position - n.global_position, 0.12)
	if d > 1.4:
		n.wish = (foe.global_position - n.global_position).normalized() * 1.6
	if _t < length:
		return
	phase = ""
	_rest = randf_range(1.0, 1.7)
	var turn: Dictionary = _turns.get(foe.get_instance_id(), {})
	turn.last = Sea.time
	turn.until = 0.0
	if d < REACH and n.facing().angle_to(foe.global_position - n.global_position) < 0.8:
		var got := foe.strike(DAMAGE.get(n.role, 22.0) * randf_range(0.85, 1.15), n)
		if got != "hit":
			n.staggered = maxf(n.staggered, 0.45)     # a caught blade leaves you open
	else:
		Sfx.play("swing", n.global_position)

func _defend(foe: Person) -> void:
	var coming: float = foe.get("wind_up") if foe.get("wind_up") != null else 0.0
	if coming > 0.35 and coming < 0.5 and _guard <= 0.0 and randf() < 0.12 * n.nerve * (1.0 - n.drunk):
		_guard = 0.6
		if n.model:
			n.model.play("block")
	elif _guard <= 0.0 and _rest > 0.3 and randf() < 0.006:
		_guard = 0.7                               # a guard raised between blows
	n.blocking = _guard > 0.0

func _take_turn(foe: Person) -> bool:
	var id := foe.get_instance_id()
	var turn: Dictionary = _turns.get_or_add(id, {"who": null, "until": 0.0, "last": -9.0})
	if turn.who != n and turn.until > Sea.time or Sea.time - turn.last < GAP:
		return false
	turn.who = n
	turn.until = Sea.time + 1.2
	return true

func _others_turn(foe: Person) -> bool:
	var turn: Dictionary = _turns.get(foe.get_instance_id(), {})
	return not turn.is_empty() and turn.who != n and turn.until > Sea.time

# --- guns ---------------------------------------------------------------------------------
func _aim(delta: float, foe: Person, d: float, visible: bool) -> void:
	_t += delta
	var length := 1.6 if n.weapon == "musket" else 1.0
	n.wind_up = clampf(_t / length, 0.0, 1.0)
	n.face(foe.global_position - n.global_position, 0.2)
	if not visible or d < 1.8:
		if _t > 0.4:
			_end_aim()
		return
	if _t >= length:
		_end_aim()
		_fire(foe, d)

func _end_aim() -> void:
	phase = ""
	_rest = 0.8
	if n.model:
		n.model.set_pose("")

func _fire(foe: Person, d: float) -> void:
	loaded = false
	_reload = 0.0
	if n.model:
		n.model.play("shoot")
	var muzzle := n.eye() - n.global_basis.y * 0.15 + n.facing() * 0.8
	Sim.make_noise(muzzle, "pistol", n)
	Game.fx.emit("muzzle", muzzle, 1.0)
	var chance := (0.92 if n.weapon == "musket" else 0.8) - d * (0.018 if n.weapon == "musket" else 0.035)
	chance -= 0.18 if foe.flat_speed() > 3.0 else 0.0
	chance -= 0.2 if foe.swimming or foe.sneaking else 0.0
	chance -= 0.2 * (1.0 - clampf(Senses.light_on(foe) * 3.0, 0.0, 1.0)) + 0.5 * n.drunk
	if randf() < clampf(chance, 0.05, 0.9) and _clear_shot(foe):
		Game.fx.emit("blood", foe.chest(), 1.0)
		foe.damage(45.0 if n.weapon == "musket" else 38.0, n)
	else:
		Game.fx.emit("splinters", foe.chest() + n.facing() * 1.5, 0.3)
	n.speak("reload")

## No shipmate in the way.
func _clear_shot(foe: Person) -> bool:
	var a := n.eye()
	var line := foe.chest() - a
	for p in Senses.people():
		if p != n and p != foe and not p.dead and Identity.knows(n, p):
			var t := (p.chest() - a).dot(line) / line.length_squared()
			if t > 0.0 and t < 1.0 and (a + line * t).distance_to(p.chest()) < 0.55:
				return false
	return Senses.sees(n, foe)

## The foe is off the ship: go to the rail, shoot if possible, shout about it.
func _across(foe: Person, _d: float) -> void:
	if n.quiet_for(7.0) and foe.swimming:
		n.speak("swimming_foe", "shout", "alarm")
	if n.ship and (n.arrived() and Sea.time > _moved):
		_moved = Sea.time + 1.0
		var local := n.ship.to_local(foe.global_position)
		var rail := n.ship.nav.nearest_pos(Vector3(local.x, n.ship.layout.floors[0].y, local.z))
		if rail.distance_to(n.position) > 1.0:
			n.travel.path_to(rail)
	n.look_toward(foe.global_position)
	n.walk(Npc.RUN)
