class_name Bell extends Thing
## The alarm. While it has a rope anyone can ring it; without one the news must travel on foot.
signal rung(by: Node)
var has_rope := true
var _rope: Node3D
var _view: Node3D
var _swing := 0.0
var _again := 0.0

static func make(s: Ship, at: Vector3) -> Bell:
	var b := Bell.new()
	b.reach = 1.8
	b._view = Kit.prop("bell", Vector3(0.35, 1.7, 0.35), Color(0.55, 0.42, 0.18))
	b.add_child(b._view)
	b._rope = Kit.box(Vector3(0.04, 0.55, 0.04), Color(0.7, 0.62, 0.45))
	b._rope.position = Vector3(0.0, 1.0, -0.2)
	b.add_child(b._rope)
	b.add_to_group("reactive")
	b.add_to_group("visible_thing")
	b.on(s, at)
	return b

## Standing you ring it, crouching you cut the rope.
func prompt_for(who: Person) -> String:
	hold = 1.2 if who.sneaking else 0.0
	if not has_rope:
		return ""
	return "Cut the bell rope" if who.sneaking else "Ring the bell (crouch to cut the rope)"

func used_by(who: Person) -> void:
	if who.sneaking:
		cut(who)
	else:
		ring(who)

func cut(_who: Person) -> void:
	has_rope = false
	_rope.scale.y = 0.35
	_rope.position.y += 0.18
	Sim.make_noise(global_position, "sneak", _who)

func ring(who: Node) -> bool:
	if not has_rope:
		return false
	if _again > 0.0:
		return true
	_again = 1.6
	_swing = 1.0
	Sim.make_noise(global_position + global_basis.y * 1.4, "bell", who)
	Sfx.play("bell", global_position, 1.0)
	rung.emit(who)
	return true

func receive_stim(what: String, amount: float, _from: Vector3, source: Node) -> void:
	if what == Stim.FORCE and amount > 3.0:        # anything that strikes it makes it speak
		_swing = 0.7
		Sim.make_noise(global_position, "bell", source, 0.35)
		Sfx.play("bell", global_position, 0.5)

func oddity() -> Dictionary:
	return {} if has_rope else {"what": "the bell rope is cut", "weight": 0.55}

func _physics_process(delta: float) -> void:
	_again = maxf(0.0, _again - delta)
	if _swing > 0.01:
		_swing = maxf(0.0, _swing - delta * 0.35)
		_view.rotation.z = sin(Sea.time * 9.0) * 0.12 * _swing
