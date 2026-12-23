extends Node
## The beds under everything: sea, wind, rigging, hull. Volumes follow the weather, the ship and the place.
var _beds := {}
var _creak := 3.0
var _gull := 4.0
var _indoors := 0.0
var _flap: Node3D
var _flood: Node3D
var _crowd: Node3D

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for n in ["sea_calm", "sea_rough", "lapping", "bow_wash", "wind_low", "rigging", "below_deck"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Sound"
		p.volume_db = -60.0
		p.stream = Sfx.loop_stream("res://audio/loops/%s.ogg" % n)
		add_child(p)
		_beds[n] = {"player": p, "now": 0.0}

func _process(delta: float) -> void:
	if not Sfx.unlocked or not is_instance_valid(Game.world):
		return
	var at := Sfx.ear()
	var ship := Ship.containing(at)
	var inside := ship != null and ship.is_indoors(at)
	_indoors = move_toward(_indoors, 1.0 if inside else 0.0, delta * 2.0)
	var out := 1.0 - _indoors
	var hush := 0.35 + 0.65 * out                                     # hull and deck between us and the weather
	var rough := clampf((Sea.roughness - 0.5) / 1.4, 0.0, 1.0)
	var wind := clampf((Sea.wind_speed - 3.0) / 11.0, 0.0, 1.0)
	var way: float = clampf(absf(ship.speed) / 7.5, 0.0, 1.0) if ship else 0.0
	var high := clampf((at.y - 2.0) / 9.0, 0.0, 1.0)
	_bed("sea_calm", (0.30 - 0.12 * rough) * hush * (1.0 - 0.5 * high), delta)
	_bed("sea_rough", 0.42 * rough * hush, delta)
	_bed("lapping", 0.30 * (1.0 - way) * (0.6 + 0.4 * out) * (1.0 - high), delta)
	_bed("bow_wash", 0.5 * way * way * (0.6 + 0.4 * out), delta)
	_bed("wind_low", (0.10 + 0.42 * wind) * out * out + 0.05 * _indoors, delta)
	_bed("rigging", (0.05 + 0.20 * wind) * out * (0.4 + 0.6 * way) * (1.0 if ship and ship.layout_id != "rowboat" else 0.15), delta)
	_bed("below_deck", 0.5 * _indoors, delta)
	if get_tree().paused:
		return
	_creaks(delta, ship, at, rough, way)
	_gulls(delta, at)
	_ship_sounds(ship)
	_port(at)

func _bed(n: String, volume: float, delta: float) -> void:
	var b: Dictionary = _beds[n]
	b.now = lerpf(b.now, volume, 1.0 - exp(-delta * 1.6))
	var p: AudioStreamPlayer = b.player
	if b.now > 0.004:
		if not p.playing:
			p.play(randf() * 6.0)
		p.volume_db = linear_to_db(b.now)
	elif p.playing:
		p.stop()

func _creaks(delta: float, ship: Ship, at: Vector3, rough: float, way: float) -> void:
	if ship == null or ship.layout_id == "rowboat":
		return
	_creak -= delta * (0.6 + rough + way)
	if _creak <= 0.0:
		_creak = randf_range(3.0, 9.0)
		var side := ship.global_basis * Vector3(randf_range(-4, 4), randf_range(-0.5, 2.0), randf_range(-6, 6))
		Sfx.play("creak", at + side, randf_range(0.3, 0.7), randf_range(0.75, 1.15))

## Gulls wake a little before the sun and stay near land.
func _gulls(delta: float, at: Vector3) -> void:
	if Sim.hour < 4.3 or Sim.hour > 8.0:
		return
	_gull -= delta
	if _gull > 0.0:
		return
	_gull = randf_range(5.0, 14.0) / clampf(Sim.hour - 3.9, 0.4, 1.5)
	if Sea.depth(at.x, at.z) < 60.0:
		Sfx.play("gull", at + Vector3(randf_range(-50, 50), randf_range(14, 30), randf_range(-50, 50)), randf_range(0.4, 0.8), randf_range(0.9, 1.1))

func _ship_sounds(ship: Ship) -> void:
	if ship == null:
		ship = Game.player_ship
	if not is_instance_valid(ship) or ship.layout == null:
		return
	_flap = _anchor(_flap, ship, Vector3(0, 6, -1))
	var luffing: bool = ship.layout_id != "rowboat" and ship.sail_set > 0.08 and ship.polar(ship.wind_angle()) < 0.08
	Sfx.loop("sail_flap", _flap, 0.85 * ship.sail_set if luffing else 0.0, 45.0)
	var hole := {}
	for h in ship.holes:
		if not h.patched and (hole.is_empty() or h.size > hole.size):
			hole = h
	_flood = _anchor(_flood, ship, hole.pos if hole else Vector3.ZERO)
	Sfx.loop("flood", _flood, clampf(0.4 + 0.4 * hole.size, 0.0, 1.0) if hole and hole.pos.y - ship.load_tons * 0.1 < 0.5 else 0.0, 22.0)

func _anchor(n: Node3D, ship: Ship, at: Vector3) -> Node3D:
	if not is_instance_valid(n):
		n = Node3D.new()
		ship.add_child(n)
	elif n.get_parent() != ship:
		n.reparent(ship, false)
	n.position = at
	return n

func _port(at: Vector3) -> void:
	var free_port: Vector3 = World.PLACES.free_port_harbour
	if at.distance_to(free_port) > 260.0 and not is_instance_valid(_crowd):
		return
	if not is_instance_valid(_crowd):
		_crowd = Node3D.new()
		Game.world.add_child(_crowd)
		_crowd.global_position = free_port + Vector3(-25, 3, 10)
	Sfx.loop("crowd", _crowd, 0.8, 200.0)
