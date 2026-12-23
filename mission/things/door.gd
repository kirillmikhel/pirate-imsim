class_name Door extends Thing
## A door, a hatch or a cage door. Closed it blocks the way, the view and most of the sound.
## An NPC simply walks at it: the door opens for an able person who may pass, and closes behind them.
signal opened(by: Person)
signal unlocked(by: Person)

enum Kind { DOOR, HATCH, CAGE }
var kind := Kind.DOOR
var portal := ""
var key_item := "iron_keys"
var iron := false
var guarded := false               ## found open, it is something to wonder about
var open := false
var locked := false:
	set(v):
		locked = v
		_weigh()
var broken := false
var size := Vector3(1.1, 2.1, 0.1) ## door: width, height, thick. Hatch: width, thick, depth.
var _leaf: Node3D
var _shape: CollisionShape3D
var _cells := PackedInt64Array()   ## walking graph points in the doorway
var _tick := randi() % 8
var _auto := 0.0                   ## seconds until it closes behind an NPC
var _strength := 60.0

static func make_door(s: Ship, at: Vector3, portal_name: String, d_size := Vector3(1.1, 2.1, 0.1), is_iron := false) -> Door:
	var d := Door.new()
	d.portal = portal_name
	d.size = d_size
	d.iron = is_iron
	d.on(s, at)
	return d

## `hole` is the opening in the floor, exactly as in the layout.
static func make_hatch(s: Ship, hole: Rect2, floor_y: float, portal_name: String) -> Door:
	var d := Door.new()
	d.kind = Kind.HATCH
	d.portal = portal_name
	d.size = Vector3(hole.size.x, 0.1, hole.size.y)
	d.on(s, Vector3(hole.get_center().x, floor_y, hole.get_center().y))
	return d

func _ready() -> void:
	add_to_group("reactive")
	add_to_group("visible_thing")
	reach = 2.0 if kind == Kind.HATCH else 1.7
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 8 if kind == Kind.CAGE else 2     # you see through bars
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size if kind != Kind.HATCH else Vector3(size.x + 0.04, 0.14, size.z + 0.04)
	_shape.shape = b
	_shape.position = Vector3(0, size.y * 0.5, 0) if kind != Kind.HATCH else Vector3(0, -0.07, 0)
	body.add_child(_shape)
	add_child(body)
	_leaf = Node3D.new()
	add_child(_leaf)
	if kind == Kind.HATCH:
		_leaf.position = Vector3(-size.x * 0.5, 0.0, 0)
		_leaf.add_child(Props.hatch_cover(Vector2(size.x, size.z)))
	else:
		_leaf.position = Vector3(-size.x * 0.5, 0, 0)
		if kind == Kind.CAGE:
			_leaf.add_child(Props.cage_door(size.x, size.y))
		else:
			_leaf.add_child(Props.iron_door(size.x, size.y) if iron else Props.door(size.x, size.y))
	if kind != Kind.HATCH:
		var astar := ship.nav.astar
		for id in astar.get_point_ids():
			var q := astar.get_point_position(id) - position
			if absf(q.y) < 0.4 and Vector2(q.x, q.z).length() < 0.6:
				_cells.append(id)
	_weigh()
	_apply(false)

## People walk the long way round rather than through a locked door, if there is one.
func _weigh() -> void:
	for id in _cells:
		if ship.nav.astar.has_point(id):
			ship.nav.astar.set_point_weight_scale(id, 60.0 if locked else 1.0)

## Middle of the opening in world space.
func middle() -> Vector3:
	return global_position + global_basis.y * (0.0 if kind == Kind.HATCH else size.y * 0.5)

func interact_at(_who: Node3D) -> Vector3:
	return global_position + global_basis.y * (0.1 if kind == Kind.HATCH else 1.1)

func can_pass(who: Person) -> bool:
	return not locked or Kit.has(who, key_item)

func prompt_for(who: Person) -> String:
	hold = 0.0
	interact_noise = ""
	if broken:
		return ""
	var it := "hatch" if kind == Kind.HATCH else ("cage" if kind == Kind.CAGE else "door")
	if open:
		return "Close the " + it
	if not locked:
		return "Open the " + it
	if Kit.has(who, key_item):
		return "Unlock the " + it
	hold = _force_time(who)
	if who.sneaking and kind != Kind.CAGE:         # crouched, with a blade and patience: slow, but it stays between you and the lock
		hold = _force_time(who) * QUIET_TIMES
		interact_noise = "sneak"
		return "Work the lock quietly (very slow)"
	interact_noise = "clang" if iron else "thud"
	if iron:
		return "Work the iron lock loose (very slow, rings loudly)" if kind == Kind.DOOR else "Force the lock (slow, noisy)"
	return "Force the locked %s (slow, noisy)" % it

const QUIET_TIMES := 2.0

func _force_time(who: Person) -> float:
	var t := 26.0 if iron and kind == Kind.DOOR else (14.0 if iron else 9.0)
	return t * (0.35 if who.get("crew_id") == "carpenter" else 1.0)

func used_by(who: Person) -> void:
	if locked:
		if Kit.has(who, key_item):
			locked = false
			unlocked.emit(who)
			Sim.make_noise(middle(), "sneak", who, 2.0)
		else:
			if who.sneaking and kind != Kind.CAGE:
				Sim.make_noise(middle(), "sneak", who, 2.0)
				locked = false
				unlocked.emit(who)
				set_open(true, who)
				return
			Sim.make_noise(middle(), "break", who)
			break_open()
			unlocked.emit(who)
			return
	if open and _blocked(who):
		return
	set_open(not open, who)
	_auto = 0.0

func set_open(b: bool, by: Person = null) -> void:
	if broken or b == open:
		return
	open = b
	Sim.make_noise(middle(), "door", by, 0.45 if by and by.sneaking else 1.0)
	_apply(true)
	if b:
		opened.emit(by)

func break_open() -> void:
	broken = true
	locked = false
	open = true
	Game.fx.emit("splinters", middle(), 0.8)
	_apply(true)
	opened.emit(null)

## Mended and locked again, as good as a tired carpenter makes it.
func repair() -> void:
	broken = false
	open = false
	locked = true
	_auto = 0.0
	_strength = 60.0
	_apply(false)

func _apply(animate: bool) -> void:
	_shape.set_deferred("disabled", open)
	if portal != "":
		ship.set_portal(portal, open)
	var target := Vector3.ZERO
	if open:
		target = Vector3(0, 0, 1.85) if kind == Kind.HATCH else Vector3(0, 1.75, 0)
		if broken:
			target.z += 0.12
	if animate:
		create_tween().tween_property(_leaf, "rotation", target, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		_leaf.rotation = target

func receive_stim(what: String, amount: float, _from: Vector3, _source: Node) -> void:
	if what != Stim.FORCE or broken:
		return
	if iron:
		Sim.make_noise(middle(), "clang", null)
	# a flask of powder opens wood or a cage lock; the iron door wants a keg
	var tough := iron and kind == Kind.DOOR
	if amount < (55.0 if tough else 12.0):
		return
	_strength -= amount * (0.9 if tough else 1.6)
	if _strength <= 0.0:
		break_open()

func oddity() -> Dictionary:
	if broken:
		return {"what": "a broken %s" % ("cage" if kind == Kind.CAGE else "door"), "weight": 0.8}
	if guarded and open and _auto <= 0.0:
		return {"what": "an open cage" if kind == Kind.CAGE else "a door that should be locked", "weight": 0.9 if kind == Kind.CAGE else 0.5}
	return {}

func _physics_process(delta: float) -> void:
	if broken:
		return
	_tick += 1
	if _tick % 8 != 0:
		return
	var near := false
	for who in Kit.people(ship):
		if who == Game.captain:                          # the captain opens doors by hand, with E, but shoulders up a lid on the stairs
			if not open and not locked and kind == Kind.HATCH and who.wish.length() > 0.2 and _under_lid(who):
				set_open(true, who)
			continue
		if not _in_way(who):
			continue
		near = true
		if not open and who.can_act() and who.wish.length() > 0.2 and can_pass(who) and _heading_here(who):
			set_open(true, who)
			_auto = 1.2
	if open and _auto > 0.0 and not near:
		_auto -= delta * 8.0
		if _auto <= 0.0 and not _blocked():
			set_open(false)

func _in_way(who: Person) -> bool:
	var d := who.position - position
	if kind == Kind.HATCH:
		return absf(d.x) < size.x * 0.5 + 0.7 and absf(d.z) < size.z * 0.5 + 0.8 and d.y > -3.2 and d.y < 0.6
	return absf(d.x) < size.x * 0.5 + 0.5 and absf(d.z) < 1.1 and absf(d.y) < 1.0 if _along_x() else \
		absf(d.z) < size.x * 0.5 + 0.5 and absf(d.x) < 1.1 and absf(d.y) < 1.0

func _along_x() -> bool:
	return absf(sin(rotation.y)) < 0.5

func _heading_here(who: Person) -> bool:
	if kind == Kind.HATCH:
		return true
	var to := global_position - who.global_position
	to.y = 0
	return to.length() < 0.5 or who.wish.normalized().dot(to.normalized()) > 0.35

## Head in the opening: the lid cannot come down on it.
func _under_lid(who: Person) -> bool:
	var d := who.position - position
	return absf(d.x) < size.x * 0.5 + 0.25 and absf(d.z) < size.z * 0.5 + 0.25 and d.y > -2.0 and d.y < -0.3

func _blocked(but: Person = null) -> bool:
	for who in Kit.people(ship):
		if kind == Kind.HATCH and _under_lid(who):
			return true
		if who != but and _in_way(who) and who.position.distance_to(position) < 1.0:
			return true
	return false
