extends Node
## Autoload `Sea`. Single source of truth for wind, waves and depth.
## The CPU function `height()` and the water shader MUST use the same WAVES table.

## Each wave: direction (x,z), wavelength m, amplitude m, speed factor.
const WAVES := [
	[Vector2(1.0, 0.15), 46.0, 0.34],
	[Vector2(0.85, -0.5), 27.0, 0.20],
	[Vector2(0.6, 0.8), 15.0, 0.10],
	[Vector2(1.0, -0.1), 8.5, 0.05],
]
const G := 9.81
const WORLD_HALF := Vector2(1150, 850)   ## playable half extents, x east, z south

signal wind_shift_warned(new_dir: Vector3, in_seconds: float)

var time := 0.0
var roughness := 1.0                      ## multiplies every amplitude
var wind_dir := Vector3(1, 0, 0)          ## unit vector the wind blows TOWARD (usual wind: from the west)
var wind_speed := 8.0                     ## m/s, 4 light .. 14 strong
## Set by the world module: func(x, z) -> float, terrain height in metres (negative = under water).
var terrain: Callable = Callable()
## Set by the weather: func(pos) -> float, how much of the wind reaches this place (1 = all, more in a gust, less in the lee of land).
var local_wind: Callable = Callable()

func _ready() -> void:
	process_physics_priority = -100

func _physics_process(delta: float) -> void:
	time += delta

## Water surface height (y) at a world position.
func height(x: float, z: float) -> float:
	var h := 0.0
	for w in WAVES:
		var d: Vector2 = w[0].normalized()
		var k: float = TAU / w[1]
		h += w[2] * sin(k * (d.x * x + d.y * z) - sqrt(G * k) * time)
	return h * roughness * shelter(x, z)

## 0..1 wave damping near land.
func shelter(x: float, z: float) -> float:
	return clampf(depth(x, z) / 9.0, 0.25, 1.0)

func normal(x: float, z: float) -> Vector3:
	var e := 1.0
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()

func terrain_height(x: float, z: float) -> float:
	return terrain.call(x, z) if terrain.is_valid() else -40.0

func wind_here(pos: Vector3) -> float:
	return wind_speed * (float(local_wind.call(pos)) if local_wind.is_valid() else 1.0)

## Water depth in metres at still water (0 on land).
func depth(x: float, z: float) -> float:
	return maxf(0.0, -terrain_height(x, z))
