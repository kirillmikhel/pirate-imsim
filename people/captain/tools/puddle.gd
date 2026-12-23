class_name Puddle extends Reactive
## Spilled lamp oil or rum. Lies there until fire finds it, then burns and gives light like any lamp.
var lit := false
var reach := 6.0
var _light: OmniLight3D

static func spill(on: Node3D, world_pos: Vector3, seconds: float, alight: bool) -> Puddle:
	var p := Puddle.new()
	p.mat = Mat.RUM
	p.fuel = seconds
	p.size = 0.8
	p.hp = 1e9
	on.add_child(p)
	p.global_position = world_pos
	if alight:
		p.receive_stim(Stim.FIRE, 5.0, world_pos, null)
	return p

func _ready() -> void:
	super()
	add_to_group("lamp")
	add_to_group("visible_thing")
	var d := CylinderMesh.new()
	d.top_radius = 0.45
	d.bottom_radius = 0.5
	d.height = 0.012
	d.radial_segments = 14
	d.rings = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.06, 0.03)
	m.roughness = 0.12
	d.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = d
	add_child(mi)
	_light = Gear.glow(Color(1.0, 0.5, 0.18), 0.0, reach)
	_light.position.y = 0.5
	add_child(_light)
	put_out.connect(func(): if spent: queue_free())

func set_lit(_b: bool) -> void:
	pass

func oddity() -> Dictionary:
	return {"what": "fire", "weight": 1.0} if burning else {"what": "spilled rum", "weight": 0.1}

func _physics_process(delta: float) -> void:
	super(delta)
	lit = burning
	_light.light_energy = move_toward(_light.light_energy, (2.2 + 0.5 * sin(Sea.time * 13.0)) if burning else 0.0, delta * 6.0)
	_light.visible = _light.light_energy > 0.02
