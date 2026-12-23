class_name Npc extends Person
## A person with a post, a job, ears, eyes, doubts and a wish to live.
## The parts: Perception (eyes, ears), Mood (fear, drink), Travel (walking, climbing, swimming), Parley (challenges),
## Errands (news and alarms), Brawler (fighting), Searcher, Gossip. This file decides which of them acts.

signal challenged(npc: Npc, options: Array)
signal mode_changed(mode: String)

const ROLES := {
	"guard": {"clothes": "navy", "outfit": "navy", "weapon": "cutlass", "nerve": 0.55, "title": "Guard"},
	"marine": {"clothes": "navy", "outfit": "marine", "weapon": "musket", "nerve": 0.8, "title": "Marine"},
	"officer": {"clothes": "officer", "outfit": "officer", "weapon": "pistol", "nerve": 0.95, "title": "Lieutenant"},
	"captain": {"clothes": "officer", "outfit": "navy_captain", "weapon": "pistol", "nerve": 0.85, "title": "Captain"},
	"cook": {"clothes": "navy", "outfit": "cook", "weapon": "cutlass", "nerve": 0.25, "title": "Cook"},
	"sailor": {"clothes": "navy", "outfit": "navy", "weapon": "cutlass", "nerve": 0.45, "title": "Sailor"},
	"sleeper": {"clothes": "navy", "outfit": "navy", "weapon": "cutlass", "nerve": 0.45, "title": "Sailor"},
	"prisoner": {"clothes": "prisoner", "outfit": "prisoner", "weapon": "none", "nerve": 0.0, "title": "Prisoner"},
	"crew": {"clothes": "pirate", "outfit": "pirate", "weapon": "cutlass", "nerve": 0.75, "title": "Sailor"},
}
const WALK := 1.35
const BRISK := 2.1
const RUN := 3.6
const CRY_AGAIN := 14.0
const KEEPS_AT_IT := 5.0                   ## seconds before a foe out of sight counts as lost, longer for a head in the water

var role := "guard"
var title := "Guard"
var awareness := Awareness.new()
var post := Vector3.ZERO                   ## ship-local home position
var home: Ship                             ## the ship this person belongs to
var routine: Array = []                    ## see docs/CONTRACTS.md
var items := {}
var knows := {}
var believes := ""                         ## who it thinks the stranger in front of it is
var acquaintances: Array[Person] = []      ## people it knows by sight although they are not of its faction
var wanted := {}                           ## description of the intruder: only traits read or told
var alarm_known := false:                  ## knows something is wrong aboard
	set(v):
		alarm_known = v
		if not v:
			heard_bell = false
			errands.forget()
var heard_bell := false
var surrendered := false
var held_by: Person
var unsettled := 0.0                       ## seconds of being jumpy after a scare
var foe: Person
var quarry: Person                         ## the stranger being watched right now
var clue := Vector3.ZERO                   ## ship-local (or world when ashore) place of the last clue
var mode := "routine"
var mode_time := 0.0
var job := ""
var said := {}                             ## {meaning, time}: what the last utterance meant to those who understood it
var wind_up := 0.0                         ## 0..1 while a blow or shot is coming
var voice := ""                            ## which set of lines to prefer
var nerve := 0.5
var weapon := "none"
var model: Node3D

var perception := Perception.new(self)
var mood := Mood.new(self)
var travel := Travel.new(self)
var parley := Parley.new(self)
var errands := Errands.new(self)
var brawler := Brawler.new(self)
var searcher := Searcher.new(self)
var _path := PackedVector3Array()
var _think := 0.0
var _speak_at := -9.0
var _cried_at := -99.0                     ## last alarm shout of this person
var _step_at := -9.0                       ## when the ladder last moved
var _rest := 0
var _order := {}
var _order_left := INF
var _entry := {}
var _patrol := 0
var _spot := Vector3.ZERO
var _spot_for := Vector3.INF
var _pause := 0.0
var _repath := 0.0
var _glance := 0.0
var _look := Vector3.ZERO                  ## parent-local direction to face while standing
var _base_look := Vector3.ZERO

static func make(r: String, s: Ship, at: Variant, called: String) -> Npc:
	var n := Npc.new()
	n.setup(r, s, at, called)
	return n

func setup(r: String, s: Ship, at: Variant, called: String) -> void:
	role = r
	var d: Dictionary = ROLES[r]
	person_name = called
	title = called
	clothes = d.clothes
	weapon = d.weapon
	nerve = d.nerve
	voice = "officer" if r == "captain" else r
	faction = {"prisoner": "prisoner", "crew": "crew"}.get(r, "navy")
	home = s
	name = called.validate_node_name()
	s.add_child(self, true)
	ship = s
	var p: Vector3 = s.layout.marks[at] if at is String else at
	post = s.nav.nearest_pos(p)
	position = post + Vector3.UP * 0.05
	_dress(d.outfit)
	if r == "sleeper":
		routine = [{"from": 0.0, "to": 24.0, "at": at, "do": "sleep"}]
		travel.lie_down(p)
	reset_physics_interpolation()

func _dress(outfit: String) -> void:
	model = PersonModel.create(outfit, hash(person_name))
	add_child(model)

func _ready() -> void:
	super()
	add_to_group("visible_thing")
	add_to_group("interactable")
	_think = randf() * 0.2
	awareness.changed.connect(_on_step)
	Sim.noise.connect(perception.hear)
	hurt.connect(_on_hurt)
	downed.connect(func(_d, _b): _release_job())

func is_officer() -> bool:
	return role == "officer" or role == "captain"

var sober: float:
	get: return 1.0 - drunk

# --- speech ----------------------------------------------------------------------
func say(text: String, kind := "voice", meaning := "") -> void:
	if text == "" or dead or unconscious > 0.0:
		return
	said = {"meaning": meaning, "time": Sea.time}
	_speak_at = Sea.time
	if kind == "shout" and model:
		model.play("shout")
	Game.say(self, title, text, kind)

## A stock line. People do not all talk at once: a remark is swallowed if somebody close by has just spoken.
func speak(key: String, kind := "voice", meaning := "") -> void:
	var hush := 0.0 if meaning != "" else (0.6 if _step_at == Sea.time else 2.2)
	for p in Senses.people() if hush > 0.0 else []:
		if p != self and p is Npc and Sea.time - p._speak_at < hush and p.faction == faction and p.global_position.distance_squared_to(global_position) < 200.0:
			return
	var line := Barks.pick(key, voice, faction == "crew")
	if line == "" and meaning != "":
		said = {"meaning": meaning, "time": Sea.time}      # the shout still carries, the words were heard already
		Sim.make_noise(global_position, kind, self)
	else:
		say(line, kind, meaning)

## Can words be made out between these two, or only that somebody is shouting?
func within_words(p: Person) -> bool:
	if p.ship != ship or ship == null:
		return p.global_position.distance_to(global_position) < 25.0
	var mine := ship.room_at(global_position)
	var theirs := ship.room_at(p.global_position)
	return mine == theirs or not ship.is_indoors(global_position) and not ship.is_indoors(p.global_position) or p.global_position.distance_to(global_position) < 5.0 and ship.sound_loss(global_position, p.global_position) < 3.0

func quiet_for(seconds: float) -> bool:
	return Sea.time - _speak_at > seconds

# --- the ladder --------------------------------------------------------------------
func _on_step(level: int, before: int) -> void:
	_step_at = Sea.time
	if not can_act() or faction == "prisoner":
		return
	if level > before:
		match level:
			Awareness.CURIOUS:
				speak(perception.reason)
			Awareness.SEARCHING:
				if not alarm_known and quiet_for(1.5):
					speak("search")
			Awareness.HOSTILE:
				foe = quarry
				wanted.merge(perception.last_read, true)
				alarm_known = true
				weapon_out = weapon != "none"
				awareness.floor_level = Awareness.CURIOUS
				if Sea.time - _cried_at < CRY_AGAIN:
					return                                 # everybody has heard that already
				_cried_at = Sea.time
				speak("hostile_false" if perception.judged.get("fits", false) else ("hostile" if before < 3 and not heard_bell else "hostile_again"), "shout", "alarm")
	elif before == Awareness.HOSTILE and foe and Sea.time - _cried_at > CRY_AGAIN * 0.5:
		speak("lost", "shout", "alarm")
	if level == Awareness.CALM:
		weapon_out = false

func set_clue(world_pos: Vector3) -> void:
	clue = home.to_local(world_pos) if home else world_pos

func clue_world() -> Vector3:
	return home.to_global(clue) if home else clue

## Somebody tells this person something: {what, place (local to home), traits}.
func learn(news: Dictionary, by: Person) -> void:
	var fresh := not alarm_known
	alarm_known = true
	wanted.merge(news.get("traits", {}), true)
	awareness.floor_level = Awareness.CURIOUS
	if awareness.level < Awareness.SEARCHING:
		clue = news.get("place", clue)
		awareness.force(Awareness.SEARCHING, clue_world())
	if fresh:
		errands.on_news(news, by)

func calm_down() -> void:
	awareness.calm()
	quarry = null
	foe = null
	weapon_out = false
	unsettled = 150.0

# --- being asked, told and handled -----------------------------------------------------
func challenge(target: Person) -> void:
	parley.begin(target)

func answer(id: String) -> bool:
	return parley.answer(id)

func order_to(local_pos: Vector3, then := "stand") -> void:
	_order = {"at": local_pos, "do": then}
	_order_left = 90.0 if faction == "navy" else INF

func stay_put() -> void:
	_order = {"at": position, "do": "stand"}
	_order_left = INF

func dismiss() -> void:
	_order = {}

func follow(who: Person) -> void:
	travel.leader = who

## Go over to another ship and treat it as one's own ground: whoever does not belong there is an intruder.
func board(s: Ship) -> void:
	routine = []
	_order = {}
	alarm_known = true
	home = s
	travel.leader = null
	travel.leap(s)
	post = s.nav.nearest_pos(Vector3(0, s.layout.floors[0].y, 0))
	clue = post
	awareness.force(Awareness.SEARCHING, s.to_global(post))

func climb(s: Ship, points: Array) -> void:
	travel.climb(s, points)

func give(item: String, count := 1) -> void:
	items[item] = items.get(item, 0) + count

func oddity() -> Dictionary:
	if carried_by or hidden_in:
		return {}
	if dead:
		return {"what": "body, dead", "weight": 1.0}
	if unconscious > 0.0:
		return {"what": "body", "weight": 0.8}
	if bound and faction != "prisoner":
		return {"what": "bound man", "weight": 0.9}
	if asleep and mode != "sleep":
		return {"what": "asleep on watch", "weight": 0.2}
	return {}

func interact_prompt(who: Person) -> String:
	if dead or unconscious > 0.0 or asleep or bound:
		return ""
	if surrendered and faction != who.faction:
		return "Tie him up" if errands.questioned else "Make him talk"
	return ""

func interact_time() -> float:
	return 1.8 if surrendered and errands.questioned else 0.0

func interact(who: Person) -> void:
	if interact_prompt(who) == "":
		return
	if errands.questioned:
		bound = true
	else:
		errands.confess()

## Something held out by hand: a bottle or a paper.
func offer(item: String, who: Person) -> bool:
	if not can_act() or faction != "navy" or awareness.level > 2:
		return false
	match item:
		"rum":
			if is_officer() or drunk > 0.8 or alarm_known:
				return false
			if parley.target == who:
				parley.settle("rum")
			else:
				mood.offered(who)
			return true
		"transfer_order":
			if parley.target != who:
				parley.begin(who)
			return parley.answer("transfer_order")
	return false

## An arm round the neck. Struggling is up to the one who holds on; a free man shouts.
func on_grabbed(who: Person) -> void:
	held_by = who
	_path.clear()

func on_released(who: Person) -> void:
	held_by = null
	if can_act():
		perception.recognise(who)

# --- each tick ----------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	mode_time += delta
	_settle_in()
	_body_clock(delta)
	if held_by:
		wish = Vector3.ZERO
	elif can_act() and not climbing:
		_think -= delta
		if _think <= 0.0:
			var dt := 0.1 if awareness.level > 0 or swimming else 0.2
			_think += dt
			perception.look(dt)
			mood.tick(dt)
			_set_mode(_decide())
		wish = Vector3.ZERO
		wind_up = 0.0
		blocking = false
		awareness.tick(delta, 0.05 if unsettled <= 0.0 else 0.03)
		_act(delta)
	elif climbing:
		travel.climb_tick(delta)
	else:
		wish = Vector3.ZERO
		wind_up = 0.0
	_move_cheaply(delta)
	if model and is_visible_in_tree():
		model.update_motion(self, delta)

## Standing still on a deck needs no collision work: we are the ship's child and ride along.
func _move_cheaply(delta: float) -> void:
	if asleep and climbing:
		return
	if wish == Vector3.ZERO and on_floor and not climbing and not carried_by and ship and staggered <= 0.0 and dazzled <= 0.0 and _push == Vector3.ZERO:
		_rest += 1
		if _rest > 5 and (_rest + get_index()) % 20 != 0:
			velocity = Vector3.ZERO
			wet = maxf(0.0, wet - delta)
			return
	else:
		_rest = 0
		if on_floor and ship and not climbing and not swimming and staggered <= 0.0 and _push == Vector3.ZERO and get_parent() == ship and travel.glide(delta):
			wet = maxf(0.0, wet - delta)
			return
	move(delta)

func _body_clock(delta: float) -> void:
	unsettled = maxf(0.0, unsettled - delta)
	drunk = maxf(0.0, drunk - delta / (900.0 if not asleep else 600.0))
	if asleep and mode == "sleep" and drunk < 0.3 and current_entry().get("do", "") != "sleep" and _order.is_empty():
		asleep = false
		travel.get_up()
	if unconscious > 0.0 and not dead:
		unconscious = maxf(0.0, unconscious - delta)
		if unconscious == 0.0:
			come_round()

func come_round() -> void:
	unconscious = 0.0
	if bound:
		return
	speak("woke_hurt")
	unsettled = 300.0
	fear = minf(1.0, fear + 0.2)
	set_clue(global_position)
	errands.news = {"what": "intruder", "place": clue, "traits": wanted.duplicate()}
	learn(errands.news, null)

func wake(kind := "") -> void:
	if not asleep or drunk > 0.75:
		return
	asleep = false
	travel.get_up()
	mood.groggy = 6.0
	unsettled = maxf(unsettled, 60.0)
	if kind == "" and quiet_for(30.0):
		speak("notice_heard")

func _set_mode(m: String) -> void:
	if m == mode:
		return
	if mode == "challenge":
		parley.drop()
	mode = m
	mode_time = 0.0
	_path.clear()
	_pause = 0.0
	if model:
		model.set_pose("")
	if m != "routine" and m != "talk":
		_release_job()
	mode_changed.emit(m)

func _decide() -> String:
	if swimming:
		return "swim"
	if surrendered:
		return "yield"
	if mood.panic > 0.0:
		return "panic"
	if foe and (not is_instance_valid(foe) or foe.dead or foe.unconscious > 0.0 or foe.bound or (foe is Npc and foe.surrendered)):
		foe = null
		speak("victory")
		awareness.meter = 2.0
	if awareness.level == Awareness.HOSTILE and foe == null and awareness.since_clue > 1.0:
		awareness.meter = 2.2 - 0.1
	if foe and awareness.level == Awareness.HOSTILE:
		if not perception.saw(foe, KEEPS_AT_IT * (2.0 if foe.swimming else 1.0)):
			awareness.meter = 2.1                      # out of sight: back to searching
			awareness.tick(0.0)
			searcher.begin()
		elif brawler.wants_out():
			return "flee" if not surrendered else "yield"
		elif errands.active() and global_position.distance_to(foe.global_position) > 4.0:
			return "errand"
		else:
			return "fight"
	if _works_the_ship():
		return "order" if not _order.is_empty() else "routine"
	if errands.active():
		return "errand"
	if mood.fire_seen():
		return "fire"
	if travel.leader and awareness.level < Awareness.HOSTILE and faction != "navy":
		return "follow"
	if parley.active():
		return "challenge"
	if awareness.level >= Awareness.SEARCHING:
		return "search" if fear < 0.75 or is_officer() else "huddle"
	if perception.patient:
		return "tend"
	if awareness.level == Awareness.CURIOUS and (awareness.since_clue < 9.0 or mode == "look" and mode_time < 9.0) and not (alarm_known and awareness.since_clue > 9.0):
		return "look"
	if not _order.is_empty():
		return "order"
	if fear > 0.6 and not is_officer():
		return "huddle"
	if mood.wants_drink():
		return "drink"
	if Gossip.engaged(self):
		return "talk"
	return "routine"

func _act(delta: float) -> void:
	match mode:
		"swim": travel.swim_home(delta)
		"yield": errands.yield_tick(delta)
		"panic": mood.panic_tick(delta)
		"fight": brawler.tick(delta)
		"flee": brawler.flee_tick(delta)
		"errand": errands.tick(delta)
		"fire": mood.fire_tick(delta)
		"follow": travel.follow_tick(delta)
		"challenge": parley.tick(delta)
		"search": searcher.tick(delta)
		"look": _look_tick(delta)
		"tend": searcher.tend_tick(delta)
		"order": _order_tick(delta)
		"huddle": mood.huddle_tick(delta)
		"drink": mood.drink_tick(delta)
		"talk": Gossip.tick(self, delta)
		_: _routine_tick(delta)

## Curious: stop, turn, and after a moment take a few steps to see better.
func _look_tick(_delta: float) -> void:
	look_toward(clue_world())
	if mode_time > 1.6 and mode_time < 6.0 and _path.is_empty() and awareness.level > 0:
		var d := clue - home_local()
		if d.length() > 2.5 and not mood.refuses(clue_world()):
			travel.path_to(home_local() + d.limit_length(3.5))
	if mode_time > 6.5 and awareness.since_clue > 4.0:
		if not alarm_known and quiet_for(3.0):
			speak("look_nothing")
		awareness.meter = minf(awareness.meter, 0.2)
		quarry = null
	walk(WALK)

func home_local() -> Vector3:
	return home.to_local(global_position) if home else global_position

# --- walking -------------------------------------------------------------------------
## Go somewhere on this ship and stay a while. False if there is no way there.
func go_to(local_pos: Vector3) -> bool:
	if ship == null:
		return false
	home = home if home else ship
	_order = {"at": local_pos, "do": "stand"}
	_order_left = 60.0
	_set_mode("order")
	return travel.path_to(local_pos)

## Someone placed by hand rather than by `make` takes the ship under their feet as home.
func _settle_in() -> void:
	if home == null and ship and on_floor:
		home = ship
		post = home.nav.nearest_pos(position)

func arrived() -> bool:
	return _path.is_empty()

func walk(speed: float) -> void:
	travel.step(speed)

func look_toward(world_pos: Vector3) -> void:
	if _path.is_empty():
		face(world_pos - global_position, 0.14)

# --- the day's work --------------------------------------------------------------------
const NOTHING := {}

func current_entry() -> Dictionary:
	var h := Sim.night_hours()
	for e in routine:
		if h >= e.get("from", 0.0) and h < e.get("to", 24.0):
			return e
	return NOTHING

func _routine_tick(delta: float) -> void:
	var e := current_entry()
	if not is_same(e, _entry):
		_entry = e
		_patrol = 0
		_path.clear()
		_release_job()
	var at: Vector3 = post
	if e.has("at"):
		at = home.layout.marks[e.at] if e.at is String else e.at
	_do_work(e.get("do", "stand"), at, e, delta)

func _do_work(what: String, at: Vector3, e: Dictionary, delta: float) -> void:
	if ship != home or home == null:
		_idle(delta)
		return
	if what == "patrol" and not e.get("points", []).is_empty():
		var pts: Array = e.points
		var p: Variant = pts[_patrol % pts.size()]
		at = home.layout.marks[p] if p is String else p
		if _near(at):
			_pause += delta
			_idle(delta)
			var stays: Array = e.get("pauses", [])
			if _pause > (stays[_patrol % pts.size()] if stays.size() == pts.size() else 4.5):
				_pause = 0.0
				_patrol += 1
		else:
			_walk_to(at, WALK)
		return
	if not _near(at):
		_walk_to(at, WALK if alarm_known == false else BRISK)
		return
	if not _path.is_empty():
		walk(WALK)                             # the last step to the exact spot
		return
	match what:
		"sleep":
			if unsettled > 0.0 or alarm_known:         # just shaken awake: sits up and listens for a while
				_idle(delta)
			else:
				travel.lie_down(at)
				mode = "sleep"
		"man", "work":
			_take_job(e.get("job", ""))
			_idle(delta)
		_:
			_idle(delta)
	_pose(what, e)

## A ship under way needs her helmsman and the hand at the sheets: no mere suspicion sends them below to look.
func _works_the_ship() -> bool:
	if home == null or ship != home or home.anchor_down or home.sail_order < 0.1 or awareness.level >= Awareness.HOSTILE:
		return false
	return home.crew_jobs.get("helm") == self or home.crew_jobs.get("sails") == self

func _near(at: Vector3) -> bool:
	if at != _spot_for:                        # searching the walking graph is not free
		_spot_for = at
		_spot = home.nav.nearest_pos(at)
	var spot := _spot
	return Vector2(position.x - spot.x, position.z - spot.z).length() < 0.6 and absf(position.y - spot.y) < 1.0

func _walk_to(at: Vector3, speed: float) -> void:
	if _path.is_empty() and Sea.time > _repath:
		_repath = Sea.time + 0.5
		travel.path_to(at)
	walk(speed)

func _pose(what: String, e: Dictionary) -> void:
	if model and flat_speed() < 0.1:
		var p: String = {"sit": "sit", "cook": "work", "work": "work", "man": "helm" if e.get("job", "") == "helm" else "work", "stand": "guard"}.get(what, "")
		if fear > 0.5:
			p = "cower"
		if model.get("pose") != p:
			model.set_pose(e.get("pose", p))

func _order_tick(delta: float) -> void:
	if _order.is_empty():
		return
	_order_left -= delta                       # an errand, not a new post for life
	var o := _order
	if o.is_empty():
		return                                 # dismissed since the last thought
	if _order_left <= 0.0:
		_order = {}
	_do_work(o.do, o.at, o, delta)

## Standing about: the head and shoulders turn now and then, which is what gives you your chance.
func _idle(delta: float) -> void:
	_glance -= delta
	if _glance <= 0.0:
		_glance = randf_range(3.5, 8.0)
		var e := _entry
		if e.has("face"):
			_base_look = e.face
		elif home and not home.is_indoors(global_position):
			_base_look = Vector3(signf(position.x) if absf(position.x) > 1.0 else 0.0, 0, 0.35 * signf(position.z)).normalized()
		elif _base_look == Vector3.ZERO:
			_base_look = -basis.z
		_look = _base_look.rotated(Vector3.UP, randf_range(-1.0, 1.0) * (0.45 if e.has("face") else 1.0) * (1.0 if unsettled <= 0.0 else 1.8))
		if unsettled > 0.0 and awareness.level < 2 and randf() < 0.12:
			speak("unsettled")
		elif randf() < 0.025 and awareness.level == 0 and quiet_for(40.0):
			speak("drunk" if drunk > 0.4 else "idle")
	if _look != Vector3.ZERO and get_parent() is Node3D:
		face((get_parent() as Node3D).global_basis * _look, 0.05)
	Gossip.consider(self)

# --- ship's jobs ------------------------------------------------------------------------
func _take_job(j: String) -> void:
	if j == "" or job == j or home == null:
		return
	var holder: Variant = home.crew_jobs.get(j)
	if holder != null and is_instance_valid(holder) and holder != self:
		return
	_release_job()
	job = j
	home.crew_jobs[j] = self

func _release_job() -> void:
	if job != "" and home and home.crew_jobs.get(job) == self:
		home.crew_jobs.erase(job)
	job = ""

# --- being hurt ---------------------------------------------------------------------------
func _on_hurt(amount: float, by: Node) -> void:
	if dead or health <= 0.0:
		_tell_witnesses(by)
		return
	if model:
		model.play("hit")
	if asleep:
		asleep = false
		travel.get_up()
	fear = minf(1.0, fear + amount * 0.004)
	if by is Person and by != self:
		if quiet_for(1.5):
			speak("hurt")
		if not Identity.knows(self, by):
			perception.recognise(by)
		staggered = maxf(staggered, 0.4)
		_tell_witnesses(by)
	elif by is Reactive:
		mood.burned(amount)

## Whoever can see both sides of a blow knows who struck it. Nobody else does.
func _tell_witnesses(by: Node) -> void:
	if not by is Person:
		return
	for p in Senses.people():
		if p is Npc and p != self and p != by and p.faction == faction and p.can_act() and not Identity.knows(p, by) \
				and p.global_position.distance_to(global_position) < 25.0 \
				and Senses.visibility(p, by) > 0.03 and Senses.sees(p, by):
			p.perception.recognise(by)
