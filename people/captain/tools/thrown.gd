class_name Thrown extends Node3D
## A thrown bottle or lantern. Flies, breaks where it lands, and spills what was in it.
const GRAVITY := 13.0
var kind := "rum"
var alight := false
var vel := Vector3.ZERO
var by: Person
var _age := 0.0
var _spin: Node3D

static func throw_from(who: Person, what: String, from: Vector3, velocity_world: Vector3, burning := false) -> Thrown:
	var t := Thrown.new()
	t.kind = what
	t.by = who
	t.alight = burning
	t.vel = velocity_world + (who.ship.velocity_world() if who.ship else Vector3.ZERO)
	who.get_tree().current_scene.add_child(t)
	t.global_position = from
	t.reset_physics_interpolation()
	return t

func _ready() -> void:
	_spin = Gear.prop("lantern" if kind == "lantern" else "bottle")
	add_child(_spin)
	if alight:
		add_child(Gear.glow(Color(1.0, 0.6, 0.25), 1.5, 7.0))

func _physics_process(delta: float) -> void:
	_age += delta
	vel.y -= GRAVITY * delta
	_spin.rotate_object_local(Vector3.RIGHT, delta * 9.0)
	var a := global_position
	var b := a + vel * delta
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 2 | 4 | 8)
	if is_instance_valid(by):
		q.exclude = [by.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_land(hit)
	elif b.y < Sea.height(b.x, b.z) and Ship.containing(b) == null:
		Sim.make_noise(b, "splash", by, 0.6)
		Game.fx.emit("splash", b, 0.3)
		queue_free()
	else:
		global_position = b
		if _age > 8.0:
			queue_free()

func _land(hit: Dictionary) -> void:
	var at: Vector3 = hit.position
	Sim.make_noise(at, "break", by)
	Game.fx.emit("splinters", at, 0.3)
	if hit.collider is Person:
		hit.collider.damage(6.0, by)
		hit.collider.staggered = maxf(hit.collider.staggered, 0.8)
	# what was inside runs down to the floor below
	var s := Ship.containing(at)
	var q := PhysicsRayQueryParameters3D.create(at + hit.normal * 0.15 + Vector3.UP * 0.05, at + hit.normal * 0.15 + Vector3.DOWN * 6.0, 1 | 2)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not floor_hit.is_empty():
		Puddle.spill(s if s else get_tree().current_scene, floor_hit.position + Vector3.UP * 0.01, 14.0 if kind == "lantern" else 22.0, alight)
	if alight:
		Stim.emit(Stim.FIRE, at, 1.3, 2.0, by)
	queue_free()
