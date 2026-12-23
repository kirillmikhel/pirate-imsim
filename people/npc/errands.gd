class_name Errands extends RefCounted
## News travels by body. Ringing the bell, telling the officer, working the signal lamps, and giving in.
## Nobody learns anything they did not hear, see or get told.

var n: Npc
var news := {}                             ## {what, place, traits}
var task := ""                             ## "", bell, tell, signal
var questioned := false
var rope_seen_cut := false
var signalled := false
var _told := {}                            ## people already told
var _strokes := 0
var _beat := 0.0
var _goal: Npc
var _yield_time := 0.0
var _decide_at := -1.0

func _init(owner: Npc) -> void:
	n = owner

func forget() -> void:
	task = ""
	signalled = false
	_decide_at = -1.0
	_told.clear()

func deciding() -> bool:
	return _decide_at > Sea.time and _decide_at < Sea.time + 1.5

func active() -> bool:
	if _decide_at > 0.0 and Sea.time > _decide_at:
		_decide_at = -1.0
		_choose()
	return task != ""

## Fresh, serious news: someone has to do something with it. A moment's thought first, so the nearest one goes.
func on_news(what: Dictionary, by: Person) -> void:
	news = what.duplicate()
	if n.faction != "navy":
		return
	if n.is_officer() and by:
		n.speak("officer.told", "shout", "alarm")
		Sim.file_report(n.wanted.duplicate(), n.home.ship_name, by.person_name)
	elif by == null and not n.heard_bell and n.quiet_for(1.0):
		n.speak("shout_alarm", "shout", "alarm")
	_decide_at = Sea.time + (0.6 if by == null else 1.4)

func _choose() -> void:
	if n.home == null or n.ship != n.home:
		return
	if n.is_officer() and not signalled:
		signalled = true
		_send_signaller()
	if n.heard_bell or n.is_officer():
		return
	# in a fight at arm's length you stay in it; the bell is for whoever is free
	if n.foe and n.awareness.level == 3 and n.global_position.distance_to(n.foe.global_position) < 5.0 and n.weapon != "none" and _busy_friends() == 0:
		_decide_at = Sea.time + 2.0
		return
	if _somebody_nearer():
		_decide_at = Sea.time + 3.0                # check again: they may never get there
		return
	task = "tell" if rope_seen_cut or not n.home.layout.marks.has("bell") else "bell"
	_strokes = 0
	n._path.clear()
	if task == "bell":
		n.speak("go_bell", "shout", "alarm")

func _busy_friends() -> int:
	var c := 0
	for p in Senses.people():
		if p is Npc and p != n and p.faction == n.faction and p.mode == "fight" and p.global_position.distance_to(n.global_position) < 12.0:
			c += 1
	return c

func _somebody_nearer() -> bool:
	var bell: Vector3 = n.home.layout.marks.get("bell", n.post)
	var mine := n.position.distance_to(bell)
	for p in Senses.people():
		if p is Npc and p != n and p.home == n.home and p.can_act() and p.alarm_known and not p.is_officer() and p.global_position.distance_to(n.global_position) < 14.0 \
				and (p.errands.task != "" or p.errands.deciding() and p.position.distance_to(bell) < mine and p.mode != "fight"):
			return true
	return false

func _send_signaller() -> void:
	if not n.home.layout.marks.has("signal_lamps"):
		return
	var best: Npc = n
	var at: Vector3 = n.home.layout.marks.signal_lamps
	for p in Senses.people():
		if p is Npc and p.home == n.home and p.can_act() and p.errands.task == "" and p.mode != "fight" and p.global_position.distance_to(n.global_position) < 20.0 \
				and p.alarm_known and n.within_words(p) and p.position.distance_to(at) < best.position.distance_to(at) + (8.0 if best == n else 0.0):
			best = p
	best.errands.task = "signal"
	best.errands._decide_at = -1.0
	best._path.clear()
	best.speak("signal_go", "shout")

func tick(delta: float) -> void:
	_beat -= delta
	match task:
		"bell": _bell(delta)
		"tell": _tell()
		"signal": _signal(delta)

func _go(at: Vector3, near: float) -> bool:
	if n.position.distance_to(at) < near:
		n._path.clear()
		return true
	if n.arrived() and Sea.time > n._repath:
		n._repath = Sea.time + 0.7
		n.travel.path_to(at)
	n.walk(Npc.RUN)
	return false

func _bell(_delta: float) -> void:
	var at := n.home.nav.nearest_pos(n.home.layout.marks.bell)
	if not _go(at, 1.4):
		return
	n.look_toward(n.home.mark("bell"))
	if _beat > 0.0:
		return
	_beat = 1.7
	var bell := find_thing(n.home, "has_rope")
	if bell and not bell.has_rope:
		rope_seen_cut = true
		n.speak("rope_cut", "shout", "alarm")
		task = "tell"
		return
	if n.model:
		n.model.play("interact")
	if bell:
		bell.interact(n)
	else:
		Sim.make_noise(n.home.mark("bell") + Vector3.UP * 1.5, "bell", n)
	_strokes += 1
	if _strokes >= 5:
		n.heard_bell = true
		task = ""

## A mission object of this ship that has a certain property, or null.
static func find_thing(s: Ship, property: String) -> Node:
	for t in s.get_tree().get_nodes_in_group("interactable"):
		if property in t and s.is_ancestor_of(t):
			return t
	return null

## On foot to an officer. If he is not where he should be, look for him, and tell everyone on the way.
func _tell() -> void:
	if not is_instance_valid(_goal) or _goal.dead or _told.has(_goal):
		_goal = null
		for p in Senses.people():
			if p is Npc and p.home == n.home and p.is_officer() and not p.dead and not _told.has(p) and (_goal == null or not p.asleep and _goal.asleep):
				_goal = p
		if _goal == null:
			task = ""
			return
	if _go(_goal.position if n.perception.saw_friend(_goal) else _goal.post, 2.2):
		if _goal.asleep:
			_goal.wake("told")
		if _goal.can_act() and _goal.position.distance_to(n.position) < 4.0:
			n.speak("tell")
			_goal.learn({"what": news.get("what", "intruder"), "place": news.get("place", n.clue), "traits": n.wanted}, n)
			task = ""
		elif _goal.unconscious > 0.0 or _goal.position.distance_to(n.position) >= 4.0:
			_told[_goal] = true
			n.speak("empty_post", "shout", "alarm")

func _signal(delta: float) -> void:
	if not _go(n.home.nav.nearest_pos(n.home.layout.marks.signal_lamps), 1.4):
		return
	n.look_toward(n.home.mark("signal_lamps"))
	_yield_time += delta
	if n.model and n.model.get("pose") != "work":
		n.model.set_pose("work")
	if _yield_time > 6.0:
		_yield_time = 0.0
		task = ""
		for t in n.get_tree().get_nodes_in_group("interactable"):
			if t.has_method("send") and n.home.is_ancestor_of(t):
				t.send("alarm", n)

# --- giving in ---------------------------------------------------------------------------
func give_in() -> void:
	n.surrendered = true
	n.weapon_out = false
	_yield_time = 0.0
	task = ""
	n.speak("bargain" if n.items.get("iron_keys", 0) > 0 else "surrender")

## Kneeling, watching for a chance. Sparing a man means he may yet talk.
func yield_tick(delta: float) -> void:
	if n.model and n.model.get("pose") != "cower":
		n.model.set_pose("cower")
	var guarded := false
	for p in Senses.people():
		if p != n and not Identity.knows(n, p) and p.can_act() and p.global_position.distance_to(n.global_position) < 9.0 and (n.perception.saw(p, 1.0) or Senses.sees(n, p)):
			guarded = true
			n.look_toward(p.global_position)
	_yield_time = 0.0 if guarded else _yield_time + delta
	if _yield_time > 12.0:
		n.surrendered = false
		n.foe = null
		n.awareness.meter = 2.0
		_yield_time = 0.0
		_decide_at = Sea.time + 0.1

func confess() -> void:
	questioned = true
	n.say(Barks.pick("talk_word") if randf() < 0.6 else Barks.pick("talk_more"))
	Gossip.teach(n, "signal_tonight", "Tonight's signal: %s." % Barks.WORD.to_lower())
	Gossip.teach(n, "keys_on_desk", "")
