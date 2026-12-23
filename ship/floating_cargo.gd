class_name FloatingCargo extends Node3D
## Something thrown overboard. It bobs, drifts slowly, marks the course of whoever dropped it, and tempts the greedy.
var kind := "rum"
var tons := 2.5
var dropped_at := 0.0                 ## Sea.time
var life := 600.0
var _y := 0.0
var _spin := 0.0

static func drop(parent: Node, at: Vector3, piece: Dictionary, by: Node) -> FloatingCargo:
	Sim.make_noise(at, "splash", by, 2.0)
	Game.fx.emit("splash", at, 0.8)
	if not piece.floats:
		return null
	var f := FloatingCargo.new()
	f.kind = piece.kind
	f.tons = piece.tons
	f.dropped_at = Sea.time
	parent.add_child(f)
	f.global_position = Vector3(at.x, Sea.height(at.x, at.z), at.z)
	f._y = f.global_position.y
	f.reset_physics_interpolation()
	return f

func _ready() -> void:
	add_to_group("floating_cargo")
	add_to_group("interactable")
	add_to_group("visible_thing")
	rotation.y = randf() * TAU
	_spin = randf_range(-0.1, 0.1)
	add_child(ShipProps.make({"rum": "rum_barrel", "salt_pork": "barrel", "planks": "planks"}.get(kind, "crate"), Vector3(0.9, 0.7, 0.9)))

func _physics_process(delta: float) -> void:
	life -= delta
	var p := global_position + Sea.wind_dir * 0.12 * delta
	var surface := Sea.height(p.x, p.z) - 0.35 - maxf(0.0, (30.0 - life) * 0.1)
	_y = lerpf(_y, surface, 1.0 - exp(-delta * 3.0))
	global_position = Vector3(p.x, _y, p.z)
	rotation.y += _spin * delta
	if life <= 0.0:
		queue_free()

func oddity() -> Dictionary:
	return {"what": "cargo in the water", "weight": 0.4}

func interact_prompt(who: Person) -> String:
	return "Haul it aboard" if who.ship and kind != "planks" and who.ship.layout_id != "rowboat" else ""

func interact_time() -> float:
	return 2.5

func interact_range() -> float:
	return 5.0

func interact(who: Person) -> void:
	if who.ship:
		who.ship.stow(kind, tons)
		queue_free()
