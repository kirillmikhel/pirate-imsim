extends RefCounted
## Three ways into the cell and three ways to open the cage, by the real doors.
func run(p) -> void:
	var h := MissionHelp.new(p)
	h.quiet()
	await p.wait(0.5)
	var t: Dictionary = h.n.things
	var c := h.c
	# 1: from the cable store, by force
	await h.at(h.prison, Vector3(1.6, -1.8, -7.0))
	p.check(t.cable_cell_door.locked and await h.use(t.cable_cell_door, "force"), "cable store: the locked door can be forced")
	await h.at(h.prison, Vector3(1.6, -1.8, -6.9))
	await h.walk(Vector3(1.6, -1.8, -4.6))
	p.check(h.room() == "cell", "cable store -> cell (%s)" % h.pose())
	# 2: down from the gun room
	await h.at(h.prison, Vector3(-2.6, 0.95, -2.0))
	p.check(await h.use(t.cell_hatch, "open"), "the cell hatch opens")
	await h.walk(Vector3(-2.6, -1.8, 1.8))
	p.check(h.room() == "cell", "gun room -> cell (%s)" % h.pose())
	# 3: keys, private hatch, powder store
	await h.at(h.prison, Vector3(-1.2, 0.95, 9.6))
	p.check(await h.use(t.keys, "keys") and Kit.has(c, "iron_keys"), "keys from the desk")
	p.check(await h.use(t.signal_book, "read") and Kit.knows(c, "signal_tonight"), "reading the signal book teaches the signal")
	p.check(not t.signal_book.gone and t.signal_book.oddity().is_empty(), "and leaves no trace")
	await h.at(h.prison, Vector3(-2.6, 0.95, 11.9))
	p.check(await h.use(t.powder_hatch, "open"), "the private hatch opens")
	await h.walk(Vector3(-2.6, -1.8, 14.6))
	p.check(h.room() == "powder_store", "cabin -> powder store (%s)" % h.pose())
	await h.at(h.prison, Vector3(1.6, -1.8, 7.0))
	p.check(await h.use(t.powder_door, "unlock"), "the iron door takes the key")
	await h.walk(Vector3(1.6, -1.8, 5.0))
	p.check(h.room() == "cell", "powder store -> cell (%s)" % h.pose())
	# the cage: key, powder, carpentry
	await h.at(h.prison, Vector3(0.2, -1.8, 0.2))
	p.check(await h.use(t.cage_door, "unlock") and t.cage_door.open and not h.n.prisoner.bound, "cage by key, prisoner freed")
	t.cage_door.repair()
	Stim.explode(t.cage_door.middle() + h.prison.global_basis.x * -0.4, 0.6, null)
	await p.wait(0.2)
	p.check(t.cage_door.broken, "cage by powder")
	t.cage_door.repair()
	Kit.bag(c)["iron_keys"] = 0
	c.dead = false; c.unconscious = 0.0; c.health = 100.0
	await h.at(h.prison, Vector3(0.2, -1.8, 0.2))
	p.check(await h.use(t.cage_door, "force") and t.cage_door.open, "cage by slow work")
