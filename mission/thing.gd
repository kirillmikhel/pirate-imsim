class_name Thing extends Node3D
## Base of every mission object: an interactable that sits on a ship (child of the ship, ship-local position).
## Override `prompt_for` and `used_by`. Nothing here knows or cares which Person is using it.

var ship: Ship
var reach := 1.7
var hold := 0.0                    ## seconds the key must be held
var interact_noise := ""           ## kind of noise made while holding
var _last_user: Person

func _init() -> void:
	add_to_group("interactable")

func on(s: Ship, local: Vector3, yaw := 0.0) -> Thing:
	ship = s
	position = local
	rotation.y = yaw
	s.add_child(self)
	return self

func prompt_for(_who: Person) -> String:
	return ""

func used_by(_who: Person) -> void:
	pass

func interact_prompt(who: Person) -> String:
	_last_user = who
	return prompt_for(who)

func interact(who: Person) -> void:
	if prompt_for(who) != "":
		used_by(who)

func interact_time() -> float:
	return hold

func interact_range() -> float:
	return reach
