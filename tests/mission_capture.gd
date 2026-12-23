extends RefCounted
## Being caught is a new situation: the cage, your tools in the cabin, and several real ways out. Also the beach.
func run(p) -> void:
	var h := MissionHelp.new(p)
	await p.wait(0.5)
	var t: Dictionary = h.n.things
	var c := h.c
	Kit.give(c, "hook"); Kit.give(c, "cutlass")
	await h.at(h.prison, h.prison.layout.marks.guard_main_s)
	c.damage(999.0, null)
	p.check(await p.until(func(): return h.n.capture.times == 1 and not h.n.capture.busy, 12.0), "beaten on deck: the night goes on")
	p.check(not c.dead and c.health > 20.0 and h.n.prison_kit.cage.holds(c), "awake in the cage (%s)" % h.pose())
	p.check(not Kit.has(c, "hook") and t.tool_locker.contents.has("hook"), "tools are in the locker in the captain's cabin")
	p.check(t.cage_door.locked and not t.cage_door.open, "the cage is locked")
	p.check(Game.goal.contains("cage"), "goal: " + Game.goal)
	await p.wait(1.0)
	# way out 1: call the guard
	await h.at(h.prison, Vector3(1.9, -1.8, -1.0))
	p.check(await h.use(t.cage_call, "call"), "you can call the guard")
	p.check(await p.until(func(): return t.cage_door.open, 22.0), "he comes and opens the gate")
	h.quiet()
	t.cage_door.repair()
	# way out 2: keys through the bars, when he sits by the cage in the small hours
	var guard: Person = h.n.prison_kit.folk["Marine Colley"]
	guard.unconscious = 0.0
	guard.asleep = true
	guard.place(h.prison.to_global(Vector3(0.45, -1.75, 1.6)))
	await h.at(h.prison, Vector3(1.6, -1.8, 1.6))
	p.check(await h.use(t.guard_keys, "keys") and Kit.has(c, "iron_keys"), "his keys can be reached through the bars")
	await h.at(h.prison, Vector3(1.6, -1.8, 0.2))
	p.check(await h.use(t.cage_door, "unlock") and t.cage_door.open, "and they fit")
	t.cage_door.repair()
	Kit.bag(c)["iron_keys"] = 0
	# way out 3: force the hinges
	await h.at(h.prison, Vector3(1.6, -1.8, 0.2))
	p.check(await h.use(t.cage_door, "force") and t.cage_door.open, "the lock can be forced from inside")
	t.cage_door.repair()
	# way out 4: through the hull
	await h.at(h.prison, Vector3(3.6, -1.8, 1.6))
	p.check(await h.use(t.cage_planks, "break"), "the planks behind give way")
	p.check(h.prison.holes.size() >= 1, "and the sea comes in")
	p.check(await h.climb(t.cage_planks.route, true), "out through the hull")
	await p.wait(1.0)
	p.check(c.ship == null and c.swimming, "swimming beside her (%s)" % h.prison.to_local(c.global_position).snapped(Vector3.ONE * 0.1))
	# the beach: no navy near
	c.place(Vector3(-300, -1.0, 100))
	for f in Kit.people(h.n.ships.frigate):
		f.unconscious = 9999.0
	await p.wait(0.2)
	var before: int = h.n.capture.times
	c.damage(999.0, null)
	p.check(await p.until(func(): return h.n.capture.times == before + 1 and not h.n.capture.busy, 12.0), "beaten at sea: washed ashore")
	await p.wait(1.0)
	p.check(not c.dead and h.n.ships.has("fishing_boat_%d" % (before + 1)), "alive, and there is a boat (%s)" % c.global_position.snapped(Vector3.ONE))
