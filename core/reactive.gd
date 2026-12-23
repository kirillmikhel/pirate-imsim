class_name Reactive extends Node3D
## Attach as a child of a prop (or extend). Gives it one material and that material's fixed answers.
enum Mat { WOOD, CANVAS, POWDER, RUM, IRON }
signal ignited
signal put_out
signal broken(from: Vector3)

@export var mat := Mat.WOOD
@export var hp := 40.0
@export var fuel := 60.0          ## seconds it burns
@export var size := 1.0           ## metres, scales flames
var heat := 0.0
var wet := 0.0                    ## seconds until dry
var burning := false
var spent := false
var _tick := 0.0

const CATCH := {Mat.WOOD: 6.0, Mat.CANVAS: 1.0, Mat.POWDER: 0.4, Mat.RUM: 0.6, Mat.IRON: 1e9}

func _ready() -> void:
	add_to_group("reactive")

func receive_stim(kind: String, amount: float, from: Vector3, source: Node) -> void:
	if spent:
		return
	match kind:
		Stim.FIRE:
			if wet > 0.0 and mat != Mat.RUM:
				wet = maxf(0.0, wet - amount)
				return
			heat += amount
			if heat >= CATCH[mat]:
				if mat == Mat.POWDER:
					spent = true
					broken.emit(from)
					Stim.explode.call_deferred(global_position, size, source)
				elif not burning:
					burning = true
					ignited.emit()
		Stim.WATER:
			wet = 120.0
			heat = 0.0
			if burning and mat != Mat.RUM:      # burning rum floats and keeps burning
				burning = false
				put_out.emit()
			if mat == Mat.POWDER:
				wet = 1e9
		Stim.FORCE:
			if mat == Mat.IRON:
				Sim.make_noise(global_position, "clang", source)
				return
			hp -= amount
			if hp <= 0.0:
				break_apart(from, source)

func break_apart(from: Vector3, source: Node = null) -> void:
	if spent:
		return
	spent = true
	Sim.make_noise(global_position, "break", source)
	Game.fx.emit("splinters", global_position, size)
	broken.emit(from)

func _physics_process(delta: float) -> void:
	if wet > 0.0 and mat != Mat.POWDER:
		wet -= delta
	if not burning:
		heat = maxf(0.0, heat - delta * 0.2)
		return
	fuel -= delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var p := global_position
		var s := Ship.containing(p)
		if s == null or not s.is_indoors(p):
			p += Sea.wind_dir * 0.8        # wind pushes fire downwind
		Stim.emit(Stim.FIRE, p + Vector3.UP * 0.4, 1.4 + size, 0.7, self)
		Sim.make_noise(global_position, "fire", self)
	if fuel <= 0.0:
		burning = false
		spent = true
		put_out.emit()
		broken.emit(global_position)
