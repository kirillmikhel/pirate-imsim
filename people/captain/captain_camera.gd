class_name CaptainCamera extends Camera3D
## The captain's camera. It lives in ship space: the pivot is stored in ship-local coordinates and turned into
## world space with the ship's INTERPOLATED transform every drawn frame, so it cannot shake against the deck.
## It takes only part of the ship's roll, which keeps the horizon calm while the deck still visibly moves.

const FOLLOW := {                              # distance, shoulder, height above feet, field of view
	"deck": [3.0, 0.5, 1.66, 66.0], "indoor": [2.35, 0.42, 1.74, 70.0], "aim": [1.75, 0.56, 1.68, 52.0],
	"swim": [3.4, 0.0, 1.75, 66.0], "climb": [3.1, 0.35, 1.5, 68.0], "down": [3.4, 0.0, 0.5, 60.0],
}
const ROLL_SHARE := 0.35
const SENS := 0.0022

var captain: Captain
var yaw := 0.0                                 ## relative to the ship's heading
var pitch := -0.16
var mode := "deck"                             ## a key of FOLLOW, or helm, spyglass, peek
var spyglass := false
var zoom := 1.0                                ## 0..1, spyglass
var just_captured := 0.0                       ## seconds in which a click still belongs to capturing the mouse
var _ship: Ship
var _frame := Transform3D.IDENTITY
var _pivot := Vector3.ZERO                     ## ship-local
var _tilt := Quaternion.IDENTITY
var _p := [3.0, 0.5, 1.66, 66.0]               ## smoothed follow values
var _orbit := 0.0                              ## 0 behind the captain .. 1 round the whole ship
var _orbit_ship: Ship
var _free := 3.0                               ## how far back the camera may be right now
var _free_side := 0.5
var _peek := {}                                ## {eye, yaw, pitch, moved}
var _align := 0.0
var _model: Node
var _model_ship: Ship
var _shake := 0.0
var _probe := SphereShape3D.new()

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50
	far = 3500.0
	near = 0.06
	_probe.radius = 0.16

func _ready() -> void:
	Game.fx.connect(_on_fx)

func start(c: Captain) -> void:
	captain = c
	_ship = c.ship
	yaw = wrapf(_yaw_of(c.global_transform) - _yaw_of(_frame_of(_ship, false)), -PI, PI)    # behind the captain, aboard or not yet
	_frame = _frame_of(_ship, true)
	_pivot = _frame.affine_inverse() * (c.global_position + Vector3.UP * 1.6)
	make_current()

# --- mouse ---------------------------------------------------------------------
var _held_frames := 0

func has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Probe.active

func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion or not has_mouse() or Game.ui_open:
		return
	if not Probe.active and _held_frames < 4:          # browsers may report the jump to the middle as a move
		return
	var s: float = SENS * Game.settings.mouse * (fov / 66.0)
	yaw = wrapf(yaw - event.screen_relative.x * s, -PI, PI)
	pitch -= event.screen_relative.y * s * (-1.0 if Game.settings.invert_y else 1.0)
	_align = 0.0

## Browsers only give the mouse away after a click, so any click on the game takes it.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not Game.ui_open and not has_mouse():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		just_captured = 0.25
		get_viewport().set_input_as_handled()

# --- views -----------------------------------------------------------------------
func world_yaw() -> float:
	return yaw + (_yaw_of(_ship.global_transform) if _in_tree(_ship) else 0.0)

func flat_forward() -> Vector3:
	return Basis(Vector3.UP, world_yaw()) * Vector3.FORWARD

func aim_dir() -> Vector3:
	return -global_basis.z

func first_person() -> bool:
	return mode == "spyglass" or mode == "peek"

## Look through a keyhole or a gap. `eye` and `dir` are ship-local.
func start_peek(eye: Vector3, dir: Vector3) -> void:
	var y := atan2(-dir.x, -dir.z)
	_peek = {"eye": eye, "yaw": y, "back": yaw}
	yaw = y
	pitch = 0.0

func end_peek() -> void:
	if not _peek.is_empty():
		yaw = _peek.back
	_peek = {}

func peeking() -> bool:
	return not _peek.is_empty()

func kick(up: float) -> void:
	pitch += up

func shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)

func _on_fx(kind: String, pos: Vector3, power: float) -> void:
	if kind == "explosion" or kind == "cannon":
		shake(clampf(power * 12.0 / maxf(4.0, pos.distance_to(global_position)), 0.0, 0.8))

func _pick_mode() -> String:
	if peeking():
		return "peek"
	if spyglass:
		return "spyglass"
	if captain.unconscious > 0.0 or captain.dead:
		return "down"
	if captain.at_station in ["helm", "oars"] and captain.ship:
		return "helm"
	if captain.climbing and captain.route:
		return "climb"
	if captain.swimming:
		return "swim"
	if captain.aiming:
		return "aim"
	return "indoor" if captain.ship and captain.ship.is_indoors(captain.chest()) else "deck"

# --- every drawn frame --------------------------------------------------------------
func _process(delta: float) -> void:
	if captain == null or not captain.is_inside_tree():
		return
	just_captured = maxf(0.0, just_captured - delta)
	_held_frames = _held_frames + 1 if has_mouse() else 0
	var was := mode
	mode = _pick_mode()
	if mode == "helm" and was != "helm":
		_align = 1.0
		_orbit_ship = captain.ship
	_change_ship(captain.ship)
	_frame = _frame_of(_ship, true)

	# how the view leans with the deck
	var up := _frame.basis.y.normalized()
	var share := 0.12 if first_person() else ROLL_SHARE
	_tilt = _tilt.slerp(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, up), share) if up.y < 0.99999 else Quaternion.IDENTITY, _ease(7.0, delta))
	if _align > 0.0:                                 # taking the wheel turns the view to the bow, unless the mouse moves
		_align = maxf(0.0, _align - delta)
		yaw = lerp_angle(yaw, 0.0, _ease(5.0, delta))
		pitch = lerpf(pitch, -0.2, _ease(5.0, delta))
	if mode == "peek":
		yaw = _peek.yaw + clampf(angle_difference(_peek.yaw, yaw), -0.7, 0.7)
		pitch = clampf(pitch, -0.45, 0.45)
	pitch = clampf(pitch, -1.25, 0.25 if mode == "helm" else 1.2)
	var view := Basis(_tilt) * Basis(Vector3.UP, _yaw_of(_frame) + yaw) * Basis(Vector3.RIGHT, pitch)

	# where the captain is, in ship space
	var feet := _frame.affine_inverse() * captain.get_global_transform_interpolated().origin
	if first_person():
		var eye: Vector3 = _peek.eye if mode == "peek" else feet + Vector3.UP * (1.05 if captain.sneaking else 1.62) - _local_dir(view.z) * 0.12
		fov = lerpf(fov, 58.0 if mode == "peek" else lerpf(34.0, 7.0, zoom), _ease(12.0, delta))
		_place(Transform3D(view, _frame * eye), delta)
		_pivot = feet + Vector3.UP * 1.6
		return

	_follow(feet, view, delta)

func _follow(feet: Vector3, view: Basis, delta: float) -> void:
	var want: Array = FOLLOW.get(mode, FOLLOW.deck)
	for i in 4:
		var w: float = want[i]
		if captain.sneaking and mode in ["deck", "indoor", "aim"]:
			w += [-0.3, 0.04, -0.34, -3.0][i]
		elif mode == "climb" and i == 2 and captain.peeking_over:
			w += 0.95
		elif mode == "deck" and i == 3 and captain.flat_speed() > 3.5:
			w += 4.0
		_p[i] = lerpf(_p[i], w, _ease(5.5, delta))
	var target: Vector3 = feet + Vector3.UP * _p[2]
	if target.distance_to(_pivot) > 4.0:
		_pivot = target                              # moved by the story, not on foot
	_pivot.x = lerpf(_pivot.x, target.x, _ease(22.0, delta))
	_pivot.z = lerpf(_pivot.z, target.z, _ease(22.0, delta))
	_pivot.y = lerpf(_pivot.y, target.y, _ease(11.0, delta))   # irons out stairs

	_orbit = move_toward(_orbit, 1.0 if mode == "helm" else 0.0, delta / 1.1)
	var o := smoothstep(0.0, 1.0, _orbit)
	var pivot := _pivot
	var back: float = _p[0]
	var side: float = _p[1]
	if o > 0.0 and is_instance_valid(_orbit_ship) and _orbit_ship == _ship:
		var l := _ship.layout
		pivot = _pivot.lerp(Vector3(0, l.wall_top + l.length * 0.09, l.length * 0.12), o)
		back = lerpf(back, l.length * 0.66 + 3.6, o)
		side *= 1.0 - o
		fov = lerpf(_p[3], 64.0, o)
	else:
		fov = _p[3]

	# Rays are cast against the physics world, so use the deck's PHYSICS transform for them.
	var phys := _frame_of(_ship, false)
	var local_view := _frame.basis.inverse() * view
	var skip: Array[RID] = []
	# round the ship, or below deck where the model opens itself for the camera, her own planks do not count
	if _ship and (o > 0.35 or (_model_of(_ship) and _ship.is_indoors(captain.chest()))):
		skip.append(_ship.get_rid())
	var room_side := _cast(phys, pivot, local_view.x * side, skip)
	_free_side = minf(room_side, lerpf(_free_side, room_side, _ease(6.0, delta)))
	var shoulder := pivot + local_view.x * _free_side
	var room := _cast(phys, shoulder, local_view.z * back, skip)
	_free = room if room < _free else lerpf(_free, room, _ease(4.5 if o < 0.01 else 9.0, delta))
	var at := shoulder + local_view.z * _free
	if mode in ["indoor", "aim"] and not skip.is_empty() and o < 0.35:       # keep the lens under the beams
		var room_name := _ship.room_at(captain.chest())
		if room_name != "":
			at.y = minf(at.y, maxf(_ship.layout.rooms[room_name].floor + 2.12, feet.y + 1.85))
	var pos := _frame * at
	if mode != "indoor":                             # rooms below the waterline are dry
		pos.y = maxf(pos.y, Sea.height(pos.x, pos.z) + 0.45)
	_place(Transform3D(view, pos), delta)
	captain.fade_model(_free < 0.55)

func _place(t: Transform3D, delta: float) -> void:
	if _shake > 0.001:
		_shake = maxf(0.0, _shake - delta * 1.8)
		var s := _shake * _shake * 0.05
		var n := Time.get_ticks_msec() * 0.001
		t.basis = t.basis * Basis.from_euler(Vector3(sin(n * 61.0) * s, sin(n * 47.0) * s, sin(n * 71.0) * s))
	global_transform = t.orthonormalized()
	_cutaway()

## Free distance along `motion` (ship-local) from `from`.
func _cast(phys: Transform3D, from: Vector3, motion: Vector3, skip: Array[RID]) -> float:
	var length := motion.length()
	if length < 0.01:
		return 0.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), phys * from)
	q.motion = phys.basis * motion
	q.collision_mask = 1 | 2
	q.exclude = skip
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return length * (r[0] if r.size() else 1.0)

# --- helpers ---------------------------------------------------------------------------
func _change_ship(s: Ship) -> void:
	if s == _ship:
		return
	var old := _frame
	yaw = wrapf(yaw + _yaw_of(_frame_of(_ship, false)) - _yaw_of(_frame_of(s, false)), -PI, PI)   # true headings: a ship just placed is drawn turning
	_ship = s
	_frame = _frame_of(s, true)
	_pivot = _frame.affine_inverse() * (old * _pivot)
	_peek = {}

func _frame_of(s: Ship, drawn: bool) -> Transform3D:
	if not _in_tree(s):
		return Transform3D.IDENTITY
	return (s.get_global_transform_interpolated() if drawn else s.global_transform).orthonormalized()

func _in_tree(s: Ship) -> bool:
	return s != null and is_instance_valid(s) and s.is_inside_tree()

func _yaw_of(t: Transform3D) -> float:
	return atan2(t.basis.z.x, t.basis.z.z)

func _local_dir(d: Vector3) -> Vector3:
	return _frame.basis.inverse() * d

func _ease(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)

## Ask the ship model to fade what stands between the lens and the captain. The model switches itself off again.
func _cutaway() -> void:
	var m := _model_of(_ship)
	if m and not first_person():
		m.set_cutaway(_ship.room_at(captain.chest()), global_position)

func _model_of(s: Ship) -> Node:
	if s != _model_ship or (_model and not is_instance_valid(_model)):
		_model_ship = s
		_model = null
		if _in_tree(s):
			for n in s.get_children():
				if n.has_method("set_cutaway"):
					_model = n
	return _model
