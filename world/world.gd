class_name World extends Node3D
## Sea, sky, wind, islands and ports. See the WORLD section of docs/CONTRACTS.md for what others may use.
## Map data every module may use. Metres, +X east, +Z south, wind usually blows toward +X.
const PLACES := {
	"navy_base": Vector3(529, 0, -447), "lookout_rock": Vector3(-88, 0, -94), "free_port": Vector3(-735, 0, 347),
	"coves": Vector3(0, 0, 523), "wreck_island": Vector3(-676, 0, -388), "main_port": Vector3(788, 0, 141),
	"silver_ship": Vector3(485, 0, 144), "fog_bank": Vector3(676, 0, 553),
	"prison_anchor": Vector3(420, 0, -500), "frigate_anchor": Vector3(440, 0, -300),
	"player_start": Vector3(250, 0, -640), "free_port_harbour": Vector3(-610, 0, 300),
	# added by WORLD
	"free_port_berth": Vector3(-664.6, 0, 330),   # alongside the quay: lie here heading north or south
	"cove_west": Vector3(-29, 0, 488), "cove_east": Vector3(70, 0, 478), "channel": Vector3(294, 0, 138),
}
## Points on land, y = ground.
const ASHORE := {
	"quay": Vector3(-672, 1.45, 330), "quay_ladder": Vector3(-668.6, 1.45, 309.5), "tavern_door": Vector3(-683.6, 1.45, 322),
	"navy_jetty": Vector3(455, 1.55, -450), "navy_parade": Vector3(529, 3.7, -455),
}
## Reef polyline (x,z). Water over it is 2.5 m. The gap between the two parts is the channel.
const REEF_NORTH := [Vector2(395, -395), Vector2(350, -330), Vector2(330, -240), Vector2(335, -147), Vector2(294, 76)]
const REEF_SOUTH := [Vector2(294, 200), Vector2(310, 320), Vector2(353, 417)]
const NO_WINDOWS := {"prison": ["cell", "powder_store"], "sloop": ["hold"]}
const BANK_RADIUS := 190.0

static var it: World

var ocean := Ocean.new()
var sky := NightSky.new()
var weather := Weather.new()
var data: WorldData
var _h: PackedFloat32Array
var _nx := 0
var _nz := 0
var _ox := 0.0
var _oz := 0.0
var _inv := 0.5
var _lamps: Array[TownLamp] = []
var _plant_mats: Array[ShaderMaterial] = []
var _fog_mat := ShaderMaterial.new()
var _glow_mat: ShaderMaterial
var _slow := 0
var _shore := Node3D.new()                 ## everything on land: not drawn from a room without windows
var _sealed := false
static var _halo_mat: ShaderMaterial

func _enter_tree() -> void:
	it = self

func _ready() -> void:
	process_priority = 100                 # after cameras have moved
	data = load("res://world/baked/world_data.res")
	var img := data.height_image.duplicate() as Image
	img.convert(Image.FORMAT_RF)
	_h = img.get_data().to_float32_array()
	_nx = img.get_width(); _nz = img.get_height()
	_ox = data.origin.x; _oz = data.origin.y; _inv = 1.0 / data.cell
	Sea.terrain = land_height
	var noise := ImageTexture.create_from_image(data.noise)
	var ripple := ImageTexture.create_from_image(data.ripple)
	add_child(weather)
	add_child(sky)
	sky.setup(data.noise, noise)
	add_child(ocean)
	ocean.setup(data, noise, ripple)
	add_child(_shore)
	_islands(noise)
	_towns(noise)
	_plants()
	_fog_cards(noise)

# --- terrain ---------------------------------------------------------------------------------------
## Height of the ground, negative under water. Bilinear over the same grid the water shader reads.
func land_height(x: float, z: float) -> float:
	var fx := clampf((x - _ox) * _inv, 0.0, _nx - 1.001)
	var fz := clampf((z - _oz) * _inv, 0.0, _nz - 1.001)
	var i := int(fx)
	var k := int(fz) * _nx + i
	fx -= i
	fz -= int(fz)
	return lerpf(lerpf(_h[k], _h[k + 1], fx), lerpf(_h[k + _nx], _h[k + _nx + 1], fx), fz)

func _body(n: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	return b

func _islands(noise: Texture2D) -> void:
	for isle in data.islands:
		var m := MeshInstance3D.new()
		m.name = isle.name
		m.mesh = isle.mesh
		var mat := ShaderMaterial.new()
		mat.shader = load("res://world/shaders/terrain.gdshader")
		mat.set_shader_parameter("noise_tex", noise)
		mat.set_shader_parameter("rock", isle.rock)
		m.material_override = mat
		_shore.add_child(m)
		if isle.name == "reef":
			continue                       # its rocks are solid, the crest only matters through Sea.depth
		var n: int = isle.size
		var hs := HeightMapShape3D.new()
		var hd := PackedFloat32Array()
		for j in n:
			var row: int = mini(isle.corner.y + j, _nz - 1) * _nx + isle.corner.x
			hd.append_array(_h.slice(row, row + n))
		for i in hd.size():
			hd[i] *= _inv                  # the shape is scaled evenly by the cell size
		hs.map_width = n; hs.map_depth = n; hs.map_data = hd
		var cs := CollisionShape3D.new()
		cs.shape = hs
		cs.scale = Vector3.ONE * data.cell
		cs.position = Vector3(_ox + (isle.corner.x + (n - 1) * 0.5) * data.cell, 0, _oz + (isle.corner.y + (n - 1) * 0.5) * data.cell)
		var b := _body(isle.name + "_land")
		b.add_child(cs)
		add_child(b)
	var rocks := _body("rocks")
	for s in data.solids:
		var cs := CollisionShape3D.new()
		if s.height > 0.0:
			var c := CylinderShape3D.new()
			c.radius = s.radius; c.height = s.height
			cs.shape = c
			cs.position = s.pos - Vector3(0, s.height * 0.5 if s.radius > 0.3 else 0.0, 0)
		else:
			var c := SphereShape3D.new()
			c.radius = s.radius
			cs.shape = c
			cs.position = s.pos
		rocks.add_child(cs)
	add_child(rocks)

func _towns(noise: Texture2D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://world/shaders/town.gdshader")
	mat.set_shader_parameter("noise_tex", noise)
	for t in data.towns:
		var m := MeshInstance3D.new()
		m.name = t.name
		m.mesh = t.mesh
		m.material_override = mat
		_shore.add_child(m)
		var cs := CollisionShape3D.new()
		cs.shape = t.shape
		var b := _body(t.name + "_walls")
		b.add_child(cs)
		add_child(b)
	for l in data.lamps:
		var lamp := TownLamp.make(l.pos, l.reach)
		_shore.add_child(lamp)
		_lamps.append(lamp)
	var glows := MultiMeshInstance3D.new()       # one call for all the far lights
	var one := halo(1.5)
	glows.material_override = one.material_override
	glows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glows.multimesh = MultiMesh.new()
	glows.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	glows.multimesh.mesh = one.mesh
	glows.multimesh.instance_count = data.glows.size()
	var box := AABB(data.glows[0], Vector3.ZERO)
	for i in data.glows.size():
		glows.multimesh.set_instance_transform(i, Transform3D(Basis(), data.glows[i]))
		box = box.expand(data.glows[i])
	glows.custom_aabb = box.grow(12.0)
	_shore.add_child(glows)
	one.free()

## The soft light around a flame, visible from any distance. Add it under any lamp.
static func halo(strength := 1.0) -> MeshInstance3D:
	if _halo_mat == null:
		_halo_mat = ShaderMaterial.new()
		_halo_mat.shader = load("res://world/shaders/glow.gdshader")
		_halo_mat.render_priority = 10
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var c := Color(1, 1, 1, clampf(strength * 0.6, 0.0, 1.0))
	a[Mesh.ARRAY_COLOR] = PackedColorArray([c, c, c, c])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var q := MeshInstance3D.new()
	q.mesh = m
	q.material_override = _halo_mat
	q.custom_aabb = AABB(-Vector3.ONE * 12.0, Vector3.ONE * 24.0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q

func _plants() -> void:
	for sway in [0.02, 0.006, 0.01, 0.0, 0.0]:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://world/shaders/plant.gdshader")
		mat.set_shader_parameter("sway", sway)
		_plant_mats.append(mat)
	var pine := FarPlants.near_pine()
	for p in data.plants:
		var m := MultiMeshInstance3D.new()
		m.multimesh = p.multimesh
		m.position = p.center
		if p.kind == 1:
			m.multimesh.mesh = pine
		var far := FarPlants.mesh(p.kind)
		var reach: float = FarPlants.RANGE[p.kind]
		if far:                            # a grove is up to 370 m across: at this range its nearest tree is some 150 m off
			var f := MultiMeshInstance3D.new()
			f.multimesh = MultiMesh.new()
			f.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			f.multimesh.mesh = far
			f.multimesh.instance_count = p.multimesh.instance_count
			f.multimesh.buffer = p.multimesh.buffer
			f.position = p.center
			f.material_override = _plant_mats[p.kind]
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.visibility_range_begin = reach
			m.visibility_range_end = reach
			_shore.add_child(f)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if p.kind < 2:                 # close trees throw the shadow of the simple tree: nobody can tell
				var dark := f.duplicate() as MultiMeshInstance3D
				dark.visibility_range_begin = 0.0
				dark.visibility_range_end = reach
				dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				_shore.add_child(dark)
		m.material_override = _plant_mats[p.kind]
		if p.kind == 2:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 700.0
		_shore.add_child(m)

func _fog_cards(noise: Texture2D) -> void:
	_fog_mat.shader = load("res://world/shaders/fogbank.gdshader")
	_fog_mat.set_shader_parameter("noise_tex", noise)
	_fog_mat.render_priority = 5
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.36, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 30
	for i in 30:
		var a := i * 2.399963
		var r := BANK_RADIUS * 0.92 * sqrt((i + 0.5) / 30.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(170.0 + 40.0 * sin(i * 3.1), 44.0 + 14.0 * cos(i * 1.7), 1)), Vector3(cos(a) * r, 0, sin(a) * r)))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = _fog_mat
	m.position = PLACES.fog_bank
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-320, -10, -320), Vector3(640, 90, 640))
	_shore.add_child(m)

# --- each frame --------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if cam.far < 3600.0:
		cam.far = 3600.0
	var cp := cam.global_position
	if cam.is_physics_interpolated_and_enabled():
		cp = cam.get_global_transform_interpolated().origin
	sky.fog_here = fog_at(cp)
	if _slow % 6 == 0:
		var c := Game.captain
		var at := c.global_position if c and c.is_inside_tree() and c.global_position.distance_squared_to(cp) < 81.0 else cp
		var ship := Ship.containing(at)
		sky.below = ship != null and ship.is_indoors(at)
		_seal(ship, at, cp)
	Detail.look(cam)
	sky.front = weather.front
	sky.veil = weather.veil
	sky.front_dir = weather.front_from
	sky.update(cam, cp.y < Sea.height(cp.x, cp.z) - 0.05 and Ship.containing(cp) == null, delta)
	sky.share(ocean.mat)
	sky.share(_fog_mat)
	_fog_mat.set_shader_parameter("strength", bank_strength())
	_fog_mat.set_shader_parameter("t", fmod(Sea.time, 3600.0))
	if _halo_mat:
		_halo_mat.set_shader_parameter("fog_density", sky.env.fog_density)
	var m := ocean.mat
	var w := weather
	m.set_shader_parameter("wind_a", Vector4(w.dir_a.x, w.dir_a.z, w.drift_a, 1.0 - w.mix_b))
	m.set_shader_parameter("wind_b", Vector4(w.dir_b.x, w.dir_b.z, w.drift_b, w.mix_b))
	var hz: Vector3 = sky._shared.col_horizon
	var lum := hz * 0.75 + (sky._shared.col_moon as Vector3) * 0.10
	m.set_shader_parameter("col_deep", Vector3(0.13, 0.25, 0.33) * lum)
	m.set_shader_parameter("col_shallow", Vector3(0.42, 1.05, 0.95) * lum)
	m.set_shader_parameter("col_foam", hz * 1.05 + (sky._shared.col_moon as Vector3) * 0.24)
	ocean.update(cp, data.glows, delta)
	set_hull_masks(Ship.all, cp)
	for pm in _plant_mats:
		pm.set_shader_parameter("wind", Sea.wind_dir * Sea.wind_speed / 8.0)
		pm.set_shader_parameter("t", fmod(Sea.time, 3600.0))
	_slow += 1
	if _slow % 12 == 0:
		_near_lamps(cp)

## In a hold without windows, with the lens inside too, nothing outside the hull is worth drawing.
func _seal(ship: Ship, at: Vector3, eye: Vector3) -> void:
	var shut := false
	if ship and not ship.sinking and Ship.containing(eye) == ship:
		var a := ship.room_at(at)
		var b := ship.room_at(eye)
		shut = not NO_WINDOWS.get(ship.layout_id, []).filter(func(r): return r == a or r == b).is_empty() \
			and [a, b].all(func(r): return ship.layout.rooms.has(r) and ship.layout.rooms[r].floor < -0.5)
	if shut == _sealed:
		return
	_sealed = shut
	_shore.visible = not shut
	for s in Ship.all:
		if s != ship and s.has_node("Model"):
			s.get_node("Model").visible = not shut

## Real lights only for the four nearest lamps ashore.
func _near_lamps(cp: Vector3) -> void:
	var near: Array = _lamps.filter(func(l): return l.global_position.distance_squared_to(cp) < 6400.0)
	near.sort_custom(func(a, b): return a.global_position.distance_squared_to(cp) < b.global_position.distance_squared_to(cp))
	near = near.slice(0, 4)
	for l in _lamps:
		l.set_near(near.has(l))

func set_hull_masks(ships: Array, cam := Vector3.INF) -> void:
	ocean.set_hull_masks(ships, cam if cam != Vector3.INF else ocean.global_position)

func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % 6 != 0:
		return
	var at := Vector3.ZERO
	if Game.captain and Game.captain.is_inside_tree():
		at = Game.captain.global_position
	elif get_viewport().get_camera_3d():
		at = get_viewport().get_camera_3d().global_position
	Sim.fog = fog_at(at)
	Sim.ambient_light = sky.sky_light * (0.6 if in_land_shadow(at) else 1.0) * lerpf(1.0, 0.8, Sim.fog)

# --- questions other modules ask ---------------------------------------------------------------------
## 0..1 how full the fog bank is: thin at dusk, thick before dawn.
func bank_strength() -> float:
	return lerpf(0.45, 1.0, smoothstep(7.5, 10.0, Sim.night_hours()))

## 0..1 fog at a place. Above 0.5 you cannot see across a ship's length of open water twice over.
func fog_at(pos: Vector3) -> float:
	var nh := Sim.night_hours()
	var d := Vector2(pos.x - PLACES.fog_bank.x, pos.z - PLACES.fog_bank.z).length()
	var bank := bank_strength() * (1.0 - smoothstep(BANK_RADIUS * 0.55, BANK_RADIUS * 1.25, d)) * (1.0 - smoothstep(35.0, 60.0, pos.y))
	var mist := 0.16 * smoothstep(9.4, 10.6, nh) * (1.0 - smoothstep(12.0, 13.0, nh))
	return clampf(maxf(bank, mist), 0.0, 1.0)

## How far a watcher at `pos` can make out a ship in this air, in metres. A handy companion to fog_at.
func fog_range(pos: Vector3) -> float:
	return lerpf(1500.0, 70.0, sqrt(clampf(fog_at(pos), 0.0, 1.0)))

## True where a hill or cliff hides the moon.
func in_land_shadow(pos: Vector3) -> bool:
	var m := sky.moon_dir
	for i in range(1, 12):
		var p := pos + m * (i * 14.0)
		if land_height(p.x, p.z) > p.y + 1.0:
			return true
	return false

## 0 = the target melts into dark land behind it, 1 = it stands black against sky glow or moonlit water.
func contrast(viewer: Vector3, target: Vector3) -> float:
	var flat := Vector3(target.x - viewer.x, 0, target.z - viewer.z)
	var dist := flat.length()
	if dist < 1.0:
		return 0.5
	var dir := flat / dist
	# land behind: does the ground beyond rise over the line of sight to the top of the target?
	var top := target.y + clampf(dist * 0.02, 1.0, 9.0)
	var rise := (top - viewer.y) / dist
	var backed := 0.0
	var near_land := 0.0
	for i in 26:
		var d := 10.0 + 6.0 * i + 1.1 * i * i
		var h := land_height(target.x + dir.x * d, target.z + dir.z * d)
		if h > viewer.y + rise * (dist + d):
			backed = 1.0
			near_land = 1.0 - clampf(d / 700.0, 0.0, 0.6)   # far land is pale with haze and hides less
			break
	var m := sky.moon_dir
	var toward := dir.dot(Vector3(m.x, 0, m.z).normalized())
	var moon := pow(maxf(toward, 0.0), 6.0) * sky.moon_visible
	var c := lerpf(0.42 + 0.58 * moon, 0.05 + 0.10 * moon, backed * near_land)
	c = maxf(c, clampf(sky.sky_light * 1.6 - 0.25, 0.0, 1.0) * (0.55 if backed else 1.0))   # by day everything shows
	var fog := maxf(fog_at(target), fog_at(viewer))
	return clampf(c * exp(-dist * 0.045 * pow(fog, 1.6)), 0.0, 1.0)
