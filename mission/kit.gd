class_name Kit extends RefCounted
## Small helpers shared by the mission objects. Looks other modules up by name, so a missing one is skipped, not fatal.

static var _classes := {}

## The script of a global class, or null while its module has not landed.
static func cls(n: String) -> Script:
	if _classes.is_empty():
		for c in ProjectSettings.get_global_class_list():
			_classes[c["class"]] = c["path"]
	return load(_classes[n]) if _classes.has(n) else null

## A ready-made prop from the art module, or a plain box of the given size.
static func prop(n: String, size := Vector3(0.5, 0.5, 0.5), color := Color(0.32, 0.22, 0.14)) -> Node3D:
	var props := cls("Props")
	if props:
		var made: Node3D = props.call("make", n)
		if made:
			return made
	return box(size, color)

## A box standing on its origin.
static func box(size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = paint(color)
	var holder := m
	holder.position.y = size.y * 0.5
	return holder

static var _paints := {}
static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		_paints[color] = mat
	return _paints[color]

# --- items: every Person may carry them ----------------------------------------
static func bag(who: Node) -> Dictionary:
	var v = who.get("items")
	if v is Dictionary:
		return v
	if not who.has_meta("items"):
		who.set_meta("items", {})
	return who.get_meta("items")

static func count(who: Node, item: String) -> int:
	return int(bag(who).get(item, 0))

static func has(who: Node, item: String) -> bool:
	return count(who, item) > 0

static func give(who: Node, item: String, n := 1) -> void:
	if who.has_method("give"):
		who.call("give", item, n)
	else:
		bag(who)[item] = count(who, item) + n

static func spend(who: Node, item: String, n := 1) -> bool:
	if count(who, item) < n:
		return false
	if who.has_method("spend"):
		return who.call("spend", item, n)
	bag(who)[item] = count(who, item) - n
	return true

static func mind(who: Node) -> Dictionary:
	var v = who.get("knows")
	if v is Dictionary:
		return v
	if not who.has_meta("knows"):
		who.set_meta("knows", {})
	return who.get_meta("knows")

static func knows(who: Node, what: String) -> bool:
	return mind(who).get(what, false)

static func learn(who: Node, what: String) -> void:
	mind(who)[what] = true

# --- people ---------------------------------------------------------------------
static func people(ship: Ship) -> Array[Person]:
	var out: Array[Person] = []
	for n in ship.get_children():
		if n is Person and not n.is_queued_for_deletion():
			out.append(n)
	return out

static func gist(who: Person) -> String:
	var v = who.get("role")
	return v if v is String else ""

static func able(who) -> bool:
	return is_instance_valid(who) and who.is_inside_tree() and who.can_act()

## Send an NPC somewhere on its ship, whatever its own routine says.
static func order(who: Person, local_pos: Vector3, then := "stand") -> void:
	if who.has_method("order_to"):
		who.call("order_to", local_pos, then)
	elif who.has_method("go_to"):
		who.call("go_to", local_pos)

static func level(who: Node) -> int:
	var a = who.get("awareness")
	return a.level if a is Awareness else 0

## The nearest able person of a faction to a ship-local place.
static func nearest(ship: Ship, faction: String, local: Vector3, except: Array = []) -> Person:
	var best: Person = null
	var bd := 1e9
	for q in people(ship):
		if q.faction != faction or except.has(q) or not able(q):
			continue
		var d := q.position.distance_to(local)
		if d < bd:
			bd = d
			best = q
	return best
