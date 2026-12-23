class_name LampWatch extends Node
## A lamp that goes out is somebody's job. After a while one man, never two, walks over and lights it again.
const PATIENCE := 9.0
const REACH := 13.0
var _dark := {}                       ## Lamp -> seconds out
var _gave_up := {}
var _man: Npc
var _lamp: Lamp
var _left := 0.0
var _tick := 0.0

func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	var s: Ship = get_parent().ship
	for l in s.get_children():
		if l is Lamp:
			if l.lit:
				_dark[l] = 0.0
			elif _dark.has(l):
				_dark[l] += 0.5
	if _man:
		_walk(s)
		return
	for l: Lamp in _dark:
		if _dark[l] > PATIENCE and not _gave_up.has(l):
			_send(s, l)
			return

func _spot(s: Ship, l: Lamp) -> Vector3:
	return s.nav.nearest_pos(l.position + Vector3.DOWN * 2.0)

func _free(n: Npc) -> bool:
	return n.can_act() and not n.alarm_known and n.awareness.level == 0 and not n.parley.active()

func _send(s: Ship, l: Lamp) -> void:
	var near := REACH
	for n: Npc in get_parent().folk.values():
		if n.ship == s and _free(n) and s.room_at(n.global_position + Vector3.UP * 0.1) == s.room_at(l.global_position) and n.position.distance_to(l.position) < near:
			near = n.position.distance_to(l.position)
			_man = n
	if _man:
		_lamp = l
		_left = 30.0
		_man.say("Lamp's out again. I'll see to it.")
		_man.order_to(_spot(s, l), "work")

func _walk(s: Ship) -> void:
	_left -= 0.5
	if not is_instance_valid(_lamp) or _left <= 0.0 or not _free(_man) or _lamp.lit:
		_done()
	elif _man.position.distance_to(_spot(s, _lamp)) < 1.0 and _left < 26.0:
		if _lamp.broken:
			_gave_up[_lamp] = true
			_man.say("Smashed. That'll come out of somebody's pay.")
		else:
			_lamp.interact(_man)
		_done()

func _done() -> void:
	if is_instance_valid(_man) and _free(_man):
		_man.dismiss()
	if _lamp:
		_dark[_lamp] = -20.0                 # let it be for a moment before anyone is sent again
	_man = null
	_lamp = null
