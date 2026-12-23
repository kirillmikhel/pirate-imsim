class_name Captain extends Person
## The player's body. Reads input, moves, and hands the rest to its parts:
## hands (acting, carrying), tools, fight, sight (what the captain can see) and cam.

signal beaten(by: Node)
signal surrendered(to: Person)
signal heard(ev: Dictionary, strength: float)
signal tool_changed(tool: String)
signal item_changed(item: String, count: int)
signal whistled(loud: bool)
signal coat_changed(clothes: String)

const TOOLS := ["lantern", "hook", "powder", "cutlass", "pistol", "rum"]
const WALK := 2.6
const RUN := 4.6
const SNEAK := 1.3
const DIVE_SECONDS := 15.0

var at_station := ""                       ## "", "helm", "gun_p"... while the player works a ship job
var tool := "none"
var items := {"lantern": 1, "hook": 1, "powder": 3, "whistle": 1, "pistol": 1, "shot": 6, "cutlass": 1, "rum": 2}
var knows := {}
var focus: Node3D
var focus_text := ""
var hold_progress := 0.0
var visibility := 0.0
var noise_level := 0.0
var reload_progress := 1.0
var powder_charges: int:                   ## the flask is counted like any other item
	get: return items.get("powder", 0)
	set(v): items["powder"] = v
var breath := 1.0
var poise := 1.0
var beaten_down := false
var aiming := false
var peeking_over := false                  ## head above the rail while hanging on a route
var route: ClimbRoute

var cam: CaptainCamera
var hands: CaptainHands
var tools: CaptainTools
var fight: CaptainFight
var sight: CaptainSight
var model: PersonModel

var _vel := Vector3.ZERO                   ## smoothed walking velocity, world space
var _station: Node3D
var _climb_dir := 0.0
var _climb_key := 0.0
var _from_inside := false
var _climb_noise := 0.0
var _own_route := false
var _mantle := {}
var _coat_hold := 0.0
var _give_up := 0.0
var _hurt_at := -99.0
var _head := 1.7
var _winded := false
var _asked_by: Node3D                      ## someone waits for an answer: 1-6, the wheel and E belong to that

func _ready() -> void:
	super()
	if person_name == "":
		person_name = "Captain"
	faction = "crew"
	clothes = "pirate"
	Game.captain = self
	model = PersonModel.create("captain", 1)
	add_child(model)
	hands = CaptainHands.new()
	tools = CaptainTools.new()
	fight = CaptainFight.new()
	sight = CaptainSight.new()
	for part in [hands, tools, fight, sight]:
		add_child(part)
		part.setup(self)
	Sim.noise.connect(_on_noise)
	Game.challenge.connect(func(npc: Node3D, target: Node3D, _options: Array): if target == self or target == ship: _asked_by = npc)
	Game.challenge_over.connect(func(npc: Node3D, _ok: bool): if npc == _asked_by: _asked_by = null)
	_make_camera.call_deferred()

func _make_camera() -> void:
	cam = CaptainCamera.new()
	cam.name = "CaptainCamera"
	get_tree().current_scene.add_child(cam)
	cam.start(self)

# --- every tick ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if cam == null:
		move(delta)
		return
	unconscious = maxf(0.0, unconscious - delta)
	if beaten_down and unconscious <= 0.0:
		revive(30.0)                       # nobody took the captain away: get up again, barely
	var control := can_act() and not Game.ui_open
	wish = Vector3.ZERO
	aiming = false
	peeking_over = false
	if not control:
		_vel = _vel.move_toward(Vector3.ZERO, 20.0 * delta)
		if not can_act():
			_let_go_of_everything()
	elif not _mantle.is_empty():
		pass
	elif cam.peeking():
		if _stick().length() > 0.4 or _pressed("interact") or _pressed("jump"):
			cam.end_peek()
	elif at_station != "":
		_work_station(delta)
	elif climbing and route:
		_climb(delta)
	elif swimming:
		_swim(delta)
	else:
		_walk(delta)
	if not _mantle.is_empty():
		_move_mantle(delta)
	if control:
		_common_keys(delta)
	hands.tick(delta, control)
	tools.tick(delta, control and at_station == "")
	fight.tick(delta, control and at_station == "")
	move(delta)
	hands.carry_along()
	_breathe(delta)
	sight.tick(delta)
	visibility = lerpf(visibility, exposure(), 1.0 - exp(-6.0 * delta))
	noise_level = maxf(0.0, noise_level - delta * 0.9)
	if Sea.time - _hurt_at > 12.0 and health < 60.0 and not beaten_down:
		health = minf(60.0, health + delta * 1.5)
	model.update_motion(self, delta)

func being_asked() -> bool:
	return is_instance_valid(_asked_by)

func _stick() -> Vector2:
	return Input.get_vector("left", "right", "forward", "back")

func _pressed(action: String) -> bool:
	return Input.is_action_just_pressed(action)

func _common_keys(delta: float) -> void:
	if _pressed("spyglass") and not climbing and not swimming and at_station in ["", "lookout"]:
		cam.spyglass = not cam.spyglass
		model.set_pose("spyglass" if cam.spyglass else "")
	if cam.spyglass:
		if _pressed("tool_next"): cam.zoom = maxf(0.0, cam.zoom - 0.12)
		if _pressed("tool_prev"): cam.zoom = minf(1.0, cam.zoom + 0.12)
		face(cam.flat_forward(), 0.3)
		if swimming or climbing:
			cam.spyglass = false
	# changing the coat takes time and privacy
	if Input.is_action_pressed("coat") and at_station == "" and on_floor and _vel.length() < 0.5:
		_change_coat(delta)
	else:
		_coat_hold = 0.0
	# holding "drop" with enemies on you is giving up
	if Input.is_action_pressed("drop") and carrying == null:
		_give_up += delta
		if _give_up > 1.0:
			_give_up = -99.0
			var who := watched_by()
			if who:
				surrendered.emit(who)
	else:
		_give_up = 0.0

# --- on foot --------------------------------------------------------------------------
func pace() -> float:
	var v := WALK
	if sneaking:
		v = SNEAK
	elif Input.is_action_pressed("run") and not aiming and not blocking_now() and carrying == null and not cam.spyglass:
		v = RUN
	if aiming or blocking_now():
		v = minf(v, 1.6)
	if tools.reloading():
		v *= 0.62
	if carrying:
		v *= 0.6
	if cam.spyglass:
		v = minf(v, 0.9)
	return v * (1.0 - 0.3 * drunk)

func blocking_now() -> bool:
	return fight.blocking

var _air := 0.0                               ## seconds off the ground; a bobbing boat gives a few hundredths, a jump more

func _walk(delta: float) -> void:
	_air = 0.0 if on_floor else _air + delta
	aiming = tools.wants_aim()
	if _pressed("sneak"):
		sneaking = not sneaking
	if sneaking and _pressed("run"):
		sneaking = false
	var stick := _stick()
	var dir := Basis(Vector3.UP, cam.world_yaw()) * Vector3(stick.x, 0, stick.y)
	if _pressed("jump") and not fight.blocking:
		var ahead := dir if dir.length() > 0.2 else facing()
		if try_mantle(ahead.normalized(), 1.35) or (dir.length() < 0.2 and try_mantle(cam.flat_forward(), 1.35)):
			return
		if on_floor and carrying == null:
			jump_now = true
			sneaking = false
	elif _air > 0.18 and dir.length() > 0.5 and carrying == null and try_mantle(dir.normalized(), 0.95):
		return
	var target := dir * pace()
	if (sneaking or ship is Rowboat) and on_floor and target.length() > 0.1 and _edge_ahead(target.normalized()):
		target = Vector3.ZERO              # careful feet stop at an edge
		_vel = Vector3.ZERO
	var rate := 3.5 if not on_floor else (18.0 if target.length() < _vel.length() - 0.05 else 13.0)
	_vel = _vel.move_toward(target, rate * delta)
	wish = _vel + _apart()
	if aiming or fight.blocking or fight.busy():
		face(cam.flat_forward(), 1.0 - exp(-16.0 * delta))
	elif _vel.length() > 0.25 and dir.length() > 0.1:
		face(_vel, 1.0 - exp(-(11.0 if on_floor else 4.0) * delta))
	_fit_collider()

## People do not collide, so keep a polite distance to those on their feet.
func _apart() -> Vector3:
	if ship == null:
		return Vector3.ZERO
	var out := Vector3.ZERO
	for p in ship.get_children():
		if p is Person and p != self and p.can_act() and not p.climbing:
			var d: Vector3 = global_position - p.global_position
			if absf(d.y) < 1.0:
				d.y = 0.0
				if d.length() < 0.55 and d.length() > 0.01:
					out += d.normalized() * (0.55 - d.length()) * 6.0
	return out.limit_length(1.5)

func _edge_ahead(dir: Vector3) -> bool:
	var from := global_position + dir * 0.45 + Vector3.UP * 0.4
	return ray(from, from + Vector3.DOWN * 1.5).is_empty()

func _fit_collider() -> void:
	var want := 1.25 if sneaking else 1.7
	if want > _head and not ray(global_position + Vector3.UP * 0.6, global_position + Vector3.UP * 1.75).is_empty():
		sneaking = true
		return
	if want != _head:
		_head = want
		(_collider.shape as CapsuleShape3D).height = want
		_collider.position.y = want * 0.5

func _swim(delta: float) -> void:
	sneaking = false
	_fit_collider()
	var stick := _stick()
	var dir := Basis(Vector3.UP, cam.world_yaw()) * Vector3(stick.x, 0, stick.y)
	if breath <= 0.0 or breath > 0.35:
		_winded = breath <= 0.0             # out of air: up, and stay up for a few breaths
	var under := Input.is_action_pressed("sneak") and not _winded
	dive = move_toward(dive, 1.0 if under else 0.0, delta * 1.6)
	var top := (1.7 if Input.is_action_pressed("run") else 1.35) * (0.6 if carrying else 1.0)
	_vel = _vel.move_toward(dir * top, 2.6 * delta)
	wish = _vel
	if _vel.length() > 0.2:
		face(_vel, 1.0 - exp(-4.0 * delta))
		_climb_noise += _vel.length() * delta
		if _climb_noise > 1.6 and dive < 0.5:
			_climb_noise = 0.0
			Sim.make_noise(global_position, "splash", self, 0.45 if Input.is_action_pressed("run") else 0.16)
	if _pressed("jump"):
		try_mantle(dir.normalized() if dir.length() > 0.2 else facing(), 2.15)

func _breathe(delta: float) -> void:
	if not swimming:
		dive = 0.0
	breath = clampf(breath + (-delta / DIVE_SECONDS if dive > 0.5 else delta / 5.0), 0.0, 1.0)

# --- mantling and vaulting ----------------------------------------------------------------
func ray(from: Vector3, to: Vector3, mask := 1 | 2 | 8) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func clear_line(from: Vector3, to: Vector3) -> bool:
	return ray(from, to, 1 | 2).is_empty()

## Pull up onto a ledge, or swing over a rail if there is no room to stand on it.
func try_mantle(dir: Vector3, reach: float) -> bool:
	if carrying:
		return false
	var up := ship.global_basis.y if ship else Vector3.UP
	var p := global_position
	for d in [0.42, 0.56, 0.72, 0.9]:
		var over: Vector3 = p + dir * d
		var hit := ray(over + up * (reach + 0.05), over + up * 0.28)
		if hit.is_empty() or hit.normal.dot(up) < 0.7:
			continue
		var h: float = (hit.position - p).dot(up)
		if h < 0.3 or h > reach:
			continue
		var lip := p + up * (h + 0.3)
		if not ray(p + up * 0.9, lip).is_empty() or not ray(lip, lip + dir * (d + 0.35)).is_empty():
			continue
		var beyond := ray(p + dir * (d + 0.42) + up * (h + 0.3), p + dir * (d + 0.42) + up * (h - 0.25))
		var end: Vector3 = p + up * (h + 0.02) + dir * (d + (0.22 if beyond else 0.5))
		if not beyond and not ray(lip, lip + dir * (d + 0.8)).is_empty():
			continue
		_start_mantle(end, h, not beyond, dir)
		return true
	return false

func _start_mantle(end: Vector3, h: float, vault: bool, dir: Vector3) -> void:
	var frame := get_parent() as Node3D
	var a := frame.to_local(global_position)
	var b := frame.to_local(end)
	climbing = true
	_mantle = {"t": 0.0, "time": (0.28 if vault else 0.34) + h * 0.32 + (0.15 if sneaking else 0.0), "a": a, "b": b,
		"mid": Vector3(lerpf(a.x, b.x, 0.25), b.y + 0.06, lerpf(a.z, b.z, 0.25)), "vault": vault, "dir": frame.global_basis.inverse() * dir, "parent": frame}
	face(dir, 1.0)
	Sim.make_noise(global_position, "sneak" if sneaking else "step", self, 1.0)

func _move_mantle(delta: float) -> void:
	var frame := _mantle.parent as Node3D
	_mantle.t += delta / _mantle.time
	var t: float = minf(_mantle.t, 1.0)
	var e := smoothstep(0.0, 1.0, t)
	var a: Vector3 = _mantle.a
	var m: Vector3 = _mantle.mid
	var b: Vector3 = _mantle.b
	global_position = frame.to_global(a.lerp(m, e).lerp(m.lerp(b, e), e))
	if t >= 1.0:
		_vel = frame.global_basis * (_mantle.dir as Vector3) * (2.4 if _mantle.vault else 1.2)
		_vy = 0.0
		on_floor = false
		climbing = false
		_mantle = {}

# --- climbing a route ----------------------------------------------------------------------
func climb(on: Node3D, points: Array) -> void:
	var r := ClimbRoute.make(on, points)
	r.remove_from_group("interactable")
	_own_route = true
	_start_climb(r)

func climb_route(r: ClimbRoute) -> void:
	_own_route = false
	_start_climb(r)

func _start_climb(r: ClimbRoute) -> void:
	hands.stop()
	route = r
	sneaking = false
	aiming = false
	_climb_dir = 0.0
	tools.choose("none")
	r.mount(self)
	_from_inside = r.riders[self] > r.length * 0.6

## W and S move along the route: up and down on steep parts, away from and toward the camera on level ones.
## The direction is kept while the key is held, so rounding a corner never turns the captain back.
func _climb(delta: float) -> void:
	if not is_instance_valid(route):
		_end_climb()
		return
	var stick := _stick()
	peeking_over = Input.is_action_pressed("aim") or (absf(stick.y) < 0.1 and _near_top())
	if _pressed("drop") or _pressed("jump"):
		var off := facing()
		_end_climb()
		_vel = -off * (1.6 if _pressed("jump") else 0.3)
		return
	if absf(stick.y) < 0.3:
		_climb_dir = 0.0
	elif _climb_dir == 0.0 or signf(stick.y) != _climb_key:
		var along := route.deck.global_basis * route.tangent(route.riders[self])
		var way := signf(along.y) if absf(along.y) > 0.5 else (1.0 if along.dot(cam.flat_forward()) >= 0.0 else -1.0)
		if along.y < -0.5 and route.points[-1].y > route.points[0].y:
			way = 1.0                          # the last step down inside the rail
		if _from_inside and route.riders[self] > route.length - 0.6:
			way = signf(stick.y)               # setting out: whatever is pressed, it leads out
		_climb_dir = way * -signf(stick.y) if _climb_dir == 0.0 else -_climb_dir
		_climb_key = signf(stick.y)
	var hurry := Input.is_action_pressed("run")
	var v := ClimbRoute.SPEED * (1.5 if hurry else 1.0) * (0.55 if carrying else 1.0) * absf(stick.y if _climb_dir != 0.0 else 0.0)
	var end := route.advance(self, _climb_dir * v * delta)
	wish = Vector3.ZERO
	_climb_noise += v * delta
	if _climb_noise > 0.8:
		_climb_noise = 0.0
		Sim.make_noise(global_position, "step" if hurry else "sneak", self, 1.5 if wet > 0.0 else 1.0)
	if _climb_dir != 0.0 and end == int(signf(_climb_dir)):
		var at_end := end > 0
		var r := route
		var onward := facing()
		_end_climb()
		_vel = onward * 0.6 if at_end else Vector3.ZERO
		if at_end:
			on_floor = false
			_vy = 0.0
		elif is_instance_valid(r):
			r.step_off(self)
		r.finished.emit(self, at_end)

func _near_top() -> bool:
	var t: float = route.riders.get(self, 0.0)
	var y := route.at(t).y
	return route.points[-1].y > route.points[0].y and y > route.points[-1].y - 0.9 and t < route.length - 0.9

func _end_climb() -> void:
	if is_instance_valid(route):
		route.dismount(self)
		if _own_route:
			route.queue_free()
	route = null
	climbing = false
	_vy = 0.0

# --- ship jobs -------------------------------------------------------------------------------
func take_station(s: Node3D) -> void:
	hands.stop()
	hands.put_down()
	tools.choose("none")
	sneaking = false
	cam.spyglass = false
	_station = s
	var n = s.get("station_name")
	if n == null:
		n = s.get("job")
	at_station = str(n) if n else str(s.name)
	_vel = Vector3.ZERO
	model.set_pose({"helm": "helm", "sails": "haul", "pump": "pump", "oars": "row", "lookout": "lean_rail"}.get(at_station, ""))

func leave_station() -> void:
	var s := _station
	at_station = ""
	_station = null
	model.set_pose("")
	if is_instance_valid(s) and s.has_method("station_left"):
		s.station_left(self)

func _work_station(delta: float) -> void:
	if not is_instance_valid(_station) or (_station.is_inside_tree() and _station.global_position.distance_to(global_position) > 4.0):
		leave_station()
		return
	var stick := _stick()
	var uses_move = _station.get("uses_move")
	if _pressed("interact") or _pressed("jump") or (uses_move == false and stick.length() > 0.5):
		leave_station()
		hands.swallow_press()
		return
	var frame := get_parent() as Node3D
	position = position.lerp(frame.to_local(_station.global_position), 1.0 - exp(-10.0 * delta))
	face(-_station.global_basis.z, 1.0 - exp(-10.0 * delta))
	model.set("helm_turn", stick.x)
	if _station.has_method("control"):
		_station.control({"steer": stick.x, "turn": stick.x, "sail": -stick.y, "row": -stick.y,
			"trim": Input.get_axis("trim_in", "trim_out"), "fire": _pressed("attack") and cam.just_captured <= 0.0,
			"aim": cam.aim_dir(), "action": _pressed("aim")}, delta)

func peek(on: Node3D, local_eye: Vector3, local_dir: Vector3) -> void:
	if on == ship or on == null:
		cam.start_peek(local_eye, local_dir)

# --- being seen ----------------------------------------------------------------------------------
func sight_eye() -> Vector3:
	return eye() + Vector3.UP * (0.7 if peeking_over else 0.0)

func sees(p: Person) -> bool:
	return sight.can_see(p)

## Someone who can see the captain at this moment, or null.
func watched_by() -> Person:
	for p in get_tree().get_nodes_in_group("person"):
		if p == self or p.faction == "crew" or p.faction == "prisoner" or not p.can_act() or p.dazzled > 0.0:
			continue
		var to: Vector3 = global_position - p.global_position
		var d := to.length()
		if d > 30.0 or p.facing().dot(to / d) < (0.3 if d > 2.0 else 0.0) or exposure() * (12.0 / maxf(d, 1.0)) < 0.15:
			continue
		if clear_line(p.eye(), chest()):
			return p
	return null

func _change_coat(delta: float) -> void:
	if _coat_hold < 0.0:
		return
	if clothes != "navy" and items.get("navy_coat", 0) <= 0:
		if _coat_hold == 0.0:
			Game.hint.emit("You have no other coat.")
		_coat_hold = -1.0
		return
	if watched_by():
		Game.hint.emit("Not while someone is watching.")
		_coat_hold = -1.0
		return
	_coat_hold += delta
	hold_progress = clampf(_coat_hold / 3.0, 0.0, 1.0)
	if _coat_hold >= 3.0:
		_coat_hold = -1.0
		put_on("pirate" if clothes == "navy" else "navy")

func put_on(what: String) -> void:
	if what == "navy" and clothes != "navy":
		spend("navy_coat")
	elif clothes == "navy" and what != "navy":
		give("navy_coat")
	clothes = what
	bloody = false
	model.set_outfit("navy" if what == "navy" else "captain")
	Sim.make_noise(global_position, "sneak", self)
	coat_changed.emit(what)

func _on_noise(ev: Dictionary) -> void:
	if ev.source == self:
		noise_level = maxf(noise_level, clampf(sqrt(ev.loud / 45.0), 0.05, 1.0))

func fade_model(hidden: bool) -> void:
	if hidden != has_meta("faded"):
		if hidden: set_meta("faded", true)
		else: remove_meta("faded")
		CaptainSight.show_meshes(model, not hidden)

# --- belongings ------------------------------------------------------------------------------------
func give(item: String, n := 1) -> void:
	items[item] = items.get(item, 0) + n
	item_changed.emit(item, items[item])

func spend(item: String, n := 1) -> bool:
	if items.get(item, 0) < n:
		return false
	items[item] -= n
	item_changed.emit(item, items[item])
	return true

func carry(p: Person) -> void:
	hands.carry(p)

func put_down() -> void:
	hands.put_down()

# --- blows -------------------------------------------------------------------------------------------
func strike(amount: float, by: Person) -> String:
	return fight.take(amount, by)

## The captain is beaten, not killed. What happens next is up to those who did it.
func damage(amount: float, by: Node) -> void:
	if beaten_down or hidden_in:
		return
	_hurt_at = Sea.time
	hurt.emit(amount, by)
	model.play("hit")
	if cam:
		cam.shake(clampf(amount / 60.0, 0.1, 0.6))
	health -= amount
	if health <= 0.0:
		health = 1.0
		beaten_down = true
		unconscious = 10.0
		_let_go_of_everything()
		_drop_down()
		downed.emit(false, by)
		beaten.emit(by)

func revive(to_health := 50.0) -> void:
	beaten_down = false
	unconscious = 0.0
	staggered = 0.0
	health = maxf(health, to_health)

func _let_go_of_everything() -> void:
	if at_station != "":
		leave_station()
	if route:
		_end_climb()
	if not _mantle.is_empty():
		_mantle = {}
		climbing = false
	hands.stop()
	hands.put_down()
	tools.let_go()
	fight.stop()
	cam.spyglass = false
	cam.end_peek()
