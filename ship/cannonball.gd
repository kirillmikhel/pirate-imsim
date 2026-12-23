class_name Cannonball extends Node3D
## An iron ball in flight. Hits whatever is in the way: hull, rigging, people, sea or land.
var velocity := Vector3.ZERO
var shooter: Ship
var age := 0.0
var _through := {}                    ## ships whose rigging it already crossed

static func launch(from_ship: Ship, pos: Vector3, vel: Vector3) -> Cannonball:
	var c := Cannonball.new()
	c.shooter = from_ship
	c.velocity = vel
	var m := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.13; ball.height = 0.26; ball.radial_segments = 8; ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.06)
	ball.material = mat
	m.mesh = ball
	c.add_child(m)
	from_ship.get_parent().add_child(c)
	c.global_position = pos
	c.reset_physics_interpolation()
	return c

func _physics_process(delta: float) -> void:
	age += delta
	if not is_instance_valid(shooter):
		shooter = null
	velocity.y -= ShipGuns.GRAVITY * delta
	var a := global_position
	var b := a + velocity * delta
	_rigging(a, b)
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 2 | 4 | 8)
	if age < 0.25 and shooter:
		q.exclude = [shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.position.y > Sea.height(hit.position.x, hit.position.z) - 0.8:
		_strike(hit)
		return
	if b.y < Sea.height(b.x, b.z):
		Game.fx.emit("splash", b, 1.5)
		Sim.make_noise(b, "splash", shooter, 4.0)
		queue_free()
		return
	global_position = b
	if age > 12.0:
		queue_free()

func _strike(hit: Dictionary) -> void:
	var dir := velocity.normalized()
	var at: Vector3 = hit.position
	Game.fx.emit("splinters", at, 1.0)
	Sim.make_noise(at, "break", shooter, 3.0)
	if hit.collider is Person:
		Game.fx.emit("blood", at, 1.0)
		hit.collider.receive_stim(Stim.FORCE, 130.0, at - dir, shooter)
	Stim.emit(Stim.FORCE, at, 2.4, 55.0, shooter)
	if hit.collider is Ship:
		var s: Ship = hit.collider
		var p := s.to_local(at)
		if p.z > s.layout.length * 0.5 - 1.6 and p.y < s.waterline() + 1.0:
			s.break_rudder()
		s.breach(at + dir * 0.15, 1.0)
	queue_free()

## Masts and canvas are not in the collision, so test the space they fill.
func _rigging(a: Vector3, b: Vector3) -> void:
	for s in Ship.all:
		if not is_instance_valid(s) or s.gone or s == shooter or _through.has(s) or s.layout.length < 10.0:
			continue
		if s.global_position.distance_squared_to(b) > 1600.0:
			continue
		var l := s.layout
		var low := s.weather_deck() + 2.2
		var box := AABB(Vector3(-l.half_beam_max * 1.2, low, -l.length * 0.42), Vector3(l.half_beam_max * 2.4, l.length * 0.75, l.length * 0.8))
		if box.intersects_segment(s.to_local(a), s.to_local(b)):
			_through[s] = true
			var chance := 0.45 + 0.55 * s.sail_set
			if randf() < chance:
				s.hurt_sails(float(s.spec.sail_hp) * randf_range(0.7, 1.3))
				Game.fx.emit("splinters", b, 0.6)
				velocity *= 0.85
