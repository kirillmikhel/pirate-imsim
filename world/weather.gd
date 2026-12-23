class_name Weather extends Node
## The wind. Every change is announced 60 s ahead: signal, a cloud bank where it will come from, and
## patches of the new wind on the water. Speeds change slowly. Runs in physics so it follows simulated time.
signal moon_cloud_warned(in_seconds: float)   ## a thick cloud is drifting toward the moon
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
# gusts: squalls that wander downwind, {pos, r, k}. A ship inside one feels k more wind; the lee between feels less.
var gusts: Array[Dictionary] = []
# the cloud on its way to the moon
var cloud_in := 0.0                        ## seconds until it covers the moon, 0 = none on its way
var cloud_left := 0.0                      ## seconds it still covers the moon
var veil := 0.0                            ## 0 clear .. 1 covered
var _cloud_wait := 120.0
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
	Sea.local_wind = local
	for i in 5:
		gusts.append(_new_gust(true))

func _new_gust(anywhere: bool) -> Dictionary:
	var half := Sea.WORLD_HALF
	var p := Vector3(_rng.randf_range(-half.x, half.x), 0, _rng.randf_range(-half.y, half.y))
	if not anywhere:
		p = Vector3(-Sea.wind_dir.x * half.x if absf(Sea.wind_dir.x) > 0.4 else p.x, 0, p.z)
	return {"pos": p, "r": _rng.randf_range(80.0, 150.0), "k": _rng.randf_range(0.35, 0.65)}

## Share of the wind that reaches a place.
func local(pos: Vector3) -> float:
	var k := 1.0
	for g in gusts:
		var d := Vector2(pos.x - g.pos.x, pos.z - g.pos.z).length()
		k = maxf(k, 1.0 + float(g.k) * (1.0 - smoothstep(float(g.r) * 0.5, float(g.r), d)))
	return k * (1.0 - 0.6 * lee(pos))

## 0..1: high ground to windward steals the wind.
func lee(pos: Vector3) -> float:
	var worst := 0.0
	for d in [25.0, 50.0, 80.0, 115.0, 155.0]:
		var p: Vector3 = pos - Sea.wind_dir * d
		worst = maxf(worst, clampf((Sea.terrain_height(p.x, p.z) - 5.0) / (d * 0.22), 0.0, 1.0))
	return worst

## Send a cloud over the moon.
func cover_moon(in_seconds := 28.0, lasting := 65.0) -> void:
	cloud_in = in_seconds
	cloud_left = lasting
	moon_cloud_warned.emit(in_seconds)

func _clouds(delta: float) -> void:
	if cloud_in > 0.0:
		cloud_in = maxf(cloud_in - delta, 0.0)
	elif cloud_left > 0.0:
		cloud_left = maxf(cloud_left - delta, 0.0)
	elif auto:
		_cloud_wait -= delta
		if _cloud_wait <= 0.0 and Sim.night_hours() > 2.9:
			_cloud_wait = _rng.randf_range(80.0, 150.0)
			cover_moon(28.0, _rng.randf_range(50.0, 80.0))
	veil = move_toward(veil, 1.0 if cloud_in <= 0.0 and cloud_left > 0.0 else 0.0, delta / 8.0)
	for i in gusts.size():
		gusts[i].pos += Sea.wind_dir * Sea.wind_speed * 0.9 * delta
		if absf(gusts[i].pos.x) > Sea.WORLD_HALF.x + 100.0 or absf(gusts[i].pos.z) > Sea.WORLD_HALF.y + 100.0:
			gusts[i] = _new_gust(false)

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
	_clouds(delta)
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
