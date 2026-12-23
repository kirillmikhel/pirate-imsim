class_name NightSky extends Node3D
## Sky dome, moon light, ambient light and fog. Colours come from the hour in Sim, nothing else.
## Keys: hours since 18:00 -> [zenith, horizon, glow, ambient colour, ambient energy, moon light, stars, Sim light]
const KEYS := [
	[0.0, Color("4f7fb5"), Color("b9cbd6"), Color("000000"), Color("a9bdd0"), 1.0, 0.0, 0.0, 0.95],
	[1.6, Color("35598f"), Color("8aa0bb"), Color("ff9a4d"), Color("8e96bd"), 0.95, 0.15, 0.0, 0.60],
	[2.5, Color("213e72"), Color("5f7ea6"), Color("ee7a3c"), Color("6d83b8"), 0.96, 0.50, 0.35, 0.34],
	[3.4, Color("152c5a"), Color("466b98"), Color("8a4a45"), Color("5877b4"), 0.96, 0.75, 0.8, 0.22],
	[4.6, Color("102650"), Color("3f668f"), Color("1a1c30"), Color("4f72b2"), 0.96, 0.85, 1.0, 0.17],
	[9.6, Color("0f244e"), Color("3c638f"), Color("10182c"), Color("4c70b2"), 0.96, 0.85, 1.0, 0.16],
	[10.5, Color("1c3a68"), Color("5b7fa3"), Color("7d4a4c"), Color("6482b6"), 0.96, 0.60, 0.55, 0.26],
	[11.2, Color("33598c"), Color("8ba3b6"), Color("f28a52"), Color("8f9cbd"), 0.98, 0.25, 0.1, 0.48],
	[12.2, Color("4f7fb5"), Color("b9cbd6"), Color("ffb070"), Color("b0bccb"), 1.05, 0.05, 0.0, 0.85],
	[24.0, Color("4f7fb5"), Color("b9cbd6"), Color("000000"), Color("a9bdd0"), 1.0, 0.0, 0.0, 0.95],
]
const CLOUD_A := 0.085
const CLOUD_B := 0.21

var env := Environment.new()
var moon := DirectionalLight3D.new()
var sun := DirectionalLight3D.new()        ## the low glow of dusk and dawn, no shadow
var dome := MeshInstance3D.new()
var mat := ShaderMaterial.new()
var moon_dir := Vector3(1, 0.3, 0).normalized()
var veil := 0.0                            ## a thick cloud sent by the weather
var moon_visible := 1.0                    ## 1 clear, 0.35 behind thick cloud
var sky_light := 0.2                       ## what Sim.ambient_light would be in the open
var cover := 0.46
var front_dir := Vector3(-1, 0, 0)
var front := 0.0
var below := false                         ## the captain (or a free camera) is inside a ship
var indoors := 0.0
var fog_here := 0.0                        ## 0..1 at the camera
var col_fog := Vector3.ONE
var _cloud_a := Vector2(0.13, 0.4)
var _cloud_b := Vector2(0.7, 0.2)
var _noise: Image

## The Compatibility renderer works in display colour, so no conversion to linear anywhere in this module.
static func vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func setup(noise: Image, noise_tex: Texture2D) -> void:
	_noise = noise
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1a30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 110.0
	moon.directional_shadow_split_1 = 0.22
	moon.shadow_blur = 1.4
	moon.shadow_opacity = 0.92
	moon.light_color = Color("aecbff")
	moon.light_specular = 0.6
	add_child(moon)
	sun.light_specular = 0.2
	add_child(sun)
	var s := SphereMesh.new()
	s.radius = 1.0; s.height = 2.0; s.radial_segments = 48; s.rings = 24
	dome.mesh = s
	mat.shader = load("res://world/shaders/sky.gdshader")
	mat.set_shader_parameter("noise_tex", noise_tex)
	mat.render_priority = -30
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	dome.custom_aabb = AABB(-Vector3.ONE * 2.0, Vector3.ONE * 4.0)
	add_child(dome)

static func moon_at(night: float) -> Vector3:
	var u := clampf((night - 2.5) / 9.0, -0.2, 1.2)
	var az := deg_to_rad(lerpf(38.0, 188.0, u))
	var alt := deg_to_rad(15.0 + 24.0 * sin(clampf(u, 0.0, 1.0) * PI) - 6.0 * maxf(u - 0.6, 0.0))
	return Vector3(cos(az) * cos(alt), sin(alt), sin(az) * cos(alt))

func _cloud(d: Vector3) -> float:
	var uv := Vector2(d.x, d.z) / (maxf(d.y, 0.0) + 0.16)
	return clampf((_tex(uv * CLOUD_A + _cloud_a) * 0.72 + _tex2(uv * CLOUD_B + _cloud_b) * 0.34 - (1.0 - cover)) / 0.32, 0.0, 1.0)

func _tex(uv: Vector2) -> float:
	return _noise.get_pixel(posmod(int(uv.x * 256.0), 256), posmod(int(uv.y * 256.0), 256)).r

func _tex2(uv: Vector2) -> float:
	return _tex(uv)

## Colours every material that imitates the sky needs.
func share(m: ShaderMaterial) -> void:
	for k in _shared:
		m.set_shader_parameter(k, _shared[k])
var _shared := {}

func update(cam: Camera3D, underwater: bool, delta: float) -> void:
	var nh := Sim.night_hours()
	var i := 0
	while i < KEYS.size() - 2 and KEYS[i + 1][0] < nh:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var f := smoothstep(0.0, 1.0, clampf((nh - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	var wind := Vector2(Sea.wind_dir.x, Sea.wind_dir.z) * Sea.wind_speed
	_cloud_a -= wind * delta * 0.00016
	_cloud_b -= wind * delta * 0.00042
	moon_dir = moon_at(nh)
	moon_visible = lerpf(moon_visible, minf(1.0 - 0.62 * smoothstep(0.25, 0.9, _cloud(moon_dir)), 1.0 - 0.9 * veil), 1.0 - exp(-delta * 0.8))
	var moonlight: float = lerpf(a[6], b[6], f)
	sky_light = lerpf(a[8], b[8], f) * lerpf(0.5, 1.0, moon_visible)
	var dusk := nh < 7.0
	var sun_side := Vector3(-0.93, 0, 0.36).normalized() if dusk else Vector3(0.95, 0, -0.30).normalized()
	var glow := vec((a[3] as Color).lerp(b[3], f)) * 0.62
	var hor := vec((a[2] as Color).lerp(b[2], f))
	var cmoon := vec(Color("ffe9c4").lerp(Color("cfe0ff"), clampf(moon_dir.y * 2.4, 0.0, 1.0))) * clampf(moonlight + 0.25, 0.0, 1.0) * moon_visible
	_shared = {"col_zenith": vec((a[1] as Color).lerp(b[1], f)), "col_horizon": hor, "col_glow": glow, "sun_side": sun_side,
		"moon_dir": moon_dir, "col_moon": cmoon, "front_dir": front_dir, "front": front}
	share(mat)
	# --- lights
	moon.look_at_from_position(Vector3.ZERO, -moon_dir)
	moon.light_energy = moonlight * 1.25 * lerpf(0.45, 1.0, moon_visible)
	moon.shadow_enabled = not Game.settings.low_quality
	var g := (a[3] as Color).lerp(b[3], f)
	# The dusk glow casts no shadow, so it must not reach below deck; a little extra fill keeps rooms readable.
	indoors = move_toward(indoors, 1.0 if below else 0.0, delta * 1.5)
	sun.visible = g.v > 0.3 and indoors < 0.99
	sun.light_color = g
	sun.light_energy = 0.55 * g.v * (1.0 - indoors)
	sun.look_at_from_position(Vector3.ZERO, -(sun_side + Vector3.UP * 0.16))
	env.ambient_light_color = (a[4] as Color).lerp(b[4], f)
	env.ambient_light_energy = lerpf(a[5], b[5], f) * lerpf(0.86, 1.0, moon_visible) * lerpf(1.0, 2.6, indoors)
	# --- fog
	col_fog = hor * lerpf(1.0, 1.25, fog_here)
	var fc := Color(col_fog.x, col_fog.y, col_fog.z)
	var density := 0.00065 + 0.030 * pow(fog_here, 1.6)
	if underwater:
		fc = Color(0.02, 0.13, 0.17)
		density = 0.14
	env.fog_light_color = fc
	env.fog_density = density
	_shared["col_fog"] = col_fog
	_shared["fog_density"] = density
	_shared["haze"] = smoothstep(0.05, 0.75, fog_here)
	mat.set_shader_parameter("col_fog", col_fog)
	mat.set_shader_parameter("haze", smoothstep(0.05, 0.75, fog_here))
	# --- dome
	mat.set_shader_parameter("stars", lerpf(a[7], b[7], f))
	mat.set_shader_parameter("star_turn", nh * 0.13)
	mat.set_shader_parameter("cover", cover + front * 0.06 + veil * 0.12)
	mat.set_shader_parameter("cloud_a", _cloud_a)
	mat.set_shader_parameter("cloud_b", _cloud_b)
	mat.set_shader_parameter("col_cloud_dark", hor * 0.42 + _shared.col_zenith * 0.5)
	mat.set_shader_parameter("col_cloud_lit", hor * 1.15 + cmoon * 0.34)
	mat.set_shader_parameter("moon_bright", 1.0 - 0.8 * veil)
	mat.set_shader_parameter("t", fmod(Sea.time, 3600.0))
	dome.global_position = cam.global_position
	dome.scale = Vector3.ONE * cam.far * 0.92
