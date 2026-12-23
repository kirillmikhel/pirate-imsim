extends RefCounted
## Core: people stay put on moving ships, walk through every room, and are carried along.
## Only walks: the ship's own people would drag anyone else into a search for whoever unlocked the powder store.
class Walker extends Npc:
	func _decide() -> String:
		return "order"

func run(p) -> void:
	var n = p.get_tree().current_scene
	var s: Ship = n.ships.sloop
	var c := Game.captain
	s.anchor_down = false
	for t in n.things.values():
		if t is Door: t.locked = false
	await p.wait(1.0)
	p.check(c.ship == s and c.on_floor, "captain stands aboard the sloop")
	var before := s.to_local(c.global_position)
	s.sail_set = 1.0; s.rudder = 0.6
	await p.wait(12.0)
	var slip := (s.to_local(c.global_position) - before).length()
	p.check(slip < 0.05, "no slip on a sailing, turning ship (%.3f m, speed %.1f)" % [slip, s.speed])
	for sid in ["prison", "sloop"]:
		var ship: Ship = n.ships[sid]
		var npc := Walker.new()
		npc.faction = ship.faction             # a stranger would be stopped by the watch
		npc.clothes = "navy" if ship.faction == "navy" else "plain"
		n.add_child(npc)
		Sim.noise.disconnect(npc.perception.hear)
		npc.place(ship.mark("spawn") + Vector3.UP * 0.1)
		await p.wait(0.5)
		p.check(npc.ship == ship, sid + ": npc aboard")
		for r in ship.layout.rooms.keys() + ["foredeck", "quarterdeck", "cable_store", "deck"].filter(func(x): return ship.layout.rooms.has(x)):
			var b: AABB = ship.layout.rooms[r].aabb
			var target := ship.nav.nearest_pos(Vector3(b.get_center().x + 0.8, b.position.y, b.get_center().z + 2.2))
			var ok: bool = npc.go_to(target)
			var got: bool = ok and await p.until(func(): return npc._path.is_empty(), 45.0)
			p.check(got and ship.room_at(npc.global_position) == r, "%s: walk to %s (in %s at %s, target %s, mode %s %s)" % [sid, r, ship.room_at(npc.global_position), ship.to_local(npc.global_position).snapped(Vector3.ONE * 0.1), target, npc.mode, npc.awareness.level])
	var pr: Ship = n.ships.prison
	print("cell to foredeck loss, open: ", pr.sound_loss(pr.mark("cell_guard"), pr.mark("guard_fore")))
	for x in pr.layout.portals:
		if x[3]: pr.set_portal(x[3], false)
	print("closed: ", pr.sound_loss(pr.mark("cell_guard"), pr.mark("guard_fore")))
	print("shapes ", pr.get_child_count(), " nav ", pr.nav.astar.get_point_count())
	p.camera(pr.to_global(Vector3(30, 22, 10)), pr.global_position)
	await p.shot("core_prison")
