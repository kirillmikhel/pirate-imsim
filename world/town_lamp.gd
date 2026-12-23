class_name TownLamp extends Node3D
## A lamp ashore. Same interface as every lamp, so it can be put out like any other. The real light only
## exists while the camera is near; the halo is always there.
var lit := true
var reach := 13.0
var _light: OmniLight3D
var _halo: MeshInstance3D

static func make(at: Vector3, r: float) -> TownLamp:
	var l := TownLamp.new()
	l.position = at
	l.reach = r
	return l

func _ready() -> void:
	add_to_group("lamp")
	_halo = World.halo(1.0)
	add_child(_halo)

func set_lit(b: bool) -> void:
	lit = b
	_halo.visible = b
	if not b:
		set_near(false)

func set_near(on: bool) -> void:
	on = on and lit
	if on and _light == null:
		_light = OmniLight3D.new()
		_light.omni_range = reach
		_light.omni_attenuation = 1.1
		_light.light_color = Color("ffab5c")
		_light.light_energy = 2.2
		_light.light_specular = 0.2
		add_child(_light)
	elif not on and _light:
		_light.queue_free()
		_light = null
