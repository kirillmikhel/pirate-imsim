extends RefCounted
## Every stair of the prison ship, up and down, upright and crouched, with the keys a player uses. Nobody may snag.

func run(p) -> void:
	var night: Night = p.get_tree().current_scene
	var c: Captain = Game.captain
	var s: Ship = night.ships.prison
	for d in s.find_children("*", "Node3D", true, false):
		if d is Door:
			d.locked = false
			d.set_open(true, c)
	for n: Npc in night.prison_kit.folk.values():        # this is about steps, not about guards
		n.process_mode = Node.PROCESS_MODE_DISABLED
		n.position.y -= 60.0
	await p.wait(0.5)
	for crouched in [false, true]:
		for st: Dictionary in s.layout.stairs:
			for up in [false, true]:
				var a: Vector3 = st.bottom if up else st.top
				var b: Vector3 = st.top if up else st.bottom
				var along := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
				c.place(s.to_global(a - along * 0.4 + Vector3.UP * 0.1))
				if c.sneaking != crouched: await p.press("sneak")
				await p.wait(0.4)
				if not up:
					for d in s.find_children("*", "Node3D", true, false):
						if d is Door: d.set_open(true)
				if up:                                     # a closed lid lifts for the captain's shoulders
					for d in s.find_children("*", "Node3D", true, false):
						if d is Door and d.kind == Door.Kind.HATCH: d.set_open(false)
				var t := Sea.time
				var ok: bool = await Drive.walk_to(p, func() -> Vector3: return s.to_global(b + along * 0.4), 0.45, 14.0)
				p.check(ok and absf(s.to_local(c.global_position).y - b.y) < 0.4, "%s %s %s (%.1f s, at %s)" % [st.name, "up" if up else "down", "crouched" if crouched else "upright", Sea.time - t, s.to_local(c.global_position).snapped(Vector3.ONE * 0.1)])
