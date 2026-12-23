extends RefCounted
## The captain aboard the prison ship: prompts, suspicion markers at every step, sounds behind walls, tools.
func run(p) -> void:
	var n = p.get_tree().current_scene
	var c := Game.captain
	var hud := Hud.instance()
	if hud == null:
		hud = Hud.new()
		n.add_child(hud)
	var pr: Ship = n.ships.prison
	c.place(pr.mark("bell") + pr.global_basis * Vector3(0.9, 0.1, 1.2), pr.global_basis * Vector3(-0.6, 0, -1))
	await p.wait(1.0)
	c.sneaking = true
	var level := 0
	for q in p.get_tree().get_nodes_in_group("person"):
		var a = q.get("awareness")
		if a is Awareness and q.ship == pr and q.can_act() and q.faction == "navy":
			a.meter = [0.6, 1.4, 2.5, 3.0][level % 4]
			a.level = mini(int(a.meter), 3)
			a.since_clue = 0.0
			level += 1
	Sim.make_noise(pr.mark("cook"), "step", null, 3.0)
	Sim.make_noise(pr.mark("cell_guard"), "voice", null, 3.0)
	Game.hint.emit("Search for [E] things to use. Doors muffle sound: listen first.")
	await p.wait(0.5)
	await p.shot("ui_stealth_1")
	p.check(hud.parts.marks._shown.size() > 0 or level == 0, "suspicion markers appear (%d people)" % level)
	c.place(pr.mark("captain_desk") + pr.global_basis * Vector3(0.6, 0.1, 1.3), pr.global_basis * Vector3(-0.3, 0, -1))
	c.call("give", "powder", 1)
	hud.parts.tools.flash(8.0)
	await p.wait(1.2)
	await p.shot("ui_stealth_2")
