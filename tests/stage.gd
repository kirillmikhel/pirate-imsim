extends Node3D
## A bare stage for the captain's probes: two ships with their models, a sea and the captain. No crew, no guards.
var ships := {}

func _ready() -> void:
	Game.world = self
	add_child(load("res://world/world.gd").new())
	_ship("sloop", World.PLACES.player_start, Vector3(1, 0, 0.6))
	_ship("prison", World.PLACES.prison_anchor, Vector3(-1, 0, 0)).anchor_down = true
	Game.player_ship = ships.sloop
	var c := Captain.new()
	add_child(c)
	if DisplayServer.get_name() != "headless":
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0.1, 0.14, 0.22)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color(0.5, 0.6, 0.8)
		e.environment.ambient_light_energy = 0.5
		add_child(e)
		var moon := DirectionalLight3D.new()
		moon.rotation = Vector3(-0.8, 0.9, 0)
		moon.light_energy = 0.6
		add_child(moon)
	c.place(ships.sloop.mark("spawn") + Vector3.UP * 0.2)

func _ship(id: String, at: Vector3, heading: Vector3) -> Ship:
	var s := Ship.new()
	s.layout_id = id
	add_child(s)
	s.global_position = at
	s.set_heading(heading.normalized())
	ships[id] = s
	ShipModel.create(s)
	return s
