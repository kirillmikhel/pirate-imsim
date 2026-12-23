class_name CaptainHands extends Node
## What the captain does with E: picks the best thing in view, holds to act, carries bodies, takes people down.

const VIEW_ANGLE := 0.75                       ## radians off the middle of the view
const GRAB_SECONDS := 1.2
var c: Captain
var _action := {}                              ## {node, id, text, time}   what E would do now
var _active := {}                              ## the action being held
var _held := 0.0
var _scan := 0
var _glow: ShaderMaterial
var _glowing: Array = []
var _swallow := false
var _noise_in := 0.0

func setup(captain: Captain) -> void:
	c = captain
	_glow = ShaderMaterial.new()
	_glow.shader = load("res://people/captain/highlight.gdshader")

func tick(delta: float, control: bool) -> void:
	var free: bool = control and c.at_station == "" and not c.climbing and not c.cam.first_person()
	if not free:
		if not _active.is_empty():
			stop()
		_set_focus({})
		_swallow = false
		return
	if not _active.is_empty():
		_hold(delta)
		return
	c.hold_progress = 0.0
	_scan -= 1
	if _scan <= 0 or (not _action.is_empty() and not is_instance_valid(_action.node)):
		_scan = 5
		_set_focus(_best())
	if Input.is_action_just_pressed("interact") and not _swallow and not c.being_asked():
		_set_focus(_best())
		if not _action.is_empty():
			_begin()
	elif Input.is_action_just_pressed("drop") and c.carrying:
		put_down()
	_swallow = false

func swallow_press() -> void:
	_swallow = true

# --- choosing ----------------------------------------------------------------------
func _best() -> Dictionary:
	var eye := c.sight_eye()
	var mid := c.global_position + Vector3.UP * 0.9
	var found := []
	for n in get_tree().get_nodes_in_group("interactable") + get_tree().get_nodes_in_group("person"):
		if n == c or n == c.carrying or not n.is_inside_tree():
			continue
		if n is Person and n.hidden_in:
			continue
		var body: bool = n is Person
		var pt: Vector3 = n.interact_at(c) if n.has_method("interact_at") else (_middle(n) if body else n.global_position)
		var reach: float = n.interact_range() if n.has_method("interact_range") else 1.7
		var near := Geometry3D.get_closest_point_to_segment(pt, c.global_position + Vector3.UP * 0.2, c.global_position + Vector3.UP * 1.7)
		var d := near.distance_to(pt)
		if d > reach:
			continue
		var angle := c.cam.aim_dir().angle_to(pt - c.cam.global_position)
		var flat := pt - mid
		flat.y = 0.0
		var beside := d < 1.0 and (flat.length() < 0.3 or c.facing().dot(flat.normalized()) > 0.35)
		if angle > (1.2 if n is ClimbRoute else VIEW_ANGLE) and not beside:
			continue
		found.append([angle + d * (0.02 if angle < 0.15 and not body else 0.35) - (0.2 if body else 0.0) + (0.9 if body and n.get("following") else 0.0) - (0.45 if n is ClimbRoute and d < 0.9 else 0.0) - (0.8 if n is GrappleLine else 0.0), n, pt])   # whoever follows you, or a hiding place, never covers the way out; a grapple beats the gun beside it
	found.sort_custom(func(a, b): return a[0] < b[0])
	for f in found:
		var hit := c.ray(eye, f[2], 1 | 2)
		if not hit.is_empty() and hit.position.distance_to(f[2]) > 0.45:
			if f[1] is Person or not c.on_floor:
				continue
			hit = c.ray(c.global_position + Vector3.UP * 1.5, f[2], 1 | 2)      # a crouching man still feels over the edge of a table
			if not hit.is_empty() and hit.position.distance_to(f[2]) > 0.45:
				continue
		var a := _person_action(f[1]) if f[1] is Person else _thing_action(f[1])
		if not a.is_empty():
			return a
	return {}

func _middle(p: Person) -> Vector3:
	return p.global_position + Vector3.UP * (0.25 if _down(p) else 1.1)

func _down(p: Person) -> bool:
	return p.dead or p.unconscious > 0.0

func _thing_action(n: Node3D) -> Dictionary:
	if not n.has_method("interact_prompt"):
		return {}
	var text: String = n.interact_prompt(c)
	if text == "":
		return {}
	return {"node": n, "id": "use", "text": text, "time": n.interact_time() if n.has_method("interact_time") else 0.0}

func _person_action(p: Person) -> Dictionary:
	if _down(p):
		if not p.has_meta("searched") and (_has_things(p) or p.clothes == "navy"):
			return {"node": p, "id": "search", "text": "Search", "time": 0.8}
		if c.carrying == null and not c.swimming:
			return {"node": p, "id": "lift", "text": "Lift the body", "time": 0.5}
		return {}
	if can_take_down(p) and not p.get("surrendered"):
		return {"node": p, "id": "takedown", "text": "Take down", "time": 0.5 if p.asleep else GRAB_SECONDS}
	return _thing_action(p)

func _has_things(p: Person) -> bool:
	var i = p.get("items")
	return i is Dictionary and not i.is_empty()

## From behind, on someone who does not know, or from any side while a lantern in the face has blinded him. Friends are never offered.
func can_take_down(p: Person) -> bool:
	if p.faction in ["crew", "prisoner"] or p.carried_by or c.carrying or c.swimming or not c.on_floor:
		return false
	var to := c.global_position - p.global_position
	if absf(to.y) > 0.7 or Vector2(to.x, to.z).length() > 1.55:
		return false
	if p.asleep:
		return true
	if p.dazzled > 0.3 and p.can_act():
		return true
	var aware = p.get("awareness")
	if aware and aware.level >= Awareness.HOSTILE and p.staggered <= 0.0:
		return false
	to.y = 0.0
	return p.can_act() and p.facing().dot(to.normalized()) < -0.15

func _set_focus(a: Dictionary) -> void:
	var before = _action.get("node")
	_action = a
	c.focus = a.get("node")
	c.focus_text = a.get("text", "")
	if not is_same(before, c.focus):
		for g in _glowing:
			if is_instance_valid(g):
				g.material_overlay = null
		_glowing.clear()
		if c.focus:
			for g in c.focus.find_children("*", "MeshInstance3D", true, false).slice(0, 16):
				if g.material_overlay == null and g.layers != 0:
					g.material_overlay = _glow
					_glowing.append(g)

# --- doing ---------------------------------------------------------------------------
func _begin() -> void:
	_active = _action
	_held = 0.0
	_noise_in = 0.4
	if _active.id == "takedown":
		var p: Person = _active.node
		p.staggered = maxf(p.staggered, _active.time + 0.1)     # caught in the arm: cannot turn or walk
		if p.has_method("on_grabbed"):
			p.on_grabbed(c)
		c.model.play("takedown")
	if _active.time <= 0.0:
		_finish()

func _hold(delta: float) -> void:
	var n = _active.node
	var ok: bool = is_instance_valid(n) and Input.is_action_pressed("interact") and c.staggered <= 0.0
	if ok:
		var pt: Vector3 = n.interact_at(c) if n.has_method("interact_at") else n.global_position
		var reach: float = (n.interact_range() if n.has_method("interact_range") else 1.7) + 0.7
		ok = Vector2(pt.x - c.global_position.x, pt.z - c.global_position.z).length() < reach
	if not ok:
		stop()
		return
	c._vel = Vector3.ZERO
	c.wish = Vector3.ZERO
	if n is Person or n.global_position.distance_to(c.global_position) > 0.4:
		c.face(n.global_position - c.global_position, 1.0 - exp(-12.0 * delta))
	_held += delta
	c.hold_progress = clampf(_held / _active.time, 0.0, 1.0)
	_noise_in -= delta
	if _noise_in <= 0.0 and _active.id == "use":
		_noise_in = 0.5
		if int(_held * 2.0) % 2 == 1:
			c.model.play("interact")
		var kind = n.get("interact_noise")
		if kind is String and kind != "":
			Sim.make_noise(n.global_position, kind, c)
	if _held >= _active.time:
		_finish()

func _finish() -> void:
	var a := _active
	_active = {}
	_scan = 2
	c.hold_progress = 0.0
	match a.id:
		"use":
			c.model.play("interact")
			a.node.interact(c)
		"search":
			search(a.node)
		"lift":
			carry(a.node)
		"takedown":
			var p: Person = a.node
			p.asleep = false
			p.staggered = 0.0
			if "held_by" in p:
				p.held_by = null
			p.knock_out(240.0, c)
			Sim.make_noise(p.global_position, "thud", c, 0.35)

func stop() -> void:
	if not _active.is_empty() and _active.id == "takedown" and is_instance_valid(_active.node):
		var p: Person = _active.node
		p.staggered = 0.25
		if p.has_method("on_released"):
			p.on_released(c)
		elif p.get("awareness"):
			p.awareness.force(Awareness.HOSTILE, c.global_position)
	_active = {}
	c.hold_progress = 0.0

## Everything in the pockets, and the coat of a sailor.
func search(p: Person) -> void:
	p.set_meta("searched", true)
	var got := PackedStringArray()
	if _has_things(p):
		for i in p.items:
			if p.items[i] is int and p.items[i] > 0:
				c.give(i, p.items[i])
				got.append(str(i).replace("_", " "))
		p.items.clear()
	if p.clothes == "navy" and c.clothes != "navy" and c.items.get("navy_coat", 0) == 0:
		p.clothes = "plain"
		c.give("navy_coat")
		got.append("navy coat")
	Game.hint.emit("Found: " + ", ".join(got) if got.size() else "Nothing useful.")
	Sim.make_noise(p.global_position, "sneak", c)

# --- carrying ----------------------------------------------------------------------------
func carry(p: Person) -> void:
	if c.carrying or p.hidden_in:
		return
	c.tools.choose("none")
	c.carrying = p
	p.carried_by = c
	p.climbing = false
	p.velocity = Vector3.ZERO
	c.model.play("pickup")

func carry_along() -> void:
	var p := c.carrying as Person
	if p == null:
		return
	if not is_instance_valid(p):
		c.carrying = null
		return
	if p.ship != c.ship or p.get_parent() != c.get_parent():
		p.go_aboard(c.ship)
	p.global_transform = c.global_transform
	if not p.dead and p.unconscious <= 0.0 and not p.bound and not p.asleep:
		put_down()                             # woke up on the captain's shoulder

## Lay the body down in front; at a rail or an edge it goes over.
func put_down() -> void:
	var p := c.carrying as Person
	if p == null:
		return
	c.carrying = null
	if not is_instance_valid(p):
		return
	p.carried_by = null
	var dir := c.facing()
	var from := c.global_position + Vector3.UP * 0.5
	var ahead := 0.75 if c.ray(from, from + dir * 1.0).is_empty() else 0.1
	p.global_position = c.global_position + dir * ahead
	p.velocity = Vector3.ZERO
	p.shove(dir, 0.3, c)
	Sim.make_noise(p.global_position, "thud", c, 0.35 if c.sneaking else 0.8)
