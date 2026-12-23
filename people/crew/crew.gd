class_name Crew extends Npc
## One of the four. Works the ship by what she needs, answers orders heard or seen, and has a habit and a hope.
## The names are placeholders: Kirill has not chosen them yet.

const NAMES := {"pilot": "Isaac Penhallow", "gunner": "Bess Corrigan", "carpenter": "Jonas Pell", "lookout": "Kit Marlow"}
const PROMISE := {"pilot": "a way home once the silver is taken", "gunner": "a fair share, paid on time",
	"carpenter": "the ship kept afloat, not spent as a tool", "lookout": "never to be left behind"}
const SKILL := {"pilot": "helm", "gunner": "gun", "carpenter": "patch", "lookout": "lookout"}
const START := {"pilot": "helm", "gunner": "gun_s", "carpenter": "pump", "lookout": "lookout"}
const REST := {"pilot": "idle_1", "gunner": "gun_p", "carpenter": "pump", "lookout": "lookout"}
const BEST_FOR := {"make_sail": ["carpenter", "pilot"], "shorten_sail": ["carpenter", "pilot"], "weigh_anchor": ["carpenter"], "drop_anchor": ["carpenter"],
	"douse_lights": ["lookout"], "light_lamps": ["lookout"], "fire_guns": ["gunner"], "hold_fire": ["gunner"], "patch": ["carpenter"], "dump_cargo": ["carpenter"],
	"steer": ["pilot"], "standing_follow": ["pilot"], "standing_hide": ["pilot"], "standing_signal": ["lookout"], "standing_distract": ["gunner"], "signal": ["lookout"]}

var crew_id := "pilot"
var trust := 0.7                           ## 0..1. Falls when a promise is broken; low trust hesitates, then refuses.
var skill := ""
var duty := ""
var bill: Watchbill
var follow_speed := 3.8
var watch: ShipWatch
var _due: Array = []                       ## orders accepted but not yet acted on: [time, order, from, target]
var _work := 0.0
var _early := 0.0
var _parted := 0.0

static func make(id: String, s: Ship, _at: Variant = null, _called := "") -> Npc:
	var c := Crew.new()
	c.crew_id = id
	c.skill = SKILL[id]
	c.setup("crew", s, START[id] if s.layout.marks.has(START[id]) else "spawn", NAMES[id])
	c.voice = id
	c.model.set_outfit(id)
	c.mood.superstition = {"pilot": 1.0, "gunner": 0.6, "carpenter": 0.8, "lookout": 1.3}[id]
	c.mood.thirst = 0.0
	c.travel.swim_speed = 1.5
	for o in Senses.people():
		if o is Crew and o != c and o.ship == s and o.bill:
			c.bill = o.bill
	if c.bill == null:
		c.bill = Watchbill.new(s)
	c.watch = ShipWatch.new(c)
	return c

func _ready() -> void:
	super()
	Sim.noise.connect(_listen_for_signal)

## A whistle from someone we know, when we were told to wait for one.
func _listen_for_signal(ev: Dictionary) -> void:
	if ev.kind != "whistle" or not bill.standing in ["standing_signal", "standing_distract"] or not can_act():
		return
	if ev.source is Person and ev.source.faction == "crew" and ev.source.ship != ship and Sim.hearing(ev, eye(), ship) > 0.0:
		obey("signal", ev.source, null, true)

const SHIP_WORK := ["make_sail", "shorten_sail", "weigh_anchor", "drop_anchor", "steer", "to_stations", "patch"]
const IDLE_TALK := ["idle", "unsettled", "odd_voice", "odd_whistle", "odd_gun", "odd_splash", "notice_heard", "notice_dark", "look_nothing", "search", "search_on", "search_friend", "search_join", "search_end", "fear_omen", "fear_dark", "relieved"]

## Nobody chats about pitch and shares with a frigate behind them.
func speak(key: String, kind := "voice", meaning := "") -> void:
	if key in IDLE_TALK and bill and bill.hunted() and foe == null:
		return
	super(key, kind, meaning)

func say(text: String, kind := "voice", meaning := "") -> void:
	super(text, "sneak" if bill and bill.hush and meaning == "" else kind, meaning)

# --- orders --------------------------------------------------------------------------
func obey(order: String, from: Person, target: Variant, answers := false) -> void:
	if trust < 0.15 and not order in ["stay", "at_ease"]:
		if answers:
			speak("refuse")
		return
	if trust < 0.35 and answers:
		speak("grumble")
		answers = false
	_due.append([Sea.time + (0.35 if trust >= 0.35 else 2.5), order, from, target, answers])

func _carry_out(order: String, from: Person, target: Variant, answers: bool) -> void:
	if ship and ship != home and order in SHIP_WORK and from.ship == ship and not ship is Rowboat:      # told to work a prize: she is ours now
		_adopt(ship)
	var b := bill
	var line := order
	b.at_ease = false if order != "at_ease" else true
	match order:
		"make_sail":
			b.sail_want = 1.0 if ship and ship.sail_set > 0.3 or b.sail_want > 0.3 else 0.55
			if ship and ship.anchor_down:
				b.anchor_want = 0
		"shorten_sail":
			b.sail_want = 0.35 if ship and ship.sail_set > 0.5 else 0.0
			line = order if b.sail_want > 0.0 else "strike_sail"
		"weigh_anchor": b.anchor_want = 0
		"drop_anchor":
			b.anchor_want = 1
			b.sail_want = 0.0
		"douse_lights": b.lights_want = 0
		"light_lamps": b.lights_want = 1
		"fire_guns": line = _aim_guns(from, target)
		"hold_fire":
			b.hold_fire = true
			b.shots_left = 0
		"patch":
			b.patching = true
			line = "no_planks" if home.planks <= 0 and not home.worst_hole().is_empty() else "aye"
		"dump_cargo":
			b.dump_left = maxi(b.dump_left, 0) + 2
			line = "dump" if not home.cargo.is_empty() else "dump_none"
		"steer":
			if target is Vector3:
				b.course = {"to": target}
				b.sail_want = 1.0
				if home.draft() < 2.4 and Counsel.reef_between(home.global_position, target):
					line = "steer_reef"
				if home.anchor_down:
					b.anchor_want = 0
		"follow": travel.leader = from
		"stay":
			travel.leader = null
			_order = {}
		"board": travel.leader = from
		"to_stations":
			line = "stations"
			travel.leader = null
			b.at_ease = false
		"standing_hide", "standing_signal", "standing_distract":
			b.standing = order
			b.lights_want = 0
			b.sail_want = 0.0
			b.course = {"stop": true}
		"standing_follow":
			b.standing = order
			b.lights_want = 0
			b.course = {"follow": from, "at": 70.0}
			b.sail_want = 0.6
			b.anchor_want = 0
		"signal":
			line = _on_signal(from)
	if answers:
		speak(line if CrewLines.has(line, crew_id) else "aye")

func _aim_guns(from: Person, target: Variant) -> String:
	bill.hold_fire = false
	bill.fire_at = target if target is Vector3 or target is Ship else null
	bill.decoy = false
	if home.powder <= 0:
		return "no_powder"
	if bill.aim() == null and from and from.ship == home:
		bill.fire_at = from.global_position + from.facing() * 200.0      # at whatever the captain is looking at
	bill.shots_left = 2
	return "aye"

func _on_signal(from: Person) -> String:
	if bill.standing == "standing_distract":
		bill.standing = ""
		bill.decoy = true
		bill.fire_at = null
		bill.shots_left = 3
		bill.lights_want = 1
		return "signal_noise"
	bill.standing = ""
	bill.course = {"follow": from, "at": 24.0}
	bill.anchor_want = 0
	bill.sail_want = 0.7
	return "signal_come"

## Something was done to a promise. Style never matters, only this.
func promise_broken(amount: float) -> void:
	trust = maxf(0.0, trust - amount)

# --- deciding ----------------------------------------------------------------------------
func set_duty(d: String) -> void:
	if d == duty:
		return
	duty = d
	_work = 0.0
	_release_job()
	_path.clear()

func _decide() -> String:
	for i in range(_due.size() - 1, -1, -1):
		if Sea.time >= _due[i][0]:
			var o: Array = _due[i]
			_due.remove_at(i)
			_carry_out(o[1], o[2], o[3], o[4])
	if ship and ship != home and ship == Game.player_ship:      # the captain has a new vessel, and so have we
		_adopt(ship)
	if ship == home:
		bill.assign()
	watch.think()
	if foe and not surrendered and ship and _hopeless():
		errands.give_in()
	var leader := travel.leader
	if leader and is_instance_valid(leader) and awareness.level >= 1 and foe == null and leader.ship != home:
		awareness.meter = minf(awareness.meter, 0.9)            # on somebody else's deck we are the noise in the dark
	if leader and foe and leader.ship != home and not leader.weapon_out and not (foe is Npc and foe.awareness.level >= 3) and health > 95.0:
		return "follow"                                           # quiet until the captain, or the enemy, is not
	return super()

## Brave, not mad: hurt and outnumbered they yield, unless the captain is fighting beside them.
func _hopeless() -> bool:
	if health > 55.0:
		return false
	var ours := 0
	var theirs := 0
	for p in ship.people():
		if p.can_act() and not p.get("surrendered"):
			ours += 1 if p.faction == "crew" else 0
			theirs += 1 if p.faction == "navy" else 0
	return theirs >= ours and (health < 35.0 or not (Game.captain.ship == ship and Game.captain.weapon_out))

func _adopt(s: Ship) -> void:
	home = s
	bill = _bill_of(s)
	travel.leader = null

func _bill_of(s: Ship) -> Watchbill:
	for o in Senses.people():
		if o is Crew and o != self and o.bill and o.bill.ship == s:
			return o.bill
	return Watchbill.new(s)

func _set_mode(m: String) -> void:
	super(m)
	if m != "routine":
		duty = ""

func _routine_tick(delta: float) -> void:
	if ship != home or home == null:
		_idle(delta)
		return
	match duty:
		"helm": _helm(delta)
		"sails": _sails(delta)
		"gun": _gun(delta)
		"patch": _patch(delta)
		"lamp": _lamp()
		"cargo": _cargo(delta)
		"anchor": _anchor(delta)
		"pump", "lookout":
			if _at(home.layout.marks[duty]):
				_take_job(duty)
				_pose_as("pump" if duty == "pump" else ("spyglass" if watch.studying else ""))
				if duty == "lookout":
					watch.look_about()
		_: _off_duty(delta)

func _pose_as(p: String) -> void:
	if model.pose != p:
		model.set_pose(p)

func _at(mark: Vector3) -> bool:
	if _near(mark) and _path.is_empty():
		return true
	_walk_to(mark, BRISK if duty != "lookout" else WALK)
	return false

func _helm(_delta: float) -> void:
	var b := bill
	if not _at(home.layout.marks.helm):
		return
	_take_job("helm")
	_pose_as("helm")
	face(home.forward(), 0.2)
	if not home.rudder_ok and not home.rudder_jury:
		_work += 1.0 / 60.0
		if _work > 6.0:
			home.rudder_jury = true
		return
	if home.anchor_down:
		return
	b.pilot.dare = crew_id == "pilot" and home.draft() < 2.4 and b.course.has("to")     # light, and told where to go: she takes the reef
	b.pilot.knows_reefs = crew_id == "pilot" or knows.get("channel_chart", false)      # only one of the four has the chart by heart
	var sail := b.sail_want if b.sail_want >= 0.0 else home.sail_order
	var c := b.course
	if c.has("stop"):
		b.pilot.heave_to()
	elif c.has("to"):
		if b.pilot.steer_to(c.to, 1.0 / 60.0, sail) < 40.0:
			b.course = {"stop": true}
			speak("arrived", "shout")
	elif c.has("follow") and is_instance_valid(c.follow):
		var to: Vector3 = c.follow.global_position
		var d := to.distance_to(home.global_position)
		if d > c.at:
			b.pilot.ignore = c.follow.ship
			b.pilot.steer_to(to, 1.0 / 60.0, clampf((d - c.at) / 80.0, 0.25, sail))
		else:
			b.pilot.heave_to()
	else:
		if _work == 0.0:
			_work = 1.0
			b.pilot.heading = home._yaw
		b.pilot.hold(b.pilot.heading, sail)
	model.helm_turn = home.rudder

func _sails(_delta: float) -> void:
	if not _at(home.layout.marks.sails):
		return
	_take_job("sails")
	if bill.sail_want >= 0.0 and not home.anchor_down:
		if home.crew_jobs.get("helm") == null or bill.held_by_other("helm"):
			home.sail_set = bill.sail_want
			bill.sail_want = -1.0                     # done: whoever holds the wheel has the say again
	_pose_as("haul" if absf(home.sail_order - home.sail_set) > 0.03 else "")

func _anchor(_delta: float) -> void:
	var b := bill
	if not _at(b._place("anchor")):
		return
	_take_job("anchor")
	_pose_as("haul")
	if b.anchor_want == 0 and not home.weighing:
		home.anchor_down = false
	elif b.anchor_want == 1 and home.speed < 3.0:
		home.anchor_down = true
		b.anchor_want = -1

func _gun(delta: float) -> void:
	var g := bill.gun()
	if not _at(home.layout.marks[g]):
		return
	_take_job(g)
	face(ShipGuns.out_dir(home, g), 0.15)
	_pose_as("work")
	if bill.shots_left <= 0:
		return
	_work += delta
	var target: Variant = bill.aim()
	if target == null:
		speak("no_target")
		bill.shots_left = 0
	elif not home.guns[g].loaded:
		if _work > 9.0:
			_work = 0.0
			speak("not_loaded", "shout")
	elif not ShipGuns.bears(home, g, target):
		if _work > 5.0:
			_work = 0.0
			speak("no_bear", "shout")
	elif _work > 0.9:
		_work = 0.0
		speak("fire", "shout")
		if home.fire_gun(g, target):
			bill.shots_left -= 1

func _patch(delta: float) -> void:
	var h := home.worst_hole()
	if h.is_empty():
		return
	var spot := home.nav.nearest_pos(Vector3(h.pos.x * 0.8, home.layout.rooms[h.room].floor if home.layout.rooms.has(h.room) else h.pos.y, h.pos.z))
	if not _at(spot):
		return
	if _work == 0.0:
		speak("patching")
	_work += delta
	_pose_as("work")
	if _work > (3.5 if crew_id == "carpenter" else 7.0):
		_work = 0.0
		if home.patch(h):
			speak("patched")

func _lamp() -> void:
	for l in bill.lamps():
		if l.lit == (bill.lights_want == 1) or l.get("broken"):
			continue
		if _at(home.nav.nearest_pos(home.to_local(l.global_position) - Vector3(0, 1.4, 0))):
			model.play("interact")
			l.set_lit(bill.lights_want == 1)
		return

func _cargo(delta: float) -> void:
	if not _at(home.nav.nearest_pos(bill._place("cargo"))):
		return
	_pose_as("haul")
	_work += delta
	if _work > (2.0 if crew_id == "carpenter" else 3.0):
		_work = 0.0
		if home.jettison(1) > 0:
			bill.dump_left -= 1
			Sim.make_noise(global_position, "splash", self)
			for p in Senses.people():
				if p is Crew and p.crew_id == "gunner":
					p.promise_broken(0.05)                 # that was her share

# --- habits: what each does when nobody is giving orders ---------------------------------------
func _off_duty(delta: float) -> void:
	if crew_id == "gunner" and _tempted_to_fire(delta):
		return
	var at: Vector3 = home.layout.marks.get(REST[crew_id], post)
	if _at(at):
		_pose_as("lean_rail" if crew_id == "gunner" else "")
		_idle(delta)

## Fires early, which is loud. Only when the enemy is plainly after us and close.
func _tempted_to_fire(delta: float) -> bool:
	var e := bill.enemy()
	if bill.hold_fire or bill.shots_left > 0 or e == null or home.anchor_down or e.anchor_down or e.global_position.distance_to(home.global_position) > 130.0 or not Sim.ambient_light > 0.02:
		_early = 0.0
		return false
	var bears := false
	for g: String in home.guns:
		bears = bears or home.guns[g].loaded and ShipGuns.bears(home, g, e.global_position)
	_early = _early + delta if bears else 0.0
	if _early > 7.0:
		_early = -40.0
		bill.fire_at = e
		bill.shots_left = 1
		speak("early", "shout")
	return false

func interact_prompt(who: Person) -> String:
	if who.faction != "crew" or not can_act() or duty in ["helm", "sails", "gun", "patch", "anchor", "cargo", "pump"]:
		return ""
	return "%s: stay here" % person_name.get_slice(" ", 0) if travel.leader == who else "%s: come with me" % person_name.get_slice(" ", 0)

func interact(who: Person) -> void:
	if interact_prompt(who) != "":
		obey("stay" if travel.leader == who else "follow", who, null, true)
