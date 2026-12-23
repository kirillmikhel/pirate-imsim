class_name Perception extends RefCounted
## One person's eyes and ears. Turns what is seen and heard into evidence on the four-step ladder.

const DWELL := 0.55                        ## least time on each step, so there is always a beat to react
const EXPECTED := ["sneak", "step", "run", "land", "door", "thud", "voice"]   ## ordinary where people are about
## how odd a sound is by nature, and how far it alone can push the ladder
const ODD := {"sneak": [0.35, 1.6], "step": [0.55, 2.0], "run": [0.8, 2.0], "land": [0.9, 2.0], "door": [0.7, 1.8], "voice": [0.8, 1.9],
	"thud": [0.9, 2.0], "splash": [1.1, 2.0], "clang": [1.3, 2.0], "break": [2.3, 2.0], "whistle": [1.1, 2.0], "fire": [0.0, 0.0],
	"shout": [1.4, 2.0], "bell": [1.2, 2.0], "pistol": [2.2, 2.0], "cannon": [2.2, 2.0], "blast": [2.5, 2.0]}

var n: Npc
var reason := "notice_seen"                ## which line announces the next step
var last_read := {}                        ## traits read off the quarry
var judged := {}
var patient: Person                        ## somebody lying down whom this person wants to help
var accepted := {}                         ## instance id -> time until which a lie holds
var distrusted := {}                       ## instance id -> true: failed a challenge
var _seen_at := {}                         ## instance id -> time last actually seen
var _doubt := {}                           ## instance id -> 0..1 face check
var _noted := {}                           ## oddities already dealt with
var _strokes: Array[float] = []            ## bell strokes heard lately
var _scan := randf() * 0.6
var _warned := -99.0

func _init(owner: Npc) -> void:
	n = owner

func saw(p: Person, within: float) -> bool:
	return Sea.time - _seen_at.get(p.get_instance_id(), -99.0) < within

func sharpness() -> float:
	var s := 1.0 - 0.65 * n.drunk
	if n.unsettled > 0.0: s *= 1.3
	if n.mood.groggy > 0.0: s *= 0.5
	if n.mode == "talk" or n.mode == "drink": s *= 0.6
	return s

# --- eyes ----------------------------------------------------------------------------
func look(dt: float) -> void:
	if n.dazzled > 0.0:
		return
	for t in Senses.strangers(n.faction):
		if not is_instance_valid(t) or t.dead or t.carried_by or Identity.knows(n, t):
			continue
		if t.global_position.distance_squared_to(n.global_position) > 3600.0:
			continue
		if t.unconscious > 0.0 or t.bound or (t is Npc and t.surrendered):      # a man who has given up is no fight
			continue
		var v := Senses.visibility(n, t) * sharpness()
		if t.global_position.distance_to(n.global_position) < 1.3 and not t.sneaking:
			v = maxf(v, 0.4)                       # at arm's length you feel someone there
		if v < 0.02 or not Senses.sees(n, t):
			continue
		_notice(t, v, dt)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.6
		_look_for_oddities()

func _notice(t: Person, v: float, dt: float) -> void:
	var id := t.get_instance_id()
	var again: bool = _seen_at.has(id) and n.foe == t
	_seen_at[id] = Sea.time
	var light := Senses.light_on(t)
	var seen := Identity.read(n, t, light)
	var j := Identity.judge(n, t, seen)
	var wrong: int = j.wrong
	if distrusted.has(id) and n.wanted.get("clothes", "") == seen.get("clothes", ""):
		wrong = 3
	elif accepted.get(id, -1.0) > Sea.time and wrong < 3:
		wrong = maxi(0, wrong - 2)
	n.believes = "friend" if wrong == 0 else ("stranger" if wrong < 3 else "enemy")
	if wrong == 0:
		if n.faction == "navy" and seen.has("face"):
			_check_face(t, id, dt)
		return
	if n.alarm_known and wrong == 2:
		wrong = 3 if seen.has("clothes") and not j.fits else 2
	var step := minf(3.0, float(n.awareness.level) + 1.0) if Sea.time - n._step_at > DWELL else float(n.awareness.level) + 0.98
	if n.awareness.level < 3:
		reason = _reason_for(t, j, light)
	n.quarry = t
	judged = j
	last_read = seen
	n.set_clue(t.global_position)
	var gain: float = v * Senses.RATE * dt * [0.0, 0.5, 0.8, 1.0][wrong] * (3.0 if again else (1.8 if n.alarm_known else (0.6 if distrusted.has(id) else 1.0)))
	n.awareness.add(gain, t.global_position, t.velocity, minf(float(wrong), step))
	if n.awareness.level == Awareness.HOSTILE:
		n.foe = t
		n.wanted.merge(seen, true)
	elif n.awareness.level >= Awareness.CURIOUS and not n.parley.active() and seen.has("clothes") and wrong < 3 \
			and n.global_position.distance_to(t.global_position) < 8.0 and (not j.fits or wrong >= 2) and n.faction == "navy":
		n.challenge(t)

func _reason_for(t: Person, j: Dictionary, light: float) -> String:
	if t.swimming:
		return "man_water"
	if j.fits and j.why in ["wet", "blood", "weapon", "sneak", "place", "body"]:
		return "warn_" + j.why
	if t.ship and t.ship != n.home and t.ship.layout_id == "rowboat":
		return "hail_boat"
	return "notice_dark" if light < 0.15 else "notice_seen"

## Clothes pass at a distance. Close by, in light, faces are checked: officers quickly, sailors slowly, crowds hardly at all.
func _check_face(t: Person, id: int, dt: float) -> void:
	if accepted.get(id, -1.0) > Sea.time or n.parley.active() or n.awareness.level > 1:
		return
	var crowd := 0
	for p in Senses.people():
		if p != t and p.ship == t.ship and p.can_act() and p.global_position.distance_squared_to(t.global_position) < 36.0:
			crowd += 1
	var rate := (1.0 / 0.9 if n.is_officer() else 1.0 / 2.6) * (0.35 if crowd >= 5 else 1.0) * sharpness()
	if n.alarm_known:
		rate *= 2.0
	_doubt[id] = _doubt.get(id, 0.0) + dt * rate
	if _doubt[id] >= 1.0:
		_doubt[id] = 0.0
		n.quarry = t
		n.set_clue(t.global_position)
		n.challenge(t)
	elif _doubt[id] < 0.3 and n.quiet_for(45.0) and Sea.time - _warned > 45.0:
		_warned = Sea.time
		n.speak("greet")

## This is the one who did it: no doubt left.
func recognise(t: Person) -> void:
	_seen_at[t.get_instance_id()] = Sea.time
	last_read = Identity.read(n, t, Senses.light_on(t))
	accepted.erase(t.get_instance_id())
	distrusted[t.get_instance_id()] = true
	judged = {"wrong": 3, "why": "violence", "fits": last_read.get("clothes", "") in ["navy", "officer"]}
	n.quarry = t
	n.foe = t
	n.set_clue(t.global_position)
	n.awareness.force(Awareness.HOSTILE, t.global_position)

# --- odd things ------------------------------------------------------------------------
func _look_for_oddities() -> void:
	if n.faction == "prisoner":
		return
	for o in Senses.oddities():
		if not is_instance_valid(o.node) or o.node == n or not o.node is Node3D:
			continue
		var node: Node3D = o.node
		var key := [node.get_instance_id(), o.what]
		if _noted.has(key):
			continue
		var at: Vector3 = node.global_position + n.global_basis.y * 0.3
		var d := at.distance_to(n.global_position)
		if d > 16.0 or Senses.cone(n, at) < 0.3 and d > 2.0:
			continue
		if d > 3.0 and Sim.light_at(at) * 16.0 < d * 0.35:
			continue
		if not Senses.clear(n.eye(), at):
			continue
		_noted[key] = Sea.time
		if n.faction == "navy" or node is Person and node.faction == n.faction:
			react_to(node, o.what, o.weight)

const WORDS := ["body", "cage", "hook", "rope", "fire", "door", "hat", "blood", "boat", "planks", "bound"]

func react_to(node: Node3D, what: String, weight: float) -> void:
	var person := node as Person
	if person and not Identity.knows(n, person):
		return                                     # a fallen enemy is no surprise to anyone
	if what.contains("asleep"):
		if n.is_officer() and n.awareness.level == 0:
			patient = person
		return
	if what.contains("fire"):
		return                                     # Mood deals with fire
	n.set_clue(node.global_position)
	reason = "see_dead" if what.contains("dead") else ""
	for w: String in WORDS:
		if reason == "" and what.contains(w):
			reason = "see_" + w
	if n.alarm_known and reason == "":
		return                                     # a small theft is nothing beside that
	if reason == "":
		if n.quiet_for(2.0):
			n.say("Hold on. %s." % (what[0].to_upper() + what.substr(1)))
	elif reason in ["see_body", "see_dead", "see_cage", "see_bound"]:
		n.speak(reason, "shout", "alarm" if reason in ["see_dead", "see_cage"] else "help")
	else:
		n.speak(reason)
	if person or what.contains("blood"):
		n.fear = minf(1.0, n.fear + 0.25 * n.mood.superstition)
	if what.contains("rope"):
		n.errands.rope_seen_cut = true
	if person and not person.dead:
		patient = person
	n.awareness.add(weight * 2.1, node.global_position, Vector3.ZERO, 2.0)
	if weight >= 0.85 and not (person and not person.dead):
		var news := {"what": reason.trim_prefix("see_"), "place": n.clue, "traits": {}}
		n.learn(news, null)

# --- ears --------------------------------------------------------------------------------
func hear(ev: Dictionary) -> void:
	var src: Node = ev.source
	if src == n or n.dead or n.unconscious > 0.0 or not Identity.OWN.has(n.faction):
		return
	var loud: float = ev.loud
	if n.global_position.distance_squared_to(ev.pos) > loud * loud:
		return
	var h := Sim.hearing(ev, n.eye(), n.ship)
	if h <= 0.02:
		return
	var kind: String = ev.kind
	if src is Person and src.faction == "prisoner" and Identity.in_cell(src):
		return                                     # he has been moaning all night
	var friend := src is Person and Identity.knows(n, src)
	if n.asleep:
		if friend and kind in EXPECTED:
			return                                 # you sleep through your own shipmates
		if friend and kind == "shout" and src is Npc and not src.said.get("meaning", "") in ["alarm", "help", "fire"]:
			return                                 # and through the usual bawling on deck
		if (kind in ["bell", "pistol", "cannon", "blast"] and h > 0.12 or h > 0.55) and randf() > n.drunk:
			n.wake("bell" if kind == "bell" else "")
			if kind == "bell":
				_strokes.append(Sea.time)              # the stroke that woke you counts
		return
	if friend and src is Npc and _understand(src, kind, h, ev):
		return
	if kind == "bell":
		_bell(ev, src, friend, h)
		return
	if n.faction == "crew" and src is Ship:         # guns and bells across the water are not a prowler on our deck
		return
	if friend and kind != "pistol" or kind == "fire" or src is Ship and src == n.home:     # our own people and our own guns
		return
	if src is Person and accepted.get(src.get_instance_id(), -1.0) > Sea.time and saw(src, 8.0) and kind in EXPECTED:
		return                                     # that is only the fellow with the papers
	if src is Person and saw(src, 0.7):
		return                                     # already watching the one who made it
	if kind in EXPECTED and _company_expected(ev.pos):
		return
	var odd: Array = ODD.get(kind, [0.7, 1.8])
	if src is Person and src.clothes in ["navy", "officer"] and kind in ["step", "door"] and n.wanted.is_empty():
		odd = [odd[0] * 0.6, 1.0]                  # shod feet at an honest pace: worth a look, no more
	var gain: float = odd[0] * lerpf(0.35, 1.3, h) * (1.3 if n.unsettled > 0.0 else 1.0) * (1.0 - 0.5 * n.drunk)
	reason = {"whistle": "odd_whistle", "voice": "odd_voice", "shout": "odd_voice", "splash": "odd_splash", "pistol": "odd_gun", "cannon": "odd_gun", "blast": "odd_gun"}.get(kind, "notice_heard")
	var blur := (1.0 - h) * 3.0
	n.set_clue(ev.pos + Vector3(randf_range(-blur, blur), 0, randf_range(-blur, blur)))
	n.awareness.add(gain, ev.pos, Vector3.ZERO, odd[1])
	n.mood.unexplained(ev.pos, h * odd[0])

## Steps and voices are ordinary where someone is known to be about.
func _company_expected(pos: Vector3) -> bool:
	for p in Senses.people():
		if p != n and p is Npc and p.faction == n.faction and not p.asleep and p.unconscious <= 0.0 and not p.dead \
				and p.global_position.distance_squared_to(pos) < 20.0:
			return true
	return false

## A shipmate's words. Returns true when that is all there is to it.
func _understand(src: Npc, kind: String, h: float, _ev: Dictionary) -> bool:
	if not kind in ["voice", "shout"]:
		return false
	if src.said.is_empty() or Sea.time - src.said.time > 0.05:
		return true                                # known voices, ordinary words
	if h < 0.1:
		return true
	if not n.within_words(src):                    # shouting somewhere, but what about?
		if kind == "shout" and src.said.meaning != "" and n.awareness.level == 0:
			reason = "odd_voice"
			n.set_clue(src.global_position)
			n.awareness.add(1.3, src.global_position, Vector3.ZERO, 1.9)
		return true
	match src.said.meaning:
		"alarm":
			var seen_foe := {"clothes": src.wanted.clothes} if src.wanted.has("clothes") else {}
			n.learn({"what": "intruder", "place": src.clue, "traits": seen_foe}, src)
			if n.awareness.level < 3:
				n.clue = src.clue
				n.awareness.since_clue = 0.0
		"help":
			if n.awareness.level < 2 and n._order.is_empty() and n.global_position.distance_to(src.global_position) < 25.0:
				n.clue = src.clue
				n.awareness.force(Awareness.SEARCHING, src.global_position)
				if n.quiet_for(4.0):
					n.speak("search_join")
		"fire":
			n.mood.told_of_fire = true
		"steady":
			n.fear = maxf(0.0, n.fear - 0.35)
		"omen":
			n.fear = minf(1.0, n.fear + 0.12 * n.mood.superstition)
	return true

## Three strokes in six seconds is the alarm. Fewer is a puzzle, and a bell with nobody near it is worse.
func _bell(ev: Dictionary, src: Node, friend: bool, h: float) -> void:
	_strokes = _strokes.filter(func(t: float) -> bool: return Sea.time - t < 6.0)
	_strokes.append(Sea.time)
	if _strokes.size() >= 3:
		if not n.heard_bell:
			n.heard_bell = true
			n.speak("bell_heard", "voice")
			if ev.ship == n.home:
				n.learn({"what": "alarm", "place": n.home.to_local(ev.pos), "traits": {}}, null)
		return
	if friend or n.heard_bell or ev.ship != n.home:
		return
	reason = "bell_puzzle"
	n.set_clue(ev.pos)
	n.awareness.add(1.2, ev.pos, Vector3.ZERO, 1.9)
	if src == null or not src is Person or not saw(src, 2.0):
		n.mood.phantom_bell = ev.pos if n.global_position.distance_to(ev.pos) > 1.0 else Vector3.INF
		n.mood.unexplained(ev.pos, h)

func saw_nobody_near(at: Vector3) -> bool:
	for p in Senses.people():
		if p != n and not p.dead and p.global_position.distance_squared_to(at) < 6.0 and Senses.sees(n, p):
			return false
	return true

func saw_friend(p: Person) -> bool:
	return p.ship == n.ship and p.global_position.distance_to(n.global_position) < 15.0 and Senses.clear(n.eye(), p.chest())

## A lantern shown on purpose. Everyone with the light in view notices, friend or not.
static func flash(at: Vector3, by: Person) -> void:
	for p in Senses.people():
		if p is Npc and not Identity.knows(p, by) and Identity.OWN.has(p.faction) and p.can_act() and p.global_position.distance_to(at) < 130.0 \
				and Senses.cone(p, at) > 0.3 and Senses.clear(p.eye(), at):
			p.perception.reason = "notice_dark"
			p.set_clue(at)
			p.awareness.add(0.8, at, Vector3.ZERO, 1.9)
