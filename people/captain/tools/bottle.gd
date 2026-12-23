class_name RumBottle extends Reactive
## A full bottle standing about. Tempting to some, breakable by all.
var item_id := "rum"

static func stand(on: Node3D, world_pos: Vector3) -> RumBottle:
	var b := RumBottle.new()
	b.mat = Mat.RUM
	b.hp = 5.0
	b.fuel = 15.0
	b.size = 0.4
	on.add_child(b)
	b.global_position = world_pos
	return b

func _ready() -> void:
	super()
	add_to_group("loose")
	add_to_group("interactable")
	add_to_group("visible_thing")
	add_child(Gear.prop("bottle"))
	broken.connect(func(_from):
		Puddle.spill(get_parent(), global_position, 20.0, burning)
		queue_free())

func oddity() -> Dictionary:
	return {"what": "rum", "weight": 0.15}

func interact_prompt(_who: Person) -> String:
	return "Take the rum"

func interact(who: Person) -> void:
	take(who)

func take(who: Node) -> void:
	if who.has_method("give"):
		who.give("rum")
	elif "items" in who:
		who.items["rum"] = who.items.get("rum", 0) + 1
	queue_free()
