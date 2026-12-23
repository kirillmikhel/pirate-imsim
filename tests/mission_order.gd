extends RefCounted
## The false transfer: refused without the coat, the word or a navy flag in sight; agreed with all of them.
func run(p) -> void:
	var h := MissionHelp.new(p)
	await p.wait(0.5)
	var c := h.c
	var ho: Handover = h.n.things.handover
	p.check(ho.prompt_for(c) == "", "no order, nothing to present")
	p.check(await _chest(p, h), "the sea chest holds a coat and the forged order")
	c.clothes = "pirate"
	p.check(ho.doubt(c) != "", "refused in pirate clothes")
	c.clothes = "navy"
	p.check(ho.doubt(c).contains("word"), "refused without tonight's word")
	Kit.learn(c, "signal_tonight")
	var sloop: Ship = h.n.ships.sloop
	sloop.global_position = h.prison.global_position + Vector3(0, 0, 30)
	await p.wait(0.2)
	p.check(ho.doubt(c).contains("flag"), "refused with a strange sloop alongside")
	h.n._flag(sloop, "navy")
	for l in p.get_tree().get_nodes_in_group("lamp"):
		if sloop.is_ancestor_of(l): l.set_lit(false)
	p.check(ho.doubt(c) == "", "nothing contradicts it now (" + ho.doubt(c) + ")")
	ho.used_by(c)
	p.check(await p.until(func(): return h.n.things.cage_door.open, 60.0), "the guard opens the cage")
	p.check(not h.n.prisoner.bound, "and he is yours")

func _chest(p, h: MissionHelp) -> bool:
	await h.at(h.n.ships.sloop, Vector3(-1.0, -1.1, 6.4))
	return await h.use(h.n.things.sloop_chest, "search") and Kit.has(h.c, "transfer_order") and Kit.has(h.c, "navy_coat")
