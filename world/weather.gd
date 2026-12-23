class_name Weather extends Node
## The wind. Every change is announced 60 s ahead: signal, a cloud bank where it will come from, and
## patches of the new wind on the water. Speeds change slowly. Runs in physics so it follows simulated time.
const USUAL := Vector3(1, 0, 0)            ## from the west
var auto := true
var next_dir := USUAL
var next_speed := 8.0
var warning := 0.0                         ## seconds left of the warning, 0 = none
var front := 0.0                           ## strength of the cloud bank 0..1
var front_from := -USUAL                   ## horizon the new wind comes from
# the two wind textures on the water: direction, metres drifted, weight
var dir_a := USUAL
var dir_b := USUAL
var drift_a := 0.0
var drift_b := 0.0
var mix_b := 0.0
var _turning := 0.0
var _from := USUAL
var _wait := 170.0
var _rng := RandomNumberGenerator.new()
var _away := false

func _init() -> void:
	_rng.randomize()

func _ready() -> void:
	process_physics_priority = -99
	Sea.wind_dir = USUAL
	Sea.wind_speed = 8.0

## Announce a new wind. It arrives after `in_seconds`.
func shift(to: Vector3, speed: float, in_seconds := 60.0) -> void:
	next_dir = Vector3(to.x, 0, to.z).normalized()
	next_speed = speed
	warning = in_seconds
	front_from = -next_dir
	dir_b = next_dir
	drift_b = drift_a
	Sea.wind_shift_warned.emit(next_dir, in_seconds)

func _physics_process(delta: float) -> void:
	drift_a += Sea.wind_speed * delta
	drift_b += Sea.wind_speed * delta
	if warning > 0.0:
		warning = maxf(warning - delta, 0.0)
		front = move_toward(front, 1.0, delta / 35.0)
		mix_b = move_toward(mix_b, 0.45, delta / 60.0)
		if warning == 0.0:
			_from = Sea.wind_dir
			_turning = 18.0
	elif _turning > 0.0:
		_turning = maxf(_turning - delta, 0.0)
		var k := smoothstep(0.0, 1.0, 1.0 - _turning / 18.0)
		Sea.wind_dir = _from.slerp(next_dir, k).normalized()
		mix_b = lerpf(0.45, 1.0, k)
		if _turning == 0.0:
			dir_a = next_dir
			drift_a = drift_b
			mix_b = 0.0
	else:
		front = move_toward(front, 0.0, delta / 50.0)
		_wait -= delta
		if auto and _wait <= 0.0:
			_wait = _rng.randf_range(110.0, 190.0)
			_away = not _away
			var turn := deg_to_rad(_rng.randf_range(24.0, 48.0)) * (1.0 if _rng.randf() < 0.5 else -1.0) if _away else 0.0
			shift(USUAL.rotated(Vector3.UP, turn), _rng.randf_range(7.5, 11.0) if _away else _rng.randf_range(6.5, 9.0))
	if warning == 0.0:
		Sea.wind_speed = move_toward(Sea.wind_speed, next_speed, delta * 0.12)
	Sea.roughness = move_toward(Sea.roughness, remap(Sea.wind_speed, 4.0, 14.0, 0.75, 1.45), delta * 0.02)
