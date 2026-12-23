extends RefCounted
## Senses: how long a guard needs to notice, search and attack, by light, distance and posture. Hearing through rooms.
var p
var s: Ship
var actor: Person

class Actor extends Person:
	var items := {}
	var knows := {}
	var go := Vector3.ZERO                  ## ship-local walking direction
	func _physics_process(delta: float) -> void:
		wish = ship.global_basis * go if ship else go
		move(delta)

class Lit extends Node3D:                       ## a lamp the test can set to an exact strength
	var lit := true
	var reach := 9.0
	func set_lit(b: bool) -> void: lit = b

func run(probe) -> void:
	p = probe
	var night = p.get_tree().current_scene
	s = night.ships.prison
	for n in p.get_tree().get_nodes_in_group("person"):       # an empty ship
		if n is Npc:
			n.queue_free()
	night.schedule.set_physics_process(false)
	night.story.set_physics_process(false)
	night.ledger.set_physics_process(false)
	for l in p.get_tree().get_nodes_in_group("lamp"):         # her own lamps out: this test brings its own light
		if s.is_ancestor_of(l):
			l.set_lit(false)
	Sim.hour = 23.0                                           # moonlight, not the last of dusk
	await p.wait(0.5)
	actor = Actor.new()
	s.add_child(actor)
	actor.ship = s
	actor.clothes = "pirate"
	await _table()
	await _hearing()

func guard(at: Vector3, look: Vector3, role := "guard") -> Npc:
	var g := Npc.make(role, s, at, "Test %d" % randi())
	g.routine = [{"from": 0.0, "to": 24.0, "at": at, "do": "stand", "face": look}]
	g.face(s.global_basis * look, 1.0)
	g.mood.superstition = 0.0
	return g

func _table() -> void:
	print("   light  dist posture   notice  search hostile | notice>hostile")
	var lamp := Lit.new()
	s.add_child(lamp)
	lamp.add_to_group("lamp")
	for light in ["lamp", "moon"]:
		for d in [3.0, 8.0, 14.0]:
			for posture in ["walk", "sneak"]:
				var at := Vector3(2.6, 3.7, -5.0)
				var g := guard(at, Vector3(0, 0, 1))
				lamp.lit = light == "lamp"
				lamp.reach = 6.0
				lamp.position = Vector3(2.6, 7.2, -5.0 + d)
				actor.sneaking = posture == "sneak"
				actor.position = Vector3(2.6, 3.75, -5.0 + d)
				if d > 10.5:
					actor.position.y = 4.95
				var t := {}
				g.awareness.changed.connect(func(l: int, _b: int) -> void:
					if not t.has(l): t[l] = Sea.time)
				var t0 := Sea.time
				for i in 40 * 20:                              # pace on the spot, 40 s at most
					actor.go = Vector3(0.0, 0, 0)
					actor.go = Vector3(1, 0, 0) * (1.2 if posture == "sneak" else 2.0) * (1.0 if i % 40 < 20 else -1.0)
					g.position.x = at.x
					g.position.z = at.z
					g.face(s.global_basis * Vector3(0, 0, 1), 1.0)
					await p.get_tree().physics_frame
					await p.get_tree().physics_frame
					await p.get_tree().physics_frame
					if t.has(3):
						break
				var f := func(l: int) -> String: return "%6.1f" % (t[l] - t0) if t.has(l) else "   >40"
				var gap: float = t[3] - t[1] if t.has(3) and t.has(1) else 99.0
				print("   %-5s %5.0f %-8s %s %s %s | %4.1f   exposure %.2f" % [light, d, posture, f.call(1), f.call(2), f.call(3), gap, actor.exposure()])
				if light == "lamp" and d == 8.0 and posture == "walk":
					p.check(gap > 1.4 and gap < 2.7, "lamplight, mid range: 1.5 to 2.5 s from notice to attack (%.1f)" % gap)
				if light == "moon" and d == 8.0 and posture == "walk":
					p.check(gap > 4.0, "in the dark it takes much longer")
				if light == "moon" and d == 8.0 and posture == "sneak":
					p.check(not t.has(1), "sneaking in the dark at 8 m goes unseen for 40 s")
				if d == 3.0 and light == "lamp":
					p.check(gap > 1.0, "even at 3 m there is a second to react")
				g.free()
				await p.wait(0.1)
	lamp.queue_free()

func _hearing() -> void:
	actor.go = Vector3.ZERO
	actor.sneaking = true
	actor.position = Vector3(3.0, -1.75, -4.5)                # low in the cell
	var far := guard(Vector3(1.5, 3.7, -14.6), Vector3(0, 0, -1))
	var near := guard(Vector3(-1.2, -1.8, 3.2), Vector3(0, 0, 1))
	var above := guard(Vector3(2.0, 0.95, 3.0), Vector3(0, 0, 1))
	var who := {"foredeck": far, "same room": near, "room above": above}
	await p.wait(0.5)
	print("   how well each hears a noise made in the cell (0 = not at all)")
	for kind in ["sneak", "step", "run", "clang", "break", "shout"]:
		var line := "   %-6s" % kind
		for w in who:
			var ev := {"pos": actor.global_position, "loud": Sim.LOUD[kind], "kind": kind, "source": actor, "ship": s}
			line += "  %s %.2f" % [w, Sim.hearing(ev, who[w].eye(), s)]
		print(line)
	Sim.make_noise(actor.global_position, "break", actor)
	await p.wait(0.2)
	p.check(near.awareness.level >= 1 and above.awareness.level >= 1, "a break is noticed in the same room and above")
	p.check(far.awareness.level == 0, "but not on the foredeck")
	var before: float = above.awareness.meter
	above.awareness.calm()
	above.awareness.level = 0
	above.awareness.meter = 0.0
	var mate := guard(Vector3(1.0, -1.8, -4.5), Vector3(0, 0, 1))
	await p.wait(0.3)
	Sim.make_noise(actor.global_position, "step", actor)
	await p.wait(0.2)
	p.check(above.awareness.level == 0, "a footstep where a shipmate is known to be is ordinary (meter was %.1f)" % before)
	mate.queue_free()
