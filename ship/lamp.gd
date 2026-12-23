class_name Lamp extends Node3D
## A lantern. Shows what is near it, and shows itself to everyone far away.
@export var lit := true
@export var reach := 9.0
@export var colour := Color(1.0, 0.66, 0.32)
@export var energy := 1.6
@export var lamp_name := "lantern"
@export var fixed := true                 ## fixed lamps are doused and lit in place by hand
var broken := false
var _light: OmniLight3D
var _flame: MeshInstance3D
var _t := 0.0
static var _glow: Texture2D

static func make(parent: Node3D, at: Vector3, light_reach := 9.0, start_lit := true) -> Lamp:
	var l := Lamp.new()
	l.reach = light_reach
	l.lit = start_lit
	l.position = at
	parent.add_child(l)
	return l

func _ready() -> void:
	add_to_group("lamp")
	add_to_group("reactive")
	if fixed:
		add_to_group("interactable")
	add_child(ShipProps.make("lantern", Vector3(0.18, 0.3, 0.18), Color(0.2, 0.16, 0.1)))
	_light = OmniLight3D.new()
	_light.omni_range = reach
	_light.light_color = colour
	_light.light_energy = energy
	_light.position.y = 0.15
	add_child(_light)
	_flame = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	m.albedo_color = colour
	m.albedo_texture = _glow_texture()
	q.material = m
	_flame.mesh = q
	_flame.position.y = 0.17
	add_child(_flame)
	_t = randf()
	_show()

static func _glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.12, Color(1, 1, 0.9, 0.7)); g.add_point(0.35, Color(0.5, 0.5, 0.5, 0.16))
		var t := GradientTexture2D.new()
		t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
		t.width = 64; t.height = 64
		_glow = t
	return _glow

func set_lit(b: bool) -> void:
	lit = b and not broken
	if is_node_ready():
		_show()

func _show() -> void:
	_flame.visible = lit and _far_glow()
	_light.visible = lit and _near()

## The effects module draws halos close by; beyond that this small point is all there is to see.
func _far_glow() -> bool:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return c == null or c.global_position.distance_to(global_position) > 390.0 or get_tree().get_first_node_in_group("fx") == null

func _near() -> bool:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return c == null or c.global_position.distance_to(global_position) < 32.0 + reach

## Real lights only near the camera; the glow stays visible for miles. A small flicker keeps it alive.
func _process(delta: float) -> void:
	_t += delta
	if not lit:
		return
	if fmod(_t, 0.4) < delta:
		_light.visible = _near()
		_flame.visible = _far_glow()
		var c := get_viewport().get_camera_3d()
		if c:                                  # keep the glow readable at sea range
			_flame.scale = Vector3.ONE * clampf(c.global_position.distance_to(global_position) / 40.0, 0.7, 10.0)
	_light.light_energy = energy * (0.94 + 0.06 * sin(_t * 9.0) + 0.04 * sin(_t * 23.0))

func receive_stim(kind: String, amount: float, _from: Vector3, source: Node) -> void:
	match kind:
		Stim.WATER:
			set_lit(false)
		Stim.FIRE:
			if amount > 1.0:
				set_lit(true)
		Stim.FORCE:
			if amount > 12.0 and not broken:
				smash(source)

## Glass breaks; burning oil goes where it falls.
func smash(source: Node = null) -> void:
	var was := lit
	broken = true
	set_lit(false)
	Sim.make_noise(global_position, "break", source, 0.6)
	if was:
		Stim.emit(Stim.FIRE, global_position, 2.0, 1.6, source)

func interact_prompt(_who: Person) -> String:
	if broken:
		return ""
	return "Put out the " + lamp_name if lit else "Light the " + lamp_name

func interact_range() -> float:
	return 2.4

func interact(_who: Person) -> void:
	set_lit(not lit)
	Sfx.play("lamp", global_position, 0.5)
