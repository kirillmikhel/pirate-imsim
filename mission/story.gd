class_name Story extends Node
## The opening words, the light goal, and one-time hints. Says what is wanted, never how to do it.
var night: Night
var _t := 0.0
var _line := 0
var _tick := 0.0
var _said := {}

## [seconds, who, text]
var OPENING := [
	[1.0, "lookout", "There she is, captain. The Penance, lamps lit, four hundred yards off the bow."],
	[7.5, "pilot", "%s is in her cage, low in the hull. He drew the channel under the fort's guns. At five she sails, and he hangs." % Night.PRISONER],
	[17.0, "carpenter", "Anchor cable up through her bow. A gunport open on her dark side. Or put me aboard and I'll open her up."],
	[26.0, "gunner", "Or that navy coat in your chest, and your forged order. You'd need tonight's signal, mind. Say the word and I'll make a noise somewhere else."],
	[37.0, "lookout", "Mark the frigate beyond her. She wakes, and it's a long beat home to the free port."],
	[45.0, "pilot", "Your ship, captain. We go when you say."],
]

func _physics_process(delta: float) -> void:
	_t += delta
	if _line < OPENING.size() and _t >= OPENING[_line][0]:
		var o: Array = OPENING[_line]
		_line += 1
		var who: Person = night.crew.get(o[1])
		# talk stops when there is nobody left to talk to, or something louder is going on
		if Kit.able(who) and who.ship == night.captain.ship and Kit.level(who) < 2 and (night.frigate_captain == null or Kit.level(night.frigate_captain) < 2):
			Game.say(who, who.person_name, o[2], "sneak")
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	Game.set_goal(goal())
	_hints()

func goal() -> String:
	var c := night.captain
	var pr := night.prisoner
	var name_ := pr.person_name
	if night.ledger.over:
		return Game.goal
	if night.prison_kit.cage.holds(c) and not night.things.cage_door.open:
		return "Get out of the cage. Your things are in the locker in the captain's cabin."
	var out: bool = pr.get("freed") == true or not pr.bound
	var aboard: bool = pr.ship == night.ships.prison
	if aboard and not out:
		if night.schedule.sailing:
			return "The prison ship is under way to the fort. Get %s off her." % name_
		if c.ship == night.ships.prison:
			return "Find %s. The cage is low in the hull." % name_
		return "Get %s off the prison ship before she sails at five." % name_
	if aboard:
		return "Get %s away from the prison ship." % name_
	if not night.ledger.with_captain(pr):
		return "Go back for %s." % name_
	if c.ship == null or c.swimming:
		return "Get %s into a boat." % name_
	if night.frigate_captain and Kit.level(night.frigate_captain) >= 2:
		return "Shake off the frigate, or outrun her to the free port."
	return "Bring %s home to the free port, west and south, against the wind." % name_

func _once(id: String, text: String) -> void:
	if _said.has(id):
		return
	_said[id] = true
	Game.hint.emit(text)

func _hints() -> void:
	var c := night.captain
	var sloop: Ship = night.ships.sloop
	var t := Sim.night_hours()
	var d := c.global_position.distance_to(night.ships.prison.global_position)
	if _t > 52.0 and c.ship == sloop and sloop.anchor_down:
		_once("choose", "Take the wheel, take the boat, or give the crew an order. Z looks through the spyglass.")
	if c.ship == sloop and c.at_station == "helm":
		_once("helm", "[W] more sail, [S] less. [A] and [D] turn the wheel. Straight into the wind she stops.")
		# sail called for with the anchor down: any crew would know what comes first
		if sloop.anchor_down and not sloop.weighing and sloop.sail_order > 0.3 and not _said.has("weigh"):
			_said.weigh = true
			Orders.give("weigh_anchor")
	elif c.ship == sloop and _t > 14.0 and _t < 50.0 and sloop.anchor_down:
		_once("start", "The wheel is behind the mast: [E] takes it. Hold [Q] to give the crew an order. [M] is the chart.")
	if c.ship == sloop and d < 120.0 and sloop.is_lit():
		_once("lit", "Your lamps are lit. A lit ship is seen from far away. A dark one is a mystery once it is seen.")
	if c.ship and c.ship != sloop and c.ship.layout_id == "rowboat" and d < 90.0:
		_once("row", "Oars are quiet if you are slow. The side away from the lamps is the dark side.")
	if c.ship == night.ships.prison and c.wet > 0.0:
		_once("wet", "Wet clothes squelch and leave marks until they dry.")
	if night.prison_kit.cage.holds(c) and night.capture.times > 0:
		_once("cage", "The hinges are old. The planks behind you are soft. The guard has keys on his belt, and a conscience.")
	if c.ship == sloop and sloop.speed > 1.5 and sloop.draft() > 2.6 and c.global_position.x < 420.0 and Sea.depth(c.global_position.x - 40.0, c.global_position.z) < 3.0:
		_once("reef", "Shoal water ahead. She sits too deep with a full hold.")
	if t > 10.0 and night.prisoner.ship == night.ships.prison:
		_once("late", "Listen: they are waking all hands. She sails within the hour.")
