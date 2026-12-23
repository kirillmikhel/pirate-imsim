extends RefCounted
## Objects by the rules of signals and materials: bell, lamps, rum, stove, powder, cable, planks, doors and sound.
func run(p) -> void:
	var h := MissionHelp.new(p)
	h.quiet()
	await p.wait(0.5)
	var t: Dictionary = h.n.things
	var c := h.c
	var heard := {"bell": 0}
	Sim.noise.connect(func(e): heard[e.kind] = heard.get(e.kind, 0) + 1)
	await h.at(h.prison, Vector3(0.0, 3.7, 4.6))
	c.sneaking = false
	p.check(t.bell.ring(c) and heard.bell == 1, "the bell rings")
	t.bell.cut(c)
	await p.wait(2.0)
	p.check(not t.bell.ring(c) and heard.bell == 1, "not after its rope is cut")
	p.check(not t.bell.oddity().is_empty(), "and the cut rope can be noticed")
	var said := {}
	t.signal_lamps.sent.connect(func(w, _b, r): said.what = w; said.right = r)
	await h.at(h.prison, Vector3(3.0, 4.9, 14.6))
	p.check(await h.use(t.signal_lamps, "do not know") and said.right == false, "a wrong lamp signal without the book")
	Kit.learn(c, "signal_tonight")
	p.check(await h.use(t.signal_lamps, "all is well") and said.right, "the right one with it")
	# noise and doors
	var a: float = h.prison.sound_loss(h.prison.mark("cell_guard"), h.prison.mark("cook"))
	t.cell_hatch.set_open(true)
	p.check(h.prison.sound_loss(h.prison.mark("cell_guard"), h.prison.mark("cook")) < a, "an open hatch lets sound through")
	# an accident beside the stove
	await h.at(h.prison, Vector3(3.0, 0.95, -4.8))
	p.check(await h.use(t.rum_1, "bottle") and Kit.has(c, "rum"), "rum fills a bottle")
	t.rum_1.spill()
	await p.wait(0.3)
	t.stove.used_by(c)
	p.check(await p.until(func(): return p.get_tree().get_nodes_in_group("reactive").any(func(r): return r is Reactive and r.burning), 6.0), "embers light the spilt rum")
	await h.at(h.prison, Vector3(-1.5, 3.7, 2.6))
	c.health = 100.0
	# powder
	var holes := h.prison.holes.size()
	t.powder_4.stuff.receive_stim(Stim.FIRE, 1.0, t.powder_4.global_position, c)
	await p.wait(1.0)
	p.check(t.powder_4.stuff.spent and t.powder_5.stuff.spent and h.prison.holes.size() > holes, "one keg sets off its neighbour and opens the hull (%d holes)" % h.prison.holes.size())
	# the cable
	await h.at(h.prison, Vector3(0.0, 3.7, -13.6))
	p.check(await h.use(t.cable_winch, "cut") and not h.prison.anchor_down, "the cable is cut")
	p.check(t.cable_bow.interact_prompt(c) == "", "and there is only one cable")
