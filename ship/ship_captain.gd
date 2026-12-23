class_name ShipCaptain extends Node
## Commands one ship. Knows only what living eyes and ears aboard bring; climbs the same ladder as a guard on foot.
## Add as a child of a Ship. Gives the same orders a player could give, and needs the same hands.

signal level_changed(level: int, before: int)
signal spyglass(target: Ship)                      ## the lookout is studying this ship (null = no longer)
signal challenge(target: Ship, text: String)       ## answer with hail(...) before time runs out
signal guns_warning(side: String, seconds: float)  ## linstocks are lit on this side ("p", "s", "chaser")
signal boarding(target: Ship, party: Array)
signal taken(target: Ship)                          ## the prize is in our hands
signal lost(target: Ship)
signal aground_by_mistake
signal gave_up(report: Dictionary)
signal rocket(over: Vector3)                       ## a signal rocket is burning over the place she suspects
signal state_changed(state: String)

const SIGNAL_ID := "signal_tonight"
const HAIL_AT := 140.0
const CHASER_AT := 400.0                           ## the long bow gun reaches far and seldom hits: it keeps a stern chase alive
const QUARTERS := 60.0                             ## seconds from the first alarm at anchor to the first gun

@export var stationary := false                    ## guards a berth: watches, hails, raises the alarm, never sails
@export var knows_reefs := true                    ## has the local chart
@export var greed := 1                             ## pieces of floating cargo worth stopping for
@export var patience := 160.0                      ## seconds of searching without a clue
@export var own_flag := "navy"
var home := Vector3.INF
var home_name := "navy_base"
var ship: Ship
var eyes: ShipLookout
var pilot: ShipPilot
var awareness := Awareness.new()
var state := "watch"                               ## watch, weigh, chase, search, investigate, salvage, board, home
var quarry: Ship = null
var watching: Ship = null
var read_traits := {}                              ## everything read of the quarry so far; this is what a report holds
var alarm := false                                 ## something is badly wrong tonight
var foes := {}                                     ## Ship -> true: seen doing harm, or caught in a lie
var expected := {}                                 ## Ship -> night_hours from which one of ours is due to be under way
var cleared := {}                                  ## Ship -> Sea.time until which it is trusted
var dismissed := {}                                ## boats found empty
var wanted: Array[Dictionary] = []                 ## traits from reports that reached home while we were there
var can_be_hailed := false
var sightings: Array = []
var guns_ready := {}                               ## side -> seconds until fire
var _look_t := 0.0
var _posts_t := 0.0
var _ask := {}                                     ## {ship, t, tries}
var _flags := {}                                   ## Ship -> {flag, at}
var rockets := 2
var _rocket_t := 0.0
var _lamp: SearchLight
var _lost_at := 0.0
var _lost_pace := 0.0
var _leg := 0
var _spot := Vector3.INF
var _salvage: FloatingCargo = null
var _work := 0.0
var _hoist := 0.0
var _quarters_at := -1.0                           ## when the guns are cleared; at anchor they are housed and lashed
var _spent := 0
var _shots := 0
var _cargo_seen := {}
var _party: Array = []
var _party_sent := false
var _hooks_after := 0.0                            ## the lines were cut: it takes time to throw new ones
var _fought := 0.0
var _searched := 0.0
var _report_due := false
var _quiet_until := 0.0
var _reef_sight := 150.0

func _ready() -> void:
	ship = get_parent() as Ship
	eyes = ShipLookout.new(ship)
	pilot = ShipPilot.new(ship)
	pilot.knows_reefs = knows_reefs
	awareness.changed.connect(_on_level)
	Sim.noise.connect(_on_noise)
	Sim.report_landed.connect(func(r): if ship.global_position.distance_to(home) < 260.0: wanted.append(r.traits))
	ship.grounded.connect(func(_d): if state != "watch": aground_by_mistake.emit())
	ship.cable_cut.connect(_on_cable_cut)
	_set_home.call_deferred()
	if ship.flag == "none":
		ship.flag = own_flag

func _set_home() -> void:
	if home == Vector3.INF:
		home = ship.global_position

func command_alive() -> bool:
	return not ship.gone and ship.crew_factor() > 0.0

func _physics_process(delta: float) -> void:
	if not command_alive():
		can_be_hailed = false
		guns_ready.clear()
		return
	_posts_t -= delta
	if _posts_t <= 0.0:
		_posts_t = 2.0
		_man_posts()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.3
		pilot.see_reef = 150.0 * minf(1.6, ShipLookout.light_factor()) * (1.0 - 0.8 * Sim.fog) * minf(1.0, eyes.quality())
		if ship.is_lit():
			pilot.see_reef *= 0.7                      # own lamps spoil night eyes
		_reef_sight = pilot.see_reef
		sightings = eyes.look()
		_judge(0.3)
	awareness.tick(delta, [0.05, 0.05, 1.0 / patience, 0.07][awareness.level])
	_lights(delta)
	_hailing(delta)
	_command(delta)
	_gunnery(delta)

# --- seeing and judging ----------------------------------------------------------
func _judge(dt: float) -> void:
	var worst := {}
	var worst_cap := 0.0
	for s in sightings:
		var cap := _suspicion(s)
		if cap > worst_cap or (cap == worst_cap and cap > 0.0 and s.ship == quarry):
			worst_cap = cap
			worst = s
	var look_at: Ship = null
	if not worst.is_empty():
		var o: Ship = worst.ship
		var pace: float = 0.08 + 0.45 * float(worst.q) + (0.5 if awareness.level >= Awareness.SEARCHING else 0.0)
		if ship.flash > 0.0 or o.flash > 0.0:
			pace += 1.0
		if worst_cap > awareness.meter - 1.0:          # a mere light does not refresh a hot chase
			awareness.add(pace * dt, worst.pos, worst.vel.normalized() if worst.vel.length() > 0.4 else Vector3.ZERO, worst_cap)
		look_at = o
		if worst_cap >= 2.0 or awareness.level >= Awareness.SEARCHING:
			if quarry != o and (quarry == null or worst_cap >= 3.0 or not seeing(quarry)):
				quarry = o
				if worst_cap >= 3.0:
					read_traits = {}
			if quarry == o:
				read_traits.merge(worst.traits, true)
		if awareness.level == Awareness.HOSTILE and o == quarry and worst_cap >= 3.0:
			foes[o] = true
	if look_at != watching:
		watching = look_at
		spyglass.emit(watching)

## How far up the ladder this sight can push us (0 = nothing odd).
func _suspicion(s: Dictionary) -> float:
	var o: Ship = s.ship
	var t: Dictionary = s.traits
	var moving := o.speed > 0.9 or o.drift.length() > 0.9
	if dismissed.has(o):
		return 0.0
	if o is Rowboat:
		if s.d < 65.0:
			if o.is_empty():
				dismissed[o] = true
				_speak("An empty boat! They have made fools of us.")
				if quarry == o:
					quarry = null
				return 0.0
			if o.moored_to == ship or o.towed_by:
				return 1.5
			return 3.0 if alarm and _strangers(o) else (1.0 if cleared.get(o, -1.0) > Sea.time else 2.0)
		if state in ["search", "investigate"]:
			return 2.0
		return 1.0
	# A flag that changes under our eyes, or that something visible contradicts, is a lie.
	var trusted: bool = cleared.get(o, -1.0) > Sea.time and not foes.has(o)      # a prize with our own men in her
	if t.has("flag") and not trusted:
		var known = _flags.get(o)
		if known and known.flag != t.flag and Sea.time - known.at < 6.0:
			_caught(o, "She has changed her colours! She is false!")
		_flags[o] = {"flag": t.flag, "at": Sea.time}
	if ShipLookout.contradicted(t) and not trusted:
		_caught(o, "Those are no navy men!")
	if foes.has(o) and (t.has("hull") or o == quarry):
		return 3.0
	if t.get("flag", "") == "pirate":
		return 3.0
	if o.faction == ship.faction and (not moving or Sim.night_hours() >= expected.get(o, INF)):
		return 0.0                                     # ours, lying where she should
	if cleared.get(o, -1.0) > Sea.time:
		return 0.0 if not o.flash > 0.0 else 3.0
	var hits := 0
	for w in wanted:
		hits = maxi(hits, _matches(w, t))
	if hits >= 3:
		return 3.0
	if t.get("flag", "") == ship.flag:
		return 1.9 if alarm else 1.0
	# A lit ship lying quietly at anchor is only a neighbour. Dark, or making sail, she is worth the glass; both, worth a visit.
	var odd := (1.0 if moving else 0.0) + (0.0 if s.lit else 1.0)
	if alarm:
		odd = 3.0 if moving and (not s.lit or o == quarry) else odd + 1.0
	return maxf(odd, float(hits))

static func _matches(w: Dictionary, t: Dictionary) -> int:
	var n := 0
	for k in ["flag", "hull", "name"]:
		if t.has(k) and w.get(k, "") == t[k] and t[k] != "none":
			n += 1
	return n

func _strangers(o: Ship) -> bool:
	return o.people().any(func(p): return not p.clothes in ["navy", "officer"])

func _caught(o: Ship, words: String) -> void:
	if foes.has(o):
		return
	foes[o] = true
	quarry = o
	awareness.force(Awareness.HOSTILE, o.global_position)
	_speak(words)

func seeing(o: Ship) -> bool:
	return o != null and sightings.any(func(s): return s.ship == o)

func _sight_of(o: Ship) -> Dictionary:
	for s in sightings:
		if s.ship == o:
			return s
	return {}

## Anyone aboard may hear. Bells and guns carry; a report needs no eyes.
func _on_noise(ev: Dictionary) -> void:
	if not ev.kind in ["bell", "cannon", "blast", "pistol", "shout"] or ev.ship == ship or not command_alive():
		return
	if Sim.hearing(ev, ship.global_position + Vector3.UP * 6.0, ship) <= 0.0:
		return
	match ev.kind:
		"bell", "cannon", "blast":
			raise_alarm(ev.pos)
		"pistol":
			if not seeing(quarry):
				awareness.add(1.1, ev.pos, Vector3.ZERO, 2.0)
		"shout":
			awareness.add(0.3, ev.pos, Vector3.ZERO, 1.0)

## Called by noise, by signal lamps, or by a boat that brings word. `traits` is what the messenger could tell.
func raise_alarm(at: Vector3, traits := {}) -> void:
	alarm = true
	if not traits.is_empty():
		wanted.append(traits)
	if not seeing(quarry) or awareness.level < Awareness.HOSTILE:
		awareness.force(Awareness.SEARCHING, at)
		awareness.last_seen_heading = Vector3.ZERO

## The other lamp signal: all is well.
func stand_down() -> void:
	alarm = false
	awareness.calm()

func _on_level(level: int, before: int) -> void:
	level_changed.emit(level, before)
	if level >= Awareness.SEARCHING and _quarters_at < 0.0:
		_quarters_at = Sea.time + (QUARTERS if ship.anchor_down else 0.0)
	elif level == Awareness.CALM:
		_quarters_at = -1.0
	if level == Awareness.CALM:
		alarm = false
	elif level == Awareness.SEARCHING and level > before and state == "watch" and watching == null:
		alarm = true                                   # word came by lamp or by ear, not by our own eyes
	if level > before:
		match level:
			Awareness.CURIOUS: _speak("Sail there! Hand me the glass.")
			Awareness.SEARCHING: _speak("Something is wrong. Find her!")
			Awareness.HOSTILE:
				_speak("Beat to quarters! After her!")
				Sim.make_noise(ship.global_position + Vector3.UP * 5.0, "bell", ship)
				alarm = true
	elif level == Awareness.SEARCHING:
		_leg = 0
		_spot = Vector3.INF
		_speak("Where did she go? Hold this course and look.")
		lost.emit(quarry)
	elif level < Awareness.SEARCHING and state in ["search", "chase", "investigate", "salvage"]:
		_give_up()

func _speak(text: String) -> void:
	if Sea.time < _quiet_until:
		return
	_quiet_until = Sea.time + 1.5
	var who: Node3D = ship
	var p = ship.crew_jobs.get("lookout")
	if p != null and is_instance_valid(p) and p.can_act():
		who = p
	# Words reach only so far across the water. Farther off, the bell, the lamps and the spyglass speak.
	if Game.captain and Game.captain.global_position.distance_to(ship.global_position) < 170.0:
		Game.say(who, ship.ship_name, text, "shout")
	else:
		Sim.make_noise(who.global_position, "shout", who)

# --- challenge ---------------------------------------------------------------------
func _hailing(delta: float) -> void:
	var near: Ship = null
	for s in sightings:
		if s.d < HAIL_AT and not (s.ship is Rowboat and s.ship.is_empty()):
			if near == null or s.ship == watching:
				near = s.ship
	can_be_hailed = near != null
	if not _ask.is_empty():
		_ask.t -= delta
		if not is_instance_valid(_ask.ship) or not seeing(_ask.ship):
			if _ask.t < -10.0:
				_ask = {}
		elif _ask.t <= 0.0:
			_unanswered(_ask.ship)
		return
	var o := watching
	if o and near == o and awareness.level in [Awareness.CURIOUS, Awareness.SEARCHING] and not foes.has(o) and cleared.get(o, -1.0) < Sea.time and _suspicion(_sight_of(o)) > 0.0:
		_ask = {"ship": o, "t": 16.0, "tries": 0}
		_put_question(o)

func _put_question(o: Ship) -> void:
	var text := "What ship is that? Give the signal for tonight!"
	challenge.emit(o, text)
	_quiet_until = 0.0
	_speak(text)

func _unanswered(o: Ship) -> void:
	_ask.tries += 1
	if _ask.tries == 1:
		_ask.t = 12.0
		awareness.add(1.0, o.global_position, Vector3.ZERO, 2.6)
		_quiet_until = 0.0
		_speak("Answer, or we fire!")
		challenge.emit(o, "Answer, or we fire!")
	else:
		_ask = {}
		_caught(o, "No answer. Open fire!")

## Answer the challenge from `from` (default: the player's ship). `answer`: "signal_tonight" is tonight's true signal;
## "navy", "merchant" or "bluff" is a story that only holds if nothing visible contradicts it, and only once.
## Returns true if they believe it.
func hail(answer: String, from: Ship = null) -> bool:
	var o := from if from else (_ask.get("ship") as Ship if not _ask.is_empty() else Game.player_ship)
	if o == null or not can_be_hailed or foes.has(o):
		return false
	var s := _sight_of(o)
	var t: Dictionary = s.get("traits", {})
	var tries: int = _ask.get("tries", 0)
	_ask = {}
	_quiet_until = 0.0
	if ShipLookout.contradicted(t):
		_caught(o, "Those are no navy men!")
		return false
	if answer == SIGNAL_ID:
		_clear(o, 400.0)
		_speak("Signal is good. Pass, friend.")
		return true
	var shows: String = t.get("flag", "none")
	var fits: bool = shows == answer or (answer == "bluff" and shows in ["navy", "merchant", "none"])
	if fits and tries == 0 and not alarm and s.get("lit", false):
		_clear(o, 75.0)                                # good enough for now; they will ask again
		_speak("Very well. Keep clear of the anchorage.")
		return true
	awareness.add(1.2, o.global_position, Vector3.ZERO, 2.9)
	_ask = {"ship": o, "t": 9.0, "tries": 1}
	_speak("That is not the signal. Heave to!")
	return false

func _clear(o: Ship, seconds: float) -> void:
	cleared[o] = Sea.time + seconds
	awareness.floor_level = Awareness.CALM
	alarm = false
	awareness.calm()
	if quarry == o:
		quarry = null

# --- finding her again ---------------------------------------------------------------
## Out of sight she lights the big lantern and swings it; now and then a rocket over the place she would search next.
func _lights(delta: float) -> void:
	var looking := state in ["search", "investigate"] and not ship.anchor_down and not seeing(quarry) and awareness.level >= Awareness.SEARCHING \
		and Sea.time - _lost_at > 14.0 and Sim.ambient_light < 0.4 and ship.free_hands() > 0
	if looking and _lamp == null:
		_lamp = SearchLight.rig(ship)
		_lamp.sweep = randf() * TAU
	elif not looking and _lamp != null and (state in ["chase", "home", "watch", "board"] or awareness.level < Awareness.SEARCHING):
		_lamp.queue_free()
		_lamp = null
	if state != "search" or rockets <= 0 or quarry == null or seeing(quarry) or ship.anchor_down or awareness.last_seen_heading == Vector3.ZERO:
		return
	_rocket_t -= delta
	if _rocket_t <= 0.0:
		_rocket_t = 55.0
		rockets -= 1
		var over := _reckoned()
		var to := (over - ship.global_position) * Vector3(1, 0, 1)
		over = ship.global_position + to.limit_length(330.0)       # as far as a rocket carries
		Flare.launch(ship, over)
		_speak("Rocket! Light up the water!")
		rocket.emit(over)

## Where she would be by now if she held her course.
func _reckoned() -> Vector3:
	return _in_sea(awareness.last_seen_pos + awareness.last_seen_heading * minf(_lost_pace * (Sea.time - _lost_at), 420.0))

# --- commanding ----------------------------------------------------------------------
func _go(s: String) -> void:
	if s != state:
		state = s
		state_changed.emit(s)

func _command(delta: float) -> void:
	pilot.blood_up = false
	pilot.ignore = null
	if ship.aground and not stationary:
		pilot.heave_to()
		if ship.kedge_left <= 0.0:
			_work += delta
			if _work > 25.0:                           # sound round the hull, get the boats out, then haul
				_work = 0.0
				ship.kedge()
		return
	if stationary:
		return
	var level := awareness.level
	if state == "watch":
		if level >= Awareness.SEARCHING:
			_go("weigh")
		return
	if state == "weigh":
		if ship.anchor_down:
			if not ship.weighing:
				ship.anchor_down = false
			if level < Awareness.CURIOUS:
				ship.anchor_down = true
				_go("watch")
			return
		_go("search")
	if state == "home":
		if level >= Awareness.SEARCHING:
			_go("search")
		else:
			_sail_home(delta)
			return
	if state == "board":
		_board(delta)
		return
	if state == "salvage":
		_pick_up(delta)
		return
	if level == Awareness.HOSTILE and seeing(quarry):
		_go("chase")
		_chase(delta)
		return
	if state == "chase":
		_go("search")
		_lost_at = Sea.time
		_rocket_t = 20.0
		_leg = 0
		_spot = Vector3.INF
	_search(delta)

func _chase(delta: float) -> void:
	var s := _sight_of(quarry)
	if s.is_empty():
		return
	var d: float = s.d
	_lost_pace = s.vel.length()
	if d > 130.0 and _tempted():
		return
	var gap := 1e9
	if d < 60.0:
		gap = ShipContact.closest(ship, quarry).gap
	if Sea.time > _hooks_after and gap < 7.0 and (s.vel - ship.velocity_world()).length() < 4.0 and not quarry is Rowboat:
		ship.grapple(quarry)
		_go("board")
		_work = 0.0
		_fought = Sea.time
		_searched = 0.0
		_party_sent = false
		_speak("Grapples away! Boarders, make ready!")
		return
	pilot.ignore = quarry
	pilot.blood_up = d < 230.0
	if pilot.blood_up:
		pilot.see_reef = minf(pilot.see_reef, _reef_sight * 0.6)     # all eyes are on the prize
	var aim: Vector3 = s.pos
	var pace := 1.0
	if d > 70.0:
		var lead := minf(d / maxf(ship.speed, 3.0), 25.0) * 0.7
		aim += s.vel * lead
	else:
		# Range up on the nearer side and match her.
		var right := quarry.right_flat()
		var side := signf((ship.global_position - s.pos).dot(right))
		aim += right * side * (ship.layout.half_beam_max + quarry.layout.half_beam_max + 1.0) + s.vel * 3.0
		var behind: float = (s.pos - ship.global_position).dot(quarry.forward_flat()) * signf(quarry.forward_flat().dot(ship.forward_flat()))
		if behind < 16.0:
			pace = clampf(0.5 + (s.vel.length() + behind * 0.12 - ship.speed) * 0.4, 0.05, 1.0)
	pilot.steer_to(aim, delta, pace)

## Floating goods within easy reach are hard to sail past.
func _tempted() -> bool:
	var c := eyes.nearest_cargo(130.0)
	if c == null or c.kind == "planks" or _cargo_seen.has(c):
		return false
	_cargo_seen[c] = true
	if _spent >= greed:
		return false
	_salvage = c
	_work = 0.0
	_speak("Cargo in the water! Pick it up, lads, quick.")
	_go("salvage")
	return true

func _pick_up(delta: float) -> void:
	_work += delta
	if _hoist > 0.0:                                   # sails backed, tackles over the side
		_hoist -= delta
		pilot.heave_to()
		ship.speed *= 1.0 - 0.35 * delta
		if _hoist <= 0.0:
			_go("search")
		return
	if not is_instance_valid(_salvage) or _work > 75.0:
		_go("search")
		return
	var d := (_salvage.global_position - ship.global_position).length()
	if d > ship.layout.length * 0.6:
		pilot.steer_to(_salvage.global_position, delta, clampf(d / 90.0, 0.25, 1.0))
		return
	_spent += 1
	_salvage.queue_free()
	_salvage = null
	_hoist = 7.0

## Down the last heading first, then wider and wider. Lights and flotsam are clues.
func _search(delta: float) -> void:
	var clue := {}
	for s in sightings:
		if _suspicion(s) >= 2.0 and s.ship != quarry:
			clue = s
	if quarry and seeing(quarry) and not dismissed.has(quarry):
		clue = _sight_of(quarry)
	if not clue.is_empty():
		_go("investigate")
		pilot.steer_to(clue.pos, delta, 0.9)
		return
	_go("search")
	var c := eyes.nearest_cargo(90.0)
	if c and not _cargo_seen.has(c) and c.kind != "planks":
		_cargo_seen[c] = true
		var line := (c.global_position - awareness.last_seen_pos) * Vector3(1, 0, 1)
		awareness.add(0.35, c.global_position, line.normalized() if line.length() > 25.0 else awareness.last_seen_heading, 2.5)
		_leg = 0
		_spot = Vector3.INF
	if _spot == Vector3.INF:
		_spot = _next_spot()
	if pilot.steer_to(_spot, delta, 0.85) < 45.0:
		_leg += 1
		_spot = _next_spot()

func _next_spot() -> Vector3:
	var h := awareness.last_seen_heading
	var from := awareness.last_seen_pos
	if h == Vector3.ZERO:                              # heard, not seen: circle the place
		return _in_sea(from + Vector3.FORWARD.rotated(Vector3.UP, _leg * 1.9) * (30.0 + 70.0 * _leg))
	if _leg == 0:                                      # dead reckoning first: a quarry who holds her course is found
		return _in_sea(_reckoned() + h * 60.0)
	var swing: float = [0.0, 0.0, 0.6, -0.6, 1.2, -1.2, 2.2, -2.2][mini(_leg, 7)]
	return _in_sea(from + h.rotated(Vector3.UP, swing) * (90.0 + 110.0 * _leg))

func _in_sea(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -Sea.WORLD_HALF.x + 60, Sea.WORLD_HALF.x - 60), 0, clampf(p.z, -Sea.WORLD_HALF.y + 60, Sea.WORLD_HALF.y - 60))

func _give_up() -> void:
	_speak("She is gone. Take us home.")
	_report_due = not read_traits.is_empty()
	gave_up.emit(read_traits)
	foes.clear()                                       # without a report to match, a face in the crowd again
	if not read_traits.is_empty():
		wanted.append(read_traits.duplicate())
	quarry = null
	alarm = false
	_spent = 0
	rockets = maxi(rockets, 2)
	_go("home")

func _sail_home(delta: float) -> void:
	if pilot.steer_to(home, delta, 0.8) < 70.0:
		pilot.heave_to()
		if ship.speed < 1.5:
			ship.anchor_down = true
			if _report_due:
				_report_due = false
				Sim.file_report(read_traits, home_name, ship.ship_name)
			read_traits = {}
			_go("watch")

# --- guns ------------------------------------------------------------------------------
func _gunnery(delta: float) -> void:
	for side in guns_ready.keys():
		guns_ready[side] -= delta
		if guns_ready[side] <= 0.0:
			guns_ready.erase(side)
			_fire(side)
	if Sea.time < _quarters_at:
		return
	if awareness.level < Awareness.HOSTILE or state in ["board", "salvage"] or not seeing(quarry):
		return
	var s := _sight_of(quarry)
	if s.is_empty() or s.d > CHASER_AT or s.d < 14.0:
		return
	for g in ship.guns:
		var side := ShipGuns.side(g)
		if guns_ready.has(side) or not ship.guns[g].loaded or ship.powder <= 0 or ShipGuns.hands(ship, g) <= 0.0:
			continue
		if ShipGuns.bears(ship, g, s.pos) and (side == "chaser" or s.d < 210.0):
			guns_ready[side] = 4.0
			guns_warning.emit(side, 4.0)
			Game.fx.emit("linstock", ship.mark(g) + Vector3.UP * 1.2, 4.0)
			_speak("Bow gun, make ready!" if side == "chaser" else "Run out the guns!")
			return

## First ball across the bow, then at the rigging, and only a cripple is hulled above the water. They want the prize.
func _fire(side: String) -> void:
	var s := _sight_of(quarry)
	if s.is_empty():
		return
	var guess: float = s.d * (0.03 if s.lit else 0.05)        # judging range at night is hard
	for g in ship.guns:
		if ShipGuns.side(g) != side:
			continue
		var t := ShipGuns.flight_time(s.d)
		var aim: Vector3 = s.pos + s.vel * t
		aim += Vector3(randfn(0.0, guess), 0, randfn(0.0, guess))
		if _shots == 0:
			aim += s.vel.normalized() * 22.0 if s.vel.length() > 1.0 else Vector3.FORWARD * 22.0
		elif quarry is Rowboat:
			aim += Vector3.UP * 0.3
		elif quarry.sail_damage < 0.7:
			aim += Vector3.UP * (quarry.weather_deck() + 4.0)
		else:
			aim += Vector3.UP * 0.9
		if ship.fire_gun(g, aim):
			_shots += 1

# --- boarding ----------------------------------------------------------------------------
func _board(delta: float) -> void:
	pilot.heave_to()
	if quarry == null or not is_instance_valid(quarry) or quarry.gone or ship.grappled != quarry:
		_hooks_after = Sea.time + 25.0
		_go("search")
		return
	awareness.force(Awareness.HOSTILE, quarry.global_position)
	_work += delta
	var gap: float = ShipContact.closest(ship, quarry).gap
	if not _party_sent and _work > 5.0 and gap < 2.5:
		_party_sent = true
		_party = _choose_party()
		boarding.emit(quarry, _party)
		_speak("Board her!")
		for i in _party.size():
			cross(_party[i], quarry, i)

	elif _party_sent:
		_hold_prize(delta)

## Whoever yields is tied. When nobody is left standing they go through her room by room, and then she is theirs.
func _hold_prize(delta: float) -> void:
	_party = _party.filter(func(p): return is_instance_valid(p) and p.can_act() and p.ship == quarry)
	if _party.is_empty():
		if _work > 40.0:                               # beaten off: think twice before sending more
			ship.cast_off()
		return
	for p in quarry.people():
		if p.faction == _party[0].faction or p.dead or p.bound:
			continue
		var near := _party.any(func(m): return m.global_position.distance_to(p.global_position) < 5.0)
		if (p.get("surrendered") or p.unconscious > 0.0) and near and p != Game.captain:
			Bonds.tie(p)
		elif _party.any(func(m): return m.awareness.level >= Awareness.HOSTILE and m.foe == p) or p.can_act() and p.weapon_out:
			_fought = Sea.time
	if Sea.time - _fought < 8.0:
		return
	var before := int(_searched / 12.0)
	_searched += delta
	var rooms: Array = quarry.layout.rooms.keys()
	if int(_searched / 12.0) != before or _searched <= delta:
		for i in _party.size():
			var r: Dictionary = quarry.layout.rooms[rooms[(before + i) % rooms.size()]]
			var mid: Vector3 = r.aabb.get_center()
			_party[i].order_to(quarry.nav.nearest_pos(Vector3(mid.x, r.floor, mid.z)))
	if _searched > 12.0 * rooms.size() + 12.0:
		_speak("She's ours. Two hands stay with the prize. Cast off!")
		for i in range(2, _party.size()):
			cross(_party[i], ship, i)
		for i in mini(2, _party.size()):
			_party[i].post = quarry.layout.marks[["helm", "lookout"][i]]
			_party[i].home = quarry
			_party[i].stay_put()
		quarry.sail_set = 0.0
		quarry.anchor_down = true
		ship.cast_off()
		cleared[quarry] = Sea.time + 400.0
		taken.emit(quarry)
		awareness.floor_level = Awareness.CALM
		_give_up()
		wanted.clear()
		awareness.calm()

## The night went on without her: back at her berth with her anchor down.
func rest() -> void:
	ship.cast_off()
	ship.sail_set = 0.0
	ship.anchor_down = true
	guns_ready.clear()
	foes.clear()
	quarry = null
	alarm = false
	wanted.clear()
	awareness.floor_level = Awareness.CALM
	awareness.calm()
	_go("watch")

func _choose_party() -> Array:
	var out: Array = []
	for p in ship.people():
		if p is Npc and p.can_act() and p.role in ["marine", "guard", "sailor"] and not p in [ship.crew_jobs.get("helm"), ship.crew_jobs.get("lookout")]:
			out.append(p)
	out.sort_custom(func(a, b): return a.role == "marine" and b.role != "marine")
	return out.slice(0, 4)

## Swing a person across to the nearest clear deck of another ship. Works for anyone.
static func cross(p: Person, to: Ship, index := 0) -> void:
	if p.has_method("board"):
		p.call("board", to)
		return
	var from_ship := p.ship
	if from_ship == null:
		return
	var here := to.to_local(p.global_position)
	var land := to.nav.nearest_pos(Vector3(signf(here.x) * to.layout.half_beam_max * 0.55, to.weather_deck(), clampf(here.z, -to.layout.length * 0.3, to.layout.length * 0.3) + index * 1.2 - 1.8))
	p.climbing = true
	var tw := p.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_interval(index * 0.7)
	var start := p.global_position
	tw.tween_method(func(k: float):
		if k <= 0.02:
			start = p.global_position
		var end := to.to_global(land)
		p.global_position = start.lerp(end, k) + Vector3.UP * sin(k * PI) * 1.8, 0.0, 1.0, 1.4)
	tw.tween_callback(func():
		p.climbing = false
		Sim.make_noise(p.global_position, "land", p))

# --- hands -----------------------------------------------------------------------------------
## Law 3: an empty post stays empty until somebody walks there. Fill the ones that matter first.
func _man_posts() -> void:
	var jobs: Array = ["lookout"]
	if ship.flood_total() > 0.0 and ship.job_mark("pump") != "":
		jobs.append("pump")
	if not stationary:
		jobs += ["helm", "sails"]
		if awareness.level >= Awareness.SEARCHING:
			jobs += ["chaser", "gun_p", "gun_s"].filter(func(g): return ship.guns.has(g))
	ship.muster(jobs, "navy" if ship.faction == "navy" else "free")

## The cable parts: half a minute to notice, call hands and let go the second anchor. Busy hands cannot.
func _on_cable_cut() -> void:
	await get_tree().create_timer(15.0, true, true).timeout
	if command_alive() and not ship.anchor_down and state == "watch":
		_speak("We are adrift! Second anchor, lively!")
		await get_tree().create_timer(20.0, true, true).timeout
		if command_alive() and state == "watch":
			ship.drop_second_anchor()
