extends RefCounted
## The free port, with and without him, unseen, described, and with the navy behind you.
func run(p) -> void:
	var h := MissionHelp.new(p)
	h.quiet()
	Hud.instance().free()                 # its closing sheet pauses the night; here it must go on
	await p.wait(0.5)
	var got := {}
	Game.ended.connect(func(k, f): got.kind = k; got.facts = f)
	var sloop: Ship = h.n.ships.sloop
	var pr: Person = h.n.prisoner
	sloop.global_position = World.PLACES.free_port_harbour
	sloop.anchor_down = true
	await p.wait(3.0)
	p.check(not got.has("kind"), "arriving without him does not end the night at once")
	await p.wait(10.0)
	p.check(got.get("kind") == "alone", "stopping there does")
	h.n._set_free()
	pr.go_aboard(sloop)
	await p.wait(0.1)
	pr.place(sloop.mark("prisoner") + Vector3.UP * 0.05)
	for k in ["clean", "known", "hunted"]:
		got.clear()
		if k == "known":
			Sim.file_report({"clothes": "pirate"}, "navy_base", "Marine Colley")
		if k == "hunted" and h.n.frigate_captain:
			h.n.ships.frigate.global_position = World.PLACES.free_port_harbour + Vector3(200, 0, 0)
			h.n.frigate_captain.awareness.force(3, sloop.global_position)
		elif k == "hunted":
			continue
		h.n.ledger.over = false
		await p.wait(1.5)
		p.check(got.get("kind") == k, "ending: " + k + " (" + str(got.get("kind")) + ")")
	var f: Dictionary = got.facts if got.has("facts") else Game.facts
	print("    ", f)
	p.check(f.prisoner == "free" and f.promises.size() == 4 and f.crew_state.size() == 4, "the ledger is filled in")
	h.n.ledger.over = false
	got.clear()
	pr.damage(999.0, null)
	await p.wait(1.0)
	p.check(got.get("kind") == "prisoner_dead", "his death ends it")
