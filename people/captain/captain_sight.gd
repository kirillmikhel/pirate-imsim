class_name CaptainSight extends Node
## "You see people only when the captain could." Third person looks round corners, the captain does not.
## People out of the captain's sight are hidden; a pale outline stays where they were last seen, then fades.

const GHOST_SECONDS := 7.0
const RANGE := 260.0
var c: Captain
var _seen := {}                                ## Person -> {visible, since, where: Transform3D (local to parent), parent}
var _ghosts := {}                              ## Person -> {node, left}
var _queue: Array = []

func setup(captain: Captain) -> void:
	c = captain
	Sim.noise.connect(_on_noise)

func can_see(p: Person) -> bool:
	return p == c or not _seen.has(p) or _seen[p].visible

func tick(delta: float) -> void:
	_fade_ghosts(delta)
	if _queue.is_empty():
		_queue = get_tree().get_nodes_in_group("person")
		for p in _seen.keys():
			if not is_instance_valid(p):
				_seen.erase(p)
	for i in maxi(1, ceili(_queue.size() / 5.0)):      # everyone is looked at about ten times a second
		var p = _queue.pop_back()
		if is_instance_valid(p) and p != c and p.is_inside_tree():
			_look_at(p)
		if _queue.is_empty():
			break

func _look_at(p: Person) -> void:
	var now := in_sight(p)
	var s: Dictionary = _seen.get(p, {})
	if s.is_empty():
		s = {"visible": true, "since": Sea.time, "where": p.transform, "parent": p.get_parent(), "ever": now}
		_seen[p] = s
		_show(p, now)
		s.visible = now
		return
	if now:
		s.where = p.transform
		s.parent = p.get_parent()
		s.ever = true
		s.last = Sea.time
	if now == s.visible:
		if not now and Sea.time - s.get("swept", 0.0) > 1.0:
			s.swept = Sea.time
			_show(p, false)                            # things they picked up meanwhile
		return
	if not now and Sea.time - s.get("last", -9.0) < 0.35:
		return                                         # a mast passing between is not losing sight
	s.visible = now
	_show(p, now)
	if now:
		_drop_ghost(p)
	elif s.ever and not p.dead and p.hidden_in == null and p.global_position.distance_to(c.global_position) < 40.0:
		_make_ghost(p, s)

func in_sight(p: Person) -> bool:
	if p.hidden_in:
		return false
	if p.faction == "crew" or p == c.carrying:
		return true
	var from := c.sight_eye()
	if from.distance_to(p.global_position) > RANGE and not c.cam.spyglass:
		return false
	return c.clear_line(from, p.eye()) or c.clear_line(from, p.global_position + Vector3.UP * 0.6)

## Lights stay, only meshes go: a lantern coming round a corner must still be seen.
static func show_meshes(root: Node, on: bool) -> void:
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		if on and g.has_meta("layers_before"):
			g.layers = g.get_meta("layers_before")
			g.remove_meta("layers_before")
		elif not on and not g.has_meta("layers_before"):
			g.set_meta("layers_before", g.layers)
			g.layers = 0

func _show(p: Person, on: bool) -> void:
	show_meshes(p, on)

# --- last known places ------------------------------------------------------------
func _make_ghost(p: Person, s: Dictionary) -> void:
	_drop_ghost(p)
	if not is_instance_valid(s.parent):
		return
	var g := Node3D.new()
	s.parent.add_child(g)
	g.transform = s.where
	var outfit := "navy"
	var seed_value := 0
	for n in p.get_children():
		if n is PersonModel:
			outfit = n.outfit
			seed_value = n.seed_value
	var m := PersonModel.create(outfit, seed_value)
	g.add_child(m)
	m.update_motion(p, 0.0)
	m.set_ghost(true)
	_ghosts[p] = {"node": g, "left": GHOST_SECONDS}

func _drop_ghost(p: Person) -> void:
	if _ghosts.has(p):
		if is_instance_valid(_ghosts[p].node):
			_ghosts[p].node.queue_free()
		_ghosts.erase(p)

func _fade_ghosts(delta: float) -> void:
	for p in _ghosts.keys():
		var g: Dictionary = _ghosts[p]
		g.left -= delta
		if not is_instance_valid(p) or not is_instance_valid(g.node) or g.left <= 0.0:
			if is_instance_valid(g.node):
				g.node.queue_free()
			_ghosts.erase(p)
		elif g.left < 1.5:                             # sinks away rather than blinking out
			g.node.scale = Vector3.ONE * clampf(g.left / 1.5, 0.05, 1.0)

func ghost_count() -> int:
	return _ghosts.size()

# --- ears --------------------------------------------------------------------------
func _on_noise(ev: Dictionary) -> void:
	if ev.source == c or c.unconscious > 0.0:
		return
	if ev.source is Person and (ev.source.faction == "crew" or can_see(ev.source)):
		return
	var strength := Sim.hearing(ev, c.sight_eye(), c.ship)
	if strength > 0.03:
		c.heard.emit(ev, strength)
