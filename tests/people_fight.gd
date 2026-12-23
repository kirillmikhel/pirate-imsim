extends RefCounted
## Fights over several seeds: one trained fighter against one, two and three, and against a musket.
var p
var s: Ship

func run(probe) -> void:
	p = probe
	var night = p.get_tree().current_scene
	s = night.ships.prison
	for x in [night.story, night.schedule, night.ledger, night.shore_boat]:
		x.set_physics_process(false)
	for n in p.get_tree().get_nodes_in_group("person"):
		if n is Npc: n.queue_free()
	await p.wait(0.3)
	var one := await _series("one guard", ["guard"], 8)
	var two := await _series("two guards", ["guard", "guard"], 8)
	var officer := await _series("the lieutenant", ["officer"], 5)
	var marine := await _series("a marine with a musket", ["marine"], 5)
	var cook := await _series("the cook", ["cook"], 5)
	p.check(one >= 3 and one <= 8, "a fair fight one against one (%d of 8)" % one)
	p.check(two <= 2, "two at once usually beat a trained fighter (%d of 8 won)" % two)
	p.check(cook >= 4, "the cook does not want to die (%d of 5)" % cook)
	print("   lieutenant %d of 5, marine %d of 5" % [officer, marine])

func _series(what: String, roles: Array, n: int) -> int:
	var won := 0
	var times := 0.0
	var gave := {"dead": 0, "surrendered": 0, "fled": 0}
	var hp := 0.0
	var gap := 9.0
	for i in n:
		seed(100 + i * 17)
		var hero := Npc.make("crew", s, Vector3(2.6, 3.7, -3.0), "Hero")
		hero.nerve = 5.0
		hero.position = Vector3(2.6, 3.75, -3.0)
		var foes: Array = []
		for k in roles.size():
			var f := Npc.make(roles[k], s, Vector3(2.6 - k * 1.5, 3.7, 1.8), "Foe %d" % k)
			f.position = Vector3(2.6 - k * 1.5, 3.75, 1.8)
			foes.append(f)
		for f: Npc in foes:
			f.perception.recognise(hero)
		hero.perception.recognise(foes[0])
		var last := [-9.0]
		var least := [9.0]
		hero.hurt.connect(func(_a: float, _b: Node) -> void:
			least[0] = minf(least[0], Sea.time - last[0])
			last[0] = Sea.time)
		var t0 := Sea.time
		var fled := {}
		while Sea.time - t0 < 50.0 and hero.can_act() and foes.any(func(f: Npc) -> bool: return f.can_act() and not f.surrendered and not fled.has(f)):
			for f: Npc in foes:
				if f.mode == "flee" and f.global_position.distance_to(hero.global_position) > 6.0: fled[f] = true
			if not is_instance_valid(hero.foe):
				for f: Npc in foes:
					if f.can_act() and not f.surrendered: hero.perception.recognise(f)
			await p.get_tree().physics_frame
		times += Sea.time - t0
		gap = minf(gap, least[0])
		if hero.can_act():
			won += 1
			hp += hero.health
		for f: Npc in foes:
			if f.dead: gave.dead += 1
			elif f.surrendered: gave.surrendered += 1
			elif fled.has(f): gave.fled += 1
			f.free()
		hero.free()
		await p.get_tree().physics_frame
	print("   against %-24s won %d of %d, mean %.0f s, health left %.0f, foes: %s, closest blows %.2f s apart" % [what, won, n, times / n, hp / maxi(won, 1), gave, gap])
	return won
