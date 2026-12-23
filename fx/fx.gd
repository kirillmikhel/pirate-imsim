class_name Fx extends Node3D
## Short-lived effects. Listens to `Game.fx`, dresses burning things in flames, puts spray at bows and a halo round lamps.
## CPUParticles3D only, so it works in the browser. Everything drifts with the wind.
const KINDS := ["explosion", "splash", "sparks", "smoke", "blood", "splinters", "muzzle", "cannon", "dust", "bubbles", "drops", "lantern_flash", "linstock"]
const MAX_FLAMES := 8
const MAX_FLASHES := 3

static var _soft: Texture2D
static var _mats := {}
var _chip: BoxMesh
var _flames := {}                  ## Reactive -> {root, light}
var _halos := {}                   ## lamp -> MeshInstance3D
var _sprays := {}                  ## Ship -> CPUParticles3D
var _flashes: Array[OmniLight3D] = []
var _scan := 0.0
var _t := 0.0

func _ready() -> void:
	add_to_group("fx")
	Game.fx.connect(_on_fx)
	_chip = BoxMesh.new()
	_chip.size = Vector3(0.05, 0.03, 0.24)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.31, 0.19)
	_chip.material = m
	for i in MAX_FLASHES:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_flashes.append(l)

static func soft() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		_soft = t
	return _soft

static func puff_material(add: bool, particles := true) -> StandardMaterial3D:
	var key := [add, particles]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if particles else BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
		m.disable_fog = add
		_mats[key] = m
	return _mats[key]

## Builds one emitter. `o` overrides: amount life speed spread dir gravity size grow colors add chip drag box local
func burst(pos: Vector3, o: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, int(o.get("amount", 12) * (0.5 if Game.settings.low_quality else 1.0)))
	p.lifetime = o.get("life", 1.0)
	p.lifetime_randomness = 0.4
	p.local_coords = o.get("local", false)
	p.direction = o.get("dir", Vector3.UP)
	p.spread = o.get("spread", 60.0)
	p.initial_velocity_min = o.get("speed", 3.0) * 0.35
	p.initial_velocity_max = o.get("speed", 3.0)
	p.gravity = o.get("gravity", Vector3.ZERO)
	p.damping_min = o.get("drag", 0.0)
	p.damping_max = o.get("drag", 0.0) * 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = o.get("box", 0.1)
	if o.get("chip", false):
		p.mesh = _chip
		p.particle_flag_align_y = false
		p.angular_velocity_min = -500.0
		p.angular_velocity_max = 500.0
		p.particle_flag_rotate_y = true
	else:
		var q := QuadMesh.new()
		var tall: float = o.get("tall", 1.0)       # flames are tongues, not balls
		q.size = Vector2(1.0, tall)
		q.material = puff_material(o.get("add", false))
		p.mesh = q
		p.angle_max = 360.0 if tall == 1.0 else 10.0
	var size: float = o.get("size", 0.3)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.25
	var c := Curve.new()
	var grow: float = o.get("grow", 1.0)
	c.max_value = maxf(1.0, grow)
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, grow))
	p.scale_amount_curve = c
	var g := Gradient.new()
	var cols: Array = o.get("colors", [Color.WHITE, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array(o.get("at", range(cols.size()).map(func(i): return float(i) / (cols.size() - 1))))
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = o.get("once", true)
	p.explosiveness = o.get("explosive", 0.9) if p.one_shot else 0.0
	if p.one_shot:
		add_child(p)
		p.global_position = pos
		p.emitting = true
		p.finished.connect(p.queue_free)
	return p

func _flash(pos: Vector3, energy: float, reach: float, seconds: float, color := Color(1.0, 0.72, 0.4)) -> void:
	var l := _flashes[0]
	for f in _flashes:
		if f.light_energy < l.light_energy:
			l = f
	l.global_position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.visible = true
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, seconds).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): l.visible = false)

## Smoke and foam are lit by the night, not by themselves.
static func dim(c: Color, a := -1.0) -> Color:
	var k := clampf(0.2 + Sim.ambient_light * 1.3, 0.0, 1.0)
	return Color(c.r * k, c.g * k, c.b * k * 1.06, c.a if a < 0.0 else a)

func _on_fx(kind: String, pos: Vector3, power: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or DisplayServer.get_name() == "headless":
		return
	var wind := Sea.wind_dir * Sea.wind_speed
	var k := clampf(power, 0.2, 3.0)
	var away := (cam.global_position - pos).normalized()
	match kind:
		"explosion":
			_flash(pos + Vector3.UP * 1.5, 9.0 * k, 22.0 + 14.0 * k, 0.9)
			burst(pos, {"amount": 2, "life": 0.2, "speed": 1.0, "spread": 180.0, "size": 7.0 * k, "grow": 1.3, "add": true, "colors": [Color(1, 0.95, 0.8, 1), Color(1, 0.6, 0.25, 0)]})
			burst(pos, {"amount": 34, "life": 1.1, "speed": 17.0 * k, "drag": 15.0, "spread": 180.0, "size": 3.0 * k, "grow": 1.5, "add": true, "gravity": Vector3.UP * 4.0,
				"colors": [Color(1, 0.78, 0.45, 0.5), Color(1, 0.46, 0.12, 0.42), Color(0.75, 0.2, 0.04, 0.28), Color(0.2, 0.03, 0, 0)]})
			burst(pos, {"amount": 30, "life": 1.3, "speed": 17.0 * k, "spread": 120.0, "size": 0.12, "add": true, "gravity": Vector3(0, -9, 0),
				"colors": [Color(1, 0.85, 0.5), Color(1, 0.45, 0.1), Color(0.6, 0.1, 0, 0)]})
			_smoke(pos + Vector3.UP, 26, 5.5, 5.0 * k, 2.8 * k, wind, 0.55, Color(0.52, 0.49, 0.47))
			burst(pos, {"chip": true, "amount": int(18 * k), "life": 2.2, "speed": 13.0 * k, "spread": 75.0, "gravity": Vector3(0, -11, 0), "size": 1.6, "colors": [Color.WHITE, Color.WHITE]})
		"cannon", "muzzle":
			var big := kind == "cannon"
			var s := 1.0 if big else 0.28
			_flash(pos, 6.0 * s + 1.0, 18.0 * s + 5.0, 0.22 if big else 0.12)
			burst(pos, {"amount": 9, "life": 0.13, "speed": 9.0 * s, "drag": 20.0, "spread": 180.0, "size": 1.5 * s, "grow": 0.3, "add": true,
				"colors": [Color(1, 0.95, 0.8), Color(1, 0.6, 0.2, 0.8), Color(0.5, 0.1, 0, 0)]})
			burst(pos, {"amount": 12 if big else 7, "life": 0.4, "speed": 14.0 * s + 2.0, "spread": 70.0, "size": 0.07, "add": true, "gravity": Vector3(0, -6, 0), "colors": [Color(1, 0.8, 0.45), Color(0.8, 0.2, 0, 0)]})
			_smoke(pos, 14 if big else 7, 5.0 if big else 2.2, 3.4 * s, 1.5 * s + 0.1, wind, 0.5 if big else 0.38, Color(0.8, 0.79, 0.76))
		"splash":
			var w := dim(Color(0.85, 0.93, 1.0), 0.7)
			burst(pos, {"amount": 20, "life": 0.9 + 0.3 * k, "speed": 4.0 + 3.0 * k, "spread": 24.0, "gravity": Vector3(0, -9.8, 0), "size": 0.16 + 0.22 * k, "grow": 1.8, "box": 0.2 * k, "colors": [w, w, Color(w, 0)]})
			burst(pos, {"amount": 14, "life": 1.2, "speed": 2.4 * k + 0.6, "spread": 88.0, "drag": 2.5, "size": 0.45 * k + 0.1, "grow": 2.2, "box": 0.3 * k, "colors": [Color(w, 0.45), Color(w, 0.2), Color(w, 0)]})
		"sparks":
			burst(pos, {"amount": int(10 * k) + 4, "life": 0.45, "speed": 5.0, "dir": (away + Vector3.UP * 0.5).normalized(), "spread": 70.0, "gravity": Vector3(0, -9, 0), "size": 0.045, "grow": 0.4, "add": true,
				"colors": [Color(1, 0.95, 0.75), Color(1, 0.6, 0.2), Color(0.8, 0.2, 0, 0)]})
			burst(pos, {"amount": 1, "life": 0.1, "speed": 0.0, "size": 0.45, "add": true, "colors": [Color(1, 0.85, 0.6, 0.7), Color(1, 0.6, 0.3, 0)]})
		"linstock":                                  # a slow match burning by the gun: the only warning before she fires
			burst(pos, {"amount": 1, "life": k * 1.3, "speed": 0.0, "size": 0.5, "grow": 1.0, "add": true, "colors": [Color(1, 0.5, 0.2, 0.9), Color(1, 0.4, 0.12, 0.8), Color(1, 0.3, 0.1, 0)]})
			burst(pos, {"amount": 10, "life": 1.2, "speed": 0.9, "spread": 60.0, "gravity": Vector3(0, -1.5, 0), "size": 0.06, "add": true, "explosive": 0.0, "colors": [Color(1, 0.8, 0.45), Color(1, 0.4, 0.1), Color(0.6, 0.1, 0, 0)]})
		"smoke":
			_smoke(pos, int(6 * k) + 3, 3.4, 1.0, 0.6 * k, wind, 0.4, Color(0.6, 0.58, 0.55))
		"blood":
			var b := Color(0.34, 0.03, 0.025)
			burst(pos, {"amount": 9, "life": 0.5, "speed": 2.2, "spread": 55.0, "dir": (away * 0.4 + Vector3.UP).normalized(), "gravity": Vector3(0, -9, 0), "size": 0.06, "grow": 0.7, "colors": [Color(b, 0.95), Color(b, 0.8), Color(b, 0)]})
			burst(pos, {"amount": 3, "life": 0.3, "speed": 0.7, "size": 0.2, "grow": 1.8, "colors": [Color(b, 0.45), Color(b, 0)]})
		"splinters":
			burst(pos, {"chip": true, "amount": int(9 * k) + 5, "life": 1.3, "speed": 5.5 + k, "spread": 80.0, "gravity": Vector3(0, -11, 0), "size": 0.8, "colors": [Color.WHITE, Color.WHITE]})
			_smoke(pos, 4, 0.9, 1.2, 0.35 * k, wind * 0.3, 0.3, Color(0.62, 0.52, 0.4))
		"lantern_flash":
			_flash(pos, 2.5, 9.0, 0.7)
			burst(pos, {"amount": 2, "life": 0.6, "speed": 0.0, "spread": 0.0, "size": 2.6, "grow": 1.4, "add": true, "box": 0.01, "colors": [Color(1, 0.86, 0.6, 0.9), Color(1, 0.7, 0.35, 0.5), Color(1, 0.6, 0.2, 0)]})
		"dust":
			_smoke(pos, 5, 1.1, 0.6, 0.3 * k, wind * 0.15, 0.22, Color(0.6, 0.55, 0.46))
		"bubbles", "drops":
			var v := dim(Color(0.8, 0.9, 1.0), 0.6)
			burst(pos, {"amount": int(6 * k) + 3, "life": 0.6, "speed": 1.6, "spread": 50.0, "gravity": Vector3(0, -7, 0), "size": 0.06, "colors": [v, Color(v, 0)]})

func _smoke(pos: Vector3, n: int, life: float, speed: float, size: float, wind: Vector3, alpha: float, tint: Color) -> void:
	var c := dim(tint)
	burst(pos, {"amount": n, "life": life, "speed": speed, "spread": 180.0, "drag": speed * 0.8, "gravity": wind * 0.28 + Vector3.UP * 0.5, "size": size, "grow": 3.4, "box": size * 0.4,
		"explosive": 0.95, "at": [0.0, 0.03, 0.45, 1.0], "colors": [Color(c, 0.0), Color(c, alpha), Color(c, alpha * 0.5), Color(c, 0.0)]})

# --- lasting effects ---------------------------------------------------------------
func _process(delta: float) -> void:
	_t += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.4
		var cam := get_viewport().get_camera_3d()
		if cam and DisplayServer.get_name() != "headless":
			_dress_fires(cam.global_position)
			_dress_lamps(cam.global_position)
			_dress_bows(cam.global_position)
	for s in _sprays:                       # the bow wave stands at the waterline, wherever load and swell put it
		if is_instance_valid(s) and s.is_inside_tree():
			for p: CPUParticles3D in _sprays[s]:
				if p.emitting:
					var g := p.global_position
					p.position.y += Sea.height(g.x, g.z) + 0.25 - g.y
	for r in _flames:
		var l: OmniLight3D = _flames[r].light
		if is_instance_valid(l) and l.visible:
			l.light_energy = 1.7 + 0.5 * sin(_t * 11.0 + l.get_instance_id() % 7) + 0.35 * sin(_t * 23.7)
	for l in _halos:
		var h: MeshInstance3D = _halos[l]
		if is_instance_valid(h) and h.visible:
			h.transparency = 0.5 + 0.06 * sin(_t * 2.1 + h.get_instance_id() % 11) + 0.03 * sin(_t * 13.0 + h.get_instance_id() % 5)

func _dress_fires(eye: Vector3) -> void:
	var fires: Array = get_tree().get_nodes_in_group("reactive").filter(func(n): return n is Reactive and n.burning and n.is_inside_tree())
	fires.sort_custom(func(a, b): return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	var near := fires.slice(0, MAX_FLAMES)
	for r in _flames.keys():
		if not is_instance_valid(r) or not r in near:
			var root = _flames[r].root
			if is_instance_valid(root):
				for c in root.get_children():
					if c is CPUParticles3D: c.emitting = false
				get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(root): root.queue_free())
			_flames.erase(r)
	for i in near.size():
		var r: Reactive = near[i]
		if not _flames.has(r):
			_flames[r] = _make_flame(r)
		_flames[r].light.visible = i < 2

func _make_flame(r: Reactive) -> Dictionary:
	var root := Node3D.new()
	r.add_child(root)
	var s := clampf(r.size, 0.4, 3.0)
	var wind := Vector3.ZERO if _indoors(r.global_position) else Sea.wind_dir * Sea.wind_speed
	var f := burst(Vector3.ZERO, {"once": false, "amount": 30, "life": 0.75, "speed": 1.7 * s, "dir": Vector3.UP, "spread": 9.0, "gravity": wind * 0.22 + Vector3.UP * 2.2, "size": 0.6 * s, "grow": 0.12, "box": 0.36 * s, "tall": 2.1, "add": true, "local": true,
		"colors": [Color(1, 0.55, 0.15, 0), Color(1, 0.62, 0.2, 0.75), Color(0.95, 0.3, 0.06, 0.5), Color(0.3, 0.04, 0, 0)]})
	var e := burst(Vector3.ZERO, {"once": false, "amount": 7, "life": 1.4, "speed": 2.4, "dir": Vector3.UP, "spread": 25.0, "gravity": wind * 0.5 + Vector3.UP, "size": 0.035, "box": 0.4 * s, "add": true, "colors": [Color(1, 0.75, 0.35), Color(1, 0.35, 0.05), Color(0.5, 0.05, 0, 0)]})
	var c := dim(Color(0.42, 0.38, 0.36))
	var m := burst(Vector3.ZERO, {"once": false, "amount": 10, "life": 3.0, "speed": 1.2, "dir": Vector3.UP, "spread": 20.0, "gravity": wind * 0.35 + Vector3.UP * 0.9, "size": 0.6 * s, "grow": 3.6, "box": 0.25 * s, "colors": [Color(c, 0), Color(c, 0.3), Color(c, 0.12), Color(c, 0)]})
	m.position.y = 0.7 * s
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.omni_range = 7.0 + 2.0 * s
	l.position.y = 0.8
	for n in [m, f, e, l]:
		root.add_child(n)
	return {"root": root, "light": l}

func _indoors(pos: Vector3) -> bool:
	var s := Ship.containing(pos)
	return s != null and s.is_indoors(pos)

## A soft breath of light in the damp air round every lit lamp.
func _dress_lamps(eye: Vector3) -> void:
	for l in get_tree().get_nodes_in_group("lamp"):
		if not l is Node3D or not l.is_inside_tree() or l.has_method("set_near"):   # town lamps bring their own
			continue
		var d: float = l.global_position.distance_to(eye)
		if not _halos.has(l):
			if d > 400.0:
				continue
			var q := QuadMesh.new()
			q.size = Vector2.ONE * clampf(float(l.get("reach")) * 0.22, 0.7, 2.2)
			q.material = puff_material(true, false)
			var h := MeshInstance3D.new()
			h.mesh = q
			h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.add_child(h)
			var tint: Material = q.material.duplicate()
			tint.vertex_color_use_as_albedo = false
			tint.albedo_color = Color(1.0, 0.66, 0.3, 0.55)
			q.material = tint
			_halos[l] = h
		if is_instance_valid(_halos[l]):
			_halos[l].visible = l.lit and d < 400.0
			_halos[l].scale = Vector3.ONE * clampf(d / 45.0, 1.0, 5.0)     # far lamps stay a visible point
	for l in _halos.keys():
		if not is_instance_valid(l):
			_halos.erase(l)

## White water thrown up at the bow, more of it in a swell and at speed.
func _dress_bows(eye: Vector3) -> void:
	for s in Ship.all:
		if not is_instance_valid(s) or not s.is_inside_tree() or s.layout == null or s.layout_id == "rowboat":
			continue
		var way := clampf((absf(s.speed) - 2.0) / 5.0, 0.0, 1.0)
		var near := s.global_position.distance_to(eye) < 220.0
		if not _sprays.has(s):
			if way <= 0.0 or not near:
				continue
			var pair := []
			for side in [-1.0, 1.0]:
				var w := Color(1, 1, 1)
				var p := burst(Vector3.ZERO, {"once": false, "amount": 40, "life": 0.8, "speed": 4.4, "dir": Vector3(side, 1.1, 0.4).normalized(), "spread": 20.0, "gravity": Vector3(0, -7.5, 0), "size": 0.42, "grow": 2.8, "box": 0.45, "colors": [Color(w, 0.0), Color(w, 0.75), Color(w, 0.3), Color(w, 0.0)]})
				s.add_child(p)
				p.position = Vector3(side * maxf(0.5, s.layout.half_beam(-s.layout.length * 0.5 + 1.6)), 0.15, -s.layout.length * 0.5 + 1.4)
				pair.append(p)
			_sprays[s] = pair
		for p: CPUParticles3D in _sprays[s]:
			if p.emitting != (way > 0.05 and near):
				p.emitting = not p.emitting
			p.color = dim(Color(0.8, 0.9, 1.0), 0.35 + 0.65 * way)
			p.initial_velocity_max = 1.8 + 3.4 * way
	for s in _sprays.keys():
		if not is_instance_valid(s):
			_sprays.erase(s)
