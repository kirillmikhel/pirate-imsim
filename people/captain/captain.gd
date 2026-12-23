class_name Captain extends Person
## STUB. Owned by the captain module.
var at_station := ""                       ## "", "helm", "gun_p"... while the player works a ship job
var tool := "none"
func _ready() -> void:
	super()
	Game.captain = self
func _physics_process(delta: float) -> void:
	move(delta)
