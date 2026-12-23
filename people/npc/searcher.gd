class_name Searcher extends RefCounted
## Looking for somebody: the last known place first, then the corners a person would choose, room by room.
## Also tending to someone found lying down.

static var _corners := {}                  ## layout id -> [{room, pos}]

var n: Npc
var _places: Array[Vector3] = []
var _pause := 0.0
var _time := 0.0
var _asked := false
var asked_along := false                   ## came because somebody asked: does not ask others in turn
var _begun := false
var _help := 0.0

func _init(owner: Npc) -> void:
	n = owner

func begin() -> void:
	_begun = false

func _start() -> void:
	_begun = true
	_time = 0.0
	_pause = 0.0
	_asked = asked_along
	asked_along = false
	_places = [n.clue]
	_places.append_array(hiding_places(n.home, n.clue, n.get_index()))

## Corners near a place: same room first, then through the doors.
static func hiding_places(s: Ship, near: Vector3, salt := 0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if s == null:
		return out
	if not _corners.has(s.layout_id):
		_corners[s.layout_id] = _find_corners(s)
	var room := s.room_local(near)
	var next := []
	for p in s.layout.portals:
		if p[0] == room: next.append(p[1])
		elif p[1] == room: next.append(p[0])
	var ranked := []
	for c in _corners[s.layout_id]:
		var tier := 0.0 if c.room == room else (12.0 if c.room in next else 60.0)
		ranked.append([tier + near.distance_to(c.pos) + fmod(hash(c.pos) * 0.001 + salt * 3.7, 7.0), c.pos])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r in ranked.slice(0, 6):
		out.append(r[1])
	return out

static func _find_corners(s: Ship) -> Array:
	var out := []
	for room: String in s.layout.rooms:
		var b: AABB = s.layout.rooms[room].aabb
		for fx in [0.12, 0.88]:
			for fz in [0.1, 0.5, 0.9]:
				var p := s.nav.nearest_pos(Vector3(lerpf(b.position.x, b.end.x, fx), b.position.y, lerpf(b.position.z, b.end.z, fz)))
				if s.room_local(p) == room and not out.any(func(o: Dictionary) -> bool: return o.pos.distance_to(p) < 1.5):
					out.append({"room": room, "pos": p})
	return out

func tick(delta: float) -> void:
	if not _begun or n.mode_time < delta * 1.5 and _time > 1.0:
		_start()
	_time += delta
	if n.awareness.since_clue < 0.15 and _time > 1.0 and not _places.is_empty() and _places[0].distance_to(n.clue) > 2.0:
		_places.push_front(n.clue)             # something new: go there instead
		n._path.clear()
	if not _asked and _time > 1.5:
		_asked = true
		_call_a_friend()
	var limit := 70.0 if n.alarm_known else 32.0
	if _time > limit and n.awareness.since_clue > 12.0:
		_give_up()
		return
	if _places.is_empty():
		_places = hiding_places(n.home, n.position, randi() % 100)
		if _places.is_empty():
			_give_up()
			return
	var goal := n.home.to_global(_places[0]) if n.home else _places[0]
	if _pause > 0.0:
		_pause -= delta
		n.face((n.facing()).rotated(Vector3.UP, 0.9), 0.04)       # look about
		if _pause <= 0.0:
			_places.remove_at(0)
			if n.quiet_for(9.0) and randf() < 0.6:
				n.speak("search_on")
		return
	if n.mood.refuses(goal):
		_places.remove_at(0)
		return
	if n.home and n.position.distance_to(n.home.nav.nearest_pos(_places[0])) < 1.0:
		_pause = randf_range(1.6, 2.8)
		n._path.clear()
	elif n.arrived() and Sea.time > n._repath:
		n._repath = Sea.time + 0.9
		if n.ship != n.home or not n.travel.path_to(_places[0]):
			_places.remove_at(0)
	n.walk(Npc.BRISK if n.alarm_known else 1.7)

func _give_up() -> void:
	_begun = false
	n.speak("search_end")
	n.calm_down()

## One friend within earshot is asked along. Officers send two.
func _call_a_friend() -> void:
	var left := 2 if n.is_officer() else 1
	for p in Senses.people():
		if left > 0 and p is Npc and p != n and p.home == n.home and p.faction == n.faction and p.can_act() and p.awareness.level < 2 \
				and p.role != "cook" and p.global_position.distance_to(n.global_position) < 14.0 and p.quiet_for(1.0) and _in_earshot(p):
			left -= 1
			if left == 0 or p.global_position.distance_to(n.global_position) < 8.0:
				n.speak("search_friend", "voice")
				p.clue = n.clue
				p.searcher.asked_along = true
				p.awareness.force(Awareness.SEARCHING, n.clue_world())
				return

## A spoken word carries across a room and through an open door, not through a deck.
func _in_earshot(p: Npc) -> bool:
	return n.within_words(p) or p.ship == n.ship and p.global_position.distance_to(n.global_position) + n.ship.sound_loss(n.global_position, p.global_position) < 7.0

# --- somebody lying down ---------------------------------------------------------------------
func tend_tick(delta: float) -> void:
	var p: Person = n.perception.patient
	if not is_instance_valid(p) or p.dead or p.carried_by or (p.unconscious <= 0.0 and not p.bound and not p.asleep) or p.ship != n.ship:
		n.perception.patient = null
		_help = 0.0
		return
	if n.global_position.distance_to(p.global_position) > 1.7:
		if n.arrived() and Sea.time > n._repath:
			n._repath = Sea.time + 0.7
			n.travel.path_to(p.position)
		n.walk(Npc.BRISK)
		return
	n._path.clear()
	n.look_toward(p.global_position)
	if _help == 0.0:
		n.speak("officer.asleep_post" if p.asleep else "wake_him")
	_help += delta
	if _help > 3.0:
		_help = 0.0
		n.perception.patient = null
		n.perception._noted.erase([p.get_instance_id(), "body"])
		p.bound = false
		if p.asleep:
			if p is Npc:
				p.drunk = minf(p.drunk, 0.6)
				p.wake("told")
		elif p is Npc:
			p.come_round()
			n.wanted.merge(p.wanted, true)
