class_name Parley extends RefCounted
## "Who goes there?" A short exchange. Answers use what the target knows and carries, never luck.
const PATIENCE := 9.0
var n: Npc
var target: Person
var options: Array = []
var _left := 0.0
var _away := 0.0
var _asked_officer := false                ## showed an order, now owes the word as well
var _strikes := 0
var _rest_until := -9.0

func _init(owner: Npc) -> void:
	n = owner

func active() -> bool:
	return target != null and is_instance_valid(target)

func begin(t: Person) -> void:
	if active() or n.awareness.level >= Awareness.HOSTILE or not n.can_act() or Sea.time < _rest_until:
		return
	target = t
	_left = PATIENCE
	_away = 0.0
	var fits: bool = Identity.OWN.navy.get(t.clothes, 3) == 0
	n.speak("challenge" if fits else "challenge_plain", "voice", "challenge")
	options = _options(t, fits)
	n.challenged.emit(n, options)
	Game.challenge.emit(n, t, options)

func _options(t: Person, fits: bool) -> Array:
	var knows: Dictionary = t.get("knows") if t.get("knows") is Dictionary else {}
	var items: Dictionary = t.get("items") if t.get("items") is Dictionary else {}
	var o: Array = []
	if knows.get("signal_tonight", false):
		o.append({"id": "signal_tonight", "text": "\"%s.\"" % Barks.WORD})
	if items.get("transfer_order", 0) > 0 and not _asked_officer:
		o.append({"id": "transfer_order", "text": "Show the transfer order"})
	if fits:
		o.append({"id": "bluff", "text": "\"New hand. Came with the shore boat.\""})
	if items.get("rum", 0) > 0 and not n.is_officer():
		o.append({"id": "rum", "text": "Offer him the rum"})
	o.append({"id": "silent", "text": "Say nothing"})
	return o

func tick(delta: float) -> void:
	if not active():
		return
	n.look_toward(target.global_position)
	_left -= delta
	var d := n.global_position.distance_to(target.global_position)
	if d > 3.4 and n.ship == target.ship and n.arrived() and Sea.time > n._repath:       # come close enough to talk
		n._repath = Sea.time + 0.6
		n.travel.path_to(n.position + (target.position - n.position).limit_length(d - 2.6))
	n.walk(Npc.WALK)
	_away = _away + delta if d > 11.0 or not n.perception.saw(target, 0.6) else 0.0
	if target is Npc and _left < PATIENCE - 1.6:
		answer(options[0].id)
	elif _left <= 0.0 or _away > 1.6:
		answer("silent")

func answer(id: String) -> bool:
	if not active() or not options.any(func(o: Dictionary) -> bool: return o.id == id):
		return false
	return settle(id)

## True if the answer satisfied (or a paper led to one more question).
func settle(id: String) -> bool:
	var t := target
	var ok := false
	var line := "reject"
	if id == "rum" and t.has_method("spend"):
		t.call("spend", "rum", 1)
	match id:
		"signal_tonight":
			ok = true
			line = "accept_word"
		"transfer_order":
			ok = not n.is_officer()                    # an officer wants the word as well as the paper
			line = "accept_order"
			if not ok:
				_asked_officer = true
				target = null
				n.say("The seal is good. And tonight's signal to go with it?")
				_ask_again(t)
				return true
		"bluff":
			ok = not n.is_officer() and not n.alarm_known and Sim.night_hours() < 5.0 and _strikes == 0 and not t.bloody
			line = "accept_bluff"
		"rum":
			ok = true
			line = "offered"
			n.mood.offered(t)
		"silent":
			line = "no_answer"
	target = null
	_rest_until = Sea.time + 6.0
	Game.challenge_over.emit(n, ok)
	if ok:
		n.speak(line)
		n.perception.accepted[t.get_instance_id()] = Sea.time + (600.0 if id != "bluff" else 240.0)
		n.awareness.meter = 0.0
		n.quarry = null
		return true
	_strikes += 1
	n.speak("reject" if line.begins_with("accept") else line)
	n.set_clue(t.global_position)
	if n.perception.saw(t, 2.0) or id != "silent":
		n.perception.distrusted[t.get_instance_id()] = true      # from here suspicion climbs fast, but it still climbs
		n.wanted.merge(n.perception.last_read if n.perception.last_read.has("clothes") else {"clothes": t.clothes}, true)
	n.awareness.force(Awareness.SEARCHING, t.global_position)
	return false

func _ask_again(t: Person) -> void:
	target = t
	_left = PATIENCE
	options = _options(t, true)
	n.challenged.emit(n, options)
	Game.challenge.emit(n, t, options)

func drop() -> void:
	if active():
		target = null
		Game.challenge_over.emit(n, false)
