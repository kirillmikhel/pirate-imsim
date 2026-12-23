class_name Flare extends Node3D
## A signal rocket: climbs, bursts, and hangs burning over the water. Everything beneath it can be seen by everybody.
const REACH := 230.0
const BURNS := 22.0
static var burning: Array = []
var _t := 0.0
var _to := Vector3.ZERO
var _from := Vector3.ZERO
var _light := OmniLight3D.new()

static func launch(from_ship: Ship, over: Vector3) -> Flare:
	var f := Flare.new()
	f._from = from_ship.to_global(Vector3(0, from_ship.weather_deck() + 2.0, 0))
	f._to = Vector3(over.x, 75.0, over.z)
	from_ship.get_parent().add_child(f)
	f.global_position = f._from
	Sim.make_noise(f._from, "pistol", from_ship)
	return f

## How strongly rockets light this place, 0..1.
static func light_on(pos: Vector3) -> float:
	var k := 0.0
	for f in burning:
		if is_instance_valid(f):
			k = maxf(k, 1.0 - smoothstep(REACH * 0.7, REACH, Vector2(pos.x - f.global_position.x, pos.z - f.global_position.z).length()))
	return k

func _ready() -> void:
	_light.omni_range = REACH
	_light.omni_attenuation = 0.7
	_light.light_color = Color("ffd9a8")
	_light.light_energy = 0.0
	add_child(_light)
	add_child(World.halo(3.0))

func _exit_tree() -> void:
	burning.erase(self)

func _physics_process(delta: float) -> void:
	_t += delta
	if _t < 3.0:
		var k := _t / 3.0
		global_position = _from.lerp(_to, k) + Vector3.UP * sin(k * PI) * 12.0
		return
	if not self in burning and _t < BURNS:
		burning.append(self)
		Game.fx.emit("sparks", global_position, 2.0)
	global_position += (Vector3.DOWN * 1.8 + Sea.wind_dir * 1.5) * delta
	_light.light_energy = (2.6 + 0.4 * sin(_t * 31.0)) * smoothstep(3.0, 3.6, _t) * (1.0 - smoothstep(BURNS - 4.0, BURNS, _t))
	if _t > BURNS:
		queue_free()
