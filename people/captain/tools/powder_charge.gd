class_name PowderCharge extends Node3D
## A flask's worth of powder with a short fuse. Opens locks and loose planks; also deafens the whole anchorage.
const FUSE := 6.0
var fuse := FUSE
var wet := false
var by: Node
var _light: OmniLight3D
var _hiss := 0.0

static func lay(on: Node3D, world_pos: Vector3, who: Node) -> PowderCharge:
	var c := PowderCharge.new()
	c.by = who
	on.add_child(c)
	c.global_position = world_pos
	return c

func _ready() -> void:
	add_to_group("reactive")
	add_to_group("visible_thing")
	add_child(Gear.prop("powder"))
	_light = Gear.glow(Color(1.0, 0.7, 0.3), 0.6, 2.2)
	add_child(_light)

func oddity() -> Dictionary:
	return {} if wet else {"what": "a burning fuse", "weight": 1.0}

func receive_stim(kind: String, _amount: float, _from: Vector3, _source: Node) -> void:
	if kind == Stim.WATER:
		wet = true
		_light.visible = false
	elif kind == Stim.FIRE and not wet:
		fuse = minf(fuse, 0.05)

func _physics_process(delta: float) -> void:
	if wet:
		return
	fuse -= delta
	_hiss -= delta
	_light.light_energy = randf_range(0.3, 0.9)
	if _hiss <= 0.0:
		_hiss = 0.5
		Sim.make_noise(global_position, "fire", self, 0.6)
		Game.fx.emit("sparks", global_position, 0.3)
	if fuse <= 0.0:
		wet = true
		var p := global_position
		Sim.make_noise(p, "blast", by if is_instance_valid(by) else null, 0.22)
		Stim.emit(Stim.FORCE, p, 2.2, 75.0, by if is_instance_valid(by) else null)
		Stim.emit(Stim.FIRE, p, 1.8, 2.5, by if is_instance_valid(by) else null)
		Game.fx.emit("explosion", p, 0.35)
		queue_free()
