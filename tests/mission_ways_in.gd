extends RefCounted
## The four ways aboard from the water, all while the ship drifts after her cable is cut.
func run(p) -> void:
	var h := MissionHelp.new(p)
	h.quiet()
	await p.wait(0.5)
	var t: Dictionary = h.n.things
	h.prison.anchor_down = false
	h.prison.sail_set = 0.4
	Kit.give(h.c, "hook")
	for w in [["way_ladder", Vector3(5.6, -1.3, -1.0), "main_deck"], ["way_cable", Vector3(0.3, -1.3, -23.6), "crew_quarters"],
			["way_gunport", Vector3(-5.9, -1.3, 2.6), "gun_room"], ["way_stern", Vector3(0.0, -1.3, 19.4), "captains_cabin"]]:
		h.c.go_aboard(null)
		await p.wait(0.05)
		h.c.place(h.prison.to_global(w[1]))
		await p.wait(0.4)
		p.check(h.c.swimming, w[0] + ": starts in the water")
		h.c.place(h.prison.to_global(w[1]))
		await p.wait(0.05)
		var ok: bool = await h.climb(t[w[0]])
		p.check(ok and h.room() == w[2], "%s leads to %s (at %s)" % [w[0], w[2], h.pose()])
	Kit.bag(h.c)["hook"] = 0
	h.c.go_aboard(null)
	h.c.place(h.prison.to_global(Vector3(-5.9, -1.3, 2.6)))
	await p.wait(0.4)
	p.check(t.way_gunport.interact_prompt(h.c) == "", "the gunport is out of reach from the water without a hook")
