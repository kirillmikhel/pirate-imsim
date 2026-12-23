class_name Ship extends AnimatableBody3D
## Any vessel. A kinematic body that everyone aboard is parented to, so people simply inherit its motion.
## Physics order each tick: Sea (-100), Ship (-50), people (0), cameras (+50).

signal traits_changed
signal breached(pos: Vector3)
signal sunk
signal grounded(depth: float)

static var all: Array[Ship] = []

@export var layout_id := "sloop"
@export var ship_name := "Unnamed"
@export var faction := "none"               ## "navy", "free", "merchant", "none"
var layout: ShipLayout
var nav: NavGrid
# --- helm inputs, set by whoever holds the job (player, crew or AI captain) ---
var rudder := 0.0                           ## -1 port .. +1 starboard
var sail_set := 0.0                         ## 0 bare masts .. 1 full
var sail_trim := 0.5                        ## 0 sheeted in .. 1 let out
var anchor_down := false
# --- state ---
var speed := 0.0                            ## m/s along the bow
var drift := Vector3.ZERO                   ## sideways slip, world space
var yaw_rate := 0.0
var flag := "none"                          ## none, navy, merchant, pirate
var hull_paint := "black"
var load_tons := 0.0                        ## cargo
var flood := {}                             ## room -> 0..1
var holes: Array = []                       ## {pos: Vector3 local, size, patched}
var aground := false
var portal_open := {}                       ## door or hatch name -> bool. Missing = open.
var crew_jobs := {}                         ## job name -> Person. Jobs: helm, sails, pump, lookout, gun_p, gun_s ...
var _loss_cache := {}
var _heave := 0.0
var _pitch := 0.0
var _roll := 0.0
var _yaw := 0.0

func _enter_tree() -> void:
	if not all.has(self):
		all.append(self)

func _exit_tree() -> void:
	if is_queued_for_deletion():
		all.erase(self)

func _ready() -> void:
	sync_to_physics = false
	collision_layer = 2
	collision_mask = 0
	process_physics_priority = -50
	add_to_group("ship")
	layout = Layouts.get_layout(layout_id)
	ShipCollision.build(self, layout)
	nav = NavGrid.new(layout)
	_yaw = rotation.y

# --- geometry queries -------------------------------------------------------
static func containing(world_pos: Vector3) -> Ship:
	for s in all:
		if is_instance_valid(s) and s.is_inside_tree() and s.contains(world_pos):
			return s
	return null

func contains(world_pos: Vector3) -> bool:
	var p := to_local(world_pos)
	return absf(p.z) <= layout.length * 0.5 and p.y > layout.keel_y and p.y < 14.0 and absf(p.x) <= layout.half_beam(p.z) + 0.15

func room_at(world_pos: Vector3) -> String:
	return room_local(to_local(world_pos))

func room_local(p: Vector3) -> String:
	var best := ""
	for n in layout.rooms:
		var b: AABB = layout.rooms[n].aabb
		if b.grow(0.05).has_point(p + Vector3(0, 0.1, 0)):
			best = n
			if layout.rooms[n].indoors:
				return n
	return best

func is_indoors(world_pos: Vector3) -> bool:
	var r := room_at(world_pos)
	return r != "" and layout.rooms[r].indoors

func mark(n: String) -> Vector3:              ## world position of a layout mark
	return to_global(layout.marks[n])

func set_portal(n: String, open: bool) -> void:
	portal_open[n] = open
	_loss_cache.clear()

## Extra metres of muffling between two points: walls, floors, closed doors.
func sound_loss(a: Vector3, b: Vector3) -> float:
	var ra := room_at(a) if contains(a) else "outside"
	var rb := room_at(b) if contains(b) else "outside"
	if ra == rb or ra == "" or rb == "":
		return 0.0
	var key := ra + ">" + rb
	if _loss_cache.has(key):
		return _loss_cache[key]
	var edges: Array = []
	for p in layout.portals:
		edges.append([p[0], p[1], 1.0 if portal_open.get(p[3], true) else 11.0])
	for n in layout.rooms:
		if not layout.rooms[n].indoors:
			edges.append(["outside", n, 1.0])
	for o in layout.hull_openings:
		var r := {"cable_hole": "crew_quarters", "gunport": "gun_room", "stern_windows": "captains_cabin"}.get(o[5], "") as String
		if r:
			edges.append(["outside", r, 6.0])
	var dist := {ra: 0.0}
	for i in layout.rooms.size() + 1:
		for e in edges:
			for pair in [[e[0], e[1]], [e[1], e[0]]]:
				if dist.has(pair[0]):
					dist[pair[1]] = minf(dist.get(pair[1], 1e9), dist[pair[0]] + e[2])
	var r: float = minf(dist.get(rb, 30.0), 30.0)
	_loss_cache[key] = r
	return r

func forward() -> Vector3:
	return -global_basis.z

func velocity_world() -> Vector3:
	return forward() * speed + drift

## Depth of water the keel needs right now.
func draft() -> float:
	return -layout.keel_y + load_tons * 0.1 + flood_total() * 1.2

func flood_total() -> float:
	var t := 0.0
	for r in flood:
		t += flood[r]
	return t

func is_lit() -> bool:
	for l in get_tree().get_nodes_in_group("lamp"):
		if l.lit and is_ancestor_of(l) and not is_indoors(l.global_position):
			return true
	return false

## What an observer can read. Keys sorted by the distance at which they show (see docs/design.md).
func traits() -> Dictionary:
	return {"flag": flag, "sails": sail_set, "lit": is_lit(), "hull": layout_id + "/" + hull_paint, "name": ship_name}

# --- damage -----------------------------------------------------------------
func breach(world_pos: Vector3, power: float) -> void:
	holes.append({"pos": to_local(world_pos), "size": power, "patched": false})
	breached.emit(world_pos)

# --- motion -----------------------------------------------------------------
## Fraction of best speed for an angle off the wind in degrees (0 = straight into the wind).
func polar(angle: float) -> float:
	var pts := {"sloop": [30, 0.0, 42, 0.62, 60, 0.85, 95, 1.0, 140, 0.85, 180, 0.7]}.get(layout_id, [58, 0.0, 72, 0.55, 95, 0.95, 140, 1.12, 180, 1.0]) as Array
	if angle <= pts[0]:
		return 0.0
	for i in range(0, pts.size() - 2, 2):
		if angle <= pts[i + 2]:
			return lerpf(pts[i + 1], pts[i + 3], (angle - pts[i]) / float(pts[i + 2] - pts[i]))
	return pts[-1]

func wind_angle() -> float:                   ## 0 = heading straight into the wind
	return rad_to_deg(forward().angle_to(-Sea.wind_dir))

func _physics_process(delta: float) -> void:
	var top := 7.5
	var want := 0.0 if anchor_down else polar(wind_angle()) * sail_set * top
	speed = move_toward(speed, want, (0.6 if want > speed else 0.35) * delta)
	yaw_rate = lerpf(yaw_rate, -rudder * 0.32 * clampf(absf(speed) / 3.0, 0.0, 1.0), delta * 1.2)
	_yaw += yaw_rate * delta
	var p := global_position + velocity_world() * delta
	_float(p, delta)

## Follow the waves gently. Tilt is kept small so walking stays comfortable.
func _float(p: Vector3, delta: float) -> void:
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var r := Vector3(cos(_yaw), 0, -sin(_yaw))
	var hl := layout.length * 0.35
	var hb := layout.half_beam_max * 1.6
	var bow := Sea.height(p.x + f.x * hl, p.z + f.z * hl)
	var stern := Sea.height(p.x - f.x * hl, p.z - f.z * hl)
	var port := Sea.height(p.x - r.x * hb, p.z - r.z * hb)
	var star := Sea.height(p.x + r.x * hb, p.z + r.z * hb)
	var k := 1.0 - exp(-delta * 1.8)
	_heave = lerpf(_heave, (bow + stern + port + star) * 0.25, k)
	_pitch = lerpf(_pitch, clampf(atan2(bow - stern, 2 * hl), -0.09, 0.09), k)
	_roll = lerpf(_roll, clampf(atan2(port - star, 2 * hb), -0.09, 0.09), k)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, -_roll)
	global_transform = Transform3D(b, Vector3(p.x, _heave - (draft() + layout.keel_y), p.z))

func set_heading(dir: Vector3) -> void:
	_yaw = atan2(-dir.x, -dir.z)
	rotation = Vector3(0, _yaw, 0)
