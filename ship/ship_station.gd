class_name ShipStation extends Node3D
## A place aboard where a job is done. `job` is the key in ship.crew_jobs, `mark_name` the layout mark.
## A person who can hold a station implements take_station(station); others simply man the job.
var ship: Ship
var job := ""
var mark_name := ""
var station_name: String:                 ## what the captain and the display call it
	get: return job
var user: Person = null
var _relieved: Person = null              ## whoever stood here before; they get the post back

const LABEL := {"helm": "Take the helm", "sails": "Handle the sails", "pump": "Man the pump", "lookout": "Keep a lookout",
	"chart": "Study the chart", "chaser": "Man the bow chaser"}

static func populate(s: Ship) -> void:
	for m in s.layout.marks:
		var j := ""
		if m in ["helm", "sails", "pump", "lookout", "chart", "anchor", "chaser"]:
			j = m
		elif m == "winch":
			j = "anchor"
		elif s.guns.has(m):
			j = m
		elif m.begins_with("cargo_"):
			j = "cargo"
		if j == "" or (s.layout_id == "rowboat" and j != "helm"):
			continue
		var st := ShipStation.new()
		st.ship = s
		st.job = j
		st.mark_name = m
		st.name = "Station_" + m
		st.position = s.layout.marks[m]
		s.add_child(st)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("station")

func interact_at(_who: Person) -> Vector3:
	return to_global(Vector3.UP * 0.9)

func interact_prompt(who: Person) -> String:
	if user == who or ship.gone:
		return ""
	match job:
		"anchor":
			if ship.aground:
				return "Haul her off the ground" if ship.kedge_left <= 0.0 else ""
			if ship.weighing:
				return "Let the anchor go again"
			return "Raise the anchor" if ship.anchor_down else ("Drop the anchor" if ship.anchors > 0 else "")
		"cargo":
			return "Heave the %s overboard" % ship.cargo[-1].kind.replace("_", " ") if ship.cargo.size() >= int(mark_name.substr(6)) else ""
		"helm":
			if ship.layout_id == "rowboat":
				return "Take the oars"
			if not ship.rudder_ok and not ship.rudder_jury:
				return "Rig a spare tiller"
	if job.begins_with("gun"):
		return "Man the gun" if ship.guns[mark_name].loaded else "Man the gun (loading)"
	return LABEL.get(job, "")

func interact_time() -> float:
	if job == "cargo":
		return 1.6
	return 6.0 if job == "helm" and not ship.rudder_ok and not ship.rudder_jury else 0.0

func interact_range() -> float:
	return 2.0

func interact(who: Person) -> void:
	match job:
		"anchor":
			if ship.aground:
				ship.kedge()
			else:
				ship.anchor_down = ship.weighing or not ship.anchor_down
				Sim.make_noise(global_position, "clang" if ship.weighing else "splash", who)
			return
		"cargo":
			ship.jettison(1)
			return
		"helm":
			if not ship.rudder_ok and not ship.rudder_jury:
				ship.rudder_jury = true
				Sim.make_noise(global_position, "thud", who)
				return
	occupy(who)
	if who.has_method("take_station"):
		who.call("take_station", self)

func occupy(who: Person) -> void:
	var before = ship.crew_jobs.get(job)
	if before != null and is_instance_valid(before) and before != who:
		_relieved = before
	user = who
	ship.man(job, who)

func station_left(who: Person) -> void:
	leave(who)

## Step away. The person who was relieved takes over again if still able.
func leave(who: Person) -> void:
	if user != who:
		return
	user = null
	ship.relieve(job, who)
	if _relieved and is_instance_valid(_relieved) and _relieved.can_act() and not _relieved in ship.crew_jobs.values():
		ship.man(job, _relieved)
	_relieved = null

## Called every physics tick by whoever holds the station.
## Keys: steer, sail, trim (-1..1), fire (bool), aim (Vector3, world direction of the look).
## Returns true when a shot left the gun.
func control(input: Dictionary, delta: float) -> bool:
	var sail: float = input.get("sail", 0.0)
	var trim: float = input.get("trim", 0.0)
	if ship is Rowboat:
		ship.row(sail, input.get("steer", 0.0))
		return false
	if job == "helm":
		ship.rudder = input.get("steer", 0.0)
	if job == "helm" or job == "sails":
		if sail != 0.0:
			ship.sail_order = clampf(ship.sail_order + sail * delta * 0.45, 0.0, 1.0)
		if trim != 0.0:
			ship.sail_trim += trim * delta * 0.4
	if input.get("fire", false) and ship.guns.has(mark_name):
		return ship.fire_gun(mark_name, target_of(input.get("aim", ShipGuns.out_dir(ship, mark_name))))
	return false

## What a look along `dir` from this gun points at: a hull, the land, the water, or a spot far off on the horizon.
func target_of(dir: Vector3) -> Vector3:
	var from := to_global(Vector3.UP * 1.5)
	dir = dir.normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * ShipGuns.RANGE, 1 | 2, [ship.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	if dir.y < -0.01:
		return from + dir * minf(ShipGuns.RANGE * 0.95, from.y / -dir.y)
	return from + dir * 260.0
