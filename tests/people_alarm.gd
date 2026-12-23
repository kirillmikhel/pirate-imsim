extends RefCounted
## News travels by body: a found body, the bell, and the same alarm with the rope cut.
var p
var night
var s: Ship
var t0 := 0.0

func run(probe) -> void:
	p = probe
	night = p.get_tree().current_scene
	s = night.ships.prison
	night.story.set_physics_process(false)
	Game.subtitle.connect(func(who: String, text: String, at: Node3D) -> void:
		if at and at.get("ship") == s: print("   %5.1f  %s (%s): %s" % [Sea.time - t0, who, at.name, text]))
	await p.wait(2.0)
	for cut in [false, true]:
		print("--- rope cut: ", cut)
		await _reset()
		night.things.bell.has_rope = not cut
		var rung := [0]
		var signalled := [""]
		night.things.bell.rung.connect(func(_b: Node) -> void: rung[0] += 1)
		night.things.signal_lamps.sent.connect(func(w: String, _by: Person, _r: bool) -> void: signalled[0] = w)
		var victim: Npc = night.prison_kit.folk["Sailor Rudd"]
		var finder: Npc = night.prison_kit.folk["Sailor Moss"]
		t0 = Sea.time
		victim.position = Vector3(3.4, 3.72, -2.0)
		finder.position = Vector3(3.4, 3.72, 4.0)
		finder.face(s.global_basis * Vector3(0, 0, -1), 1.0)
		victim.damage(200.0, null)
		var found: bool = await p.until(func() -> bool: return finder.alarm_known, 40.0)
		p.check(found, "the body is found (%.1f s)" % (Sea.time - t0))
		var officer: Npc = night.prison_kit.folk["Lieutenant Harrow"]
		var below: Npc = night.prison_kit.folk["Marine Tull"]
		await p.until(func() -> bool: return officer.alarm_known, 60.0)
		var t_off := Sea.time - t0
		await p.until(func() -> bool: return below.alarm_known, 60.0)
		var t_below := Sea.time - t0
		await p.until(func() -> bool: return signalled[0] == "alarm", 40.0)
		var t_lamps := Sea.time - t0                 # the lamps may be worked before the last stroke
		await p.until(func() -> bool: return _who_know() >= 10 and (cut or rung[0] >= 3), 1.0 if cut else 12.0)
		var awake := _who_know()
		print("   officer knows after %.1f s, gun room after %.1f s, lamps %s after %.1f s, bell strokes %d, people who know: %d of 12" % [t_off, t_below, signalled[0], t_lamps, rung[0], awake])
		for q: Npc in night.prison_kit.folk.values():
			if not q.alarm_known: print("   does not know: ", q.name, " asleep ", q.asleep, " mode ", q.mode)
		if cut:
			p.check(rung[0] == 0, "a bell with no rope stays silent")
			p.check(officer.alarm_known, "the officer was told anyway")
		else:
			p.check(rung[0] >= 3, "the bell was rung")
			p.check(awake >= 10, "the bell wakes the ship")
		p.check(signalled[0] == "alarm", "somebody worked the signal lamps")

func _who_know() -> int:
	return night.prison_kit.folk.values().filter(func(q: Npc) -> bool: return q.alarm_known).size()

func _reset() -> void:
	for q: Npc in night.prison_kit.folk.values():
		q.free()
	Barks.reset()
	Senses._odd_at = -9.0
	night.prison_kit.folk.clear()
	night.prison_kit.man()
	await p.wait(1.0)
