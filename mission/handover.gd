class_name Handover extends Thing
## The quiet way: a navy coat, a transfer order and tonight's word, given to the officer. If nothing in sight
## contradicts the lie, he has the prisoner brought to the gate and gives him to you.
signal agreed(to: Person)
signal refused(to: Person, why: String)
var officer: Person
var prison: PrisonShip
var done := false
var _keeper: Person
var _spoiled := false

static func offer_to(o: Person, p: PrisonShip) -> Handover:
	var h := Handover.new()
	h.officer = o
	h.prison = p
	h.reach = 2.2
	h.position = Vector3(0, 1.2, 0)
	o.add_child(h)
	return h

func prompt_for(who: Person) -> String:
	if done or _spoiled or who == officer or who.faction == "navy" or not Kit.able(officer) or Kit.level(officer) >= Awareness.SEARCHING:
		return ""
	return "Present the transfer order" if Kit.has(who, "transfer_order") else ""

func used_by(who: Person) -> void:
	var why := doubt(who)
	if why != "":
		_spoiled = true
		Game.say(officer, officer.person_name, why, "voice")
		var a = officer.get("awareness")
		if a is Awareness:
			a.force(Awareness.SEARCHING, who.global_position)
		refused.emit(who, why)
		return
	done = true
	Kit.spend(who, "transfer_order")
	Game.say(officer, officer.person_name, "In order, and the word is right. Take him, and good riddance. Bring up the prisoner!", "shout")
	agreed.emit(who)
	for p: Npc in prison.folk.values():       # the order is called through the ship: nobody stops these two now
		p.acquaintances.append(Game.world.prisoner)
		p.perception.accepted[who.get_instance_id()] = Sea.time + 600.0
	_keeper = _with_keys()

## What gives the lie away, in the officer's words. "" when nothing does.
func doubt(who: Person) -> String:
	if not who.clothes in ["navy", "officer"]:
		return "The fort sends me its orders by the hand of a tramp? Hold that one!"
	if who.bloody:
		return "Whose blood is that on your coat?"
	if not Kit.knows(who, "signal_tonight"):
		return "And the word for tonight? You don't know it. Marines!"
	for s in Ship.all:
		if is_instance_valid(s) and s.faction == "free" and s.layout.length > 10.0 and s.global_position.distance_to(global_position) < 90.0:
			if s.flag != "navy":
				return "Navy orders, and that sloop flies no navy flag. Whose is she?"
			for p in Kit.people(s):
				if p.faction == "crew" and not s.is_indoors(p.global_position) and p.clothes == "pirate" and s.is_lit():
					return "Those are no navy hands on your deck. Hold this one!"
	return ""

func _with_keys() -> Person:
	for p: Person in prison.folk.values():
		if Kit.able(p) and Kit.has(p, "iron_keys"):
			return p
	return Kit.nearest(prison.ship, "navy", prison.ship.layout.marks.cage_door)

func _physics_process(_d: float) -> void:
	if done and Engine.get_physics_frames() % 30 == 0:
		for p: Npc in prison.folk.values():
			if p.alarm_known:                     # until something shows the lie
				p.acquaintances.erase(Game.world.prisoner)
	if not done or _keeper == null:
		return
	if not Kit.able(_keeper):
		_keeper = _with_keys()
		return
	var gate := prison.cage.door
	if _keeper.position.distance_to(gate.position) < 1.5:
		gate.locked = false
		gate.guarded = false                   # opened by order: an open cage is no news now
		gate.set_open(true, _keeper)
		Game.say(_keeper, _keeper.person_name, "On your feet. You're wanted at the fort.")
		_keeper = null
	elif Engine.get_physics_frames() % 120 == 0:
		Kit.order(_keeper, gate.position + Vector3(-0.8, 0, 0))
