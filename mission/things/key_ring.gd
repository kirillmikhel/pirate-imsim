class_name KeyRing extends Thing
## Keys on somebody's belt. A child of that person, so they walk about with it.
var owner_person: Person
static func hang(who: Person) -> KeyRing:
	var k := KeyRing.new()
	k.owner_person = who
	k.reach = 1.5
	k.position = Vector3(0.22, 0.95, 0.12)
	var v := Kit.prop("keys", Vector3(0.05, 0.14, 0.05), Color(0.7, 0.68, 0.6))
	k.add_child(v)
	who.add_child(k)
	return k

func _physics_process(_d: float) -> void:
	visible = Kit.has(owner_person, "iron_keys")

func prompt_for(who: Person) -> String:
	if who == owner_person or owner_person.dead or owner_person.unconscious > 0.0 or not Kit.has(owner_person, "iron_keys"):
		return ""                         # the fallen are searched, not robbed
	hold = 1.6
	if owner_person.asleep:
		return "Lift the keys from the belt"
	var to := who.global_position - owner_person.global_position
	return "Lift the keys from the belt" if owner_person.facing().dot(to.normalized()) < 0.1 else ""

func used_by(who: Person) -> void:
	Kit.bag(owner_person)["iron_keys"] = 0
	Kit.give(who, "iron_keys", 1)
	if owner_person.can_act() and not who.sneaking:
		Sim.make_noise(global_position, "step", who)
