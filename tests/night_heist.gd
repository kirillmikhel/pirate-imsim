extends RefCounted
## The whole job in the real night, played with keys and mouse only. One run per way in:
##   ROUTE=cable|ladder|gunport|stern|disguise  tools/play.sh tests/night_heist.gd      (HOUR=23 by default)
## Only open water is shortened. Prints where a player would be stuck and who noticed what.
var p
var night: Night
var c: Captain
var s: Ship
var sloop: Ship
var route := ""
var t0 := 0.0
var worst := 0
var _flash_at := -9.0
var inside := 0                       ## frames with the lens in the hull or under water

const OUTSIDE := {"cable": Vector3(0.4, -1.3, -29.0), "ladder": Vector3(10.0, -1.3, -1.0), "gunport": Vector3(-10.0, -1.3, 2.6), "stern": Vector3(0.0, -1.3, 24.0)}
const ROOM := {"cable": "crew_quarters", "ladder": "main_deck", "gunport": "gun_room", "stern": "captains_cabin"}

func run(probe) -> void:
	p = probe
	night = p.get_tree().current_scene
	c = Game.captain
	s = night.ships.prison
	sloop = night.ships.sloop
	route = OS.get_environment("ROUTE") if OS.has_environment("ROUTE") else "gunport"
	var hour := OS.get_environment("HOUR")
	Sim.hour = float(hour) if hour != "" else (22.8 if route == "stern" else 21.0)     # the captain is in bed from 22:36
	c.beaten.connect(func(by): note("BEATEN by %s" % by.name))
	for n: Npc in night.prison_kit.folk.values():
		n.awareness.changed.connect(func(l: int, was: int):
			worst = maxi(worst, l)
			if l > was and (l > 1 or n.global_position.distance_to(c.global_position) < 9.0): note("%s -> %s (%.1f m, seen %.2f, light %.2f) %s" % [n.name, ["calm", "curious", "searching", "HOSTILE"][l],
				n.global_position.distance_to(c.global_position), c.exposure(), Sim.light_at(c.chest()), n.perception.reason]))
	p.get_tree().physics_frame.connect(_watch)
	Game.subtitle.connect(func(who: String, text: String, at: Node3D) -> void:
		if at and at.get("ship") == s and c.global_position.distance_to(at.global_position) < 14.0: print("           %s: %s" % [who, text]))
	await p.wait(30.0)                                 # everybody to where the hour wants them
	t0 = Sea.time
	note("route " + route)
	if route == "disguise":
		await _disguise()
		note("done: worst suspicion %d, lens in a wall %d frames" % [worst, inside])
		return
	if not await _leave_sloop() or not await _get_in():
		return
	if not await _reach_prisoner():
		return
	if not await _get_out():
		return
	await _home()
	note("done: worst suspicion %d, alarm known to %d, lens in a wall %d frames" % [worst, night.prison_kit.folk.values().filter(func(n): return n.alarm_known).size(), inside])

func _watch() -> void:
	if OS.has_environment("TRACE") and Engine.get_physics_frames() % 60 == 0 and Sea.time - t0 > 40.0:
		var m: Npc = night.prison_kit.folk.get(OS.get_environment("TRACE"), night.prisoner)
		note("%s at %s %s lvl %d, me %s" % [m.name, m.position.snapped(Vector3.ONE * 0.1), m.mode, m.awareness.level, s.to_local(c.global_position).snapped(Vector3.ONE * 0.1)])
	if c.ship and c.cam and c.ship.is_indoors(c.chest()) and c.cam.global_position.distance_to(c.global_position) < 1.0 and not c.cam.first_person():
		inside += 1

func note(t: String) -> void:
	print("   %6.1f  %-16s %s" % [Sea.time - t0, room(), t])

func room() -> String:
	if c.swimming: return "in the water"
	return c.ship.name + "/" + c.ship.room_at(c.global_position + Vector3.UP * 0.1) if c.ship else "ashore"

func stuck(what: String) -> bool:
	for h in ["cell_hatch", "cabin_hatch", "powder_hatch", "cable_hatch"]:
		if night.things.get(h): print("           %s open %s" % [h, night.things[h].open])
	for n in s.get_children():
		if n is Person and n != c and n.global_position.distance_to(c.global_position) < 3.5: print("           near: %s at %s %s" % [n.name, n.position.snapped(Vector3.ONE * 0.1), n.get("mode")])
	note("STUCK: %s   at %s, focus '%s'" % [what, (c.ship if c.ship else s).to_local(c.global_position).snapped(Vector3.ONE * 0.1), c.focus_text])
	await p.shot("stuck_" + route)
	p.failures += 1
	return false

# --- hands ------------------------------------------------------------------------
## Look at a thing until its prompt shows, then hold E as long as asked.
func use(n: Node3D, must := "", timeout := 4.0) -> bool:
	if c.beaten_down: return false
	var at := func() -> Vector3: return n.interact_at(c) if n.has_method("interact_at") else n.global_position + Vector3.UP * (1.0 if n is Person and not n.get("dead") and n.unconscious <= 0.0 else 0.1)
	for i in int(timeout / 0.25):
		if not is_instance_valid(n): return false
		await Drive.aim_at(p, at)
		await p.wait(0.15)
		if c.focus == n and (must == "" or must.to_lower() in c.focus_text.to_lower()):
			var text := c.focus_text
			p.hold("interact")
			await p.wait(0.1)
			await p.until(func() -> bool: return c.hold_progress <= 0.0, 60.0)
			p.release("interact")
			await p.wait(0.3)
			note("[%s]" % text)
			return true
	return false

func sneak(on: bool) -> void:
	if c.sneaking != on:
		await p.press("sneak")

func walk(ship: Ship, to: Vector3, close := 0.5, timeout := 40.0) -> bool:
	var end: float = Sea.time + timeout
	while Sea.time < end and not c.beaten_down:
		var path := ship.nav.path(ship.to_local(c.global_position), to)
		if path.is_empty(): return false
		var from := c.global_position
		var got := true
		for q in path:
			if ship == s and c.sneaking: await _chance(q)
			if not await Drive.walk_to(p, func() -> Vector3: return ship.to_global(q), 0.35, 5.0):
				got = false
				break
		var level := absf(ship.to_local(c.global_position).y - to.y) < 0.9
		if level and (got or Vector2(to.x, to.z).distance_to(Vector2(ship.to_local(c.global_position).x, ship.to_local(c.global_position).z)) < close): return true
		if c.focus and "Open" in c.focus_text:
			await use(c.focus, "Open")
		elif c.global_position.distance_to(from) < 0.3:
			await p.press("jump")
			var side := "left" if randf() < 0.5 else "right"      # somebody or something in the way: step round
			p.hold(side); await p.wait(0.5); p.release(side)
			if c.global_position.distance_to(from) < 0.2: note("hung up at %s, next %s, path %s" % [ship.to_local(from).snapped(Vector3.ONE * 0.1), path[0].snapped(Vector3.ONE * 0.1), path.size()])
	return false

## What a careful player does: nobody looking that way, or wait where it is dark.
func _chance(q: Vector3) -> void:
	var from: Vector3 = s.to_local(c.global_position)
	for i in 80:
		var seen := false
		for n: Npc in night.prison_kit.folk.values():
			if not n.can_act() or n.ship != s or n.awareness.level > 1: continue
			for at in [q, from.lerp(q, 0.5)]:
				var w := s.to_global(at + Vector3.UP * 0.7)
				var light := Sim.light_at(w) * 0.5
				var reach := Senses.NIGHT_REACH + Senses.LIGHT_REACH * light
				if Senses.cone(n, w) * (1.0 - n.eye().distance_to(w) / reach) > 0.12 and Senses.clear(n.eye(), w): seen = true
		if not seen or c.exposure() > 0.3: return
		await p.wait(0.25)

func climb(r: ClimbRoute, down := false) -> bool:
	if not await use(r): return await stuck("no prompt for " + r.prompt)
	if not c.climbing and c.focus == r and not await use(r): return await stuck("cannot take hold: " + r.prompt)
	var key := "back" if down else "forward"
	p.hold(key)
	var ok: bool = await p.until(func() -> bool: return not c.climbing, 25.0)
	p.release(key)
	await p.wait(0.4)
	return ok or await stuck("climbing does not end")

func swim(to: Callable, close := 1.2, timeout := 40.0) -> bool:
	return await Drive.walk_to(p, to, close, timeout)

# --- walking in by the front ---------------------------------------------------------
var _asked: Npc
var _asked_at := 0.0

## Think for a second, then press the number of the best honest-looking answer.
func _talk() -> void:
	if _asked == null or not _asked.parley.active():
		_asked = null
		for n: Npc in night.prison_kit.folk.values():
			if n.parley.active() and n.parley.target == c: _asked = n; _asked_at = Sea.time
		return
	if Sea.time - _asked_at < 1.2: return
	var ids: Array = _asked.parley.options.map(func(o): return o.id)
	for want in ["signal_tonight", "bluff", "silent"]:
		if ids.has(want):
			note("%s asks; I answer %s" % [_asked.name, want])
			var who := _asked
			_asked = null
			for down in [true, false]:                    # a real key: while asked, the numbers are answers and not tools
				var k := InputEventKey.new()
				k.keycode = KEY_1 + ids.find(want)
				k.physical_keycode = k.keycode
				k.pressed = down
				Input.parse_input_event(k)
				await p.wait(0.1)
			if who.parley.active() and who.parley.target == c: note("the key did nothing")
			return

func _disguise() -> bool:
	var t: Dictionary = night.things
	var ho: Handover = t.handover
	var v: Prisoner = night.prisoner
	var boat: Rowboat = night.ships.rowboat
	if not await walk(sloop, Vector3(-1.0, -1.1, 6.4)): return await stuck("to the sea chest")
	if not await use(t.sloop_chest): return await stuck("no prompt for the chest")
	p.hold("coat"); await p.wait(3.6); p.release("coat")
	note("wearing %s, carrying %s" % [c.clothes, c.items.keys()])
	if not await _leave_sloop(): return false
	var talk := func() -> void:
		if not is_instance_valid(p): return
		_talk()
	var timer := Timer.new(); timer.wait_time = 0.3; timer.timeout.connect(talk); night.add_child(timer); timer.start()
	if not await climb(t.way_ladder): return false
	await sneak(false)
	note("on deck in a navy coat, in plain sight")
	await p.shot("disguise_deck")
	if not await walk(s, Vector3(0.0, 0.95, 5.0)): return await stuck("down to the cabin door")
	if not t.cabin_door.open and not await use(t.cabin_door, "Open"): return await stuck("cabin door")
	if not await walk(s, Vector3(-0.6, 0.95, 9.7)): return await stuck("to the desk")
	if not await use(t.signal_book, "Read"): return await stuck("no prompt for the book")
	if not c.knows.has("signal_tonight"): return await stuck("did not learn the word")
	var o: Npc = ho.officer
	for i in 6:
		if not await walk(s, s.to_local(o.global_position) + Vector3(0, 0, -1.2), 1.4): return await stuck("to the officer")
		await p.until(func() -> bool: return not o.parley.active(), 12.0)
		await use(ho, "Present", 2.0)
		if ho.done or ho._spoiled: break
	await p.shot("disguise_officer")
	if not ho.done: return await stuck("he does not take the order (%s)" % ho.doubt(c))
	note("the officer agrees")
	if not await p.until(func() -> bool: return t.cage_door.open, 90.0): return await stuck("nobody opens the cage")
	note("the cage is opened for me")
	if not t.cell_hatch.open:
		await walk(s, Vector3(-1.4, 0.95, 0.2))
		if not t.cell_hatch.open and not await use(t.cell_hatch, "Open"): return await stuck("cell hatch")
	for i in 4:                                        # a hatch may have fallen shut behind somebody
		if s.to_local(c.global_position).y > 0.0 and not t.cell_hatch.open:
			await walk(s, Vector3(-1.4, 0.95, 0.2))
			if not t.cell_hatch.open: await use(t.cell_hatch, "Open")
		if await walk(s, Vector3(0.3, -1.8, 0.4), 0.9, 14.0): break
	if s.to_local(c.global_position).y > 0.0: return await stuck("down to the cage")
	await walk(s, Vector3(1.9, -1.8, 0.4), 0.5, 10.0)
	if not v.following and v.interact_prompt(c) == "Hush him": await use(v, "Hush")
	if not v.following and not await use(v, "Follow"): return await stuck("he will not follow")
	if not await walk(s, Vector3(3.4, 3.7, -1.0)): return await stuck("up to the ladder")
	if not await p.until(func() -> bool: return v.global_position.distance_to(c.global_position) < 3.5, 40.0): return await stuck("he does not come up (%s, %s)" % [s.to_local(v.global_position), v.mode])
	note("both at the ladder, alarm known to %d" % night.prison_kit.folk.values().filter(func(n): return n.alarm_known).size())
	timer.stop()
	p.check(night.prison_kit.folk.values().all(func(n): return n.can_act() or n.asleep), "disguise: nobody was touched")
	return await _row_home()

## Down the ladder into the boat, he after me, and over to the sloop with both hands on the oars.
func _row_home() -> bool:
	var v: Prisoner = night.prisoner
	var boat: Rowboat = night.ships.rowboat
	if not await climb(night.things.way_ladder, true): return false
	if c.ship != boat:
		for n in boat.get_children():
			if n.has_method("interact_prompt") and n.interact_prompt(c) == "Climb into the boat": await use(n)
		p.hold("forward")
		await p.until(func() -> bool: return c.ship == boat and not c.climbing, 6.0)
		p.release("forward")
	if c.ship != boat: return await stuck("not in the boat")
	if not await p.until(func() -> bool: return v.ship == boat and not v.climbing, 45.0): return await stuck("he does not get into the boat (%s %s)" % [s.to_local(v.global_position), v.mode])
	note("both in the boat")
	for n in boat.get_children():
		if n.has_method("interact_prompt") and n.interact_prompt(c) == "Cast off": await use(n, "Cast off")
	if not await use(boat.get_node("Station_helm")): return await stuck("cannot take the oars")
	p.hold("back"); await p.wait(6.0); p.release("back")
	note("rowing off, %.1f m from her side" % s.to_local(boat.global_position).x)
	boat.global_position = sloop.to_global(Vector3(14.0, 0, 3.0)); boat.set_heading(sloop.global_basis * Vector3(-1, 0, 0))      # open water, shortened
	boat.reset_physics_interpolation()
	p.hold("forward")
	await p.until(func() -> bool: return sloop.to_local(boat.global_position).x < 5.0, 30.0)
	p.release("forward"); await p.wait(3.0)
	await p.press("interact")
	for i in 14:
		await Drive.turn_to(p, sloop.global_position - c.global_position)
		p.hold("forward"); await p.press("jump"); await p.wait(0.5); p.release("forward")
		if c.ship == sloop: break
	p.check(c.ship == sloop, "from the boat onto the sloop (%s)" % sloop.to_local(c.global_position))
	var ok: bool = await p.until(func() -> bool: return v.ship == sloop and not v.climbing, 40.0)
	p.check(ok, "%s: rowed home, both on the sloop after %.0f s" % [route, Sea.time - t0])
	return ok

# --- the job --------------------------------------------------------------------------
func _leave_sloop() -> bool:
	if route in ["ladder", "disguise"]:                          # by boat
		var boat: Rowboat = night.ships.rowboat
		var rope: Node3D
		for n in boat.get_children():
			if n.has_method("interact_prompt") and "rope" in str(n.get_script().resource_path) + n.name.to_lower() or n.has_method("interact_prompt") and n.interact_prompt(c) == "Haul the boat alongside": rope = n
		if not await walk(sloop, Vector3(0.9, 1.35, 7.4)): return await stuck("cannot walk to the stern")
		if rope and not await use(rope, "Haul"): return await stuck("cannot haul the boat in")
		await p.wait(8.0)
		note("boat lies at %s" % sloop.to_local(boat.global_position).snapped(Vector3.ONE * 0.1))
		var side := signf(sloop.to_local(boat.global_position).x)
		if not await walk(sloop, Vector3(1.9 * side, 1.35, clampf(sloop.to_local(boat.global_position).z, -5.0, 5.0))): return await stuck("cannot walk to the rail")
		p.hold("forward")
		for i in 12:
			await Drive.turn_to(p, boat.global_position - c.global_position)
			await p.press("jump")
			await p.wait(0.4)
			if c.ship == boat or c.swimming: break
		p.release("forward")
		await p.wait(0.6)
		if c.ship != boat:
			note("missed the boat")
			if not await swim(func() -> Vector3: return boat.global_position, 1.6): return await stuck("cannot reach the boat")
			for n in boat.get_children():
				if n.has_method("interact_prompt") and n.interact_prompt(c) == "Climb into the boat": await use(n)
			p.hold("forward")
			await p.until(func() -> bool: return c.ship == boat and not c.climbing, 6.0)
			p.release("forward")
		if c.ship != boat: return await stuck("cannot get into the boat")
		note("in the boat")
		await p.shot("heist_boat")
		for n in boat.get_children():
			if n.has_method("interact_prompt") and n.interact_prompt(c) in ["Cast off"]: await use(n, "Cast off")
		var oars: ShipStation = boat.get_node("Station_helm")
		if not await use(oars): return await stuck("cannot take the oars")
		p.hold("forward"); await p.wait(5.0)
		note("rowing at %.1f m/s, tow %s" % [boat.speed, boat.towed_by])
		boat.global_position = s.to_global(Vector3(24.0, 0, -1.0)); boat.set_heading(s.global_basis * Vector3(-1, 0, 0))
		boat.reset_physics_interpolation()
		await p.until(func() -> bool: return s.to_local(boat.global_position).x < 9.5, 30.0)
		p.release("forward")
		await p.shot("heist_row")
		await p.wait(4.0)
		note("boat at %s" % s.to_local(boat.global_position).snapped(Vector3.ONE * 0.1))
		await p.press("interact")
		await Drive.walk_to(p, func() -> Vector3: return boat.to_global(Vector3(0, 0, -1.0)), 0.3, 3.0)
		for n in boat.get_children():
			if n.has_method("interact_prompt") and n.interact_prompt(c) == "Tie up here": await use(n, "Tie up")
		await p.wait(6.0)
		note("moored at %s" % s.to_local(boat.global_position).snapped(Vector3.ONE * 0.1))
		return true
	if not await walk(sloop, Vector3(-2.0, 1.35, 0.4)): return await stuck("cannot walk to the rail")
	p.hold("forward")
	for i in 8:
		await Drive.turn_to(p, sloop.global_basis * Vector3(-1, 0, 0))
		await p.press("jump"); await p.wait(0.5)
		if c.swimming: break
	p.release("forward")
	if not c.swimming: return await stuck("cannot leave the sloop")
	note("swimming")
	await p.wait(2.0)
	c.place(s.to_global(OUTSIDE[route]))              # open water, shortened
	await p.wait(0.5)
	return true

func _get_in() -> bool:
	var r: ClimbRoute = night.things["way_" + route]
	if c.ship is Rowboat:                          # to the end of the boat nearest the ladder
		var b: Ship = c.ship
		await sneak(true)                                    # so as not to step over the side
		await Drive.walk_to(p, func() -> Vector3: return b.to_global(Vector3(0, 0, clampf(b.to_local(s.to_global(r.points[0])).z, -1.1, 1.1))), 0.35, 3.0)
	if c.swimming:
		var foot := r.points[0]
		await swim(func() -> Vector3: return s.to_global(foot), 1.3, 40.0)
	await p.shot("heist_way_" + route)
	if route == "ladder":                              # the starboard hand walks forward now and then: go up behind his back
		var hand: Npc = night.prison_kit.folk["Sailor Moss" if Sim.night_hours() < 6.0 else "Sailor Bly"]
		var tull2: Npc = night.prison_kit.folk["Marine Tull"]
		await p.until(func() -> bool: return hand.position.z < -1.5 and hand.position.z > -6.5 and hand.wish.length() > 0.8 and hand.facing().dot(s.global_basis.z) < -0.7 and tull2.position.z < 3.0, 150.0)   # just gone forward
		await sneak(true)
	if not await climb(r): return false
	if s.room_at(c.global_position + Vector3.UP * 0.1) != ROOM[route]: return await stuck("came out in the wrong place")
	note("aboard, wet %.0f s, exposure %.2f" % [c.wet, c.exposure()])
	await sneak(true)
	return true

func _reach_prisoner() -> bool:
	var t: Dictionary = night.things
	match route:
		"stern":
			if not await walk(s, Vector3(-2.6, 0.95, 10.6)): return await stuck("to the desk")
			await p.shot("heist_desk")
			if not await use(t.keys): return await stuck("no prompt for the keys")
			if not await use(t.signal_book): note("signal book not taken")
			if not t.powder_hatch.open:
				if not await walk(s, Vector3(-1.5, 0.95, 12.6)): return await stuck("to the powder hatch")
				if not await use(t.powder_hatch, 'Open'): return await stuck("powder hatch")
			if not await walk(s, Vector3(1.6, -1.8, 6.9)): return await stuck("down to the powder store")
			if not await use(t.powder_door): return await stuck("powder door")
		"cable":
			if not t.cable_hatch.open:
				if not await walk(s, Vector3(0.9, 0.95, -9.0)): return await stuck("to the cable hatch")
				if not t.cable_hatch.open and not await use(t.cable_hatch, 'Open'): return await stuck("cable hatch")
			if not await walk(s, Vector3(1.6, -1.8, -6.9)): return await stuck("down to the cable store")
			await p.shot("heist_cable_store")
			if not await use(t.cable_cell_door): return await stuck("cable store door")
		_:
			var tull: Npc = night.prison_kit.folk["Marine Tull"]
			if route == "ladder" and not await walk(s, Vector3(-1.0, 0.95, -1.6)): return await stuck("down the main hatch")
			var cook: Npc = night.prison_kit.folk["Cook Barrow"]
			var waited := Sea.time                      # among the crates until the marine is forward and the cook minds his pot
			await p.until(func() -> bool: return tull.position.z < -5.0 and (cook.position.z < -5.0 or cook.asleep or cook.facing().dot((c.global_position - cook.global_position).normalized()) < 0.2), 90.0)
			note("waited %.0f s for the gap (Tull at %s)" % [Sea.time - waited, tull.position.snapped(Vector3.ONE * 0.1)])
			if not t.cell_hatch.open:
				if not await walk(s, Vector3(-1.4, 0.95, 0.2)): return await stuck("to the cell hatch")
				if not t.cell_hatch.open and not await use(t.cell_hatch, 'Open'): return await stuck("cell hatch")
	note("next to the cell")
	var behind_me: Door = {"stern": t.powder_door, "cable": t.cable_cell_door}.get(route)
	if behind_me:                                      # an open door is a thing guards notice
		await walk(s, Vector3(1.6, -1.8, 5.2 if route == "stern" else -5.0), 0.5, 6.0)
		if behind_me.open: await use(behind_me, "Close")
	await p.shot("heist_cell")
	var guard: Npc = night.prison_kit.folk["Marine Colley"]
	if not await _take(guard): return await stuck("the guard could not be taken (%s)" % guard.mode)
	note("guard down")
	if c.items.get("iron_keys", 0) == 0:
		if not await use(guard, "Search"): return await stuck("cannot search the guard")
	if not await walk(s, Vector3(0.3, -1.8, 0.4)): return await stuck("to the cage")
	if not await use(t.cage_door): return await stuck("cage door")
	if not t.cage_door.open and not await use(t.cage_door, "Open"): return await stuck("cage door stays shut")
	var v: Prisoner = night.prisoner
	if not await walk(s, Vector3(1.9, -1.8, 0.4)): note("cannot step into the cage")
	if v.interact_prompt(c) == "Hush him" and not await use(v, "Hush"): return await stuck("cannot hush him")
	await p.shot("heist_prisoner")
	if not v.following and not await use(v, "Follow"): return await stuck("he will not follow")
	return true

func _take(guard: Npc) -> bool:
	for i in 220:                                      # stay in the dark until his back is turned, then close in
		if guard.unconscious > 0.0 or guard.dead or c.beaten_down: break
		if c.global_position.distance_to(guard.global_position) < 1.7:
			await Drive.aim_at(p, func() -> Vector3: return guard.global_position + Vector3.UP * 1.1)
			await p.wait(0.1)
		if c.focus == guard and c.focus_text == "Take down":
			await p.shot("heist_takedown")
			await use(guard, "Take down", 1.0)
			if c.tools.lantern and c.tools.lantern.lit: await p.press("lantern")
			continue
		if guard.awareness.level > 0 and guard.can_act() and c.global_position.distance_to(guard.global_position) < 2.4 \
				and guard.facing().dot((c.global_position - guard.global_position).normalized()) > 0.5 and Sea.time > _flash_at:
			_flash_at = Sea.time + 6.5                     # found out: the lantern in his face
			await Drive.aim_at(p, func() -> Vector3: return guard.global_position + Vector3.UP * 1.1)
			if c.tools.lantern and c.tools.lantern.lit: await p.press("lantern")
			await p.press("lantern")
			var beam := c.cam.aim_dir()
			var gap := guard.eye() - c.chest()
			note("flashed him: blind %.1f s (lit %s, %.1f m, beam %.2f, his face %.2f)" % [guard.dazzled, c.tools.lantern.lit if c.tools.lantern else null, gap.length(), beam.dot(gap.normalized()), guard.facing().dot(-gap.normalized())])
			await Drive.walk_to(p, func() -> Vector3: return guard.global_position, 1.1, 1.0)
			await use(guard, "Take down", 0.8)
			if c.tools.lantern and c.tools.lantern.lit: await p.press("lantern")
			continue
		var to := c.global_position - guard.global_position
		if guard.facing().dot(to.normalized()) > 0.1 and to.length() > 2.0:
			await p.wait(0.5)
			if i % 24 == 23 and to.length() < 11.0:        # he will not turn round by himself: lure him
				await p.press("whistle"); note("whistled")
			continue
		await walk(s, s.to_local(guard.global_position + guard.global_basis.z * 0.8), 0.6, 1.2)
	return guard.unconscious > 0.0 or guard.dead

func _get_out() -> bool:
	var v: Prisoner = night.prisoner
	var r: ClimbRoute = night.things["way_" + ("gunport" if route == "ladder" else route)]
	var way_in := r.points[-1]
	if route == "stern" and not await walk(s, Vector3(1.6, -1.8, 8.0)): return await stuck("back through the powder store")
	if route == "cable":                               # listen at the foot of the stairs until the marine has gone aft
		var tull: Npc = night.prison_kit.folk["Marine Tull"]
		await p.until(func() -> bool: return tull.position.z > -4.0 and tull.position.z < 1.0 and tull.facing().dot(s.global_basis.z) > 0.0, 60.0)
	if not await walk(s, way_in): return await stuck("back to the way out")
	await p.until(func() -> bool: return v.global_position.distance_to(c.global_position) < 3.0, 15.0)
	note("prisoner is in %s, %.1f m behind" % [s.room_at(v.global_position + Vector3.UP * 0.1), v.global_position.distance_to(c.global_position)])
	if route in ["ladder", "gunport"]:                  # boots overhead: out when they have gone forward
		var over: Npc = night.prison_kit.folk["Sailor Rudd"]
		await p.until(func() -> bool: return over.position.z < -3.0 and over.wish.dot(s.global_basis.z) < 0.1, 60.0)
		note("Rudd has gone forward (%s)" % over.position.snapped(Vector3.ONE * 0.1))
	if not await climb(r, true): return false
	note("out")
	var ok: bool = await p.until(func() -> bool: return v.swimming, 45.0)
	if not ok: note("prisoner at %s mode %s" % [s.to_local(v.global_position).snapped(Vector3.ONE * 0.1), v.mode]); return await stuck("he does not come out")
	note("he is in the water after me")
	await swim(func() -> Vector3: return s.to_global(Vector3(signf(r.points[0].x) * 16.0, 0, r.points[0].z * 1.4)), 2.0, 14.0)
	await p.until(func() -> bool: return v.global_position.distance_to(c.global_position) < 4.0, 20.0)
	note("he is %.1f m away" % v.global_position.distance_to(c.global_position))
	await p.shot("heist_away")
	return true

func _home() -> void:
	var v: Prisoner = night.prisoner
	var boat: Ship = night.ships.rowboat
	if boat.towed_by:                                         # into the boat from the water, and out again
		c.place(boat.to_global(Vector3(2.4, -1.0, 0.3)))
		await p.wait(0.6)
		for n in boat.get_children():
			if n.has_method("interact_prompt") and n.interact_prompt(c) == "Climb into the boat": await use(n)
		p.hold("forward")
		await p.until(func() -> bool: return c.ship == boat and not c.climbing, 6.0)
		p.release("forward")
		await p.wait(1.0)
		p.check(c.ship == boat, "a swimmer can haul himself into the boat (focus '%s')" % c.focus_text)
		if c.ship: c.go_aboard(null)
	c.place(sloop.to_global(Vector3(-9.0, -1.3, 3.0)))        # open water, shortened
	v.go_aboard(null)
	v.global_position = sloop.to_global(Vector3(-11.0, -1.3, 3.0))
	v.reset_physics_interpolation()
	await p.wait(0.5)
	var best: ClimbRoute
	for r: ClimbRoute in p.get_tree().get_nodes_in_group("climb_route"):
		if r.deck == sloop and (best == null or r.points[0].x < best.points[0].x): best = r
	if best == null: await stuck("no way up the sloop"); return
	await swim(func() -> Vector3: return sloop.to_global(best.points[0]), 1.3)
	if not await climb(best): return
	var ok: bool = await p.until(func() -> bool: return v.ship == sloop and not v.climbing, 40.0)
	p.check(ok, "%s: both back on the sloop after %.0f s" % [route, Sea.time - t0])
