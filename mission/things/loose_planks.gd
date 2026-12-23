class_name LoosePlanks extends Thing
## Rotten planking below the waterline. Break it out and there is a way through the hull, for people and for the sea.
signal broken_out(by: Person)
var route: ClimbRoute
var out := false
var _view: Node3D
var _side := -1.0

## `at` is just inside the hull. side -1 port, +1 starboard.
static func make(s: Ship, at: Vector3, side: float, seconds := 7.0) -> LoosePlanks:
	var p := LoosePlanks.new()
	p._side = side
	p.hold = seconds
	p.interact_noise = "thud"
	p._view = _boards(side)
	p.add_child(p._view)
	p.add_to_group("reactive")
	p.on(s, at)
	return p

## Four sprung strakes, paler where the damp has got behind them.
static func _boards(side: float) -> Node3D:
	var root := Node3D.new()
	for i in 4:
		var b := Kit.box(Vector3(0.05, 0.2, 1.15 - 0.09 * (i % 2)), [Color(0.33, 0.27, 0.19), Color(0.27, 0.21, 0.14)][i % 2])
		b.position = Vector3(side * 0.12 - side * 0.03 * (i % 3), -0.35 + i * 0.22, 0.04 * (i % 3))
		b.rotation = Vector3(0.05 * (i % 3 - 1), 0.03 * (i % 2), 0)
		root.add_child(b)
	return root

func prompt_for(who: Person) -> String:
	hold = 3.0 if who.get("crew_id") == "carpenter" else 7.0
	return "" if out else "Break out the loose planks (the sea will come in)"

func used_by(who: Person) -> void:
	_break(who)

func receive_stim(what: String, amount: float, _from: Vector3, _source: Node) -> void:
	if what == Stim.FORCE and amount > 20.0:
		_break(null)

func _break(who: Person) -> void:
	if out:
		return
	out = true
	_view.visible = false
	_open_route()
	Sim.make_noise(global_position, "break", who)
	Game.fx.emit("splinters", global_position, 1.0)
	ship.breach(global_position, 0.45)
	if who:
		Kit.give(who, "planks", 2)
	broken_out.emit(who)

## The way through. Set by hand: this opening is not in the layout, so the route must not go over the rail.
func _open_route() -> void:
	var x := ship.layout.half_beam(position.z) + 0.75
	var foot := ship.layout.floors[-1].y as float
	route = ClimbRoute.make(ship, [Vector3.ZERO, Vector3.UP], "Squeeze in through the broken planks")
	route.points = PackedVector3Array([Vector3(_side * (x + 0.8), -1.3, position.z), Vector3(_side * x, position.y - 0.3, position.z),
		Vector3(position.x - _side * 0.6, foot + 0.03, position.z)])
	route.length = route.points[0].distance_to(route.points[1]) + route.points[1].distance_to(route.points[2])
