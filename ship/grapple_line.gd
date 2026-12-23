class_name GrappleLine extends Node3D
## Two hooks and their lines, fast in the rail of the ship that was caught. Anybody can cut them.
var held: Ship
var by: Ship

static func hook(from_ship: Ship, to: Ship) -> void:
	for c in to.get_children():
		if c is GrappleLine:
			c.queue_free()
	var l := GrappleLine.new()
	l.held = to
	l.by = from_ship
	var side := signf(to.to_local(from_ship.global_position).x)
	l.position = to.nav.nearest_pos(Vector3(side * to.layout.half_beam_max, to.weather_deck(), 0)) + Vector3(side * 0.5, 0.9, 0)
	to.add_child(l)
	l.add_to_group("interactable")
	var h := Props.make("hook")
	if h:
		l.add_child(h)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(by) or by.grappled != held:
		queue_free()

func interact_prompt(_who: Person) -> String:
	return "Cut the grapples"

func interact_time() -> float:
	return 2.5

func interact_range() -> float:
	return 2.2

func interact(who: Person) -> void:
	Sim.make_noise(global_position, "chop", who)
	by.cast_off()
	held.cast_off()
