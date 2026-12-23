class_name Hud extends CanvasLayer
static func hunter_of(ship: Ship) -> Awareness:
	for c in ship.get_children():
		if not c is Person and c.get("awareness") is Awareness:
			return c.awareness
	return ship.get("awareness") as Awareness
func _ready() -> void:
	if get_tree().get_nodes_in_group("fx").is_empty():
		Game.world.add_child.call_deferred(Fx.new())
