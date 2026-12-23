class_name Ocean extends MeshInstance3D
## The visible sea. A polar grid that follows the camera, fine nearby and coarse at the horizon.
const SHIPS := 6
const LAMPS := 10
const SEGMENTS := 128
var mat := ShaderMaterial.new()
var _ship_a := PackedVector4Array()
var _ship_b := PackedVector4Array()
var _ship_c := PackedVector4Array()
var _lit: Array = []                       ## chosen lamp nodes or Vector4 fixed lights
var _pick := 0.0

func setup(d: WorldData, noise: Texture2D, ripple: Texture2D) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _grid()
	custom_aabb = AABB(Vector3(-4000, -20, -4000), Vector3(8000, 40, 8000))
	mat.shader = load("res://world/shaders/ocean.gdshader")
	mat.render_priority = -20              # first of the transparent things, so spray and smoke draw over it
	material_override = mat
	var ext := Vector2(d.height_image.get_size()) * d.cell
	var o := d.origin - Vector2.ONE * d.cell * 0.5
	mat.set_shader_parameter("map", Vector4(o.x, o.y, 1.0 / ext.x, 1.0 / ext.y))
	mat.set_shader_parameter("height_tex", ImageTexture.create_from_image(d.height_image))
	mat.set_shader_parameter("noise_tex", noise)
	mat.set_shader_parameter("ripple_tex", ripple)
	for a in [_ship_a, _ship_b, _ship_c]:
		a.resize(SHIPS)

func _grid() -> ArrayMesh:
	var v := PackedVector3Array([Vector3.ZERO])
	var idx := PackedInt32Array()
	var r := 0.0
	var ring := 0
	while r < 3400.0:
		r += maxf(0.6, r * 0.041)
		for s in SEGMENTS:
			var a := TAU * (s + 0.5 * (ring & 1)) / SEGMENTS
			v.append(Vector3(cos(a) * r, 0, sin(a) * r))
		for s in SEGMENTS:
			var s2 := (s + 1) % SEGMENTS
			var o := 1 + ring * SEGMENTS
			if ring == 0:
				idx.append_array([0, o + s, o + s2])
			else:
				var i := o - SEGMENTS
				if ring & 1:
					idx.append_array([i + s, o + s, i + s2, i + s2, o + s, o + s2])
				else:
					idx.append_array([i + s, o + s, o + s2, i + s, o + s2, i + s2])
		ring += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Sea time as it should be drawn this frame: ships are interpolated between ticks, so the water must be too.
static func draw_time() -> float:
	return Sea.time - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second

func update(cam: Vector3, glows: PackedVector3Array, delta: float) -> void:
	global_position = Vector3(cam.x, 0, cam.z)
	var t := draw_time()
	var w: Array[Vector4] = []
	for q in Sea.WAVES:
		var d: Vector2 = q[0].normalized()
		var k: float = TAU / q[1]
		w.append(Vector4(d.x * k, d.y * k, fmod(sqrt(Sea.G * k) * t, TAU), q[2] * Sea.roughness))
	mat.set_shader_parameter("waves", w)
	mat.set_shader_parameter("t", fmod(t, 3600.0))
	_lamps(cam, glows, delta)

## Cut the sea out of hulls and draw foam and wakes. Nearest six ships.
func set_hull_masks(ships: Array, cam: Vector3) -> void:
	var near: Array = ships.filter(func(s): return is_instance_valid(s) and s.is_inside_tree() and s.layout and s.global_position.distance_squared_to(cam) < 160000.0)
	if near.size() > SHIPS:
		near.sort_custom(func(a, b): return a.global_position.distance_squared_to(cam) < b.global_position.distance_squared_to(cam))
	var n := mini(near.size(), SHIPS)
	for i in n:
		var s: Ship = near[i]
		var x := s.get_global_transform_interpolated()
		var f := -x.basis.z
		var yaw := atan2(-f.x, -f.z)
		_ship_a[i] = Vector4(x.origin.x, x.origin.z, cos(yaw), sin(yaw))
		_ship_b[i] = Vector4(s.layout.length * 0.5, s.layout.half_beam_max, s.layout.bow_taper, s.layout.stern_taper)
		# a hull whose rail is under water is flooded: no cut-out any more
		var rail := x.origin.y + s.layout.wall_top - 0.15
		_ship_c[i] = Vector4(s.layout.stern_beam, rail, absf(s.speed), clampf(-s.yaw_rate / maxf(absf(s.speed), 1.0), -0.05, 0.05))
	mat.set_shader_parameter("ship_a", _ship_a)
	mat.set_shader_parameter("ship_b", _ship_b)
	mat.set_shader_parameter("ship_c", _ship_c)
	mat.set_shader_parameter("ship_count", n)

func _lamps(cam: Vector3, glows: PackedVector3Array, delta: float) -> void:
	_pick -= delta
	if _pick <= 0.0:
		_pick = 0.3
		var c: Array = []
		for l in get_tree().get_nodes_in_group("lamp"):
			if l.lit and l.is_visible_in_tree():
				var s := Ship.containing(l.global_position)
				if s == null or not s.is_indoors(l.global_position):
					c.append([l.global_position.distance_to(cam) / clampf(l.reach / 10.0, 0.5, 2.0), l])
		for g in glows:
			c.append([g.distance_to(cam) * 0.7 + 40.0, g])
		c.sort_custom(func(a, b): return a[0] < b[0])
		_lit = c.slice(0, 4 if Game.settings.low_quality else LAMPS).map(func(q): return q[1])
	var u := PackedVector4Array()
	u.resize(LAMPS)
	var n := 0
	for l in _lit:
		var p := Vector3.INF
		var k := 1.0
		if l is Vector3:
			p = l
			k = 1.3
		elif is_instance_valid(l) and l.lit:
			p = l.get_global_transform_interpolated().origin
			k = clampf(l.reach / 11.0, 0.4, 1.6)
		if p != Vector3.INF:
			u[n] = Vector4(p.x, p.y, p.z, k)
			n += 1
	mat.set_shader_parameter("lamp", u)
	mat.set_shader_parameter("lamp_count", n)
