class_name AnchorCable extends Thing
## The cable where it can be cut: at the winch, or where it comes in through the bow.
signal cut_through(by: Person)
static func make(s: Ship, at: Vector3) -> AnchorCable:
	var c := AnchorCable.new()
	c.hold = 6.0
	c.interact_noise = "sneak"
	c.on(s, at)
	return c

func prompt_for(_who: Person) -> String:
	return "Cut the anchor cable" if ship.anchor_down else ""

func used_by(who: Person) -> void:
	if ship.has_method("cut_cable"):
		ship.call("cut_cable")
	else:
		ship.anchor_down = false
	Sim.make_noise(global_position, "thud", who)
	cut_through.emit(who)
