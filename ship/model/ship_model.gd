class_name ShipModel extends Node3D
## What a ship looks like. A child of Ship; reads its state every frame and never writes to it.
##   ShipModel.create(ship)              builds and attaches it
##   set_cutaway(room, camera_pos)       call every frame from the camera, "" when the captain is on an open deck or ashore
##   set_windows_lit(b)                  the stern lights: is anyone awake in there?
##   set_room_water(room, local_y)       called from Ship.room_water_y(room) if the ship has it
##   guns[mark]                          Node3D of each working gun on the sloop (for recoil); muzzle(mark) in world space
##   show_cable(b)                       the anchor cable of a ship at anchor

const BAKED := "res://assets/ships/%s.res"
static var _meshes := {}                        ## layout id -> {chunk: ArrayMesh}, shared by every ship of that kind
static var _cut_mats: Array[ShaderMaterial] = []
static var _cut_owner: ShipModel

var ship: Ship
var rig: ShipRig
var guns := {}
var parts := {}                                 ## chunk name -> MeshInstance3D
var _glass: ShaderMaterial
var _sail_mat: ShaderMaterial
var _wheel: Node3D
var _flag: MeshInstance3D
var _pennant: MeshInstance3D
var _name_board: Label3D
var _water := {}
var _cut := 0.0
var _room_cut := 0.0
var _want_room := ""
var _cut_age := 99.0
var _seen_flag := "?"
var _wheel_turn := 0.0

static func create(s: Ship) -> ShipModel:
	var m := ShipModel.new()
	m.name = "Model"
	m.ship = s
	s.add_child(m)
	m._build()
	return m

# --- building -------------------------------------------------------------------------
static func fingerprint(l: ShipLayout) -> int:
	return hash([l.length, l.half_beam_max, l.bow_taper, l.stern_taper, l.stern_beam, l.keel_y, l.wall_top, l.floors, l.walls, l.stairs, l.hull_openings, l.rooms])

static func meshes_for(l: ShipLayout) -> Dictionary:
	if not _meshes.has(l.id):
		var path := BAKED % l.id
		if ResourceLoader.exists(path):
			var r: Resource = load(path)
			if r.get_meta("fingerprint", 0) == fingerprint(l):
				_meshes[l.id] = r.get_meta("chunks")
		if not _meshes.has(l.id):                    # layout changed since the last bake: still correct, only plainer
			push_warning("ship art for '%s' is out of date, run tools/bake_ships.sh" % l.id)
			var out := {}
			var kits := ShipBuilder.new(l).build()
			for k in kits:
				out[k] = kits[k].mesh()
			_meshes[l.id] = out
	return _meshes[l.id]

func _build() -> void:
	var l := ship.layout
	var meshes := meshes_for(l)
	var wood := _watch(Props.material())
	_glass = ShaderMaterial.new()
	_glass.shader = load("res://assets/materials/window.gdshader")
	_watch(_glass)
	for c: String in meshes:
		if c.begins_with("yards") or c in ["boom", "gaff", "sails"]:
			continue
		var n := MeshInstance3D.new()
		n.name = c
		n.mesh = meshes[c]
		n.material_override = _glass if c == "glass" else wood
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if c in ["rig", "cable"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c == "shadow":                             # the visible hull is cut open round the captain; this one never is
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			n.material_override = StandardMaterial3D.new()
		if l.rooms.has(c) and l.rooms[c].indoors:     # from farther off a gunport is a dark dot, whatever is behind it
			Detail.until(n, l.length * 0.5 + 70.0)
		add_child(n)
		parts[c] = n
	if meshes.has("sails"):
		_sail_mat = ShaderMaterial.new()
		_sail_mat.shader = load("res://assets/materials/sail.gdshader")
		_sail_mat.set_shader_parameter("grain", load("res://assets/textures/grain.png"))
		_watch(_sail_mat)
		rig = ShipRig.new()
		rig.name = "Rig"
		add_child(rig)
		rig.setup(ship, meshes, wood, _sail_mat)
		_flags()
	if l.id != "rowboat":
		_wheel = Props.make("wheel")
		add_child(_wheel)
		_wheel.position = l.marks.helm + Vector3(0, 0, -0.40)    # arm's length for PersonModel's "helm" pose
	if l.id == "sloop":
		for g in ["gun_p", "gun_s", "gun_p2", "gun_s2"]:
			var m: Vector3 = l.marks[g]
			var n := Props.make("cannon")
			var s := signf(m.x)
			add_child(n)
			n.scale = Vector3.ONE * 0.72
			n.rotation.y = -s * PI / 2
			n.position = Vector3(s * (l.half_beam(m.z) - 0.47), m.y, m.z)
			guns[g] = n
	_label()

func _watch(m: ShaderMaterial) -> ShaderMaterial:
	if not _cut_mats.has(m):
		_cut_mats.append(m)
	return m

func _flags() -> void:
	var pl := rig.p
	_flag = Props.flag("navy", pl.flag[1], true)
	_watch(_flag.material_override)
	add_child(_flag)
	_flag.position = pl.flag[0]
	if pl.pennant != null:
		_pennant = Props.flag("navy", Vector2(9.0, 0.5), true)
		_pennant.material_override.set_shader_parameter("pennant", 1.0)
		_watch(_pennant.material_override)
		add_child(_pennant)
		_pennant.position = pl.pennant

func _label() -> void:
	var at := {"sloop": [Vector3(0, 1.75, 0.17), 0.3], "prison": [Vector3(0, 4.32, 0.22), 0.36], "frigate": [Vector3(0, 4.94, 0.22), 0.38]}
	if not at.has(ship.layout_id):
		return
	_name_board = Label3D.new()
	_name_board.font_size = 96
	_name_board.outline_size = 0
	_name_board.pixel_size = at[ship.layout_id][1] / 96.0
	_name_board.modulate = Color("#c9a14e")
	_name_board.shaded = true
	_name_board.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_name_board.position = at[ship.layout_id][0] + Vector3(0, 0, ship.layout.length * 0.5)
	add_child(_name_board)

func muzzle(gun: String) -> Vector3:
	return guns[gun].to_global(Vector3(0, 0.58, -1.05)) if guns.has(gun) else ship.mark(gun)

func set_windows_lit(b: bool) -> void:
	_glass.set_shader_parameter("lit", 1.0 if b else 0.0)

func show_cable(b: bool) -> void:
	if parts.has("cable"):
		parts.cable.visible = b

# --- every frame ------------------------------------------------------------------------
func _process(delta: float) -> void:
	if rig:
		rig.update(delta)
		_sail_mat.set_shader_parameter("thin", 1.0 if Game.captain and Game.captain.ship == ship else 0.0)
	if _wheel:
		_wheel_turn = lerpf(_wheel_turn, -ship.rudder * 4.0, 1.0 - exp(-delta * 4.0))
		_wheel.get_node("Spin").rotation.z = _wheel_turn
	if _flag:
		if ship.flag != _seen_flag:
			_seen_flag = ship.flag
			Props.set_flag(_flag, ship.flag)
			if _pennant: _pennant.visible = ship.flag == "navy"
		var w := rig.wind_local()
		var yaw := atan2(-w.z, w.x)
		_flag.rotation.y = yaw
		if _pennant: _pennant.rotation.y = yaw
	if _name_board and _name_board.text != ship.ship_name:
		_name_board.text = ship.ship_name
	if parts.has("cable"):
		show_cable(ship.anchor_down)
	if ship.has_method("room_water_y"):
		for r in ship.layout.rooms:
			if ship.layout.rooms[r].indoors:
				set_room_water(r, ship.call("room_water_y", r))
	if Engine.get_process_frames() % 10 == 0:
		_hide_deep_rooms()
	if _cut_owner == self:
		_animate_cut(delta)

## From the weather deck nobody sees past the first deck below: spare the rooms at the bottom of the ship.
func _hide_deep_rooms() -> void:
	var cam := get_viewport().get_camera_3d()
	var low := -INF
	if cam:
		low = ship.to_local(cam.global_position).y
		if Game.captain and Game.captain.ship == ship:
			low = minf(low, ship.to_local(Game.captain.global_position).y)
	for r in ship.layout.rooms:
		if parts.has(r) and ship.layout.rooms[r].indoors:
			parts[r].visible = low - ship.layout.rooms[r].floor < 5.0

func set_room_water(room: String, local_y: float) -> void:
	var r: Dictionary = ship.layout.rooms[room]
	if not (local_y > r.floor + 0.02):                     # also catches NAN
		if _water.has(room): _water[room].visible = false
		return
	if not _water.has(room):
		var b: AABB = r.aabb
		var st := MeshKit.new()
		var prev: Array = []
		for i in 13:
			var z := lerpf(b.position.z + 0.07, b.end.z - 0.07, i / 12.0)
			var x := ship.layout.half_beam(z) - 0.1
			var row: Array = []
			for j in 9:
				row.append(st.vert(Vector3(x * (j / 4.0 - 1.0), 0, z), Vector3.UP, 0, 0))
			if prev:
				for j in 8:
					st.quad_i(prev[j], prev[j + 1], row[j + 1], row[j])
			prev = row
		var n := MeshInstance3D.new()
		n.mesh = st.mesh()
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/materials/room_water.gdshader")
		m.set_shader_parameter("grain", load("res://assets/textures/grain.png"))
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_water[room] = n
	_water[room].visible = true
	_water[room].position.y = local_y

# --- cutaway ------------------------------------------------------------------------------
## Open up everything between the camera and the captain. Call each frame while the captain is aboard.
func set_cutaway(room: String, camera_pos: Vector3) -> void:
	if _cut_owner != self:
		if room == "" and is_instance_valid(_cut_owner) and _cut_owner._cut_age < 0.3:
			return                                          # another ship is showing its insides
		_cut_owner = self
	_cut_age = 0.0
	var l := ship.layout
	var inv := ship.get_global_transform_interpolated().affine_inverse() if ship.is_inside_tree() else Transform3D()
	var cam := inv * camera_pos
	var inside: bool = room != "" and l.rooms.has(room) and l.rooms[room].indoors
	_want_room = room if inside else ""
	var focus := cam + Vector3(0, 0, -0.01)
	var c := Game.captain
	if c and c.ship == ship:
		focus = inv * c.get_global_transform_interpolated().origin + Vector3(0, 1.1, 0)
	elif inside:
		focus = l.rooms[room].aabb.get_center()
	if inside:
		var b: AABB = l.rooms[room].aabb
		var z := clampf(cam.z, b.position.z + 0.4, b.end.z - 0.4)
		var x := minf(l.half_beam(z), l.half_beam(clampf(focus.z, b.position.z, b.end.z))) - 0.3
		_param("cut_min", Vector3(-x, b.position.y + 0.02, b.position.z + 0.1))
		_param("cut_max", Vector3(x, b.end.y - 0.42, b.end.z - 0.1))      # just under the beams
	_param("cut_inv", Projection(inv))
	_param("cut_cam", cam)
	_param("cut_focus", focus)

func _animate_cut(delta: float) -> void:
	_cut_age += delta
	var on := _cut_age < 0.3
	_cut = move_toward(_cut, 1.0 if on else 0.0, delta * 6.0)
	_room_cut = move_toward(_room_cut, 1.0 if on and _want_room != "" else 0.0, delta * 6.0)
	_param("cut_on", _cut)
	_param("cut_room", _room_cut)
	if _cut <= 0.0 and not on:
		_cut_owner = null

static func _param(n: String, v: Variant) -> void:
	for m in _cut_mats:
		m.set_shader_parameter(n, v)
