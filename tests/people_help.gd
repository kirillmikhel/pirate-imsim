extends RefCounted
## The prisoner follows on deck, over the side and into a boat. A fire on board brings the buckets, burning rum does not go out.
var p
var night
var s: Ship
var t0 := 0.0

func run(probe) -> void:
	p = probe
	night = p.get_tree().current_scene
	s = night.ships.prison
	for x in [night.story, night.schedule, night.ledger, night.shore_boat, night.capture]:
		x.set_physics_process(false)
	Game.subtitle.connect(func(who: String, text: String, at: Node3D) -> void:
		if at and at.get("ship") in [s, null]: print("   %5.1f  %s: %s" % [Sea.time - t0, who, text]))
	await p.wait(1.0)
	await _fire()
	await _prisoner()

func _fire() -> void:
	print("--- a crate on fire on the main deck")
	t0 = Sea.time
	var crate := Reactive.new()
	crate.position = Vector3(-2.0, 3.75, -3.5)
	s.add_child(crate)
	crate.receive_stim(Stim.FIRE, 20.0, crate.global_position, null)
	var out: bool = await p.until(func() -> bool: return not crate.burning, 58.0)
	p.check(out and crate.fuel > 2.0, "wood is put out after %.0f s" % (Sea.time - t0))
	await p.wait(4.0)
	print("--- burning rum")
	t0 = Sea.time
	var rum := Reactive.new()
	rum.mat = Reactive.Mat.RUM
	rum.fuel = 40.0
	rum.position = Vector3(2.0, 3.75, -3.5)
	s.add_child(rum)
	rum.receive_stim(Stim.FIRE, 20.0, rum.global_position, null)
	await p.wait(25.0)
	p.check(rum.burning, "burning rum keeps burning whatever they throw")
	var gave_up := 0
	for n: Npc in night.prison_kit.folk.values():
		gave_up += 1 if n.mood._gave_up else 0
	p.check(gave_up > 0, "%d have given it up" % gave_up)
	rum.queue_free()
	await p.wait(1.0)

func _prisoner() -> void:
	print("--- the prisoner")
	for n: Npc in night.prison_kit.folk.values():
		n.free()
	night.prison_kit.folk.clear()
	var pr: Prisoner = night.prisoner
	var c: Captain = night.captain
	t0 = Sea.time
	pr.bound = false
	pr.freed = true
	night.things.cage_door.locked = false
	for d in ["cage_door", "cell_hatch", "main_hatch"]:
		night.things[d].set_open(true)
	c.go_aboard(s)
	c.place(s.to_global(Vector3(-1.2, -1.75, 3.0)))
	await p.wait(0.5)
	if pr.interact_prompt(c) == "Hush him": pr.interact(c)
	p.check(pr.interact_prompt(c) == "Follow me", "he can be asked along")
	pr.interact(c)
	await p.until(func() -> bool: return pr.global_position.distance_to(c.global_position) < 3.0, 25.0)
	p.check(pr.global_position.distance_to(c.global_position) < 3.0, "he comes out of the cage (%.0f s)" % (Sea.time - t0))
	c.place(s.to_global(Vector3(3.0, 3.8, -1.0)))
	var up: bool = await p.until(func() -> bool: return pr.global_position.distance_to(c.global_position) < 3.0, 60.0)
	p.check(up, "up two decks after %.0f s (at %s)" % [Sea.time - t0, pr.position])
	await p.wait(18.0)
	p.check(pr.told_secret and c.knows.get("silver_secret", false), "calm and close, he whispers what he knows")
	var boat: Ship = night.ships.rowboat
	if boat.has_method("cast_off_line"): boat.cast_off_line()
	boat.anchor_down = true
	boat.global_position = s.to_global(Vector3(7.6, 0, -1.0))
	boat.set_heading(s.forward())
	c.go_aboard(boat)
	c.place(boat.to_global(Vector3(0, 0.1, 0.3)))
	t0 = Sea.time
	var got: bool = await p.until(func() -> bool: return pr.ship == boat and pr.on_floor, 50.0)
	p.check(got, "into the boat after %.0f s (ship %s, swimming %s)" % [Sea.time - t0, pr.ship, pr.swimming])
	c.go_aboard(null)
	c.place(s.to_global(Vector3(17, -1.2, -4)))
	t0 = Sea.time
	await p.until(func() -> bool: return pr.swimming, 25.0)
	print("   captain swimming %s at %s, he is %s, mode %s, climbing %s, ship %s" % [c.swimming, boat.to_local(c.global_position), boat.to_local(pr.global_position), pr.mode, pr.climbing, pr.ship])
	p.check(pr.swimming, "he follows into the water when he must (%.0f s)" % (Sea.time - t0))
	c.go_aboard(boat)
	c.place(boat.to_global(Vector3(0, 0.1, 0.3)))
	got = await p.until(func() -> bool: return pr.ship == boat and pr.on_floor, 60.0)
	p.check(got, "and climbs back in, health %.0f" % pr.health)
