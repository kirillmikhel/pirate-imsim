class_name Orders extends RefCounted
## Orders are sound or light. Whoever hears or sees one may act on it, and that includes the wrong people.

const WORDS := {
	"make_sail": "Make sail!", "shorten_sail": "Shorten sail!", "weigh_anchor": "Weigh anchor!", "drop_anchor": "Let go the anchor!",
	"douse_lights": "Lights out!", "light_lamps": "Light the lamps!", "fire_guns": "Fire!", "hold_fire": "Hold your fire!",
	"patch": "Patch those holes!", "dump_cargo": "Cargo overboard!", "board": "Boarders away!", "follow": "With me.", "stay": "Stay here.",
	"to_stations": "To your stations!", "at_ease": "Stand easy.", "steer": "Steer as I've marked.",
	"standing_hide": "Lie low until I'm back.", "standing_follow": "Shadow me, out of sight.",
	"standing_signal": "Come when I signal.", "standing_distract": "Make a noise when I signal.", "signal": "Now!"}
const LIST := {
	"make_sail": "Make sail", "shorten_sail": "Shorten sail", "weigh_anchor": "Weigh anchor", "drop_anchor": "Drop anchor",
	"douse_lights": "Douse the lights", "light_lamps": "Light the lamps", "fire_guns": "Fire the guns", "hold_fire": "Hold fire",
	"patch": "Patch the holes", "dump_cargo": "Cargo overboard", "board": "Board them", "follow": "With me", "stay": "Stay here",
	"to_stations": "To your stations", "at_ease": "At ease", "steer": "Steer for my mark", "signal": "The agreed signal",
	"standing_hide": "Wait hidden", "standing_follow": "Shadow me", "standing_signal": "Come at my signal", "standing_distract": "Make a noise at my signal"}
const QUIET := ["follow", "stay", "at_ease"]
const LANTERN_REACH := 600.0

static var standing := "":                 ## standing order in force ("" = none)
	get:
		var b := _bill()
		return b.standing if b else ""

## Everybody who can hear or see the order obeys, sooner or later. False: nobody noticed.
static func give(order: String, who := "all", from: Person = null, target: Variant = null) -> bool:
	if from == null:
		from = Game.captain
	if from == null or not WORDS.has(order):
		return false
	var crew := _crew()
	var here := crew.filter(func(c: Crew) -> bool: return c.ship == from.ship and from.ship != null or c.global_position.distance_to(from.global_position) < 8.0)
	var far := 0.0
	for c: Crew in here:
		far = maxf(far, c.global_position.distance_to(from.global_position))
	var kind := "voice" if order in QUIET or not here.is_empty() and far < 7.0 else "shout"
	if order == "signal" and here.is_empty():
		return _lantern(crew, from) or _whistle(crew, from)
	Game.say(from, "You", WORDS[order], kind)
	var ev := {"pos": from.eye(), "loud": Sim.LOUD[kind], "kind": kind, "ship": from.ship}
	var heard := crew.filter(func(c: Crew) -> bool: return Sim.hearing(ev, c.eye(), c.ship) > 0.03)
	if heard.is_empty() and here.is_empty():
		return _lantern(crew, from, order, target)
	return _deliver(heard, order, who, from, target)

static func _deliver(heard: Array, order: String, who: String, from: Person, target: Variant) -> bool:
	if who != "all":
		heard = heard.filter(func(c: Crew) -> bool: return c.crew_id == who)
	if heard.is_empty():
		return false
	var best: Array = Crew.BEST_FOR.get(order, [])
	heard.sort_custom(func(a: Crew, b: Crew) -> bool:
		return (0.0 if a.crew_id in best else 100.0) + a.global_position.distance_to(from.global_position) < (0.0 if b.crew_id in best else 100.0) + b.global_position.distance_to(from.global_position))
	if order == "follow" and who == "all":
		heard = heard.filter(func(c: Crew) -> bool: return c.travel.leader == null).slice(0, 1)      # one at a time: each is a pair of hands less aboard
	var spokesman := true
	for c: Crew in heard:
		c.obey(order, from, target, spokesman)
		spokesman = false
	return true

## A light shown from far away. Seen by whoever keeps a lookout, on either side.
static func _lantern(crew: Array, from: Person, order := "signal", target: Variant = null) -> bool:
	var items: Variant = from.get("items")
	if not items is Dictionary or items.get("lantern", 0) <= 0 or from.ship and from.ship.is_indoors(from.global_position):
		return false
	Game.fx.emit("lantern_flash", from.eye() + Vector3.UP * 0.4, 1.0)
	Perception.flash(from.eye(), from)
	var saw := crew.filter(func(c: Crew) -> bool:
		return c.global_position.distance_to(from.global_position) < LANTERN_REACH * (1.0 - 0.7 * Sim.fog) and not (c.ship and c.ship.is_indoors(c.global_position)) and Senses.clear(c.eye() + Vector3.UP, from.eye()))
	return _deliver(saw, order, "all", from, target)

static func _whistle(crew: Array, from: Person) -> bool:
	Sim.make_noise(from.eye(), "whistle", from)
	var ev := {"pos": from.eye(), "loud": Sim.LOUD.whistle, "kind": "whistle", "ship": from.ship}
	return _deliver(crew.filter(func(c: Crew) -> bool: return Sim.hearing(ev, c.eye(), c.ship) > 0.0), "signal", "all", from, null)

static func _crew() -> Array:
	return Senses.people().filter(func(p: Person) -> bool: return p is Crew and p.can_act())

static func _bill() -> Watchbill:
	for p in Senses.people():
		if p is Crew and p.bill:
			return p.bill
	return null
