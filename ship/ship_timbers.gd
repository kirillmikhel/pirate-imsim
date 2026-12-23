class_name ShipTimbers extends Reactive
## Lets fire act on the ship herself. Each room has two patches of timber, each rig one of canvas.
## Timber that burns through opens the hull; burning canvas eats sail.

static func populate(s: Ship) -> void:
	if s.layout.length < 10.0:
		return
	var rooms := s.rooms_below()
	for r in rooms:
		var b: AABB = rooms[r]
		for k in [0.25, 0.75]:
			_add(s, Mat.WOOD, Vector3(0, b.position.y + 0.2, b.position.z + b.size.z * k), 170.0, 2.2)
	for z in [-0.3, 0.0, 0.3]:
		_add(s, Mat.WOOD, Vector3(0, s.weather_deck() + 0.1, z * s.layout.length), 200.0, 1.8)
	_add(s, Mat.CANVAS, Vector3(0, s.weather_deck() + 2.4, -s.layout.length * 0.1), 25.0, 1.5)

static func _add(s: Ship, m: Mat, at: Vector3, burn: float, big: float) -> void:
	var t := ShipTimbers.new()
	t.mat = m
	t.fuel = burn
	t.size = big
	t.hp = 1e9
	t.position = at
	s.add_child(t)
	t.broken.connect(t._burnt_through)

func _physics_process(delta: float) -> void:
	if not burning and heat <= 0.0 and wet <= 0.0:
		return
	super(delta)
	if burning and mat == Mat.CANVAS:
		(get_parent() as Ship).hurt_sails(delta / 25.0)

func _burnt_through(_from: Vector3) -> void:
	var s := get_parent() as Ship
	if mat == Mat.WOOD and position.y < s.weather_deck() - 0.2:
		s.breach(s.to_global(Vector3(s.layout.half_beam(position.z) * 0.85, position.y + 0.3, position.z)), 1.5)
