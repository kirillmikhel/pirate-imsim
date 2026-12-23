class_name PersonModel extends Node3D
## The visible body of a Person: clothes, animation, held things. Child of the Person at the zero transform, facing -Z.
## Bodies are posed from baked clips (PersonClips) plus live layers: crossfade, look, sea legs, drink, coat tails.

signal struck(shot: String)                 ## the moment a one-shot makes contact

const OUTFITS := ["captain", "pirate", "pilot", "gunner", "carpenter", "lookout", "navy", "marine", "officer", "navy_captain", "cook", "prisoner"]
const N := 24
const JOB_POSES := {"guard": "guard", "aim": "aim", "sit": "sit", "helm": "helm", "haul": "haul", "pump": "pump", "row": "row", "spyglass": "spyglass", "lean_rail": "lean_rail", "cower": "cower",
	"work": "work", "warm_hands": "warm_hands", "listen": "listen", "stir": "stir", "sleep": "sleep", "bound": "bound", "idle_a": "idle_a", "idle_b": "idle_b"}
const LYING := ["lie_0", "lie_1", "sleep", "carried", "float", "bound"]
const UPPER_FROM := 1                        ## bones 1..13 are the upper body

var outfit := ""
var seed_value := 0
var pose := ""                              ## see set_pose
var helm_turn := 0.0                        ## -1..1, turns the hands on the wheel in the "helm" pose; follows the rudder aboard a ship
var pose_speed := 1.0                       ## plays job poses faster or slower
var weapon := "cutlass"                     ## stance when the Person has weapon_out: "cutlass" or "pistol". hold() sets it from the prop's name.
var skeleton: Skeleton3D
var body: MeshInstance3D
var far_body: MeshInstance3D                ## the same person with a third of the triangles, shown beyond NEAR metres
const NEAR := 7.0

var _face := {}
var _material: ShaderMaterial
var _shoulder := 0.0
var _hands := {}                            ## "R", "L", "both" -> BoneAttachment3D
var _held := {}
var _clip: PersonClips.Clip
var _clip_name := ""
var _t := 0.0                               ## 0..1 within the clip
var _from: Array[Quaternion] = []
var _from_hip := Vector3.ZERO
var _fade := 1.0
var _fade_time := 0.25
var _out: Array[Quaternion] = []
var _out_hip := Vector3.ZERO
var _base: Array[Quaternion] = []           ## pose before the live layers, what crossfades start from
var _base_hip := Vector3.ZERO
var _shot := ""
var _shot_t := 0.0
var _shot_w := 0.0
var _upper := ""                            ## looping pose laid over the arms and trunk while walking
var _upper_w := 0.0
var _upper_t := 0.0
var _phase := 0.0
var _vel := Vector3.ZERO                    ## smoothed velocity in the body's own axes
var _move_yaw := 0.0
var _look_target := Vector3.INF
var _look := Vector2.ZERO
var _yaw := 0.0
var _yaw_rate := 0.0
var _height := 0.0
var _tails: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]   ## FR, FL, BR, BL, hair
var _tails_v: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _time := 0.0
var _idle := "idle_a"
var _idle_left := 6.0
var _skip := 0
var _owed := 0.0
var _was_down := false
var _drunk := 0.0
var _ghost := false
var _wet := 0.0
var _blood := 0.0
var _wet_set := 0.0
var _blood_set := 0.0

static func create(outfit_name: String, seed_number := 0) -> PersonModel:
	var m := PersonModel.new()
	m.seed_value = seed_number
	m._face = PersonLook.face_for(outfit_name, seed_number)
	m._build()
	m.set_outfit(outfit_name)
	return m

## Bakes every clip at once (about a quarter second). Call while loading so nothing hitches later.
static func warm_up() -> void:
	for c in PersonClips.LOOPS:
		PersonClips.get_clip(c)
	for c in PersonClips.SHOTS:
		PersonClips.get_clip(c)

func _build() -> void:
	name = "PersonModel"
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	for b in N:
		skeleton.add_bone(PersonRig.NAMES[b])
		if PersonRig.PARENT[b] >= 0:
			skeleton.set_bone_parent(b, PersonRig.PARENT[b])
	body = MeshInstance3D.new()
	body.name = "Body"
	body.visibility_range_end = NEAR
	far_body = MeshInstance3D.new()
	far_body.name = "FarBody"
	far_body.visibility_range_begin = NEAR
	for b: MeshInstance3D in [body, far_body]:
		skeleton.add_child(b)
		b.skeleton = NodePath("..")
	for a: Array in [_from, _out, _base]:
		a.resize(N)
		a.fill(Quaternion.IDENTITY)
	var g := RandomNumberGenerator.new()
	g.seed = seed_value + 31
	_time = g.randf() * 40.0
	_t = g.randf()
	_phase = g.randf()
	_idle_left = g.randf_range(4.0, 14.0)

func set_outfit(o: String) -> void:
	outfit = o
	var d := PersonLook.dress(o, seed_value, _face)
	_shoulder = d.shoulder
	for b in N:
		var p := PersonRig.PARENT[b]
		skeleton.set_bone_rest(b, Transform3D(Basis(), PersonLook.rest(b, _shoulder) - (PersonLook.rest(p, _shoulder) if p >= 0 else Vector3.ZERO)))
		skeleton.set_bone_pose_position(b, skeleton.get_bone_rest(b).origin)
	skeleton.scale = Vector3.ONE * float(_face.size)
	body.mesh = d.mesh
	far_body.mesh = d.far_mesh
	body.skin = d.skin
	far_body.skin = d.skin
	_material = d.material
	_apply_stains()
	set_ghost(_ghost)
	_clip = null
	_pose_now()

# --- commands ------------------------------------------------------------------
func play(shot: String) -> void:
	if PersonClips.SHOTS.has(shot):
		_shot = shot
		_shot_t = 0.0
		_skip = 0

func one_shot_length(shot: String) -> float:
	return PersonClips.get_clip(shot).length if PersonClips.SHOTS.has(shot) else 0.0

func playing() -> String:
	return _shot

func set_pose(p: String) -> void:
	pose = p

## Puts a thing in a hand: "R", "L" or "both" (carried before the chest). null empties it. The model owns and frees props.
func hold(prop: Node3D, hand := "R") -> void:
	if is_instance_valid(_held.get(hand)):
		_held[hand].queue_free()
	_held.erase(hand)
	if prop == null:
		return
	if prop.get_parent():
		prop.get_parent().remove_child(prop)
	hand_node(hand).add_child(prop)
	_held[hand] = prop
	var kind := kind_of(prop)
	match kind:
		"pistol", "cutlass":
			weapon = kind
		"bottle":                            # stands upright when put down, lies along the fist when held
			prop.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0, 0.09))
	if prop.has_meta("prop") and kind == "lantern":
		for part in prop.get_children():     # modelled from its foot; hangs from its ring
			part.position.y -= 0.47

## What a held thing is, whoever made it.
static func kind_of(prop: Node3D) -> String:
	if prop == null:
		return ""
	if prop.has_meta("prop"):
		return prop.get_meta("prop")
	return "lantern" if prop.has_method("set_lit") else prop.name.to_lower()

func held(hand := "R") -> Node3D:
	return _held.get(hand) if is_instance_valid(_held.get(hand)) else null

## A node in the grip of a hand: -Z along a held blade or barrel, +Y away from the fingers.
func hand_node(hand := "R") -> Node3D:
	if not _hands.has(hand):
		var at := BoneAttachment3D.new()
		at.name = "Hold" + hand
		skeleton.add_child(at)
		var grip := Node3D.new()
		grip.name = "Grip"
		at.add_child(grip)
		if hand == "both":
			at.bone_name = "chest"
			grip.position = Vector3(0, 0.93, -0.40) - PersonRig.REST[PersonRig.CHEST]
		else:
			at.bone_name = "hand_" + hand
			var s := 1.0 if hand == "R" else -1.0
			var along := (PersonRig.REST[PersonRig.HAND_R] - PersonRig.REST[PersonRig.FORE_R]).normalized() * Vector3(s, 1, 1)
			var z := (Vector3.BACK - along * along.z).normalized()
			grip.basis = Basis((-along).cross(z), -along, z)
			grip.position = along * 0.088 - grip.basis.x * s * 0.030
		_hands[hand] = grip
	return _hands[hand]

func head_position() -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(PersonRig.HEAD) * Vector3(0, 0.075, -0.03))

func look_at_point(world_pos: Vector3) -> void:
	_look_target = world_pos

func set_wet(amount: float) -> void:
	_wet_set = amount
func set_bloody(amount: float) -> void:
	_blood_set = amount

func _apply_stains() -> void:
	_material.set_shader_parameter("wet", _wet)
	_material.set_shader_parameter("blood", _blood)

static var _ghost_material: ShaderMaterial
func set_ghost(on: bool) -> void:
	_ghost = on
	if on and _ghost_material == null:
		_ghost_material = ShaderMaterial.new()
		_ghost_material.shader = load("res://people/model/ghost.gdshader")
	for b: MeshInstance3D in [body, far_body]:
		b.material_override = _ghost_material if on else _material
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for h in _held.values():
		if is_instance_valid(h):
			h.visible = not on

## Copies another model's look and exact pose, for a ghost left where someone was last seen.
func copy_pose(other: PersonModel) -> void:
	for b in N:
		skeleton.set_bone_pose_rotation(b, other.skeleton.get_bone_pose_rotation(b))
	skeleton.set_bone_pose_position(0, other.skeleton.get_bone_pose_position(0))

# --- every tick ------------------------------------------------------------------
func update_motion(p: Person, delta: float) -> void:
	if _ghost:
		return
	_owed += delta
	if _shot != "":
		_run_shot(delta)
	if _skip > 0:
		_skip -= 1
		return
	var dt := minf(_owed, 0.2)
	_owed = 0.0
	if not is_visible_in_tree():
		_skip = 8
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position) * cam.fov / 70.0
		_skip = 0 if d < 14.0 else (1 if d < 28.0 else (3 if d < 60.0 else 7))
	_time += dt
	_sense(p, dt)
	_choose(p, dt)
	_compose(p, dt)

func _run_shot(delta: float) -> void:
	var c := PersonClips.get_clip(_shot)
	var before := _shot_t
	_shot_t += delta
	if before < c.strike and _shot_t >= c.strike:
		struck.emit(_shot)
	if _shot_t >= c.length:
		_shot = ""

func _sense(p: Person, dt: float) -> void:
	var v := global_basis.orthonormalized().inverse() * p.velocity
	_vel = _vel.lerp(v, 1.0 - exp(-12.0 * dt))
	var y := p.rotation.y
	_yaw_rate = lerpf(_yaw_rate, clampf(wrapf(y - _yaw, -PI, PI) / dt, -8.0, 8.0), 1.0 - exp(-8.0 * dt))
	_yaw = y
	_drunk = move_toward(_drunk, p.drunk, dt)
	var wet := maxf(_wet_set, clampf(p.wet / 25.0, 0.0, 1.0))
	var blood := maxf(_blood_set, 0.75 if p.bloody else 0.0)
	if absf(wet - _wet) > 0.02 or absf(blood - _blood) > 0.02:
		_wet = move_toward(_wet, wet, dt * 1.5)
		_blood = move_toward(_blood, blood, dt * 3.0)
		_apply_stains()

## Which full-body clip, and what lies over the arms.
func _choose(p: Person, dt: float) -> void:
	var speed := Vector2(_vel.x, _vel.z).length()
	var want := ""
	var over := ""
	var rate := 1.0                          # cycles per second factor, or metres for strides
	var fade := 0.25
	var down := p.dead or p.unconscious > 0.0
	var parry := p.weapon_out and pose in ["guard", "parry"]        # with a weapon out, "guard" means blade up
	if p.carried_by:
		want = "carried"
	elif down and p.swimming:
		want = "float"; fade = 0.8
	elif down:
		if not _was_down and _clip_name not in LYING:
			_begin("fall_%d" % (seed_value % 2), 0.12)
			_t = 0.0
		want = _clip_name if _clip_name.begins_with("fall") and _t < 1.0 else "lie_%d" % (seed_value % 2)
		fade = 0.1
	elif p.asleep:
		want = "sleep"; fade = 0.5
	elif p.bound:
		want = "bound"; fade = 0.4
	elif (_was_down or _clip_name == "getup") and _clip_name != "carried" and speed < 1.0 and not (_clip_name == "getup" and _t >= 1.0):
		if _was_down:
			_begin("getup", 0.3)
			_t = 0.0
		want = "getup"
	elif p.climbing:
		var y := p.position.y
		var dy := y - _height
		want = "climb"
		_t = fposmod(_t + clampf(dy, -0.2, 0.2) / PersonClips.get_clip("climb").length, 1.0)
		rate = 0.0
		fade = 0.2
	elif p.swimming:
		want = "swim" if speed > 0.45 else "tread"
		rate = speed; fade = 0.45
	elif speed > 0.35 and (speed > 0.7 or parry or not JOB_POSES.has(pose)):
		want = "sneak" if p.sneaking else ("run" if speed > (2.5 if _clip_name == "run" else 2.8) else "walk")
		fade = 0.18
	elif JOB_POSES.has(pose) and not parry:
		want = JOB_POSES[pose]; fade = 0.35; rate = pose_speed
	elif p.sneaking:
		want = "sneak_idle"; fade = 0.22
	elif p.fear > 0.85 and not p.weapon_out:
		want = "cower"; fade = 0.3
	elif p.weapon_out:
		want = "parry" if parry else ("sword" if weapon == "cutlass" else "pistol"); fade = 0.12 if parry else 0.25
	elif p.fear > 0.4:
		want = "idle_tense"; fade = 0.4
	else:
		_idle_left -= dt
		if _idle_left < 0.0:
			_idle = "idle_b" if _idle == "idle_a" else "idle_a"
			_idle_left = 9.0 + fposmod(_time * 7.3, 9.0)
		want = _idle; fade = 0.7
	_was_down = down
	_height = p.position.y
	# arms
	if not (p.climbing or p.swimming or down or p.asleep or p.carried_by):
		if p.carrying is Person:
			over = "carry_body"
		elif p.carrying or held("both"):
			over = "carry_box"
		elif p.weapon_out:
			over = "parry" if parry else ("sword" if weapon == "cutlass" else "pistol")
	if want != _clip_name or _clip == null:
		_begin(want, fade)
		_job_tool(want)
	if _clip.stride:
		if want != "climb":
			_advance_stride(speed, dt, want)
	elif want == "helm":
		if p.ship:
			helm_turn = p.ship.rudder
		_t = lerpf(_t, clampf(helm_turn * 0.5 + 0.5, 0.0, 1.0), 1.0 - exp(-6.0 * dt))
	elif _clip.loop:
		_t = fposmod(_t + dt * rate / _clip.length, 1.0)
	else:
		_t = minf(1.0, _t + dt / _clip.length)
	if over != "":
		_upper = over
		_upper_t = fposmod(_upper_t + dt / PersonClips.get_clip(over).length, 1.0)
	_upper_w = move_toward(_upper_w, 1.0 if over != "" else 0.0, dt * 5.0)

func _begin(clip: String, fade: float) -> void:
	var c := PersonClips.get_clip(clip)
	var strides: bool = _clip != null and _clip.stride and c.stride
	_from.assign(_base)                      # crossfade from wherever the body is right now
	_from_hip = _base_hip
	_fade = 0.0 if _clip else 1.0
	_fade_time = fade
	if not strides:                          # walking and running share the phase, so feet do not jump
		_t = fposmod(_phase + _time * 0.13, 1.0) if c.loop and not c.stride else (0.12 if c.stride else 0.0)
	_clip = c
	_clip_name = clip

## Things that belong to a pose and would look silly missing: the spyglass at the eye, the hammer.
var _tool_shown: Node3D
func _job_tool(clip: String) -> void:
	if is_instance_valid(_tool_shown):
		_tool_shown.queue_free()
		_tool_shown = null
	if clip in ["spyglass", "work"] and held("R") == null:
		_tool_shown = PersonLook.tool(clip)
		hand_node("R").add_child(_tool_shown)

func _advance_stride(speed: float, dt: float, clip: String) -> void:
	var yaw := atan2(-_vel.x, -_vel.z) if clip != "swim" else 0.0
	var dir := 1.0
	if absf(yaw) > deg_to_rad(105):          # walking backwards
		yaw = wrapf(yaw + PI, -PI, PI)
		dir = -1.0
	_move_yaw = lerp_angle(_move_yaw, yaw, 1.0 - exp(-10.0 * dt))
	_t = fposmod(_t + dir * speed * dt / (_clip.length * float(_face.size)), 1.0)

# --- putting the pose together --------------------------------------------------------
func _compose(p: Person, dt: float) -> void:
	_sample(_clip, _t, _base)
	_base_hip = _sampled_hip
	var strides := _clip.stride and _clip_name not in ["climb", "swim"]
	var speed := Vector2(_vel.x, _vel.z).length()
	if strides:
		var full: float = {"walk": 1.0, "sneak": 0.7, "run": 3.0}[_clip_name]
		var k := clampf(speed / full, 0.0, 1.0)
		if k < 1.0:                          # short steps when barely moving
			_blend("sneak_idle" if _clip_name == "sneak" else "idle_a", fposmod(_time / 8.0, 1.0), 0, N, (1.0 - k) * 0.7)
	if _upper_w > 0.0 and _upper != "":
		var u := smoothstep(0.0, 1.0, _upper_w)
		var still := not strides and _clip_name != _upper
		if still and not JOB_POSES.has(pose):
			_blend(_upper, _upper_t, 0, N, u)
		elif strides:
			_blend(_upper, _upper_t, UPPER_FROM, 14, u * (0.8 if _upper.begins_with("carry") else 0.9))
	for h: String in ["R", "L"]:             # a lit lantern is held up, a dark one hangs by the leg
		var thing := held(h)
		if kind_of(thing) == "lantern" and thing.get("lit") != false and (_shot == "" or h == "L") and _clip_name not in ["climb", "swim", "tread", "helm"]:
			var first := PersonRig.ARM_R if h == "R" else PersonRig.ARM_L
			_blend("lantern", _upper_t, first, first + 4, 0.92)
	if _shot != "":
		var c := PersonClips.get_clip(_shot)
		var u := minf(smoothstep(0.0, 0.10, _shot_t), smoothstep(0.0, 0.18, c.length - _shot_t))
		var legs := strides or _clip_name in ["sit", "row", "swim", "tread", "climb"] or p.sneaking
		_blend(_shot, _shot_t / c.length, UPPER_FROM if legs else 0, 14 if legs else N, u)
	if _fade < 1.0:
		_fade = minf(1.0, _fade + dt / maxf(_fade_time, 0.01))
		var u := smoothstep(0.0, 1.0, _fade)
		for b in 20:
			_base[b] = _from[b].slerp(_base[b], u)
		_base_hip = _from_hip.lerp(_base_hip, u)
	_live(p, dt, strides, speed)

func _live(p: Person, dt: float, strides: bool, speed: float) -> void:
	for b in 20:
		_out[b] = _base[b]
	_out_hip = _base_hip
	var alive := not (p.dead or p.unconscious > 0.0 or p.asleep or p.carried_by)
	if alive:
		if strides:                          # legs follow the way we move, the chest the way we face
			var y := _move_yaw
			_out[0] = Quaternion(Vector3.UP, y) * _out[0]
			_out_hip = Quaternion(Vector3.UP, y) * _out_hip
			_out[1] = Quaternion(Vector3.UP, -y * 0.5) * _out[1]
			_out[2] = Quaternion(Vector3.UP, -y * 0.5) * _out[2]
			var bank := clampf(_yaw_rate * speed * 0.018, -0.16, 0.16)      # lean into turns
			_out[0] = Quaternion(Vector3.BACK, bank) * _out[0]
		elif absf(_yaw_rate) > 0.5 and _clip_name.begins_with("idle"):    # shuffle round on the spot
			_phase = fposmod(_phase + absf(_yaw_rate) * dt * 0.28, 1.0)
			_blend_out_legs("walk", _phase, clampf(absf(_yaw_rate) * 0.22, 0.0, 0.5))
		# Sea legs: the trunk stays upright while the deck heels.
		var up := global_basis.orthonormalized().inverse() * Vector3.UP
		if _clip_name not in ["climb", "swim", "tread", "bound"]:
			_out[1] = Quaternion(Vector3.BACK, clampf(-up.x * 0.55, -0.3, 0.3)) * Quaternion(Vector3.RIGHT, clampf(up.z * 0.45, -0.25, 0.25)) * _out[1]
		if _drunk > 0.02:
			var a := sin(_time * 1.35) + 0.6 * sin(_time * 2.31 + 1.0)
			var c := sin(_time * 1.1 + 2.0) + 0.5 * sin(_time * 2.7)
			_out[0] = Quaternion(Vector3.BACK, a * 0.075 * _drunk) * Quaternion(Vector3.RIGHT, c * 0.05 * _drunk) * _out[0]
			_out_hip += Vector3(-a * 0.055, -0.03, c * 0.03) * _drunk
			_out[2] = _out[2] * Quaternion(Vector3.BACK, -a * 0.12 * _drunk) * Quaternion(Vector3.RIGHT, -0.10 * _drunk)
			_out[4] = _out[4] * Quaternion(Vector3.BACK, sin(_time * 1.7) * 0.22 * _drunk) * Quaternion(Vector3.RIGHT, (-0.12 + c * 0.10) * _drunk)
			_out[6] = _out[6] * Quaternion(Vector3.BACK, (0.12 + 0.10 * c) * _drunk)
			_out[10] = _out[10] * Quaternion(Vector3.BACK, (-0.12 + 0.10 * a) * _drunk)
		if p.fear > 0.6:
			_out[2] = _out[2] * Quaternion(Vector3.UP, sin(_time * 41.0) * 0.008 * p.fear)
		_turn_head(dt)
	skeleton.set_bone_pose_position(0, PersonRig.REST[0] + _out_hip)
	for b in 20:
		skeleton.set_bone_pose_rotation(b, _out[b])
	_swing_cloth(dt, strides, speed, alive)
	for h: String in ["R", "L"]:             # a lantern always hangs straight down, with a little swing
		var thing := held(h)
		if kind_of(thing) == "lantern":
			var at := PersonRig.HAND_R if h == "R" else PersonRig.HAND_L
			var palm := (skeleton.global_basis * skeleton.get_bone_global_pose(at).basis * hand_node(h).basis).orthonormalized()
			var swing := Quaternion(Vector3.RIGHT, _tails[2].x * 0.7) * Quaternion(Vector3.BACK, _tails[2].y)
			thing.basis = palm.inverse() * Basis(Quaternion(Vector3.UP, global_rotation.y) * swing)

func _turn_head(dt: float) -> void:
	var want := Vector2.ZERO
	if _look_target != Vector3.INF:
		var d := global_transform.affine_inverse() * _look_target - Vector3(0, 1.55, 0)
		want = Vector2(clampf(atan2(-d.x, -d.z), -1.35, 1.35), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.6))
		if d.z > 0.0 and absf(d.x) < d.z * 0.3:
			want = Vector2.ZERO              # straight behind: give up instead of snapping side to side
	elif absf(_yaw_rate) > 0.3:
		want.x = clampf(_yaw_rate * 0.14, -0.5, 0.5)       # eyes lead a turn
	_look = _look.lerp(want, 1.0 - exp(-6.0 * dt))
	if _look.length() < 0.004:
		return
	_out[2] = _out[2] * Quaternion(Vector3.UP, _look.x * 0.18)
	_out[3] = _out[3] * Quaternion(Vector3.UP, _look.x * 0.32) * Quaternion(Vector3.RIGHT, _look.y * 0.35)
	_out[4] = _out[4] * Quaternion(Vector3.UP, _look.x * 0.50) * Quaternion(Vector3.RIGHT, _look.y * 0.65)

## Coat tails and long hair: damped springs that gravity, motion and the thighs push around.
func _swing_cloth(dt: float, _strides: bool, speed: float, alive: bool) -> void:
	var down := (global_basis.orthonormalized() * Basis(_out[0])).inverse() * Vector3.DOWN
	var flat := absf(down.y) < 0.55          # lying down: let the coat lie
	var gx := clampf(atan2(-down.z, -down.y), -1.2, 1.2) if not flat else 0.0
	var gz := clampf(atan2(down.x, -down.y), -0.9, 0.9) if not flat else 0.0
	var flutter := 0.035 * sin(_time * 5.3) + 0.02 * sin(_time * 8.9 + 1.7)
	var drag := clampf(_vel.z * 0.085, -0.45, 0.35)            # moving forward (-Z) trails backward
	var flare := clampf(absf(_yaw_rate) * 0.05, 0.0, 0.28)
	var room := clampf((PersonRig.REST[0].y + _out_hip.y + 0.04) / 0.62, 0.05, 1.0)
	var floor_angle := acos(room) if not flat and not _clip_name in ["swim", "tread", "carried", "float", "climb"] else 0.0    # low down, the skirts spread over the floor
	var h := minf(dt, 0.034)
	for i in 5:
		var want := Vector2(gx + drag, gz + clampf(-_vel.x * 0.06, -0.3, 0.3) + clampf(_yaw_rate * 0.03, -0.2, 0.2))
		if i < 4:
			var side := 1.0 if i % 2 == 0 else -1.0
			var leg := _out[PersonRig.LEG_R if side > 0.0 else PersonRig.LEG_L] * Vector3.DOWN
			var thigh := atan2(-leg.z, -leg.y)
			want.x += flutter * (1.0 + speed * 0.4) * (1.0 if i < 2 else 1.4) * (1.0 if side > 0.0 else 0.7)
			want.y += side * (flare + 0.02 * speed)
			if flat:
				want = Vector2(thigh * 0.7, leg.x)
				if down.z > 0.4 and i >= 2:      # on the back: lies under the legs, not through the floor
					want.x += 0.26
				elif down.z < -0.4 and i < 2:
					want.x -= 0.24
			elif i < 2:                      # a thigh lifts its panel a little way, then slips out past it
				want.x = maxf(want.x, minf(thigh * 0.86, 0.62))
				want.y += side * maxf(0.0, thigh - 0.60) * 0.42
				want.x = maxf(want.x, floor_angle)
			else:
				want.x = clampf(want.x, -1.3, 0.25)
				want.x = minf(minf(want.x, thigh * 0.62 + 0.02), -floor_angle)
			want.y = maxf(want.y * side, asin(clampf(leg.x * side, -1.0, 1.0)) * 0.8 if not flat else -9.0) * side
		else:
			var hd := (skeleton.global_basis.orthonormalized() * skeleton.get_bone_global_pose(PersonRig.HEAD).basis).inverse() * Vector3.DOWN
			want = Vector2(clampf(atan2(-hd.z, -hd.y) + drag * 1.2, -1.4, 0.12), clampf(atan2(hd.x, -hd.y), -0.6, 0.6)) if alive and hd.y < -0.2 else Vector2.ZERO
		var stiff := 95.0 if i < 4 else 130.0
		_tails_v[i] += ((want - _tails[i]) * stiff - _tails_v[i] * 11.0) * h
		_tails[i] += _tails_v[i] * h
		if i < 2:                            # cloth never passes through the thigh
			var leg2 := _out[PersonRig.LEG_R if i == 0 else PersonRig.LEG_L] * Vector3.DOWN
			_tails[i].x = maxf(_tails[i].x, minf(atan2(-leg2.z, -leg2.y) * 0.80 - 0.02, 0.60)) if not flat else _tails[i].x
		var bone := PersonRig.SKIRT_FR + i if i < 4 else PersonRig.HAIR
		skeleton.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, _tails[i].x) * Quaternion(Vector3.BACK, _tails[i].y))

var _sampled_hip := Vector3.ZERO
func _sample(c: PersonClips.Clip, t: float, into: Array[Quaternion]) -> void:
	var n := c.frames.size()
	var x := t * (n if c.loop and c != PersonClips.get_clip("helm") else n - 1)
	var i := mini(int(x), n - 1)
	var j := (i + 1) % n if c.loop else mini(i + 1, n - 1)
	var f := x - i
	var a: Array[Quaternion] = c.frames[i]
	var b: Array[Quaternion] = c.frames[j]
	for k in 20:
		into[k] = a[k].slerp(b[k], f)
	_sampled_hip = c.hip[i].lerp(c.hip[j], f)

func _blend(clip: String, t: float, first: int, last: int, amount: float) -> void:
	var c := PersonClips.get_clip(clip)
	var n := c.frames.size()
	var x := t * (n if c.loop else n - 1)
	var i := mini(int(x), n - 1)
	var j := (i + 1) % n if c.loop else mini(i + 1, n - 1)
	var a: Array[Quaternion] = c.frames[i]
	var b: Array[Quaternion] = c.frames[j]
	for k in range(first, mini(last, 20)):
		_base[k] = _base[k].slerp(a[k].slerp(b[k], x - i), amount)
	if first == 0:
		_base_hip = _base_hip.lerp(c.hip[i].lerp(c.hip[j], x - i), amount)

func _blend_out_legs(clip: String, t: float, amount: float) -> void:
	var c := PersonClips.get_clip(clip)
	var a: Array[Quaternion] = c.frames[int(t * c.frames.size()) % c.frames.size()]
	for k in range(PersonRig.LEG_R, 20):
		_out[k] = _out[k].slerp(a[k], amount)

## A sensible pose before the first update, and for shots without a Person.
func _pose_now() -> void:
	show_clip("idle_a", _t)

## Shows one frame of a clip (tests, portraits, ghosts).
func show_clip(clip: String, t: float) -> void:
	_clip = PersonClips.get_clip(clip)
	_clip_name = clip
	_t = t
	_sample(_clip, t, _base)
	_base_hip = _sampled_hip
	skeleton.set_bone_pose_position(0, PersonRig.REST[0] + _base_hip)
	for b in 20:
		_out[b] = _base[b]
		skeleton.set_bone_pose_rotation(b, _base[b])
