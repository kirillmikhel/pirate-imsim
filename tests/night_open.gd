extends RefCounted
## PART=open: the first minutes with key presses only. PART=ends: two ledgers. Run with --shots.
func run(p) -> void:
	var n: Node = p.get_tree().current_scene
	var cap := Game.captain
	var s: Ship = n.ships.sloop
	Game.hint.connect(func(t): print("  HINT ", t))
	if OS.get_environment("PART") == "ends":
		s.anchor_down = false
		n.capture._move_ship(s, World.PLACES.free_port_harbour + Vector3(30, 0, 0), Vector3(-1, 0, 0))
		await p.wait(1.0)
		n.prisoner.go_aboard(s)
		await p.wait(0.2)
		n.prisoner.place(s.mark("prisoner") + Vector3.UP * 0.05)
		if OS.get_environment("KIND") == "hunted":
			n.capture._move_ship(n.ships.frigate, World.PLACES.free_port_harbour + Vector3(300, 0, 60), Vector3(-1, 0, 0))
			n.frigate_captain.awareness.force(3, s.global_position)
		var t := Sea.time
		await p.until(func(): return n.ledger.over, 20.0)
		print("  over after %.1f s: %s" % [Sea.time - t, Game.facts.get("title")])
		await p.wait(9.0)
		await p.shot("ledger_" + OS.get_environment("KIND"))
		return
	await p.wait(4.0)
	print("  focus ", cap.focus_text, " at ", cap.position)
	await p.shot("open_1")
	var seen := {}
	for step in [["back", 1.6], ["left", 1.0], ["right", 1.6], ["forward", 2.0], ["back", 3.0]]:
		Input.action_press(step[0])
		var end: float = Sea.time + step[1]
		while Sea.time < end:
			await p.get_tree().physics_frame
			if cap.focus_text != "": seen[cap.focus_text] = seen.get(cap.focus_text, 0) + 1
		Input.action_release(step[0])
	print("  prompts seen on a stroll: ", seen, " now at ", cap.position, " helm at ", s.layout.marks.helm)
	await p.shot("open_2")
	cap.place(s.mark("helm") + s.global_basis.z * 0.2 + Vector3.UP * 0.05, s.forward())
	await p.wait(0.5)
	for l in s.get_children(): if l is Lamp: l.remove_from_group("interactable")      # the probe cannot turn its head
	await p.wait(0.3)
	print("  focus at the wheel: ", cap.focus_text)
	await p.press("interact", 0.2)
	await p.wait(2.0)
	await p.shot("open_3")
	await p.press("forward", 2.0)
	await p.wait(3.0)
	print("  W at the wheel with the anchor down: sail ", s.sail_set, " order ", s.sail_order, " anchor ", s.anchor_down, " weighing ", s.weighing)
	await p.shot("open_4")
	await p.wait(12.0)
	await p.press("left", 2.0)
	print("  then: speed %.1f anchor %s sail %.2f station %s" % [s.speed, s.anchor_down, s.sail_set, cap.at_station])
	await p.shot("open_5")
