extends RefCounted
## Lies, drink and fear.
const Senses_ := preload("res://tests/people_senses.gd")
var p
var night
var s: Ship
var t0 := 0.0
var actor
var asked: Array = []

func run(probe) -> void:
	p = probe
	night = p.get_tree().current_scene
	s = night.ships.prison
	night.story.set_physics_process(false)
	night.schedule.set_physics_process(false)
	night.ledger.set_physics_process(false)
	Game.subtitle.connect(func(who: String, text: String, at: Node3D) -> void:
		if at and at.get("ship") == s: print("   %5.1f  %s (%s): %s" % [Sea.time - t0, who, at.name, text]))
	Game.challenge.connect(func(n: Node3D, _t: Node3D, o: Array) -> void:
		asked = [n, o]
		print("   %5.1f  options: %s" % [Sea.time - t0, o.map(func(x: Dictionary) -> String: return x.id)]))
	actor = Senses_.Actor.new()
	s.add_child(actor)
	actor.ship = s
	actor.faction = "crew"
	var lamp = Senses_.Lit.new()
	s.add_child(lamp)
	lamp.add_to_group("lamp")
	lamp.position = Vector3(2.6, 6.0, -1.0)
	lamp.reach = 14.0
	for c in [["navy coat at 9 m", "navy", 9.0, {}, "", 0], ["pirate clothes at 9 m", "pirate", 9.0, {}, "", 3],
			["navy coat, wet and armed, 9 m", "navy", 9.0, {}, "contradict", 1],
			["navy coat close, knows the signal", "navy", 2.2, {"signal_tonight": true}, "signal_tonight", 0],
			["navy coat close, bluffs a sailor", "navy", 2.2, {}, "bluff", 0],
			["navy coat close, says nothing", "navy", 2.2, {}, "silent", 3],
			["navy coat close, bluffs an officer", "navy", 2.2, {}, "bluff officer", 3]]:
		await _lie(c)
	await _drink()
	await _fear()

func _clear() -> void:
	for n in p.get_tree().get_nodes_in_group("person"):
		if n is Npc: n.free()
	Senses._odd_at = -9.0
	Barks.reset()
	asked = []

func _guard(at: Vector3, look: Vector3, role := "guard") -> Npc:
	var g := Npc.make(role, s, at, "%s %d" % [role, randi() % 1000])
	g.routine = [{"from": 0.0, "to": 24.0, "at": at, "do": "stand", "face": look}]
	g.face(s.global_basis * look, 1.0)
	return g

func _lie(c: Array) -> void:
	print("--- ", c[0])
	_clear()
	t0 = Sea.time
	var g := _guard(Vector3(2.6, 3.7, -5.0), Vector3(0, 0, 1), "officer" if c[4].contains("officer") else "guard")
	actor.position = Vector3(2.6, 3.75, -5.0 + c[2])
	actor.clothes = c[1]
	actor.dead = false
	actor.unconscious = 0.0
	actor.health = 100.0
	actor.knows = c[3]
	actor.items = {}
	actor.wet = 60.0 if c[4] == "contradict" else 0.0
	actor.weapon_out = c[4] == "contradict"
	var top := 0
	var reply: String = c[4].split(" ")[0]
	for i in 60 * 14:
		await p.get_tree().physics_frame
		top = maxi(top, g.awareness.level)
		if c[4] == "contradict": actor.wet = 60.0
		if not asked.is_empty() and Sea.time - t0 > 1.0 and reply != "contradict" and reply != "":
			await p.wait(1.0)
			(asked[0] as Npc).answer(reply)
			asked = []
	if c[5] == 1:
		p.check(top >= 1 and top < 3, "contradictions raise suspicion without an attack (highest: %s)" % Awareness.NAMES[top])
	else:
		p.check(top == c[5], "highest step: %s" % Awareness.NAMES[top])

func _drink() -> void:
	print("--- rum left where a guard passes")
	_clear()
	actor.position = Vector3(0, -1.75, 10)
	t0 = Sea.time
	var g := _guard(Vector3(2.6, 3.7, -4.0), Vector3(0, 0, 1))
	var mate := _guard(Vector3(2.0, 3.7, -5.4), Vector3(0, 0, 1))
	Loose.make(s, Vector3(3.0, 3.7, 1.0), "rum", "a bottle of rum", "bottle")
	var ok: bool = await p.until(func() -> bool: return g.asleep or mate.asleep, 90.0)
	p.check(ok, "somebody is asleep after %.0f s (drunk %.2f and %.2f)" % [Sea.time - t0, g.drunk, mate.drunk])
	print("--- rum with an officer watching")
	_clear()
	t0 = Sea.time
	g = _guard(Vector3(2.6, 3.7, -4.0), Vector3(0, 0, 1))
	_guard(Vector3(2.6, 3.7, -5.5), Vector3(0, 0, 1), "officer")
	Loose.make(s, Vector3(3.0, 3.7, 0.0), "rum", "a bottle of rum", "bottle")
	await p.wait(12.0)
	p.check(g.drunk == 0.0, "nobody drinks in front of the lieutenant")

func _fear() -> void:
	print("--- a bell with nobody near it, in the dark")
	_clear()
	for l in p.get_tree().get_nodes_in_group("loose"):
		if l.item_id == "rum": l.free()
	for l in p.get_tree().get_nodes_in_group("lamp"):
		l.remove_from_group("lamp")
	t0 = Sea.time
	var g := _guard(Vector3(2.6, 3.7, -4.0), Vector3(0, 0, 1))
	g.mood.superstition = 1.3
	var mate := _guard(Vector3(1.5, 3.7, -14.6), Vector3(0, 0, -1))
	var top := 0.0
	var left := 0.0
	for i in 60 * 60:
		await p.get_tree().physics_frame
		if i in [60 * 5, 60 * 25, 60 * 40]:
			Sim.make_noise(s.mark("bell") + Vector3.UP, "bell", null)
		top = maxf(top, g.fear)
		left = maxf(left, g.position.distance_to(g.post))
		if g.fear > 0.6 and i % 300 == 0:
			print("   %5.1f  fear %.2f, %s, %.0f m from post, %.0f m from mate" % [Sea.time - t0, g.fear, g.mode, g.position.distance_to(g.post), g.position.distance_to(mate.position)])
	p.check(top > 0.6, "fear climbs (%.2f)" % top)
	p.check(left > 5.0, "a frightened man leaves the post (%.0f m)" % left)
