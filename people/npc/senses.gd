class_name Senses extends RefCounted
## What anyone can see and how exposed anyone is. Shared caches keep 25 people cheap. Nothing here knows who the player is.

const NIGHT_REACH := 6.0            ## metres you can make out a standing man in total darkness
const LIGHT_REACH := 44.0           ## added at full light
const RATE := 1.5                   ## ladder steps per second at perfect visibility

static var _frame := -1
static var _people: Array[Person] = []
static var _light := {}             ## instance id -> [time, light]
static var _odd_at := -9.0
static var _odd: Array = []         ## [{node, what, weight}]
static var _fires: Array = []
static var _rum: Array = []
static var _contrast := Callable()
static var _query: PhysicsRayQueryParameters3D

static func people() -> Array[Person]:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_people.clear()
		for n in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("person"):
			if not n.is_queued_for_deletion():
				_people.append(n)
	return _people

## Light falling on a person, refreshed a few times a second.
static func light_on(p: Person) -> float:
	var id := p.get_instance_id()
	var c: Array = _light.get(id, [])
	if not c.is_empty() and absf(Sea.time - c[0]) < 0.2:
		return c[1]
	var l := Sim.light_at(p.chest())
	_light[id] = [Sea.time, l]
	return l

## 0..1.4: how much a person's posture and movement draw the eye.
static func bearing(p: Person) -> float:
	if p.swimming:
		return 0.35
	var v := p.flat_speed()
	var m := 0.7 if v < 0.3 else (1.35 if v > 3.2 else 1.0)
	return m * (0.5 if p.sneaking else 1.0)

## 0..1 how visible this person is right now to someone a few metres away. For the HUD.
static func exposure(p: Person) -> float:
	return clampf(bearing(p) * lerpf(0.15, 1.1, sqrt(light_on(p))), 0.0, 1.0)

## 1 straight ahead, fading at the edge of sight, 0 behind.
static func cone(viewer: Person, to: Vector3) -> float:
	var dir := to - viewer.eye()
	var a := rad_to_deg(viewer.facing().angle_to(dir))
	if a < 35.0:
		return 1.0
	if a < 60.0:
		return lerpf(1.0, 0.35, (a - 35.0) / 25.0)
	if a < 95.0:
		return lerpf(0.35, 0.0, (a - 60.0) / 35.0)
	return 0.0

## Everything except walls: distance, light, posture, movement, contrast and the cone. Roughly 0..1.3.
static func visibility(viewer: Person, target: Person) -> float:
	var d := viewer.eye().distance_to(target.chest())
	if d > 60.0:
		return 0.0
	var c := cone(viewer, target.chest())
	if c <= 0.0:
		return 0.0
	var l := light_on(target)
	var b := bearing(target)
	var reach := (NIGHT_REACH + LIGHT_REACH * l) * lerpf(0.45, 1.0, clampf(b, 0.0, 1.0))
	if d > reach:
		return 0.0
	var v := (1.0 - d / reach) * c * b * lerpf(0.35, 1.2, sqrt(l))
	if d > 10.0:
		v *= lerpf(0.5, 1.25, contrast(viewer.eye(), target.chest()))
	return v

static func contrast(from: Vector3, to: Vector3) -> float:
	if _contrast.is_null():
		var w: Object = World
		_contrast = Callable(w, "contrast") if w.has_method("contrast") else func(_a, _b): return 0.67
	return _contrast.call(from, to)

static func clear(from: Vector3, to: Vector3) -> bool:
	if _query == null:
		_query = PhysicsRayQueryParameters3D.new()
		_query.collision_mask = 1 | 2
	_query.from = from
	_query.to = to
	return (Engine.get_main_loop() as SceneTree).root.world_3d.direct_space_state.intersect_ray(_query).is_empty()

## Line of sight to the head or chest.
static func sees(viewer: Person, target: Person) -> bool:
	return clear(viewer.eye(), target.eye()) or clear(viewer.eye(), target.chest())

## Everything unusual that can be seen anywhere, twice a second for everybody together.
static func oddities() -> Array:
	if absf(Sea.time - _odd_at) > 0.5:
		_scan()
	return _odd

static func fires() -> Array:
	if absf(Sea.time - _odd_at) > 0.5:
		_scan()
	return _fires

## Bottles left where a sailor can find them.
static func rum() -> Array:
	if absf(Sea.time - _odd_at) > 0.5:
		_scan()
	return _rum

static func _scan() -> void:
	_odd_at = Sea.time
	_odd = []
	_fires = []
	var tree := Engine.get_main_loop() as SceneTree
	for n in tree.get_nodes_in_group("visible_thing"):
		var o: Dictionary = n.oddity()
		if not o.is_empty():
			_odd.append({"node": n, "what": o.what, "weight": o.weight})
	for n in tree.get_nodes_in_group("reactive"):
		if n is Reactive and n.burning:
			_fires.append(n)
	_rum = tree.get_nodes_in_group("rum")
	for n in tree.get_nodes_in_group("loose"):
		if n.get("item_id") == "rum" and n.is_visible_in_tree():
			_rum.append(n)
	for id in _light.keys():
		if Sea.time - _light[id][0] > 5.0:
			_light.erase(id)
