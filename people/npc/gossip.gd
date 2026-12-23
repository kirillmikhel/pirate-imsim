class_name Gossip extends RefCounted
## Idle talk between two people who stand near each other. Anyone in earshot can learn from it.

static var _talks := {}                    ## ship id -> running conversation
static var _next := {}                     ## ship id -> earliest time for the next one
static var _done := {}                     ## talk id -> time an outsider last heard it
static var _order := 0

static func reset() -> void:
	_talks.clear()
	_next.clear()
	_done.clear()
	_order = 0

static func _free(p: Npc) -> bool:
	return p.can_act() and p.awareness.level == 0 and p.fear < 0.6 and p.arrived() and p.mode in ["routine", "talk"] and p.unsettled < 60.0

static func engaged(p: Npc) -> bool:
	if p.home == null:
		return false
	var c: Dictionary = _talks.get(p.home.get_instance_id(), {})
	return not c.is_empty() and (c.a == p or c.b == p)

## Called while somebody stands idle.
static func consider(p: Npc) -> void:
	if p.home == null or p.faction != "navy" or (Engine.get_physics_frames() + p.get_index() * 7) % 60 != 0 or not _free(p):
		return
	var id := p.home.get_instance_id()
	if _talks.has(id) or Sea.time < _next.get(id, 12.0):
		return
	for q in Senses.people():
		if q is Npc and q != p and q.home == p.home and not q.is_officer() and not p.is_officer() and q.mode == "routine" and _free(q) \
				and q.position.distance_to(p.position) < 5.0 and absf(q.position.y - p.position.y) < 1.0:
			var talk := _pick()
			if talk.is_empty():
				_next[id] = Sea.time + 30.0
				return
			_talks[id] = {"a": p, "b": q, "talk": talk, "i": 0, "t": 1.0}
			return

## Useful talk that nobody outside has heard yet comes first.
static func _pick() -> Dictionary:
	for k in Barks.TALKS.size():
		var t: Dictionary = Barks.TALKS[(_order + k) % Barks.TALKS.size()]
		if Sea.time - _done.get(t.id, -999.0) > (420.0 if not t.teaches.is_empty() else 600.0):
			_order = (_order + k + 1) % Barks.TALKS.size()
			return t
	return {}

static func tick(p: Npc, delta: float) -> void:
	var id := p.home.get_instance_id()
	var c: Dictionary = _talks.get(id, {})
	if c.is_empty():
		return
	var other: Npc = c.b if c.a == p else c.a
	if not is_instance_valid(other) or not _free(other) or p.position.distance_to(other.position) > 7.0:
		_end(id)
		return
	if c.a == p and p.position.distance_to(other.position) > 2.2 and c.i == 0:
		if p.arrived():
			p.travel.path_to(other.position + (p.position - other.position).normalized() * 1.3)
	p.look_toward(other.global_position)
	p.walk(Npc.WALK)
	if c.a != p:
		return
	c.t -= delta
	if c.t > 0.0:
		return
	var lines: Array = c.talk.lines
	if c.i >= lines.size():
		_end(id)
		return
	var who: Npc = c.a if lines[c.i][0] == "A" else c.b
	who.say(lines[c.i][1])
	if c.talk.teaches.has(c.i):
		if teach(who, c.talk.teaches[c.i], c.talk.fact):
			_done[c.talk.id] = Sea.time + 9999.0
	elif c.talk.teaches.is_empty():
		_done[c.talk.id] = Sea.time
	c.i += 1
	c.t = 1.5 + String(lines[c.i - 1][1]).length() * 0.055

static func _end(id: int) -> void:
	_talks.erase(id)
	_next[id] = Sea.time + randf_range(22.0, 40.0)

## Whoever is near enough to make out the words now knows this. Returns true if an outsider heard.
static func teach(speaker: Npc, what: String, fact: String) -> bool:
	var ev := {"pos": speaker.eye(), "loud": Sim.LOUD.voice, "kind": "voice", "ship": speaker.ship}
	var heard := false
	for p in Senses.people():
		if p == speaker or not p.can_act() or not p.get("knows") is Dictionary or p.global_position.distance_to(speaker.global_position) > 12.0:
			continue
		if Sim.hearing(ev, p.eye(), p.ship) > 0.1:
			var fresh: bool = not p.knows.get(what, false)
			p.knows[what] = true
			if p.faction != speaker.faction:
				heard = true
				if fresh and fact != "" and p == Game.captain:
					Game.hint.emit(fact)
	return heard
