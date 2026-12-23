class_name HidingPlace extends Node3D
## A locker, a tarpaulin, a gap behind the barrels. Swallows one body, or hides one able person who can look out.
var prompt := "Hide"
var inside: Person
var station_name := "hiding"
var uses_move := false                         ## any step leaves it

static func make(ship: Node3D, local_pos: Vector3, text := "Hide") -> HidingPlace:
	var h := HidingPlace.new()
	h.prompt = text
	h.position = local_pos
	ship.add_child(h)
	return h

func _ready() -> void:
	add_to_group("interactable")

func interact_prompt(who: Person) -> String:
	if inside:
		return "Pull out the body" if not inside.can_act() and who.carrying == null else ""
	return "Hide the body" if who.carrying is Person else prompt

func interact_time() -> float:
	return 0.7

func interact(who: Person) -> void:
	if inside:
		release()
	elif who.carrying is Person:
		var body := who.carrying as Person
		who.carrying = null
		body.carried_by = null
		_swallow(body)
		Sim.make_noise(global_position, "thud", who, 0.4)
	elif who.has_method("take_station"):
		who.take_station(self)
		_swallow(who)

func _swallow(p: Person) -> void:
	inside = p
	p.hidden_in = self
	p.velocity = Vector3.ZERO
	p.global_position = global_position
	CaptainSight.show_meshes(p, false)

func release() -> void:
	if inside and is_instance_valid(inside):
		inside.hidden_in = null
		CaptainSight.show_meshes(inside, true)
	inside = null

func station_left(_who: Person) -> void:
	release()

func _physics_process(_delta: float) -> void:
	if inside and not is_instance_valid(inside):
		inside = null
	elif inside and not inside.dead and inside.unconscious <= 0.0 and not inside.bound and inside.get("at_station") != "hiding":
		release()                                  # woke up in there
		Sim.make_noise(global_position, "thud", self)
