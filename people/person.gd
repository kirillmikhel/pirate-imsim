class_name Person extends CharacterBody3D
## Shared body for the captain and everyone else. Subclasses decide where to go; this class does the moving.
## While aboard, a Person is a CHILD of the Ship, and `velocity` holds only motion relative to the deck.

signal hurt(amount: float, by: Node)
signal downed(dead: bool, by: Node)
signal changed_ship(ship: Ship)

const GRAVITY := 16.0
@export var person_name := ""
@export var faction := "none"              ## navy, free, crew, prisoner
@export var clothes := "plain"             ## visible trait: plain, pirate, navy, officer, prisoner
var ship: Ship
var health := 100.0
var dead := false
var unconscious := 0.0                     ## seconds left
var asleep := false
var drunk := 0.0                           ## 0..1
var fear := 0.0                            ## 0..1
var wet := 0.0                             ## seconds until dry
var bloody := false
var weapon_out := false
var blocking := false                      ## guard up: stops blades from the front
var sneaking := false
var swimming := false
var climbing := false                      ## set by whoever scripts a climb; disables gravity and steering
var bound := false
var dive := 0.0                            ## 0 = swim at the surface, 1 = under water (hidden, holding breath)
var staggered := 0.0                       ## seconds off balance: cannot walk, strike or block
var dazzled := 0.0                         ## seconds of blindness after a bright light in the eyes
var carrying: Node3D = null
var carried_by: Person = null
var wish := Vector3.ZERO                   ## desired velocity, WORLD space, horizontal
var jump_now := false
var on_floor := false
var _stride := 0.0
var _vy := 0.0
var _collider: CollisionShape3D
var hidden_in: Node3D = null               ## a HidingPlace: out of sight, out of play
var _push := Vector3.ZERO                  ## shove momentum, world space, fades quickly
var _exposure := 0.0
var _exposure_time := -1.0

func _init() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 8
	floor_max_angle = deg_to_rad(56)
	floor_snap_length = 0.35
	platform_floor_layers = 0              # the ship already carries us; no platform velocity
	platform_wall_layers = 0
	_collider = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.28
	c.height = 1.7
	_collider.shape = c
	_collider.position.y = 0.85
	add_child(_collider)

func _ready() -> void:
	add_to_group("person")
	add_to_group("reactive")

func can_act() -> bool:
	return not dead and unconscious <= 0.0 and not asleep and not bound and carried_by == null

func eye() -> Vector3:
	return global_position + global_basis.y * (1.05 if sneaking else 1.58)

func chest() -> Vector3:
	return global_position + global_basis.y * (0.7 if sneaking else 1.15)

func facing() -> Vector3:
	return -global_basis.z

## How easy this person is to see right now, 0..1: light on the body, posture, movement. The guards' senses
## and the captain's own display both use this, so what the player reads is what the guards get.
func exposure() -> float:
	if hidden_in:
		return 0.0
	if absf(Sea.time - _exposure_time) < 0.1:
		return _exposure
	_exposure_time = Sea.time
	var e := Sim.light_at(chest())
	if swimming:
		e *= 0.35 * (1.0 - dive)
	elif climbing:
		e *= 0.8
	else:
		e *= (0.6 if sneaking else 1.0) * (0.7 + 0.12 * minf(flat_speed(), 5.0))
	_exposure = clampf(e, 0.0, 1.0)
	return _exposure

## What someone looking at this person can read.
func traits() -> Dictionary:
	return {"clothes": clothes, "weapon": weapon_out, "wet": wet > 0.0, "bloody": bloody, "sneaking": sneaking,
		"carrying_body": carrying is Person, "face": person_name}

# --- moving -------------------------------------------------------------------
func move(delta: float) -> void:
	_board_check()
	collision_layer = 0 if dead or unconscious > 0.0 else 4      # nobody trips over a body lying in a doorway
	staggered = maxf(0.0, staggered - delta)
	dazzled = maxf(0.0, dazzled - delta)
	if climbing or carried_by or hidden_in:
		velocity = Vector3.ZERO
		return
	if staggered > 0.0:
		wish = Vector3.ZERO
	var up := ship.global_basis.y if ship else Vector3.UP
	up_direction = up
	var surface := Sea.height(global_position.x, global_position.z)
	var indoors := ship != null and ship.contains(global_position)
	var submerged := surface - global_position.y
	var swam := swimming
	swimming = not indoors and submerged > (0.9 if swimming else 1.15)
	if swimming and not swam and _vy < -3.5:
		Sim.make_noise(global_position, "splash", self, clampf(-_vy / 9.0, 0.2, 1.5))     # let down gently from a rope it is hardly a sound
		Game.fx.emit("splash", Vector3(global_position.x, surface, global_position.z), clampf(-_vy / 8.0, 0.3, 1.5))
	if swimming:
		wet = 60.0
		_vy = lerpf(_vy, clampf((submerged - 1.35 - dive * 1.5) * 3.0, -2.5, 2.5), delta * 5.0)
		velocity = wish.limit_length(1.7) + Vector3.UP * _vy
		move_and_slide()
		on_floor = false
		return
	wet = maxf(0.0, wet - delta)
	if on_floor:
		_vy = -4.0 if wish.dot(get_floor_normal() - up) > 0.05 else 0.0   # stay glued when walking down steep stairs
		if jump_now:
			_vy = 5.6
			Sim.make_noise(global_position, "step", self)
	else:
		_vy -= GRAVITY * delta
	jump_now = false
	_push = _push.move_toward(Vector3.ZERO, delta * (9.0 if on_floor else 2.0))
	var flat := wish + _push
	flat -= up * flat.dot(up)
	velocity = flat + up * _vy
	floor_snap_length = 0.0 if _vy > 0.1 else 0.35
	var was := on_floor
	var fall := -_vy
	move_and_slide()
	on_floor = is_on_floor()
	if was and not on_floor and _vy < 0.0:
		_vy = 0.0                         # stepped off an edge: start the fall from rest
	if on_floor and not was and fall > 5.0:
		Sim.make_noise(global_position, "land", self)
		if fall > 13.0:
			damage((fall - 13.0) * 12.0, null)
	if is_on_ceiling():
		_vy = minf(_vy, 0.0)
	if on_floor:
		_footsteps((velocity - up * velocity.dot(up)).length(), delta)   # real speed: no steps against a wall

func flat_speed() -> float:
	return Vector2(wish.x, wish.z).length()

func _footsteps(v: float, delta: float) -> void:
	_stride += v * delta
	if _stride > (1.1 if v > 3.2 else 0.8):
		_stride = 0.0
		var kind := "sneak" if sneaking else ("run" if v > 3.2 else "step")
		Sim.make_noise(global_position, kind, self, (1.5 if wet > 0.0 else 1.0) * (1.4 if carrying else 1.0))

## Attach to whichever ship is under our feet.
func _board_check() -> void:
	if carried_by or hidden_in or climbing:    # a climb decides for itself which ship it belongs to
		return
	if ship and is_instance_valid(ship) and ship.contains(global_position + Vector3.UP * 0.3):
		return                             # where two hulls overlap, you stay on your own
	var here := Ship.containing(global_position + Vector3.UP * 0.3)
	if here == null and ship and not swimming and not climbing and ship.to_local(global_position).y > 0.5 \
			and ship.global_position.distance_to(global_position) < ship.layout.length * 0.5 + 4.0:
		here = ship if not on_floor else null      # keep the ship's motion during a jump
	if here != ship:
		go_aboard(here)

func go_aboard(s: Ship) -> void:
	ship = s
	var g := global_transform
	var parent: Node = s if s else Game.world
	if parent and get_parent() != parent:
		_change_parent.call_deferred(parent)
	global_transform = g
	changed_ship.emit(s)

func _change_parent(parent: Node) -> void:
	if is_instance_valid(parent) and get_parent() != parent:
		reparent(parent, true)
		reset_physics_interpolation()     # or it is drawn for a frame at the old local place in the new parent

func place(world_pos: Vector3, look := Vector3.ZERO) -> void:
	global_position = world_pos
	_vy = 0.0
	if look != Vector3.ZERO:
		face(look, 1.0)
	reset_physics_interpolation()

## Turn toward a world direction. t = 0..1 fraction this call. Keeps feet on the deck plane.
func face(dir: Vector3, t := 0.2) -> void:
	var parent_basis := (get_parent() as Node3D).global_basis.orthonormalized() if get_parent() is Node3D else Basis()
	var local := parent_basis.inverse() * dir
	if Vector2(local.x, local.z).length() < 0.01:
		return
	rotation = Vector3(0, lerp_angle(rotation.y, atan2(-local.x, -local.z), t), 0)

# --- being affected -----------------------------------------------------------
func receive_stim(kind: String, amount: float, from: Vector3, source: Node) -> void:
	match kind:
		Stim.FIRE:
			if not swimming and wet < 30.0:
				fear = minf(1.0, fear + 0.15 * amount)
				damage(amount * 6.0, source)
		Stim.FORCE:
			damage(amount, source)
			if amount > 25.0 and not dead:
				knock_out(12.0, source)
			velocity += (global_position - from).normalized() * amount * 0.05
		Stim.WATER:
			wet = 60.0

func damage(amount: float, by: Node) -> void:
	if dead:
		return
	health -= amount
	hurt.emit(amount, by)
	if health <= 0.0:
		dead = true
		_drop_down()
		downed.emit(true, by)

## Every hand-to-hand blow goes through here, whoever deals it. A raised guard (`blocking`) stops it
## from the front only. Override to parry.
## Returns "hit", "blocked" or "parried"; a parried attacker is staggered.
func strike(amount: float, by: Person) -> String:
	if blocking and can_act() and by and facing().angle_to(by.global_position - global_position) < 1.15:
		Sim.make_noise(global_position, "clang", self)
		Game.fx.emit("sparks", chest() + facing() * 0.4, 0.5)
		return "blocked"
	Game.fx.emit("blood", chest(), amount / 40.0)
	damage(amount, by)
	return "hit"

## Push someone. Next to a rail or an open edge they go over it.
func shove(dir: Vector3, power: float, _by: Node = null) -> void:
	dir.y = 0.0
	dir = dir.normalized()
	staggered = maxf(staggered, 0.3 * power)
	_push = dir * minf(power, 3.0) * 2.0
	if ship and not ship.is_indoors(global_position):
		var out := ship.to_local(global_position + dir)
		var hb := ship.layout.half_beam(out.z)
		var here := ship.to_local(global_position)
		var beyond := absf(out.x) > hb and absf(out.x) > absf(here.x)
		if beyond or absf(out.z) > ship.layout.length * 0.5:
			global_position += dir * 0.95 + Vector3.UP * 1.05
			_vy = 1.5

func knock_out(seconds: float, by: Node) -> void:
	if dead:
		return
	unconscious = maxf(unconscious, seconds)
	_drop_down()
	downed.emit(false, by)

func _drop_down() -> void:
	wish = Vector3.ZERO
	if carrying:
		carrying = null
