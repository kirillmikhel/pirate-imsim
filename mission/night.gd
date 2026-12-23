extends Node3D
## STUB. Owned by the mission module. Builds the world, ships and people, then runs the night.
var ships := {}
func _ready() -> void:
	Game.world = self
	var w: Node3D = load("res://world/world.gd").new()
	add_child(w)
	_ship("sloop", World.PLACES.player_start, Vector3(1, 0, 0.6))
	_ship("prison", World.PLACES.prison_anchor, Vector3(-1, 0, 0)).anchor_down = true
	_ship("frigate", World.PLACES.frigate_anchor, Vector3(-1, 0, 0)).anchor_down = true
	Game.player_ship = ships.sloop
	var c: Captain = load("res://people/captain/captain.gd").new()
	add_child(c)
	c.place(ships.sloop.mark("spawn") + Vector3.UP * 0.2)
	if DisplayServer.get_name() != "headless":
		var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.9, 0.4, 0); add_child(l)
		get_tree().debug_collisions_hint = true
func _ship(id: String, at: Vector3, heading: Vector3) -> Ship:
	var s := Ship.new()
	s.layout_id = id
	add_child(s)
	s.global_position = at
	s.set_heading(heading.normalized())
	ships[id] = s
	return s
