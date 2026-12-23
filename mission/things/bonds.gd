class_name Bonds extends Thing
## Rope on somebody's wrists. A child of that person; anyone may cut it.
var held: Person
static func tie(who: Person) -> Bonds:
	who.bound = true
	var b := Bonds.new()
	b.held = who
	b.hold = 1.4
	b.position = Vector3(0, 0.9, 0)
	who.add_child(b)
	return b

func prompt_for(who: Person) -> String:
	return "Cut %s loose" % held.person_name if who != held and held.bound and not held.dead else ""

func used_by(_who: Person) -> void:
	held.bound = false
	queue_free()
