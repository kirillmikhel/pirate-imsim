extends RefCounted
## Tools, takedown, carrying, disguise, fighting and "only what the captain sees", all with real input.
class Dummy extends Person:
	var items := {}
	var awareness := Awareness.new()
	var hits := 0
	var fights := false
	var _next := 1.1
	func _physics_process(delta: float) -> void:
		wish = Vector3.ZERO
		unconscious = maxf(0.0, unconscious - delta)
		if fights and can_act() and staggered <= 0.0 and Game.captain.unconscious <= 0.0:
			var to := Game.captain.global_position - global_position
			face(to, 0.2)
			if to.length() > 1.4:
				wish = to.normalized() * 3.0
			else:
				_next -= delta
				if _next < 0.0:
					_next = 1.25
					hits += 1
					Game.captain.strike(24.0, self)
		move(delta)

var n
var c: Captain
var pr: Ship

func man(at: Vector3, look: Vector3) -> Dummy:
	var d := Dummy.new()
	d.faction = "navy"
	d.clothes = "navy"
	d.items = {"iron_keys": 1}
	pr.add_child(d)
	d.place(pr.to_global(at + Vector3.UP * 0.05), pr.global_basis * look)
	d.add_child(PersonModel.create("navy", 3))
	return d

func put(at: Vector3, look: Vector3) -> void:
	c.place(pr.to_global(at + Vector3.UP * 0.05), pr.global_basis * look)

func run(p) -> void:
	n = p.get_tree().current_scene
	c = Game.captain
	pr = n.ships.prison
	await p.wait(0.5)
	var noises := []
	Sim.noise.connect(func(ev): noises.append(ev))

	# --- takedown, search, carry, hide, overboard
	var g := man(Vector3(2.0, 3.7, 1.0), Vector3(0, 0, 1))
	put(Vector3(2.0, 3.7, -1.2), Vector3(0, 0, 1))
	await p.press("sneak")
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, 1), -0.2)
	await Drive.walk_to(p, func(): return g.global_position, 0.95)
	await p.wait(0.2)
	p.check(c.focus == g and c.focus_text == "Take down", "behind the guard: '%s'" % c.focus_text)
	noises.clear()
	p.hold("interact"); await p.wait(0.6)
	p.check(g.staggered > 0.0 and g.unconscious <= 0.0, "he is held while the takedown runs")
	await p.wait(0.8); p.release("interact")
	var loudest: float = noises.map(func(e): return e.loud).max() if noises.size() else 0.0
	p.check(g.unconscious > 200.0 and not g.dead and loudest <= 6.0, "taken down, alive, loudest noise %.1f m" % loudest)
	await p.wait(0.3)
	p.check(c.focus_text == "Search", "then: " + c.focus_text)
	p.hold("interact"); await p.wait(1.0); p.release("interact"); await p.wait(0.3)
	p.check(c.items.get("iron_keys", 0) == 1 and c.items.get("navy_coat", 0) == 1, "keys and coat found")
	p.check(c.focus_text == "Lift the body", "then: " + c.focus_text)
	p.hold("interact"); await p.wait(0.7); p.release("interact"); await p.wait(0.1)
	p.check(c.carrying == g, "on the shoulder")
	var h := HidingPlace.make(pr, Vector3(3.6, 3.7, -3.6), "Hide in the locker")
	await Drive.walk_to(p, func(): return h.global_position, 0.8)
	await p.wait(0.2)
	p.hold("interact"); await p.wait(0.9); p.release("interact")
	p.check(g.hidden_in == h and c.carrying == null and g.exposure() == 0.0, "body in the locker")
	p.hold("interact"); await p.wait(0.9); p.release("interact"); await p.wait(0.2)
	p.check(g.hidden_in == null, "and out again")
	p.hold("interact"); await p.wait(0.7); p.release("interact")
	await Drive.turn_to(p, pr.global_basis * Vector3(1, 0, 0))
	p.hold("forward"); await p.wait(1.5); p.release("forward")
	await p.press("drop"); await p.wait(3.0)
	p.check(g.swimming, "over the side at the rail (%s)" % pr.to_local(g.global_position).snapped(Vector3.ONE * .1))
	g.queue_free()

	# --- disguise
	var w := man(Vector3(3.0, 3.7, -1.0), Vector3(0, 0, 1))
	put(Vector3(3.0, 3.7, 3.0), Vector3(0, 0, -1))
	Sim.ambient_light = 0.4
	p.hold("coat"); await p.wait(3.5); p.release("coat")
	p.check(c.clothes == "pirate" and c.watched_by() == w, "no changing coats while watched")
	w.face(pr.global_basis * Vector3(0, 0, -1), 1.0)
	await p.wait(0.1)
	p.hold("coat"); await p.wait(3.3); p.release("coat"); await p.wait(0.1)
	p.check(c.clothes == "navy", "three quiet seconds: a navy coat")
	Sim.ambient_light = 0.12

	# --- captain-only-sees
	await p.press("sneak")
	put(Vector3(3.0, 3.7, 1.0), Vector3(0, 0, -1))
	await p.wait(0.6)
	p.check(c.sees(w), "sees a man on the same deck")
	var body := w.get_child(1).find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D
	w.place(pr.to_global(Vector3(2.5, 1.0, 3.0)))
	await p.wait(0.8)
	p.check(not c.sees(w) and body.layers == 0 and c.sight.ghost_count() == 1, "one deck below: hidden, a ghost stays")
	var heard := []
	c.heard.connect(func(ev, st): heard.append([ev.kind, st]))
	Sim.make_noise(w.global_position, "voice", w)
	p.check(heard.size() == 1 and heard[0][1] > 0.1, "but his voice is heard (%s)" % [heard])
	await p.wait(CaptainSight.GHOST_SECONDS + 0.5)
	p.check(c.sight.ghost_count() == 0, "the ghost fades")
	w.queue_free()

	# --- lantern: shows, is seen, dazzles, burns
	var dark := c.exposure()
	await p.press("lantern"); await p.wait(0.3)
	p.check(c.tools.lantern.lit and c.exposure() > dark + 0.3, "an open lantern gives you away (%.2f -> %.2f)" % [dark, c.exposure()])
	await p.press("lantern")
	var z := man(Vector3(3.0, 3.7, -1.5), Vector3(0, 0, 1))
	put(Vector3(3.0, 3.7, 1.0), Vector3(0, 0, -1))
	await Drive.turn_to(p, z.global_position - c.global_position)      # the light goes where you look
	await p.wait(6.0)
	await p.press("lantern"); await p.wait(0.05)
	p.check(z.dazzled > 1.0, "blinds a man at 2.5 m for %.1f s" % z.dazzled)
	z.queue_free()
	await p.press("tool_1")
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1), -0.25)
	p.hold("aim"); await p.wait(0.3); await p.press("attack"); p.release("aim"); await p.wait(1.5)
	var fires: Array = p.get_tree().get_nodes_in_group("lamp").filter(func(l): return l is Puddle and l.burning)
	p.check(fires.size() == 1 and c.items.lantern == 0 and pr.contains(fires[0].global_position), "thrown lit, it burns on the deck")
	for f in fires: f.queue_free()
	c.give("lantern")

	# --- powder trail lights a keg
	put(Vector3(3.2, 3.7, 3.5), Vector3(0, 0, -1))
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1), -0.5)
	var keg := Reactive.new(); keg.mat = Reactive.Mat.POWDER; keg.size = 0.3
	pr.add_child(keg); keg.position = Vector3(3.2, 3.9, -1.6)
	await p.press("tool_3")
	p.hold("attack"); p.hold("forward"); await p.wait(1.95); p.release("forward"); p.release("attack"); await p.wait(0.3)
	var grains: int = pr.get_children().filter(func(x): return x is PowderGrain).size()
	p.check(grains >= 11 and c.powder_charges == 2, "a trail of %d pinches for one charge" % grains)
	put(Vector3(3.2, 3.7, 4.3), Vector3(0, 0, -1))
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1), -0.6)
	await p.wait(0.3)
	p.check(c.focus_text == "Light the powder", "at the end of the trail: '%s'" % c.focus_text)
	var t0 := Sea.time
	p.hold("interact"); await p.wait(0.7); p.release("interact")
	var blew: bool = await p.until(func(): return keg.spent, 6.0)
	p.check(blew, "burns along its line and blows the keg after %.1f s" % (Sea.time - t0 - 0.7))
	c.revive(100.0); c.health = 100.0
	await p.wait(0.5)

	# --- a charge breaks what is weak
	var lock := Reactive.new(); lock.hp = 40.0
	pr.add_child(lock); lock.position = Vector3(3.6, 4.4, -4.6)
	put(Vector3(3.6, 3.7, -3.4), Vector3(0, 0, -1))
	await Drive.turn_to(p, pr.global_basis * Vector3(0, 0, -1), -0.4)
	await p.press("aim")
	put(Vector3(-3.0, 3.7, 4.0), Vector3(0, 0, -1))
	await p.wait(6.5)
	p.check(lock.spent, "a laid charge breaks a lock after its fuse")

	# --- hook and line from the water, then up the rope
	c.place(pr.to_global(Vector3(8.0, -1.4, -3.0)))
	await p.wait(0.6)
	await p.press("tool_2")
	await Drive.aim_at(p, func(): return pr.to_global(Vector3(4.8, 4.65, -3.0)))
	await p.press("attack"); await p.wait(1.2)
	p.check(c.tools.line != null and c.items.hook == 0, "the hook bites the rail")
	await Drive.walk_to(p, func(): return c.tools.line.route.interact_at(c), 0.9, 6.0)
	await p.wait(0.2)
	await p.press("interact"); await p.wait(0.1)
	p.check(c.climbing, "onto the rope")
	p.hold("forward"); await p.until(func(): return not c.climbing, 9.0); p.release("forward"); await p.wait(0.4)
	p.check(c.ship == pr and c.on_floor, "up the rope and on deck")
	await p.press("tool_2"); await p.press("attack"); await p.wait(0.3)
	p.check(c.items.hook == 1 and c.tools.line == null, "shaken loose and back in hand")

	# --- whistles
	noises.clear()
	await p.press("whistle", 0.1); await p.wait(0.2)
	p.hold("whistle"); await p.wait(0.6); p.release("whistle")
	var wh: Array = noises.filter(func(e): return e.kind == "whistle").map(func(e): return e.loud)
	p.check(wh.size() == 2 and wh[0] < 14.0 and wh[1] > 30.0, "soft and loud whistle %s" % [wh])

	# --- rum
	await p.press("tool_6"); await p.press("attack"); await p.wait(0.2)
	p.check(p.get_tree().get_nodes_in_group("loose").size() >= 1 and c.items.rum == 1, "a bottle left standing")

	# --- pistol
	var e := man(Vector3(-3.0, 3.7, -4.0), Vector3(0, 0, 1))
	put(Vector3(-3.0, 3.7, 3.0), Vector3(0, 0, -1))
	await p.press("tool_5")
	p.hold("aim"); await p.wait(0.4)
	await Drive.aim_at(p, func(): return e.chest())
	await p.press("attack"); p.release("aim"); await p.wait(0.2)
	p.check(e.health < 40.0 and c.reload_progress < 0.1, "a shot at 7 m: health %.0f" % e.health)
	p.hold("forward"); await p.wait(0.6)
	p.check(c.velocity.length() < 1.9, "slow while reloading (%.1f m/s)" % c.velocity.length())
	p.release("forward"); await p.wait(8.0)
	p.check(c.reload_progress == 1.0 and c.items.shot == 5, "loaded again after 8 s")
	e.queue_free()

	# --- one opponent can be beaten with parries, two trained ones win against plain swinging
	for foes in [1, 2]:
		c.revive(100.0); c.health = 100.0; c.poise = 1.0
		put(Vector3(-3.0, 3.7, 0.0), Vector3(0, 0, -1))
		var en: Array = []
		for i in foes:
			var d := man(Vector3(-3.4 + i * 1.4, 3.7, -2.5), Vector3(0, 0, 1))
			d.fights = true
			d.awareness.force(3)
			en.append(d)
		if c.tool != "cutlass": await p.press("tool_4")
		var t := 0.0
		while t < 25.0 and c.unconscious <= 0.0 and en.any(func(d): return not d.dead):
			var near: Dummy = en.filter(func(d): return not d.dead)[0]
			await Drive.turn_to(p, near.global_position - c.global_position)
			if near._next < 0.16 and near.staggered <= 0.0:
				p.hold("aim"); await p.wait(0.25); p.release("aim")
			else:
				await p.press("attack", 0.05)
			t += 0.3
			await p.wait(0.1)
		if foes == 1:
			p.check(en[0].dead and c.health > 40.0, "a duel with good parries is won (health %.0f)" % c.health)
		else:
			p.check(c.beaten_down or c.health < 45.0, "two at once hurt badly (health %.0f, beaten %s)" % [c.health, c.beaten_down])
		for d in en: d.queue_free()
	await p.wait(0.1)
	c.revive(100.0)
	var got := []
	c.beaten.connect(func(by): got.append(by))
	c.damage(500.0, null)
	p.check(not c.dead and c.beaten_down and got.size() == 1, "beaten, not dead")
