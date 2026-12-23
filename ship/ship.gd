class_name Ship extends AnimatableBody3D
## Any vessel. A kinematic body that everyone aboard is parented to, so people simply inherit its motion.
## Physics order each tick: Sea (-100), Ship (-50), people (0), cameras (+50).

signal traits_changed
signal breached(pos: Vector3)
signal sunk
signal grounded(depth: float)
signal refloated
signal cargo_changed
signal cable_cut
signal anchor_set                           ## an anchor (first or second) bit
signal struck(what: String)                 ## "hull", "sails", "mast", "rudder"
signal gun_fired(gun: String)

static var all: Array[Ship] = []

@export var layout_id := "sloop"
@export var ship_name := "Unnamed"
@export var faction := "none"               ## "navy", "free", "merchant", "none"
## True: a ship that never had any crew behaves as if every post were filled (tests, empty scenes).
## The first person who takes a job, or the first Npc aboard, ends this for good.
@export var assume_hands := true
var layout: ShipLayout
var nav: NavGrid
var spec: Dictionary                        ## Hulls.spec(layout_id)
# --- orders. WRITING gives the order; READING tells what the ship is really doing right now. ---
var rudder: float:                          ## -1 port .. +1 starboard
	get: return _rudder
	set(v): rudder_order = clampf(v, -1.0, 1.0)
var sail_set: float:                        ## 0 bare masts .. 1 full
	get: return _sail
	set(v): sail_order = clampf(v, 0.0, 1.0)
var sail_trim: float:                       ## 0 sheeted in .. 1 let out
	get: return _trim
	set(v):
		_trim = clampf(v, 0.0, 1.0)
		_since_trim = 0.0
var anchor_down: bool:                      ## true bites at once; false starts weighing, which takes time and hands
	get: return _anchor
	set(v):
		if v and not _anchor and anchors > 0:
			_anchor = true
			anchor_set.emit()
		weighing = not v and _anchor
		if not weighing:
			weigh_progress = 0.0
var rudder_order := 0.0
var sail_order := 0.0
# --- state ---
var speed := 0.0                            ## m/s along the bow
var drift := Vector3.ZERO                   ## sideways slip, world space
var yaw_rate := 0.0
var heel := 0.0                             ## radians, starboard side down is positive
var drive_want := 0.0                       ## speed the sails are asking for
var luffing := false
var flag := "none"                          ## none, navy, merchant, pirate
var hull_paint := "black"
var load_tons := 0.0                        ## cargo
var cargo: Array = []                       ## {kind, tons, floats}
var anchors := 2
var weighing := false
var weigh_progress := 0.0                   ## 0..1
var flood := {}                             ## room -> 0..1
var holes: Array = []                       ## {pos: Vector3 local, size, patched, patch_left, room, wet, flowing}
var sail_damage := 0.0                      ## 0..1
var mast_ok := true
var rudder_ok := true
var rudder_jury := false                    ## a spare tiller is rigged: half the bite
var planks := 0
var powder := 0                             ## cannon charges
var guns := {}                              ## gun mark -> {loaded: bool, t: seconds left}
var flash := 0.0                            ## seconds the last muzzle flash still gives us away
var aground := false
var ground_lift := 0.0
var kedge_left := 0.0
var kedge_dir := Vector3.ZERO
var alongside: Ship = null                  ## hull we lie gently against
var grappled: Ship = null                   ## hull we are hooked to
var sinking := false
var gone := false                           ## sunk. Stays in the tree as a wreck.
var last_crash := -100.0
var last_ground := -100.0
var air := {}                               ## Person -> seconds of breath left below water
var portal_open := {}                       ## door or hatch name -> bool. Missing = open.
var crew_jobs := {}                         ## job name -> Person. Jobs: helm, sails, pump, lookout, gun_p, gun_s ...
var _ever_manned := false
var _hands_t := 0.0
var _crew_factor := 1.0
var _tick := 0.0
var _sound_t := 0.0
var _near_ground := true
var _rudder := 0.0
var _sail := 0.0
var _trim := 0.5
var _since_trim := 100.0
var _anchor := false
var _rooms_below := {}
var _openings: Array = []
var _outline := PackedVector2Array()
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
	spec = Hulls.spec(layout_id)
	ShipCollision.build(self, layout)
	nav = NavGrid.new(layout)
	_yaw = rotation.y
	_outline = ShipContact._outline(layout)
	powder = spec.powder
	planks = spec.planks
	_find_rooms()
	ShipGuns.setup(self)
	ShipStation.populate(self)
	ShipTimbers.populate(self)

# --- geometry queries -------------------------------------------------------
static func containing(world_pos: Vector3) -> Ship:
	for s in all:
		if is_instance_valid(s) and s.is_inside_tree() and s.contains(world_pos):
			return s
	return null

func contains(world_pos: Vector3) -> bool:
	if gone:
		return false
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

## Metres light travels from a to b: straight in the same room or under the open sky, else through one open door or hatch.
func light_path(a: Vector3, b: Vector3) -> float:
	var ra := room_at(a) if contains(a) else ""
	var rb := room_at(b) if contains(b) else ""
	var open_a: bool = ra == "" or not layout.rooms[ra].indoors
	var open_b: bool = rb == "" or not layout.rooms[rb].indoors
	if ra == rb or open_a and open_b:
		return a.distance_to(b)
	var best := INF
	for p in layout.portals:
		if (p[0] == ra and p[1] == rb or p[0] == rb and p[1] == ra) and portal_open.get(p[3], true):
			var gap := to_global(p[2] + Vector3.UP * (0.0 if layout.rooms[p[0]].floor != layout.rooms[p[1]].floor else 1.2))
			best = minf(best, (a.distance_to(gap) + gap.distance_to(b)) * 1.25)
	return best

func forward() -> Vector3:
	return -global_basis.z

func velocity_world() -> Vector3:
	return forward() * speed + drift

## Depth of water the keel needs right now.
func draft() -> float:
	return -layout.keel_y + load_tons * float(spec.sink_per_ton) + flood_total() * float(spec.reserve)

## Ship-local height of the sea's surface.
func waterline() -> float:
	return draft() + layout.keel_y - ground_lift

func waterline_world_y() -> float:
	return to_global(Vector3(0, waterline(), 0)).y

## 0..1 share of all the space below deck that is full of water.
func flood_total() -> float:
	var t := 0.0
	for r in flood:
		t += flood[r] * _rooms_below[r].get_volume()
	return t / _below_volume

func is_lit() -> bool:
	for l in get_tree().get_nodes_in_group("lamp"):
		if l.lit and is_ancestor_of(l) and not is_indoors(l.global_position):
			return true
	return false

## What an observer can read. Keys sorted by the distance at which they show (see docs/design.md).
func traits() -> Dictionary:
	return {"flag": flag, "sails": sail_set, "lit": is_lit(), "hull": layout_id + "/" + hull_paint, "name": ship_name}

## Hoist other colours. Anyone reading our flag at this moment sees the lie begin.
func set_flag(f: String) -> void:
	if f != flag:
		flag = f
		traits_changed.emit()

# --- crew -------------------------------------------------------------------
const JOB_REACH := {"helm": 3.0, "sails": 9.0, "pump": 3.5, "anchor": 4.0, "lookout": 100.0, "chart": 3.0}

func job_mark(job: String) -> String:
	if layout.marks.has(job):
		return job
	return "winch" if job == "anchor" else ""

## 0 nobody, 1 manned, 1.3 the right specialist. Hurt, asleep, drunk or absent people do not count.
func hands_ok(job: String) -> float:
	if _ghosts():
		return 1.0
	var p = crew_jobs.get(job)
	if p == null or not is_instance_valid(p) or not p.can_act() or p.ship != self:
		return 0.0
	var m := job_mark(job)
	var at := to_local(p.global_position)
	if m != "" and at.distance_to(layout.marks[m]) > JOB_REACH.get(job, 3.5):
		return 0.0
	if job == "lookout" and is_indoors(p.global_position):
		return 0.0
	var skill := 1.0
	if p.get("crew_id") == {"helm": "pilot", "pump": "carpenter", "lookout": "lookout"}.get(job, "gunner" if job.begins_with("gun") or job == "chaser" else "-"):
		skill = 1.3
	return skill * (1.0 - 0.6 * p.drunk)

func man(job: String, who: Person) -> void:
	for j in crew_jobs.keys():
		if crew_jobs[j] == who:
			crew_jobs.erase(j)
	crew_jobs[job] = who
	_ever_manned = true
	_hands_t = 0.0

func relieve(job: String, who: Person = null) -> void:
	if who == null or crew_jobs.get(job) == who:
		crew_jobs.erase(job)
		_hands_t = 0.0

## Send the nearest able people of `side_name` who have no post to fill these jobs. Posts stay empty until someone walks there.
func muster(jobs: Array, side_name := "", skip_roles: Array = ["captain", "officer", "prisoner"]) -> void:
	var mine := side_name if side_name else side()
	for j in jobs:
		var holder = crew_jobs.get(j)
		var m := job_mark(j)
		if m == "" or hands_ok(j) > 0.0:
			continue
		var spot := nav.nearest_pos(layout.marks[m])
		if holder != null and is_instance_valid(holder) and holder.can_act() and holder.ship == self and not holder.weapon_out:
			if holder is Npc:
				_send(holder, spot)                   # wandered off, or still on the way
			continue
		var best: Npc = null
		var near := 1e9
		for p in people():
			if not p is Npc or not p.can_act() or side_of(p) != mine or p.role in skip_roles or p.weapon_out or p in crew_jobs.values():
				continue
			var d: float = to_local(p.global_position).distance_to(layout.marks[m])
			if d < near:
				near = d
				best = p
		if best == null:
			return
		man(j, best)
		_send(best, spot)

func _send(p: Npc, spot: Vector3) -> void:
	p.post = spot
	if p.has_method("order_to"):
		p.call("order_to", spot, "work")
	else:
		p.go_to(spot)

func _ghosts() -> bool:
	if not _ever_manned and not crew_jobs.is_empty():
		_ever_manned = true
	return assume_hands and not _ever_manned

static func side_of(p: Person) -> String:
	return "navy" if p.faction == "navy" else "free"

func people() -> Array:
	return get_children().filter(func(c): return c is Person)

## Whose ship is this right now? Whoever works her.
func side() -> String:
	for j in ["helm", "sails", "anchor", "lookout"]:
		var p = crew_jobs.get(j)
		if p != null and is_instance_valid(p) and p.can_act():
			return side_of(p)
	return "navy" if faction == "navy" else "free"

## People able to work who have no post and are not in a fight.
func free_hands() -> int:
	if _ghosts():
		return spec.hands
	var n := 0
	var mine := side()
	for p in people():
		if p.can_act() and side_of(p) == mine and not p in crew_jobs.values() and not p.weapon_out:
			n += 1
	return n

## Able hands aboard against the number she needs, 0..1. Refreshed twice a second.
func crew_factor() -> float:
	return _crew_factor

func _count_hands() -> void:
	if _ghosts():
		_crew_factor = 1.0
		for c in get_children():
			if c is Npc:
				_ever_manned = true
		return
	var n := 0
	var mine := side()
	for p in people():
		if p.can_act() and (side_of(p) == mine or p in crew_jobs.values()):
			n += 1
	_crew_factor = clampf(n / float(spec.hands), 0.0, 1.0)

# --- anchor and lines ---------------------------------------------------------
## Quiet and quick: she starts to drift. Whoever commands may order drop_second_anchor() if enough hands are free.
func cut_cable() -> void:
	if not _anchor:
		return
	_anchor = false
	weighing = false
	weigh_progress = 0.0
	anchors -= 1
	Sim.make_noise(mark(job_mark("anchor")) if job_mark("anchor") else global_position, "thud", self)
	cable_cut.emit()

## True if there was an anchor and hands to drop it.
func drop_second_anchor() -> bool:
	if _anchor or anchors <= 0 or free_hands() < ceili(spec.hands * 0.5):
		return false
	anchor_down = true
	Sim.make_noise(global_position, "splash", self, 2.0)
	return true

func _anchor_work(delta: float) -> void:
	if weighing:
		weigh_progress += delta / float(spec.weigh) * maxf(_crew_factor, 0.5 * hands_ok("anchor") / float(spec.hands))
		if weigh_progress >= 1.0:
			_anchor = false
			weighing = false
			weigh_progress = 0.0

func grapple(o: Ship) -> void:
	grappled = o
	GrappleLine.hook(self, o)
	Sim.make_noise(global_position, "thud", self)

func cast_off() -> void:
	for o in all:
		if is_instance_valid(o) and o.grappled == self:
			o.grappled = null
	grappled = null

## Haul off with a small anchor and the whole crew. Needs hands and about 20 seconds.
func kedge() -> void:
	if not aground or kedge_left > 0.0:
		return
	var best := 1e9
	for i in 16:
		var d := Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16))
		var pen := ShipContact.ground_pen(self, global_position + d * 7.0, _yaw) - 0.05 * d.dot(-forward_flat())
		if pen < best:
			best = pen
			kedge_dir = d
	kedge_left = 20.0

# --- cargo --------------------------------------------------------------------
const CARGO := {"rum": true, "timber": true, "cloth": true, "salt_pork": true, "iron": false, "silver": false, "shot": false}

func stow(kind: String, tons := 2.5) -> void:
	cargo.append({"kind": kind, "tons": tons, "floats": CARGO.get(kind, true)})
	load_tons += tons
	cargo_changed.emit()

## Fill the hold with a mixed cargo of about this weight.
func load_cargo(tons: float) -> void:
	var kinds := ["rum", "timber", "iron", "cloth", "salt_pork"]
	while tons > 0.05:
		stow(kinds[cargo.size() % kinds.size()], minf(tons, 2.5))
		tons -= 2.5

## Throw up to n pieces overboard. What floats stays behind and marks our course.
func jettison(n := 1) -> int:
	var done := 0
	while done < n and not cargo.is_empty():
		var c: Dictionary = cargo.pop_back()
		load_tons = maxf(0.0, load_tons - c.tons)
		var lee := signf(wind_local().x) if wind_local().x != 0.0 else 1.0
		var at := global_position + right_flat() * lee * (layout.half_beam_max + 1.5) - forward_flat() * (done * 2.5 - 2.0)
		FloatingCargo.drop(get_parent(), at, c, self)
		done += 1
	if done:
		cargo_changed.emit()
	return done

## Take one piece out without throwing it in the sea (someone carries it off).
func unload() -> Dictionary:
	if cargo.is_empty():
		return {}
	var c: Dictionary = cargo.pop_back()
	load_tons = maxf(0.0, load_tons - c.tons)
	cargo_changed.emit()
	return c

## "light", "laden" or "overloaded", by how deep she sits.
var strain := 0.0                                  ## 0..1 full sail in too much wind: at 1 something parts

func load_state() -> String:
	var sink := (draft() + layout.keel_y) / float(spec.sink_laden)
	return "light" if sink < 0.5 else ("laden" if sink < 1.15 else "overloaded")

func load_factor() -> float:
	var sink := maxf(0.0, (draft() + layout.keel_y) / float(spec.sink_laden))
	return maxf(0.3, 1.0 - 0.18 * minf(sink, 1.0) - 0.9 * maxf(0.0, sink - 1.0))

# --- damage -----------------------------------------------------------------
## Rooms that can take water: name -> AABB. Hulls without modelled rooms get one called "bilge".
func rooms_below() -> Dictionary:
	return _rooms_below

var _below_volume := 1.0
var _deck_y := 1.0
var _low_opening := 100.0
func _find_rooms() -> void:
	for r in layout.rooms:
		if layout.rooms[r].indoors:
			_rooms_below[r] = layout.rooms[r].aabb
	_deck_y = 1e9
	for f in layout.floors:
		if _rooms_below.values().all(func(b): return f.y > b.position.y + 0.1):
			_deck_y = minf(_deck_y, f.y)
	if layout_id == "rowboat":
		_deck_y = 0.45
	if _rooms_below.is_empty():
		var w := layout.half_beam_max * 0.9
		var y := layout.keel_y * 0.9
		_rooms_below["bilge"] = AABB(Vector3(-w, y, -layout.length * 0.45), Vector3(2 * w, _deck_y - 0.1 - y, layout.length * 0.9))
	_below_volume = 0.0
	for r in _rooms_below:
		_below_volume += _rooms_below[r].get_volume()
	var hl := layout.length * 0.5
	for o in layout.hull_openings:
		var room: String = {"cable_hole": "crew_quarters", "gunport": "gun_room", "stern_windows": "captains_cabin"}.get(o[5], "")
		if room != "":
			var at := Vector3(0, o[2], -hl) if o[0] == 2 else (Vector3(0, o[2], hl) if o[0] == 0 else Vector3(o[0] * layout.half_beam(o[1]), o[2], o[1]))
			_openings.append({"name": o[5], "pos": at, "room": room, "width": o[4]})
			_low_opening = minf(_low_opening, o[2] - 0.8)
	_low_opening = minf(_low_opening, _deck_y - 0.2)

func weather_deck() -> float:
	return _deck_y

func lowest_opening() -> float:
	return _low_opening

func sea_openings() -> Array:
	return _openings

func breach(world_pos: Vector3, power: float) -> void:
	var p := to_local(world_pos)
	var room := ShipFlooding.room_for(self, p)
	holes.append({"pos": p, "size": power, "patched": false, "patch_left": 0.0, "room": room, "wet": false, "flowing": false})
	add_child(HullHole.make(holes[-1]))
	breached.emit(world_pos)
	struck.emit("hull")

## A quick patch. Holds about five minutes, then weeps again until someone redoes it.
func patch(hole: Dictionary) -> bool:
	if planks <= 0 or (hole.patched and hole.patch_left > 60.0):
		return false
	planks -= 1
	hole.patched = true
	hole.patch_left = 300.0
	Sim.make_noise(to_global(hole.pos), "thud", self)
	return true

## The hole that most needs a carpenter, or {}.
func worst_hole() -> Dictionary:
	var best := {}
	var score := 0.0
	for h in holes:
		if h.room != "" and (not h.patched or h.patch_left <= 0.0):
			var s: float = h.size * (0.2 + maxf(0.0, ShipFlooding.sea_depth_at(self, h.pos)))
			if s > score:
				score = s
				best = h
	return best

## Ship-local height of the water in a room. Equals the room's floor (or lower) when dry.
func room_water_y(room: String) -> float:
	if not _rooms_below.has(room):
		return layout.rooms[room].floor if layout.rooms.has(room) else layout.keel_y
	return ShipFlooding._water_y(self, _rooms_below, room)

func hurt_sails(amount: float) -> void:
	sail_damage = clampf(sail_damage + amount, 0.0, 1.0)
	struck.emit("sails")
	if sail_damage > 0.8 and mast_ok:
		mast_ok = false
		struck.emit("mast")
		Sim.make_noise(global_position, "break", self, 3.0)
		Game.fx.emit("splinters", to_global(Vector3(0, _deck_y + 3.0, 0)), 2.0)

func break_rudder() -> void:
	rudder_ok = false
	rudder_jury = false
	struck.emit("rudder")

func rudder_power() -> float:
	return 1.0 if rudder_ok else (0.55 if rudder_jury else 0.12)

## She leans toward the side that holds the water.
func list_angle() -> float:
	if flood.is_empty():
		return 0.0
	var lean := 0.0
	for h in holes:
		if h.room != "" and flood.get(h.room, 0.0) > 0.0:
			lean += signf(h.pos.x) * h.size
	return clampf(lean, -1.0, 1.0) * minf(flood_total() * 0.3, 0.09)

func _founder(delta: float) -> void:
	if not sinking:
		if waterline() > _deck_y + 0.2 and not aground:
			sinking = true
			cast_off()
			Sim.make_noise(global_position, "break", self, 3.0)
		return
	for r in _rooms_below:                             # the last seconds: every hatch is under
		flood[r] = minf(1.0, flood.get(r, 0.0) + delta * 0.06)
	if waterline() > _deck_y + 1.0 or flood_total() > 0.97:
		_go_down()

func _go_down() -> void:
	gone = true
	_anchor = false
	collision_layer = 0
	for l in get_tree().get_nodes_in_group("lamp"):
		if is_ancestor_of(l):
			l.set_lit(false)
	while not cargo.is_empty():
		var c: Dictionary = cargo.pop_back()
		if c.floats:
			FloatingCargo.drop(get_parent(), global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), c, self)
	for i in 1 + int(spec.mass / 60.0):
		FloatingCargo.drop(get_parent(), global_position + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)), {"kind": "planks", "tons": 0.1, "floats": true}, self)
	Sim.make_noise(global_position, "splash", self, 8.0)
	Game.fx.emit("splash", global_position, 4.0)
	sunk.emit()

func _sink_away(delta: float) -> void:
	var floor_y := Sea.terrain_height(global_position.x, global_position.z) - layout.keel_y
	speed = 0.0
	if global_position.y > floor_y:
		global_position.y = maxf(floor_y, global_position.y - delta * 1.1)
		rotation.x = move_toward(rotation.x, 0.25, delta * 0.03)

# --- cannon -------------------------------------------------------------------
## side: "p", "s", "chaser", a gun mark such as "gun_p2", or -1 / 1. Fires the first loaded gun that bears.
func fire_gun(side_or_gun: Variant, target_pos: Vector3) -> bool:
	return ShipGuns.fire(self, side_or_gun, target_pos)

# --- motion -----------------------------------------------------------------
## Fraction of best speed for an angle off the wind in degrees (0 = straight into the wind).
func polar(angle: float) -> float:
	if angle < no_go():
		return 0.0
	return Hulls.polar(spec.polar, angle)

## Closest angle to the wind at which she still sails. Torn sails and a lost mast open it up.
func no_go() -> float:
	var a := float(spec.polar[0])
	if not mast_ok:
		return maxf(a, 80.0)
	return a + (12.0 if sail_damage > 0.45 else 0.0)

func forward_flat() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))

func right_flat() -> Vector3:
	return Vector3(cos(_yaw), 0, -sin(_yaw))

func wind_angle() -> float:                   ## 0 = heading straight into the wind
	return rad_to_deg(forward_flat().angle_to(-Sea.wind_dir))

## Where the wind blows, in ship terms: x > 0 toward starboard, z > 0 toward the stern.
func wind_local() -> Vector3:
	return Vector3(Sea.wind_dir.dot(right_flat()), 0, -Sea.wind_dir.dot(forward_flat()))

func add_velocity(dv: Vector3) -> void:
	var f := forward_flat()
	var along := dv.dot(f)
	speed += along
	drift += dv - f * along

func hold_mass() -> float:
	return float(spec.mass) * (30.0 if _anchor or aground else 1.0)

func outline() -> PackedVector2Array:
	return _outline

func ignores(_o: Ship) -> bool:
	return false

## Everything a display or a helmsman wants to know.
func manoeuvre_state() -> Dictionary:
	var a := wind_angle()
	return {"wind_angle": a, "wind_side": signf(wind_local().x), "speed": speed, "trim": _trim, "best_trim": ShipSailing.best_trim(a),
		"sail": _sail, "sail_order": sail_order, "rudder": _rudder, "heel": heel, "leeway": drift.length(),
		"depth": Sea.depth(global_position.x, global_position.z), "draft": draft(), "load_state": load_state(),
		"luffing": luffing, "in_irons": a < no_go() and _sail > 0.1 and speed < 1.5, "no_go": no_go(), "aground": aground,
		"anchor": _anchor, "weighing": weigh_progress if weighing else -1.0, "flood": flood_total(), "powder": powder, "planks": planks}

func _physics_process(delta: float) -> void:
	if gone:
		_sink_away(delta)
		return
	_hands_t -= delta
	if _hands_t <= 0.0:
		_hands_t = 0.5
		_count_hands()
	flash = maxf(0.0, flash - delta)
	_anchor_work(delta)
	_drive(delta)
	var from := global_position
	var to := from + (forward_flat() * speed + drift) * delta
	if kedge_left > 0.0:
		kedge_left -= delta * maxf(0.3, _crew_factor)
		if _crew_factor > 0.0:
			to = from + kedge_dir * 0.55 * delta
		if not aground:
			kedge_left = minf(kedge_left, 14.0)        # haul on to the anchor, or she is blown straight back
	if _anchor:
		to = from + (to - from) * 0.5
	to += ShipContact.hulls(self, delta)
	_sound_t -= delta
	if _sound_t <= 0.0:                              # take soundings; far from land there is no need to feel for the bottom
		_sound_t = 0.5
		_near_ground = ShipContact.shoal_near(self)
	if _near_ground and not (_anchor and to.distance_squared_to(from) < 1e-7):
		to = ShipContact.ground(self, from, to, delta)
	to.x = clampf(to.x, -Sea.WORLD_HALF.x, Sea.WORLD_HALF.x)
	to.z = clampf(to.z, -Sea.WORLD_HALF.y, Sea.WORLD_HALF.y)
	ShipFlooding.step(self, delta)
	ShipGuns.step(self, delta)
	_founder(delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		ShipFlooding.soak(self, 1.0)
		if sail_damage > 0.3 and mast_ok and hands_ok("sails") > 0.0 and speed < 7.0:
			sail_damage -= 0.0015                  # patching canvas while under way
	_float(to, delta)

## What moves this vessel. Rowboat overrides it.
func _drive(delta: float) -> void:
	ShipSailing.step(self, delta)

## Follow the waves gently. Tilt is kept small so walking stays comfortable.
func _float(p: Vector3, delta: float) -> void:
	var f := forward_flat()
	var r := right_flat()
	var hl := layout.length * 0.35
	var hb := layout.half_beam_max * 1.6
	var bow := Sea.height(p.x + f.x * hl, p.z + f.z * hl)
	var stern := Sea.height(p.x - f.x * hl, p.z - f.z * hl)
	var port := Sea.height(p.x - r.x * hb, p.z - r.z * hb)
	var star := Sea.height(p.x + r.x * hb, p.z + r.z * hb)
	var k := 1.0 - exp(-delta * 1.8)
	_heave = lerpf(_heave, (bow + stern + port + star) * 0.25, k)
	_pitch = lerpf(_pitch, clampf(atan2(bow - stern, 2 * hl), -0.09, 0.09), k)
	_roll = lerpf(_roll, clampf(atan2(port - star, 2 * hb), -0.07, 0.07), k)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, -_roll - heel)
	global_transform = Transform3D(b, Vector3(p.x, _heave - waterline(), p.z))

func set_heading(dir: Vector3) -> void:
	_yaw = atan2(-dir.x, -dir.z)
	yaw_rate = 0.0
	rotation = Vector3(0, _yaw, 0)
