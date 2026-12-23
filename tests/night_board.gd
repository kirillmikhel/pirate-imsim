extends RefCounted
## The frigate lies alongside a crippled sloop in the real night. CASE = fight, hide, powder, cut, boat, sunk, steal.
var p
var n: Node
var s: Ship
var f: Ship
var c: ShipCaptain
var cap: Captain
var t0 := 0.0

func now() -> int: return int(Sea.time - t0)
func navy(x: Ship) -> int: return x.people().filter(func(q): return q.faction == "navy" and q.can_act()).size()
func state() -> String:
	var out := "  %4d s  %s %s gap %d grappled %s navy aboard %d crew" % [now(), c.state, Awareness.NAMES[c.awareness.level], f.global_position.distance_to(s.global_position), f.grappled != null, navy(s)]
	for id in n.crew:
		var q: Person = n.crew[id]
		out += " %s:%s" % [id.left(3), "dead" if q.dead else ("out" if q.unconscious > 0.0 else ("bound" if q.bound else ("yield" if q.get("surrendered") else str(int(q.health)))))]
	return out + " | captain %d on %s at %s" % [cap.health, cap.ship.ship_name if cap.ship else "none", s.room_at(cap.global_position) if cap.ship == s else str(cap.global_position.round())]

func run(probe) -> void:
	p = probe
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7)
	n = p.get_tree().current_scene
	s = n.ships.sloop; f = n.ships.frigate; c = n.frigate_captain; cap = Game.captain
	t0 = Sea.time
	n.capture.woke.connect(func(w): print("  %4d s  WOKE %s" % [now(), w]))
	Game.subtitle.connect(func(sp, tx, _w): if _w is Node3D and _w.global_position.distance_to(s.global_position) < 14.0: print("  %4d s    %s: %s" % [now(), sp, tx.left(50)]))
	Game.ended.connect(func(k, _f): print("  %4d s  ENDED %s" % [now(), k]))
	n.capture.woke.connect(func(_w):
		for i in 16:
			await p.wait(0.5)
			var pr: Ship = n.ships.prison
			if i in [0, 15]: print("   trace ", pr.to_local(cap.global_position).snappedf(0.1), " ", cap.ship != null, " climbing ", cap.climbing, " prison ", pr.global_position.snappedf(0.1), " cage locked ", n.things.cage_door.locked))
	c.boarding.connect(func(_s, party): print("  %4d s  BOARDING %d" % [now(), party.size()]))
	var what := OS.get_environment("CASE") if OS.has_environment("CASE") else "fight"
	print("== ", what)
	await p.wait(1.0)
	await call("_" + what)
	print(state())

func _alongside() -> void:
	s.anchor_down = false
	s.sail_damage = 0.95
	f.anchor_down = false
	n.capture._move_ship(s, Vector3(0, 0, -560), Vector3(1, 0, 0))
	n.capture._move_ship(f, Vector3(-75, 0, -546), Vector3(1, 0, 0))
	c.state = "chase"
	c._caught(s, "There she is!")
	c._quarters_at = Sea.time + 999.0
	await _log(280.0, func(): return navy(s) > 0)
	p.check(navy(s) > 0, "marines come aboard after %d s" % now())

func _log(limit: float, done: Callable) -> bool:
	var end := Sea.time + limit
	var next := 0.0
	while Sea.time < end:
		if done.call(): return true
		if Sea.time > next:
			next = Sea.time + 25.0
			print(state())
		await p.get_tree().physics_frame
	return false

func _fight() -> void:
	await _alongside()
	await _log(150.0, func(): return n.capture.times > 0 and not n.capture.busy or navy(s) == 0 and c.state != "board")
	await p.wait(6.0)

func _hide() -> void:
	cap.place(s.to_global(s.nav.nearest_pos(s.layout.marks.cargo_1)) + Vector3.UP * 0.05)
	await _alongside()
	await _log(150.0, func(): return n.capture.times > 0 and not n.capture.busy)
	await p.wait(6.0)

func _cut() -> void:
	await _alongside()
	s.sail_damage = 0.2
	var line: Node3D = s.get_children().filter(func(x): return x is GrappleLine)[0]
	cap.place(s.to_global(s.nav.nearest_pos(line.position)) + Vector3.UP * 0.05, line.global_position - cap.global_position)
	for q in n.crew.values(): if q.position.distance_to(cap.position) < 3.0: q.place(s.mark("lookout"))
	cap.cam.look_toward(line.global_position) if cap.cam.has_method("look_toward") else null
	await p.wait(0.4)
	print("  focus: ", cap.focus, " ", cap.focus_text, " line d ", line.global_position.distance_to(cap.chest()))
	await p.press("interact", 3.0)
	p.check(f.grappled == null, "the captain cut the grapples")
	Orders.give("make_sail")
	await _log(60.0, func(): return s.grappled == null and f.global_position.distance_to(s.global_position) > 60.0)

func _powder() -> void:
	await _alongside()
	Stim.explode(s.mark("cargo_1"), 3.0, cap)
	await _log(90.0, func(): return n.capture.times > 0 and not n.capture.busy)
	await p.wait(6.0)

func _sunk() -> void:
	s.anchor_down = false
	n.capture._move_ship(s, Vector3(-250, 0, 60), Vector3(-1, 0, 0))
	for i in 7:
		s.breach(s.to_global(Vector3(2.0, -0.8, -5.0 + i * 1.6)), 1.6)
	print("  ", state())
	await _log(200.0, func(): return s.gone)
	p.check(s.gone, "she is gone after %d s; captain swimming %s" % [now(), cap.swimming])
	var b: Ship = n.ships.rowboat
	print("  rowboat %d m away, gone %s, towed %s" % [b.global_position.distance_to(cap.global_position), b.gone, b.towed_by])
	await p.wait(20.0)
	for id in n.crew:
		var q: Person = n.crew[id]
		print("  ", id, " dead ", q.dead, " swimming ", q.swimming, " ship ", q.ship.ship_name if q.ship else "none", " d ", int(q.global_position.distance_to(b.global_position)))

func _steal() -> void:
	var pr: Ship = n.ships.prison
	for q in pr.people():
		if q.faction == "navy": q.unconscious = 9999.0
	cap.go_aboard(pr); cap.place(pr.mark("helm") + Vector3.UP * 0.05)
	for id in n.crew:
		n.crew[id].go_aboard(pr); n.crew[id].place(pr.to_global(pr.nav.nearest_pos(pr.layout.marks.sails + Vector3(1, 0, 1))) + Vector3.UP * 0.05)
	await p.wait(3.0)
	pr.cut_cable()
	print("  player ship ", Game.player_ship.ship_name, " home ", n.crew.pilot.home.ship_name, " captain station ", pr.has_node("Station_helm"))
	Orders.give("steer", "all", null, Vector3(-200, 0, -600))
	await p.wait(2.0)
	Orders.give("make_sail")
	var from := pr.global_position
	for i in 8:
		await p.wait(15.0)
		print("  %4d s  %.1f m/s sail %.2f/%.2f moved %d aground %s hands %.2f duties %s" % [now(), pr.speed, pr.sail_set, pr.sail_order, pr.global_position.distance_to(from), pr.aground, pr.crew_factor(), n.crew.values().map(func(q): return q.duty)])
	p.check(pr.speed > 1.5 or pr.global_position.distance_to(from) > 80.0, "the prison ship is under way with four hands")
