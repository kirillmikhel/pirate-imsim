class_name Watchbill extends RefCounted
## Who does what aboard one ship. Every job needs a pair of hands; when there are more jobs than hands, the last ones
## on the list go undone. Also holds the ship's standing orders and her course.

var ship: Ship
var standing := ""
var course := {}                           ## {} hold as she goes | {to: Vector3} | {follow: Person, at: metres} | {stop: true}
var sail_want := -1.0                      ## -1 as it is
var lights_want := -1                      ## -1 as they are, 0 dark, 1 lit
var anchor_want := -1                      ## -1 as it is, 0 up, 1 down
var dump_left := 0
var patching := true
var hold_fire := false
var shots_left := 0
var fire_at: Variant = null                ## Vector3, Ship, or null = whatever bears
var decoy := false                         ## shots are for the noise
var at_ease := false
var pilot: ShipPilot
var threat := {}                           ## the warship on our heels as last seen: {ship, pos, t}
var hush := false                          ## she is near and has not found us: whisper
var told := {}                             ## remark -> when
var next_word := 0.0
var _shot_at := -99.0
var _next := 0.0

func _init(s: Ship) -> void:
	ship = s
	pilot = ShipPilot.new(s)
	Sim.noise.connect(_on_noise)

func _on_noise(ev: Dictionary) -> void:
	if ev.kind == "cannon" and ev.source is Ship and ev.source != ship and is_instance_valid(ship) and ev.pos.distance_to(ship.global_position) < 500.0:
		_shot_at = Sea.time

## Guns have spoken within the last half minute.
func under_fire() -> bool:
	return Sea.time - _shot_at < 30.0

func hunted() -> bool:
	return under_fire() or not threat.is_empty() and Sea.time - float(threat.t) < 40.0

func hands() -> Array:
	return Senses.people().filter(func(p: Person) -> bool:
		return p is Crew and p.ship == ship and p.can_act() and p.travel.leader == null and p.awareness.level < 3)

## A person who is not one of the four holds this job (usually the captain).
func held_by_other(job: String) -> bool:
	var h: Variant = ship.crew_jobs.get(job)
	return h != null and is_instance_valid(h) and not h is Crew and h.can_act() and h.ship == ship

func lamps() -> Array:
	return ship.get_tree().get_nodes_in_group("lamp").filter(func(l: Node) -> bool: return ship.is_ancestor_of(l) and not l.get_parent() is Person and not ship.is_indoors(l.global_position))

func needs() -> Array:
	var out: Array = []                    # [job, weight, specialist]
	var sailing := not ship.anchor_down and (ship.speed > 0.4 or ship.sail_set > 0.02 or not course.is_empty())
	if anchor_want == 0 and ship.anchor_down or anchor_want == 1 and not ship.anchor_down:
		out.append(["anchor", 10.0, "carpenter"])
	if sailing and not held_by_other("helm"):
		out.append(["helm", 9.5, "pilot"])
	if patching and ship.planks > 0 and not ship.worst_hole().is_empty():
		out.append(["patch", 9.0, "carpenter"])
	if (sailing or sail_want > 0.0) and not held_by_other("sails"):
		out.append(["sails", 8.0, "carpenter" if out.is_empty() or out[-1][0] != "patch" else ""])
	if lights_want >= 0 and lamps().any(func(l: Node) -> bool: return l.lit != (lights_want == 1) and not l.get("broken")):
		out.append(["lamp", 8.5, "lookout"])
	if dump_left > 0 and not ship.cargo.is_empty():
		out.append(["cargo", 7.5, "carpenter"])
	if shots_left > 0:
		out.append(["gun", 9.2, "gunner"])
	if ship.flood_total() > 0.08:
		out.append(["pump", 7.0 + 3.0 * ship.flood_total(), "carpenter"])
	elif ship.guns.values().any(func(g: Dictionary) -> bool: return not g.loaded):
		out.append(["gun", 6.0, "gunner"])
	if not at_ease:
		out.append(["lookout", 5.0, "lookout"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out

## Once a second. The right person if free, else the nearest one.
func assign() -> void:
	if Sea.time < _next:
		return
	_next = Sea.time + 1.0
	var free := hands()
	var orders := {}
	var wants := needs()
	for need in wants:
		if free.is_empty():
			break
		var best: Crew = null
		var cost := INF
		for c: Crew in free:
			var at := _place(need[0])
			var d := c.position.distance_to(at) * 0.4
			if c.crew_id != need[2]:
				d += 4.0
				for other in wants:
					if other[2] == c.crew_id and other[0] != need[0]:
						d += 6.0               # wanted elsewhere for what they do best
			if c.duty == need[0]:
				d -= 3.0
			if d < cost:
				cost = d
				best = c
		free.erase(best)
		orders[best] = need[0]
	for c: Crew in hands():
		c.set_duty(orders.get(c, ""))

func _place(job: String) -> Vector3:
	match job:
		"patch":
			var h := ship.worst_hole()
			return h.pos if not h.is_empty() else Vector3.ZERO
		"lamp":
			for l in lamps():
				if l.lit != (lights_want == 1):
					return ship.to_local(l.global_position)
		"cargo": return ship.layout.marks.get("cargo_%d" % clampi(ship.cargo.size(), 1, 4), Vector3.ZERO)
		"gun": return ship.layout.marks[gun()]
		"anchor": return ship.layout.marks.get("anchor", ship.layout.marks.get("winch", Vector3.ZERO))
	return ship.layout.marks.get(job, Vector3.ZERO)

## The gun that can do something: the one that bears, else one that needs loading.
func gun() -> String:
	var target: Variant = aim()
	var pick := ""
	for g: String in ship.guns:
		if g.begins_with("gun_"):
			if target is Vector3 and ShipGuns.bears(ship, g, target) and (pick == "" or ship.guns[g].loaded):
				pick = g
	if pick == "":
		for g: String in ship.guns:
			if not ship.guns[g].loaded:
				pick = g
	return pick if pick else "gun_s"

func enemy() -> Ship:
	var best: Ship = null
	for o in Ship.all:
		if is_instance_valid(o) and o != ship and not o.gone and o.faction == "navy" and o.global_position.distance_to(ship.global_position) < ShipGuns.RANGE:
			if best == null or o.global_position.distance_to(ship.global_position) < best.global_position.distance_to(ship.global_position):
				best = o
	return best

func aim() -> Variant:
	if fire_at is Ship:
		if not is_instance_valid(fire_at):
			return null
		var t: float = fire_at.global_position.distance_to(ship.global_position) / ShipGuns.SPEED
		return fire_at.global_position + fire_at.velocity_world() * t + Vector3.UP * 2.0
	if fire_at is Vector3:
		return fire_at
	if decoy:                              # out to sea, on whatever side is loaded, away from everybody
		for g: String in ship.guns:
			if g.begins_with("gun_") and ship.guns[g].loaded:
				return ship.global_position + ShipGuns.out_dir(ship, g) * 250.0
	var e := enemy()
	return e.global_position + Vector3.UP * 2.0 if e else null
