extends RefCounted
## Run with tests/shipsim_sea.tscn. The guard frigate against a sloop: what gets away, what does not, and why.
const Lib = preload("res://tests/shipsim_lib.gd")
const HOME := Vector3(-600, 0, 300)
var n: Node3D
var log_t := 0.0
func run(p) -> void:
	n = Lib.clear(p)
	seed(11)
	Sim.set_physics_process(false)
	var only := OS.get_environment("CASE")
	for c in ["straight", "windward", "reef", "dark", "decoy", "cargo", "bait", "blind", "adrift"]:
		if only == "" or only == c:
			await call(c, p)

func _frigate(at: Vector3, heading: Vector3, hunting: Ship = null) -> ShipCaptain:
	var f := Lib.ship(n, "frigate", at, heading, "navy")
	f.flag = "navy"
	for m in ["lamp_stern", "lamp_main"]:
		Lamp.make(f, f.layout.marks[m], 9.0)
	var c := ShipCaptain.new()
	f.add_child(c)
	c.home = World.PLACES.frigate_anchor
	if hunting:
		c.state = "chase"
		c.quarry = hunting
		c.alarm = true
		c.foes[hunting] = true
		c.awareness.force(Awareness.HOSTILE, hunting.global_position)
		f._sail = 1.0
		f.speed = 7.0
	return c

func _sloop(at: Vector3, heading: Vector3, tons := 0.0) -> Ship:
	var s := Lib.ship(n, "sloop", at, heading, "free")
	s.load_cargo(tons)
	s._sail = 1.0
	s.sail_set = 1.0
	s.speed = 7.0
	Lamp.make(s, s.layout.marks.lamp_stern, 9.0, false)
	return s

func _end(c: ShipCaptain, others: Array) -> void:
	c.ship.free()
	for o in others:
		if is_instance_valid(o): o.free()
	for f in n.get_tree().get_nodes_in_group("floating_cargo"):
		f.free()
	Sim.ambient_light = 0.12
	Sim.fog = 0.0

## Follow the action until `until` returns true. Prints a line now and then.
func _play(p, c: ShipCaptain, s: Ship, seconds: float, steer: Callable, until: Callable) -> bool:
	var t0 := Sea.time
	var next := 0.0
	while Sea.time - t0 < seconds:
		steer.call(Sea.time - t0)
		await p.get_tree().physics_frame
		if Sea.time - t0 >= next:
			next += 10.0 if OS.has_environment("CASE") else 30.0
			print("     %3d s  %s  gap %4d m  %s/%s  frigate %.1f m/s at %d deg%s  sloop %.1f sails %d%% shots %d" % [Sea.time - t0, Vector2(c.ship.global_position.x, c.ship.global_position.z).round(), c.ship.global_position.distance_to(s.global_position), c.state, Awareness.NAMES[c.awareness.level], c.ship.speed, c.ship.wind_angle(), " AGROUND" if c.ship.aground else "", s.speed, 100 - s.sail_damage * 100, c._shots])
		if until.call():
			return true
	return false

func straight(p) -> void:
	print("-- running before the wind: she catches you")
	var s := _sloop(Vector3(-600, 0, -50), Vector3(1, 0, -0.2))
	var c := _frigate(Vector3(-760, 0, -50), Vector3(1, 0, -0.2), s)
	Sea.terrain = func(_x, _z): return -30.0
	var pilot := ShipPilot.new(s)
	var t0 := Sea.time
	var caught := await _play(p, c, s, 260.0, func(_t): pilot.hold(ShipPilot.yaw_of(Vector3(1, 0, -0.2))), func(): return c.state == "board")
	p.check(caught, "grappled after %.0f s, sail damage %.2f, holes %d, shots %d" % [Sea.time - t0, s.sail_damage, s.holes.size(), c._shots])
	Sea.terrain = Lib.terrain
	_end(c, [s])

func windward(p) -> void:
	print("-- close to the wind")
	var s := _sloop(Vector3(700, 0, 0), Lib.off_wind(48))
	var c := _frigate(Vector3(860, 0, 60), Lib.off_wind(64), s)
	var pilot := ShipPilot.new(s)
	Sea.terrain = func(_x, _z): return -30.0
	var away := await _play(p, c, s, 420.0, func(_t): pilot.steer_to(Vector3(-900, 0, 0), 1.0 / 60.0), func(): return c.awareness.level < Awareness.HOSTILE)
	var gap := c.ship.global_position.distance_to(s.global_position)
	p.check(away or gap > 320.0, "beating to windward leaves her behind: gap %.0f m, hits on the sails %.2f, shots %d" % [gap, s.sail_damage, c._shots])
	Sea.terrain = Lib.terrain
	_end(c, [s])

func reef(p) -> void:
	print("-- over the reef, light")
	var s := _sloop(Vector3(450, 0, -190), Vector3(-0.75, 0, 0.66), 10.0)
	var c := _frigate(Vector3(590, 0, -200), Vector3(-0.6, 0, 0.8), s)
	var pilot := ShipPilot.new(s)
	var over := [false]
	await _play(p, c, s, 240.0, func(t):
		if t > 6.0 and not s.cargo.is_empty(): s.jettison(1)
		if s.global_position.x < 290.0: over[0] = true
		pilot.hold(ShipPilot.yaw_of(Vector3(-0.75, 0, 0.66))), func(): return c.awareness.level < Awareness.HOSTILE)
	var gap := c.ship.global_position.distance_to(s.global_position)
	p.check(over[0] and (gap > 350.0 or c.ship.aground), "dumped cargo and crossed; she went round or stuck (aground %s), gap %.0f m" % [c.ship.aground, gap])
	_end(c, [s])

func dark(p) -> void:
	print("-- go dark and turn")
	var s := _sloop(Vector3(-100, 0, -500), Vector3(-0.5, 0, -0.75))
	Sim.ambient_light = 0.07
	var c := _frigate(Vector3(170, 0, -420), Vector3(-0.5, 0, -0.9), s)
	var pilot := ShipPilot.new(s)
	var lost_at := [-1.0]
	var up := ShipPilot.yaw_of(-Sea.wind_dir)
	var gone := await _play(p, c, s, 420.0, func(t):
		if c.awareness.level < Awareness.HOSTILE and lost_at[0] < 0.0 : lost_at[0] = t
		if not c.seeing(s): s.sail_set = 0.55; pilot.steer_to(Vector3(-700, 0, -100), 1.0 / 60.0, 0.55)
		else: pilot.hold(up - deg_to_rad(52), 1.0), func(): return c.state == "home")
	p.check(gone, "lost her after %.0f s, she searched and went home, gap %.0f m" % [lost_at[0], c.ship.global_position.distance_to(s.global_position)])
	print("     report would hold: ", c.read_traits)
	_end(c, [s])

func decoy(p) -> void:
	print("-- lit boat adrift")
	var s := _sloop(Vector3(-200, 0, -300), Vector3(-0.4, 0, 0.9))
	Sim.ambient_light = 0.07
	var c := _frigate(Vector3(60, 0, -420), Vector3(-0.6, 0, 0.8), s)
	var pilot := ShipPilot.new(s)
	var b := Rowboat.create(n, s.global_position - s.forward_flat() * 14.0, s.forward_flat())
	b.tow_behind(s)
	var got := [false, false]
	c.state_changed.connect(func(st): if st == "investigate": got[0] = true)
	await _play(p, c, s, 300.0, func(t):
		if t > 12.0 and b.towed_by:
			b.get_children().filter(func(x): return x is Lamp)[0].set_lit(true)
			b.set_adrift()
		if t > 12.0: pilot.steer_to(Vector3(-600, 0, -350), 1.0 / 60.0, 0.6)
		else: pilot.hold(ShipPilot.yaw_of(Vector3(-0.4, 0, 0.9)))
		if c.dismissed.has(b): got[1] = true, func(): return got[1])
	p.check(got[0] and got[1], "she goes to the light, finds it empty; sloop is %.0f m away" % c.ship.global_position.distance_to(s.global_position))
	_end(c, [s, b])

func cargo(p) -> void:
	print("-- cargo tempts her")
	var s := _sloop(Vector3(-300, 0, 150), Vector3(-0.1, 0, -1), 5.0)
	var c := _frigate(Vector3(-280, 0, 330), Vector3(-0.1, 0, -1), s)
	var pilot := ShipPilot.new(s)
	var stopped := [false]
	c.state_changed.connect(func(st): if st == "salvage": stopped[0] = true)
	await _play(p, c, s, 90.0, func(t):
		if t > 2.0 and not s.cargo.is_empty(): s.jettison(1)
		pilot.hold(ShipPilot.yaw_of(Vector3(-0.1, 0, -1))), func(): return false)
	p.check(stopped[0] and c.ship.global_position.distance_to(s.global_position) > 230.0, "she stops for the barrels; gap grew from 180 to %.0f m" % c.ship.global_position.distance_to(s.global_position))
	_end(c, [s])

func bait(p) -> void:
	print("-- baited onto the reef on a black night")
	Sim.ambient_light = 0.03
	Sim.fog = 0.25
	var s := _sloop(Vector3(180, 0, -230), Vector3(1, 0, 0.1))
	var c := _frigate(Vector3(80, 0, -250), Vector3(1, 0, 0.1), s)
	var pilot := ShipPilot.new(s)
	var stuck := await _play(p, c, s, 90.0, func(_t): pilot.hold(ShipPilot.yaw_of(Vector3(1, 0, 0.1))), func(): return c.ship.aground)
	p.check(stuck, "she cannot see the reef (sees %.0f m) and runs aground" % c.pilot.see_reef)
	var freed := await _play(p, c, s, 260.0, func(_t): pilot.hold(ShipPilot.yaw_of(Vector3(1, 0, 0.1))), func(): return not c.ship.aground)
	print("     hauled off again: ", freed, ", holes ", c.ship.holes.size())
	_end(c, [s])

func blind(p) -> void:
	print("-- nobody at the lookout")
	var s := _sloop(Vector3(100, 0, -300), Vector3(-1, 0, 1))
	var c := _frigate(Vector3(280, 0, -500), Vector3(-1, 0, 0.7), null)
	var a: float = c.eyes.range_to(s)
	var cook := Lib.hand(c.ship, "helm")
	c.ship.man("helm", cook)
	await p.wait(0.6)
	p.check(c.eyes.range_to(s) < a * 0.3, "sight falls from %.0f to %.0f m" % [a, c.eyes.range_to(s)])
	cook.dead = true
	await p.wait(0.6)
	p.check(c.eyes.range_to(s) == 0.0 and not c.command_alive(), "a dead ship sees nothing")
	_end(c, [s])

func adrift(p) -> void:
	print("-- identity")
	for case in ["own flag", "true signal", "changed flag", "pirates on deck", "unlit stranger", "no answer"]:
		var s := Lib.ship(n, "sloop", Vector3(-300, 0, -600), Vector3(1, 0, 0), "free")
		s.anchor_down = true
		var lamp := Lamp.make(s, s.layout.marks.lamp_stern, 9.0, case != "unlit stranger")
		s.flag = "navy" if case != "unlit stranger" else "none"
		var c := _frigate(Vector3(-300, 0, -500 if case != "pirates on deck" else -550), Vector3(-1, 0, 0))
		c.ship.anchor_down = true
		if case == "pirates on deck":
			Lib.hand(s, "sails", "crew")
		var asked := [0]
		c.challenge.connect(func(_t, _x): asked[0] += 1)
		var t0 := Sea.time
		await p.until(func(): return asked[0] > 0 or c.awareness.level >= 2, 40.0)
		var t1 := Sea.time - t0
		match case:
			"own flag":
				p.check(c.hail("navy", s) and c.awareness.level == 0, "asked after %.0f s, the lie holds" % t1)
				await p.wait(80.0 + 20.0)
				p.check(asked[0] > 1, "but they ask again")
			"true signal":
				p.check(c.hail("signal_tonight", s), "asked after %.0f s, true signal passes" % t1)
				await p.wait(60.0)
				p.check(c.awareness.level == 0, "and she stays calm")
			"changed flag":
				s.set_flag("merchant")
				await p.wait(2.0)
				p.check(c.awareness.level == 3, "a flag changed in plain sight makes her hostile")
			"pirates on deck":
				await p.wait(5.0)
				p.check(c.awareness.level == 3, "pirates under a navy flag are seen through up close")
			"unlit stranger":
				p.check(c.awareness.level >= 1, "an unlit ship is suspicious (%s after %.0f s, asked %d)" % [Awareness.NAMES[c.awareness.level], t1, asked[0]])
			"no answer":
				await p.until(func(): return c.awareness.level == 3, 60.0)
				p.check(c.awareness.level == 3 and asked[0] == 2, "silence: asked twice, hostile after %.0f s" % (Sea.time - t0))
				var fired := [false]
				c.ship.gun_fired.connect(func(_g): fired[0] = true)
				await p.until(func(): return fired[0], 30.0)
				var t2 := Sea.time
				await p.until(func(): return not c.ship.anchor_down, 100.0)
				print("     fires from her anchor: %s, anchor up after %.0f s more" % [fired[0], Sea.time - t2])
		_end(c, [s])
