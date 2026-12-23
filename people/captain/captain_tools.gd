class_name CaptainTools extends Node
## The captain's tools. One grammar for all: LMB uses, holding RMB aims (or blocks, or is the second use).

const RELOAD := 8.0
const TRAIL_PER_CHARGE := 10.0                 ## metres of trail from one flask charge
const NEEDS := {"lantern": "lantern", "hook": "hook", "powder": "powder", "cutlass": "cutlass", "pistol": "pistol", "rum": "rum"}
var c: Captain
var lantern: HandLantern
var line: HookLine
var _load := RELOAD                            ## seconds of reloading done
var _reload_sound := 0.0
var _pour_left := 0.0
var _last_grain := Vector3.INF
var _newest: PowderGrain
var _whistle := -1.0
var _flight := {}                              ## hook on its way {left, target}
var _arc: MultiMeshInstance3D
var _busy := 0.0
var _shown := "none"

func setup(captain: Captain) -> void:
	c = captain
	_make_arc()
	_refresh_lantern.call_deferred()

func tick(delta: float, control: bool) -> void:
	_busy = maxf(0.0, _busy - delta)
	_keep_true()
	_fly_hook(delta)
	_reload(delta, control)
	c.reload_progress = clampf(_load / RELOAD, 0.0, 1.0) if c.items.get("shot", 0) > 0 or _load >= RELOAD else 0.0
	_arc.visible = false
	if not control:
		_whistle = -1.0
		return
	_keys(delta)
	if c.climbing or c.carrying or c.staggered > 0.0 or c.cam.first_person() or not c.hands._active.is_empty():
		return
	var click := Input.is_action_just_pressed("attack") and c.cam.just_captured <= 0.0 and _busy <= 0.0
	match c.tool:
		"lantern":
			if c.aiming:
				_show_arc()
			if click and c.aiming:
				_throw("lantern")
			elif click:
				toggle_lantern()
		"rum":
			if c.aiming:
				_show_arc()
			if click and c.aiming:
				_throw("rum")
			elif click:
				_offer_or_place()
		"hook":
			if click:
				_hook()
		"powder":
			if Input.is_action_pressed("attack") and c.cam.just_captured <= 0.0:
				_pour()
			else:
				_last_grain = Vector3.INF
			if Input.is_action_just_pressed("aim"):
				_lay_charge()
		"pistol":
			if click:
				_shoot()

func _keys(delta: float) -> void:
	for i in (0 if c.being_asked() else Captain.TOOLS.size()):
		if Input.is_action_just_pressed("tool_%d" % (i + 1)):
			choose("none" if c.tool == Captain.TOOLS[i] else Captain.TOOLS[i])
	if not c.cam.spyglass and not c.being_asked():
		if Input.is_action_just_pressed("tool_next"): _cycle(1)
		if Input.is_action_just_pressed("tool_prev"): _cycle(-1)
	if Input.is_action_just_pressed("lantern"):
		toggle_lantern()
	# a short breath lures one man, a long one calls the crew
	if Input.is_action_just_pressed("whistle") and c.items.get("whistle", 0) > 0 and c.dive < 0.5:
		_whistle = 0.0
	if _whistle >= 0.0:
		_whistle += delta
		if _whistle > 0.4 or not Input.is_action_pressed("whistle"):
			var loud := _whistle > 0.4
			_whistle = -1.0
			c.model.play("whistle")
			Sim.make_noise(c.eye(), "whistle", c, 1.0 if loud else 0.35)
			c.whistled.emit(loud)

func _cycle(step: int) -> void:
	var all := ["none"] + Captain.TOOLS
	var i := all.find(c.tool)
	for k in all.size():
		i = wrapi(i + step, 0, all.size())
		if _have(all[i]):
			choose(all[i])
			return

func _have(what: String) -> bool:
	if (what == "hook" and line) or (what == "powder" and _pour_left > 0.0):
		return true
	return what == "none" or c.items.get(NEEDS[what], 0) > 0

func choose(what: String) -> void:
	if what == c.tool:
		return
	if not _have(what):
		Game.hint.emit("You have no %s." % what)
		return
	if c.carrying and what != "none":
		return
	c.tool = what
	_busy = 0.08
	_show_tool()

## Belongings can also change from outside (searched, disarmed, given): hands always show what is really there.
func _keep_true() -> void:
	if not _have(c.tool):
		c.tool = "none"
	if c.tool != _shown:
		_show_tool()
	if lantern and c.items.get("lantern", 0) <= 0:
		_lantern_gone()
	elif lantern == null and c.items.get("lantern", 0) > 0 and _busy <= 0.0:
		_refresh_lantern()

func _show_tool() -> void:
	var what: String = c.tool
	_shown = what
	c.weapon_out = what in ["cutlass", "pistol"]
	_last_grain = Vector3.INF
	c.model.set_pose("")
	c.model.hold(null if what in ["none", "lantern"] else Gear.prop({"rum": "bottle"}.get(what, what)), "R")
	c.tool_changed.emit(what)

func wants_aim() -> bool:
	return c.tool in ["lantern", "rum", "hook", "pistol"] and Input.is_action_pressed("aim") and c.carrying == null and c.staggered <= 0.0

## Hands open: what was lit goes dark.
func let_go() -> void:
	choose("none")
	if lantern and lantern.lit:
		lantern.set_lit(false)

# --- lantern ---------------------------------------------------------------------------
func _refresh_lantern() -> void:
	if c.items.get("lantern", 0) > 0 and lantern == null:
		lantern = HandLantern.new()
		lantern.holder = c
		c.model.hold(lantern, "L")

func toggle_lantern() -> void:
	_refresh_lantern()
	if lantern == null:
		Game.hint.emit("You have no lantern.")
	elif c.swimming and not lantern.lit:
		Game.hint.emit("It will not burn in the water.")
	else:
		if not lantern.lit and c.at_station == "" and not c.climbing:
			c.face(c.cam.flat_forward(), 1.0)      # the light goes where you look
		lantern.set_lit(not lantern.lit)
		Sim.make_noise(c.chest(), "sneak", c)

func _lantern_gone() -> void:
	lantern = null
	c.model.hold(null, "L")

# --- throwing ------------------------------------------------------------------------------
func _throw_start() -> Vector3:
	return c.eye() + c.cam.flat_forward() * 0.35 + c.global_basis.x * 0.2

func _throw_velocity() -> Vector3:
	return (c.cam.aim_dir() + Vector3.UP * 0.22).normalized() * 11.0

func _throw(what: String) -> void:
	if not c.spend(what):
		return
	c.model.play("throw")
	var alight := what == "lantern" and lantern != null and lantern.lit
	if what == "lantern":
		_lantern_gone()
	Thrown.throw_from(c, what, _throw_start(), _throw_velocity(), alight)
	if c.items.get(what, 0) <= 0:
		choose("none")
	_busy = 0.6

func _make_arc() -> void:
	_arc = MultiMeshInstance3D.new()
	_arc.top_level = true
	_arc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var s := SphereMesh.new()
	s.radius = 0.025
	s.height = 0.05
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.6)
	s.material = m
	mm.mesh = s
	mm.instance_count = 16
	_arc.multimesh = mm
	_arc.visible = false
	add_child(_arc)

func _show_arc() -> void:
	_arc.visible = true
	_arc.global_transform = Transform3D.IDENTITY
	var p := _throw_start()
	var v := _throw_velocity()
	var stopped := false
	for i in 16:
		if not stopped:
			for k in 3:
				v.y -= Thrown.GRAVITY * 0.025
				var hit := c.ray(p, p + v * 0.025, 1 | 2 | 8)
				p = hit.position if hit else p + v * 0.025
				if hit:
					stopped = true
					break
		_arc.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (3.0 if stopped else 1.0)), p))

# --- rum ---------------------------------------------------------------------------------------
func _offer_or_place() -> void:
	if c.focus is Person and c.focus.has_method("offer"):
		if c.focus.offer("rum", c):
			c.spend("rum")
			c.model.play("interact")
			_after_rum()
		return
	var from := c.chest()
	var to := from + c.facing() * 0.7
	var ahead := c.ray(from, to)
	var over: Vector3 = ahead.position - c.facing() * 0.15 if ahead else to
	var down := c.ray(over, over + Vector3.DOWN * 2.0)
	if down.is_empty() or not c.spend("rum"):
		return
	RumBottle.stand(c.ship if c.ship else c.get_tree().current_scene, down.position)
	Sim.make_noise(down.position, "sneak", c)
	c.model.play("interact")
	_after_rum()

func _after_rum() -> void:
	_busy = 0.5
	if c.items.get("rum", 0) <= 0:
		choose("none")

# --- hook and line ---------------------------------------------------------------------------------
func _hook() -> void:
	if not _flight.is_empty():
		return
	if line:
		if c.global_position.distance_to(line.global_position) < HookLine.REACH + 3.0:
			take_back_hook()
		else:
			Game.hint.emit("Too far to shake the hook loose.")
		return
	_busy = 0.6
	c.model.play("throw")
	Sim.make_noise(c.chest(), "sneak", c)
	# people and loose things first, then rails
	var eye := c.cam.global_position
	var hit := c.ray(eye, eye + c.cam.aim_dir() * (HookLine.REACH + 3.0), 1 | 2 | 4 | 8)
	if hit and hit.collider is Person and hit.collider != c:
		_flight = {"left": hit.position.distance_to(c.chest()) / 26.0, "person": hit.collider}
		return
	var item := _loose_in_view(eye)
	if item:
		_flight = {"left": 0.3, "item": item}
		return
	var a := HookLine.aim(c)
	if a.is_empty():
		_flight = {"left": 0.35}
	else:
		a.left = 0.15 + (a.deck as Node3D).to_global(a.edge).distance_to(c.chest()) / 26.0
		_flight = a

func _loose_in_view(eye: Vector3) -> Node3D:
	for n in get_tree().get_nodes_in_group("loose"):
		if n.is_inside_tree() and n.global_position.distance_to(c.chest()) < HookLine.REACH \
				and c.cam.aim_dir().angle_to(n.global_position - eye) < 0.05 and c.clear_line(c.eye(), n.global_position + Vector3.UP * 0.15):
			return n
	return null

func _fly_hook(delta: float) -> void:
	if _flight.is_empty():
		return
	_flight.left -= delta
	if _flight.left > 0.0:
		return
	var f := _flight
	_flight = {}
	if f.has("person") and is_instance_valid(f.person):
		var p: Person = f.person                      # tangled: pulled off balance toward the thrower
		p.shove(c.global_position - p.global_position, 2.0, c)
		p.staggered = 2.6
		Sim.make_noise(p.global_position, "thud", c)
		if p.get("awareness"):
			p.awareness.force(Awareness.SEARCHING, p.global_position)
	elif f.has("item") and is_instance_valid(f.item):
		f.item.take(c)
	elif f.has("deck") and is_instance_valid(f.deck):
		c.spend("hook")
		line = HookLine.fix(c, f)
	else:
		Sim.make_noise(c.global_position + c.facing() * 3.0, "thud", c, 0.6)
		Game.hint.emit("The hook found nothing to bite.")

func take_back_hook() -> void:
	if line == null:
		return
	if c.route and c.route == line.route:
		return
	Sim.make_noise(line.global_position, "clang", c, 0.25)
	line.remove()
	line = null
	c.give("hook")

# --- powder ------------------------------------------------------------------------------------------
func _pour() -> void:
	if not c.on_floor:
		return
	var here := c.global_position
	if _last_grain != Vector3.INF:
		var gap := (c.get_parent() as Node3D).to_global(_last_grain).distance_to(here)
		if gap < PowderGrain.SPACING:
			return
		_pour_left -= gap
	if _pour_left <= 0.0:
		if c.powder_charges <= 0:
			if Input.is_action_just_pressed("attack"):
				Game.hint.emit("The flask is empty.")
			return
		c.powder_charges -= 1
		_pour_left = TRAIL_PER_CHARGE
	var g := PowderGrain.new()
	c.get_parent().add_child(g)
	g.global_position = here + Vector3.UP * 0.015
	if is_instance_valid(_newest) and _last_grain != Vector3.INF and _newest.has_meta("middle"):
		_newest.remove_from_group("interactable")
	if _last_grain != Vector3.INF:
		g.set_meta("middle", true)                # stops being an end when the next one follows
	g.add_to_group("interactable")
	_newest = g
	_last_grain = (c.get_parent() as Node3D).to_local(here)
	Sim.make_noise(here, "sneak", c, 0.6)

func _lay_charge() -> void:
	if c.powder_charges <= 0:
		Game.hint.emit("The flask is empty.")
		return
	if c.swimming:
		return
	c.powder_charges -= 1
	var eye := c.cam.global_position
	var hit := c.ray(eye, eye + c.cam.aim_dir() * 5.0)
	var at := c.global_position + c.facing() * 0.6 + Vector3.UP * 0.05
	if hit and hit.position.distance_to(c.chest()) < 1.9:
		at = hit.position + hit.normal * 0.1
	PowderCharge.lay(c.get_parent(), at, c)
	c.model.play("interact")
	Game.hint.emit("Six seconds. Get clear.")

# --- pistol --------------------------------------------------------------------------------------------
func reloading() -> bool:
	return _load < RELOAD and c.items.get("shot", 0) > 0 and c.tool == "pistol"

func _reload(delta: float, control: bool) -> void:
	if not reloading() or not control or c.climbing or c.swimming or c.staggered > 0.0:
		return
	var before := _load
	_load += delta
	if int(before / 2.0) != int(_load / 2.0):
		c.model.play("reload")
		Sim.make_noise(c.chest(), "sneak", c, 2.0)
	if _load >= RELOAD:
		_load = RELOAD
		c.spend("shot")

func _shoot() -> void:
	if _load < RELOAD:
		Game.hint.emit("Not loaded." if c.items.get("shot", 0) > 0 else "No shot left.")
		return
	_load = 0.0
	_busy = 0.5
	c.model.play("shoot")
	c.face(c.cam.flat_forward(), 1.0)
	var eye := c.cam.global_position
	var dir := c.cam.aim_dir()
	var wild := 0.008 if c.aiming else 0.05
	dir = (dir + Vector3(randf_range(-wild, wild), randf_range(-wild, wild), randf_range(-wild, wild))).normalized()
	# the camera decides where, the barrel decides what is in the way
	var seen := c.ray(eye + dir * 1.2, eye + dir * 90.0, 1 | 2 | 4 | 8)
	var target: Vector3 = seen.position if seen else eye + dir * 90.0
	var muzzle := c.eye() + c.facing() * 0.5 - Vector3.UP * 0.12
	var hit := c.ray(muzzle, muzzle + (target - muzzle) * 1.05, 1 | 2 | 4 | 8)
	Sim.make_noise(muzzle, "pistol", c)
	Game.fx.emit("muzzle", muzzle, 0.4)
	c.cam.kick(0.035)
	c.cam.shake(0.45)
	if hit.is_empty():
		return
	if hit.collider is Person:
		var p: Person = hit.collider
		var head := p.to_local(hit.position).y > 1.42
		Game.fx.emit("blood", hit.position, 1.0)
		p.damage(200.0 if head else 72.0, c)
		p.staggered = maxf(p.staggered, 1.2)
	else:
		Game.fx.emit("splinters", hit.position, 0.4)
		Stim.emit(Stim.FORCE, hit.position, 0.4, 20.0, c)
