class_name LampLine extends Thing
## The line the stern lantern is lowered by, made fast low on the transom. With a hook it can be caught from the water.
func _init() -> void:
	super()
	reach = 1.9
	hold = 1.2

func prompt_for(who: Person) -> String:
	var lamp := ship.get_node_or_null("lamp_stern") as Lamp
	return "Catch the lamp line with the hook" if lamp and lamp.lit and Kit.has(who, "hook") else ""

func used_by(who: Person) -> void:
	(ship.get_node("lamp_stern") as Lamp).set_lit(false)
	Sim.make_noise(global_position, "sneak", who)
