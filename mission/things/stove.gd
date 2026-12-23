class_name Stove extends Thing
## The galley stove. Warm, so the watch drifts to it, and full of embers.
var lit := true
var _cool := 0.0

static func make(s: Ship, at: Vector3) -> Stove:
	var v := Stove.new()
	var view := Kit.prop("stove")
	Props.set_glow(view, true)
	v.add_child(view)
	v.add_to_group("reactive")
	v.hold = 1.0
	v.reach = 1.9
	v.on(s, at)
	return v

func prompt_for(_who: Person) -> String:
	return "Rake the embers out onto the deck" if lit and _cool <= 0.0 else ""

func used_by(who: Person) -> void:
	_scatter(who)

func receive_stim(what: String, amount: float, _from: Vector3, source: Node) -> void:
	if not lit:
		return
	if what == Stim.FORCE and amount > 25.0:
		_scatter(source)
	elif what == Stim.WATER:
		lit = false

func _scatter(source: Node) -> void:
	_cool = 60.0
	var p := global_position + global_basis * Vector3(0.35, 0.1, -1.1)
	Game.fx.emit("sparks", p, 1.0)
	Stim.emit(Stim.FIRE, p, 1.9, 1.6, source)
	Sim.make_noise(p, "clang", source, 0.6)

func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
