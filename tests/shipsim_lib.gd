extends RefCounted
## Shared set-up for the shipsim probes: a plain test sea with the reef and a few islands, and ships on demand.
static func reef(x: float, z: float) -> float:
	var d := 1e9
	for line in [World.REEF_NORTH, World.REEF_SOUTH]:
		for i in line.size() - 1:
			d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(x, z), line[i], line[i + 1]).distance_to(Vector2(x, z)))
	return d

static func terrain(x: float, z: float) -> float:
	var h := -16.0
	for i in [[529, -447, 60], [-88, -94, 35], [0, 523, 90], [-735, 347, 80], [-676, -388, 90]]:
		var d: float = Vector2(x - i[0], z - i[1]).length() - i[2]
		h = maxf(h, 6.0 if d < 0.0 else -d * 0.4)
	var r := reef(x, z)
	return maxf(h, -2.5 - maxf(0.0, r - 10.0) * 0.6)

## Back to an empty sea with a steady wind and a moonlit night. Probes here run in tests/shipsim_sea.tscn.
static func clear(p, sea := true) -> Node3D:
	var n: Node3D = p.get_tree().current_scene
	for s in Ship.all.duplicate():
		if is_instance_valid(s):
			s.free()
	Ship.all.clear()
	if sea:
		Sea.terrain = terrain
	Sea.wind_dir = Vector3(1, 0, 0)
	Sea.wind_speed = 8.0
	Sim.ambient_light = 0.12
	Sim.fog = 0.0
	return n

static func ship(n: Node3D, id: String, at: Vector3, heading: Vector3, faction := "none") -> Ship:
	var s := Ship.new()
	s.layout_id = id
	s.ship_name = id
	s.faction = faction
	n.add_child(s)
	s.global_position = at
	s.set_heading(heading.normalized())
	s.reset_physics_interpolation()
	return s

static func off_wind(deg: float) -> Vector3:
	return (-Sea.wind_dir).rotated(Vector3.UP, deg_to_rad(deg))

static func hand(s: Ship, mark: String, faction := "navy", role := "sailor") -> Npc:
	var p := Npc.new()
	p.role = role
	p.faction = faction
	p.clothes = "navy" if faction == "navy" else "pirate"
	s.add_child(p)
	p.ship = s
	p.position = s.nav.nearest_pos(s.layout.marks[mark]) + Vector3.UP * 0.05
	return p
