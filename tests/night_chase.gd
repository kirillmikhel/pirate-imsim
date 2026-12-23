extends RefCounted
## The chase in the REAL night, played through keys and spoken orders. CASE = run (sail sensibly for the free port), reef, wind,
## dark, decoy, cable, still. Without CASE: run. Prints a log of the gap, every shot and every call, and how it ended.
var n: Node
var s: Ship
var f: Ship
var c: ShipCaptain
var t0 := 0.0
var p
var first := {}                    ## milestone -> seconds
var shots := 0
var hits := 0
var tense := 0
var calls := {}
var pilot: ShipPilot
var goal := Vector3.ZERO
var way: Array = []
var straight := false              ## steer by hand for the mark: the careful pilot never takes a reef

func now() -> int:
	return int(Sea.time - t0)

func mark(k: String, more := "") -> void:
	if not first.has(k):
		first[k] = now()
		print("  %4d s  %s %s  gap %d" % [now(), k, more, gap()])

func gap() -> int:
	return int(f.global_position.distance_to(s.global_position))

func run(probe) -> void:
	p = probe
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7)
	n = p.get_tree().current_scene
	s = n.ships.sloop
	f = n.ships.frigate
	c = n.frigate_captain
	pilot = ShipPilot.new(s)
	t0 = Sea.time
	c.state_changed.connect(func(st): print("  %4d s  frigate: %s  gap %d" % [now(), st, gap()]))
	c.level_changed.connect(func(l, b): print("  %4d s  level %d->%d" % [now(), b, l]); if l == 3: tense += 1; mark("hostile"))
	f.gun_fired.connect(func(g): shots += 1; print("  %4d s  FIRES %s  gap %d" % [now(), g, gap()]))
	s.struck.connect(func(w): hits += 1; print("  %4d s  HIT %s  sails %.2f holes %d" % [now(), w, s.sail_damage, s.holes.size()]))
	c.guns_warning.connect(func(_a, _b): tense += 1)
	c.rocket.connect(func(o): tense += 1; print("  %4d s  ROCKET %d m from us, gap %d" % [now(), o.distance_to(s.global_position), gap()]))
	World.it.weather.moon_cloud_warned.connect(func(_s): print("  %4d s  cloud toward the moon" % now()))
	c.challenge.connect(func(o, tx): print("  %4d s  hail: %s" % [now(), tx]) if o == s else null)
	Game.subtitle.connect(_heard)
	var what := OS.get_environment("CASE") if OS.has_environment("CASE") else "run"
	print("== ", what)
	await call("_" + what)
	print("  end %d s: gap %d, frigate %s/%s, shots %d, hits %d, tense %d, sails %.2f, holes %d, flood %.2f, calls %s" % [now(), gap(), c.state, Awareness.NAMES[c.awareness.level], shots, hits, tense, s.sail_damage, s.holes.size(), s.flood_total(), calls])

func _heard(speaker: String, text: String, who: Node3D) -> void:
	if who is Crew:
		calls[speaker] = calls.get(speaker, 0) + 1
		print("  %4d s    %s: %s" % [now(), speaker, text])

## Walk to the helm and take it with the act key; if the way is barred, say so.
func _take_helm() -> void:
	var cap := Game.captain
	var st: Node3D = s.get_node("Station_helm")
	cap.place(s.mark("helm") + s.global_basis.z * 0.2 + Vector3.UP * 0.05)
	await p.wait(0.3)
	await p.press("interact", 0.2)
	await p.wait(0.3)
	if cap.at_station == "":
		print("  (helm not taken by key: focus ", cap.focus, "; ", cap.focus_text, ")")
		st.interact(cap)
	p.check(cap.at_station == "helm", "the captain has the helm")

func _leave(lights := true) -> void:
	await p.wait(3.0)
	await _take_helm()
	if not lights:
		Orders.give("douse_lights")
	Orders.give("weigh_anchor")
	await p.wait(1.0)
	Orders.give("make_sail")
	await p.wait(6.0)
	Orders.give("make_sail")
	p.check(await p.until(func(): return not s.anchor_down, 60.0), "anchor up after %d s" % now())

## One tick of a scripted helmsman who only turns the wheel (A/D); sails and sheets are the crew's.
func _steer(to: Vector3) -> float:
	var want := s.sail_order
	var was := [s.rudder_order, s.sail_trim, s._since_trim]
	var left := Vector2(to.x - s.global_position.x, to.z - s.global_position.z).length()
	if straight:
		pilot.hold(ShipPilot.yaw_of(to - s.global_position), want)
	else:
		pilot.steer_to(to, 1.0 / 60.0, want)
	var r := s.rudder_order
	s.rudder_order = was[0]            # only the wheel in the captain's hands may move her
	s._trim = was[1]
	s._since_trim = was[2]
	for a in [["left", r < s._rudder - 0.06], ["right", r > s._rudder + 0.06]]:
		if a[1]: Input.action_press(a[0])
		else: Input.action_release(a[0])
	return left

func _sail(points: Array, limit: float, each := Callable(), done := Callable()) -> bool:
	way = points.duplicate()
	var next := 0.0
	var start := Sea.time
	while Sea.time - start < limit and not s.gone:
		if _steer(way[0]) < 40.0 and way.size() > 1:
			way.remove_at(0)
		await p.get_tree().physics_frame
		if each.is_valid(): each.call()
		if gap() < 60: mark("under 60 m")
		if s.aground: mark("aground")
		if Sea.time - start >= next:
			next += 20.0
			print("  %4d s  gap %4d  %s/%s frigate %s %.1f m/s%s | sloop %s %.1f m/s wind %d sails %.2f trim %.2f/%.2f" % [now(), gap(), c.state, Awareness.NAMES[c.awareness.level], Vector2(f.global_position.x, f.global_position.z).round(), f.speed, " AGROUND" if f.aground else "", Vector2(s.global_position.x, s.global_position.z).round(), s.speed, s.wind_angle(), s.sail_set, s.sail_trim, ShipSailing.best_trim(s.wind_angle())])
		if done.is_valid() and done.call():
			return true
		if way.size() == 1 and s.global_position.distance_to(way[0]) < 45.0:
			return true
	return false

func _bell() -> void:
	Sim.make_noise(n.ships.prison.mark("bell"), "bell", n.ships.prison)

const PORT := Vector3(-610, 0, 300)
const PAST := Vector3(395, 0, -575)

## Lie still, lights on: nothing should happen.
func _still() -> void:
	await p.wait(90.0)
	p.check(c.awareness.level == 0 and c.watching == null, "a lit sloop at anchor is left alone (meter %.2f)" % c.awareness.meter)

## Close past the prison ship with lamps lit, alarm raised, then home by the shortest safe way.
func _run() -> void:
	await _leave()
	await _sail([PAST], 90.0)
	_bell()
	mark("bell")
	var ok: bool = await _sail([Vector3(150, 0, -450), PORT], 420.0)
	p.check(ok and not s.gone, "home at the free port")
	p.check(first.has("hostile"), "hunted on the way")

func _escaped() -> bool:
	return c.awareness.level < 2 and first.has("hostile")

func _dump(to: Vector3) -> void:
	mark("dumping")
	for i in 5:
		if s.load_tons > 0.0:
			Orders.give("dump_cargo")
			await _sail([to], 7.0)
	print("  %4d s  draft %.2f, %.1f t left" % [now(), s.draft(), s.load_tons])

## Down the seaward side of the reef till she has come round its tip, then over it, where she cannot follow.
func _reef() -> void:
	await _leave()
	await _sail([Vector3(320, 0, -520)], 60.0)
	_bell()
	await _sail([Vector3(290, 0, -470), Vector3(180, 0, -330), Vector3(240, 0, -200), Vector3(120, 0, -300), Vector3(240, 0, -180), Vector3(100, 0, -300)], 200.0, Callable(), func(): return f.global_position.z < -430.0)
	await _dump(Vector3(-100, 0, -330))
	await _sail([Vector3(290, 0, -215)], 90.0, Callable(), func(): return gap() < 230)
	mark("crossing the reef")
	Orders.give("douse_lights")
	var least := [99.0]
	straight = true
	var over := await _sail([Vector3(425, 0, -205)], 90.0, func(): least[0] = minf(least[0], Sea.depth(s.global_position.x, s.global_position.z)))
	straight = false
	print("  %4d s  east of the reef: %s, least depth %.1f, draft %.2f, gap %d, at %s" % [now(), over, least[0], s.draft(), gap(), s.global_position.round()])
	p.check(over and least[0] < 5.0 and not first.has("aground"), "she went over the reef itself, not round it")
	var ok: bool = await _sail([Vector3(425, 0, -60), Vector3(420, 0, 100), Vector3(250, 0, 138), PORT], 400.0, Callable(), _escaped)
	p.check(ok and not s.gone, "over the reef and away")

## Same reef, but by the book: throw the cargo over, mark the far side, let the pilot take her.
func _pilotreef() -> void:
	await _leave()
	await _sail([Vector3(320, 0, -520)], 60.0)
	_bell()
	await _dump(Vector3(300, 0, -380))
	await _sail([Vector3(290, 0, -330)], 60.0)
	Game.captain.leave_station()
	Orders.give("steer", "all", null, Vector3(440, 0, -200))
	mark("pilot told")
	var least := 99.0
	var end := Sea.time + 120.0
	while Sea.time < end and s.global_position.x < 415.0:
		await p.get_tree().physics_frame
		least = minf(least, Sea.depth(s.global_position.x, s.global_position.z))
	print("  %4d s  %s least depth %.1f aground %s" % [now(), s.global_position.round(), least, s.aground])
	p.check(s.global_position.x >= 410.0 and least < 4.0 and not s.aground, "the pilot took her over the reef")

func _wind() -> void:
	await _leave()
	await _sail([Vector3(330, 0, -560)], 60.0)
	_bell()
	await _dump(Vector3(150, 0, -600))
	await _sail([Vector3(-420, 0, -560)], 240.0, Callable(), func(): return gap() > 560)
	Orders.give("douse_lights")
	mark("lights out")
	var ok: bool = await _sail([Vector3(-420, 0, -560), PORT], 300.0, Callable(), _escaped)
	p.check(ok and not s.gone, "away upwind")

func _dark() -> void:
	await _leave()
	await _sail([Vector3(330, 0, -560)], 60.0)
	_bell()
	await _sail([Vector3(0, 0, -600)], 200.0, Callable(), func(): return not f.anchor_down)
	Orders.give("douse_lights")
	mark("lights out")
	await _sail([Vector3(-60, 0, -640)], 60.0, Callable(), func(): return not c.seeing(s))
	mark("out of sight")
	var ok: bool = await _sail([Vector3(-150, 0, -250), PORT], 400.0, Callable(), _escaped)
	p.check(ok and not s.gone, "lost her in the dark")

func _decoy() -> void:
	await _leave()
	await _sail([Vector3(330, 0, -560)], 60.0)
	_bell()
	await _sail([Vector3(0, 0, -600)], 200.0, Callable(), func(): return not f.anchor_down)
	Orders.give("douse_lights")
	await p.wait(3.0)
	var b: Ship = n.ships.rowboat
	for l in b.get_children():
		if l is Lamp: l.set_lit(true)
	b.set_adrift()
	mark("decoy lit and adrift")
	var ok: bool = await _sail([Vector3(-150, 0, -250), PORT], 400.0, Callable(), func(): return c.dismissed.has(b) or _escaped())
	mark("fooled" if c.dismissed.has(b) else "lost")
	p.check(ok and not s.gone and gap() > 250, "the lit boat buys time")

func _cable() -> void:
	var pr: Ship = n.ships.prison
	await p.wait(3.0)
	var from := pr.global_position
	for q in pr.people():
		if q is Npc: q.unconscious = 9999.0
	pr.cut_cable()
	var got: bool = await p.until(func(): return pr.aground, 200.0)
	p.check(got, "she drifts %d m in %d s and grounds" % [from.distance_to(pr.global_position), now()])
