class_name Locker extends Thing
## A chest or locker holding items. Confiscated tools end up in one.
signal emptied(by: Person)
var contents := {}
var title := "the chest"
var locked := false

static func make(s: Ship, at: Vector3, text: String, what: Dictionary, prop_name := "chest") -> Locker:
	var l := Locker.new()
	l.title = text
	l.contents = what
	l.hold = 0.8
	l.add_child(Kit.prop(prop_name, Vector3(0.8, 0.6, 0.5), Color(0.3, 0.2, 0.12)))
	l.on(s, at)
	return l

func prompt_for(_who: Person) -> String:
	return "" if contents.is_empty() else "Search " + title

func used_by(who: Person) -> void:
	var names: Array[String] = []
	for k: String in contents:
		Kit.give(who, k, contents[k])
		names.append(k.replace("_", " "))
	contents = {}
	Sim.make_noise(global_position, "sneak", who, 2.0)
	Game.hint.emit("Found: " + ", ".join(names))
	emptied.emit(who)
