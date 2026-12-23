class_name ShipLookout extends RefCounted
## What a ship can see, and only through a living pair of eyes on deck.
## A sighting: {ship, pos, vel, d, q (0..1 how clearly), lit, traits (only what can be read at that distance), seen_at}

const FLAG_AT := 340.0               ## metres at which each trait can be read by a good light
const HULL_AT := 170.0
const CLOTHES_AT := 70.0
const NAME_AT := 45.0

var ship: Ship
var world: Node = null

func _init(s: Ship) -> void:
	ship = s

## 0 blind .. 1.3. With the post empty, whoever is on deck still catches what comes very close.
func quality() -> float:
	var q := ship.hands_ok("lookout")
	if q > 0.0:
		return q
	return 0.22 if ship.crew_factor() > 0.0 else 0.0

func eye() -> Vector3:
	var at: Vector3 = ship.layout.marks.get("lookout", ship.layout.marks.helm)
	return ship.to_global(at + Vector3.UP * (4.0 if ship.layout.length > 10.0 else 1.5))

## 0 melts into dark land, 1 stands out against sky and moonlight.
func contrast(to: Vector3) -> float:
	if world == null or not is_instance_valid(world):
		world = null
		for c in (Game.world.get_children() if Game.world else []):
			if c is World:
				world = c
	if world and world.has_method("contrast"):
		return clampf(world.call("contrast", eye(), to), 0.0, 1.0)
	return 0.6

static func light_factor() -> float:
	return clampf(sqrt(Sim.ambient_light / 0.12), 0.45, 2.6)

## Distance at which this ship would just be noticed from here.
func range_to(o: Ship) -> float:
	var clear := 1.0 - 0.75 * clampf(Sim.fog, 0.0, 1.0)
	var c := contrast(o.global_position + Vector3.UP * 4.0)
	var r: float = 430.0 * (0.3 + 0.7 * o.sail_set) * lerpf(0.35, 1.25, c) * light_factor() * float(o.spec.size)
	if o.is_lit():
		r = maxf(r, 900.0 if o.layout.length > 10.0 else 520.0)
	var lit_up := Flare.light_on(o.global_position)
	if lit_up > 0.2:
		r = maxf(r, 750.0 * lit_up)
	if SearchLight.light_on(o.global_position):
		r = maxf(r, 420.0)
	if o.flash > 0.0:
		r = maxf(r, 1100.0)
	return r * clear * quality()

func sees_over(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not ship.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	for i in range(1, 6):                     # headlands, even before their collision exists
		var p := from.lerp(to, i / 6.0)
		if Sea.terrain_height(p.x, p.z) > p.y + 1.0:
			return false
	return true

func look() -> Array:
	var out: Array = []
	if quality() <= 0.0:
		return out
	var from := eye()
	for o in Ship.all:
		if o == ship or not is_instance_valid(o) or o.gone or not o.is_inside_tree():
			continue
		var d := o.global_position.distance_to(from)
		if d > 1200.0:
			continue
		var r := range_to(o)
		if d >= r or not sees_over(from, o.global_position + Vector3.UP * minf(4.0, o.layout.length * 0.3)):
			continue
		out.append({"ship": o, "pos": o.global_position, "vel": o.velocity_world(), "d": d, "q": 1.0 - d / r, "lit": o.is_lit(), "traits": read(o, d)})
	return out

## Only what the eye can make out at this distance and light.
func read(o: Ship, d: float) -> Dictionary:
	var t := {}
	var by_light := 1.3 if o.is_lit() else clampf(light_factor() * 0.6, 0.3, 1.3)
	by_light *= 1.0 - 0.6 * Sim.fog
	if d < FLAG_AT * by_light:
		t["flag"] = o.flag
	if d < HULL_AT * by_light:
		t["hull"] = o.layout_id + "/" + o.hull_paint
	if d < NAME_AT * by_light:
		t["name"] = o.ship_name
	if d < CLOTHES_AT * by_light:
		var worn: Array = []
		for p in o.people():
			if not p.dead and not o.is_indoors(p.global_position) and not p.clothes in worn:
				worn.append(p.clothes)
		t["clothes"] = worn
	return t

## A flag is a lie the moment something else visible contradicts it.
static func contradicted(t: Dictionary) -> bool:
	if t.get("flag", "none") != "navy":
		return false
	for c in t.get("clothes", []):
		if not c in ["navy", "officer", "prisoner"]:
			return true
	return false

func nearest_cargo(within: float) -> FloatingCargo:
	var best: FloatingCargo = null
	var reach := within * quality()
	for c in ship.get_tree().get_nodes_in_group("floating_cargo"):
		var d: float = c.global_position.distance_to(ship.global_position)
		if d < reach:
			reach = d
			best = c
	return best
