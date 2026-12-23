class_name PowderGrain extends Node3D
## One pinch of a powder trail. It knows nothing of its neighbours: each burning pinch is simply fire,
## and fire lights powder. So a trail burns along its line, sets off kegs, and fails where it got wet.
const SPACING := 0.34
static var _mesh: CylinderMesh
var wet := false
var _lit_for := -1.0
var _by: Node

func _ready() -> void:
	add_to_group("reactive")
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.top_radius = 0.08
		_mesh.bottom_radius = 0.17
		_mesh.height = 0.018
		_mesh.radial_segments = 7
		_mesh.rings = 0
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.045, 0.045, 0.05)
		_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(randf_range(0.8, 1.4), 1.0, randf_range(0.8, 1.4))
	add_child(mi)
	set_physics_process(false)

func receive_stim(kind: String, amount: float, _from: Vector3, source: Node) -> void:
	if kind == Stim.WATER:
		wet = true
	elif kind == Stim.FIRE and not wet and _lit_for < 0.0 and amount > 0.15:
		_lit_for = 0.0
		_by = source
		set_physics_process(true)

func _physics_process(delta: float) -> void:
	_lit_for += delta
	if _lit_for > 0.075:
		Stim.emit(Stim.FIRE, global_position + Vector3.UP * 0.05, 0.62, 0.8, _by if is_instance_valid(_by) else null)
		Sim.make_noise(global_position, "fire", self, 0.5)
		Game.fx.emit("sparks", global_position, 0.5)
		queue_free()

# --- lighting it by hand; only the ends of a trail are in the "interactable" group --------------
func interact_prompt(who: Person) -> String:
	return "Light the powder" if not wet and "items" in who and who.items.get("lantern", 0) > 0 else ""

func interact_time() -> float:
	return 0.6

func interact(who: Person) -> void:
	receive_stim(Stim.FIRE, 1.0, global_position, who)
