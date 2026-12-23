class_name Props extends RefCounted
## Every loose object. Props.make(name) gives a Node3D with its origin on the floor (or at the hinge, or the grip for things
## held in the hand), facing -Z. Meshes are cached, so the tenth barrel costs nothing.
## Moving parts are named children: "Spin" (wheel, winch), "Bell", "Rope" (bell rope), "Handle" (pump), "Glow" (flame).

const M := preload("res://ship/model/mesh_kit.gd")
static var _cache := {}
static var _mat: ShaderMaterial
static var _flag_mesh: ArrayMesh
static var P: Dictionary = ShipBuilder.palette("prison")

const HANDHELD := ["keys", "hook", "cutlass", "pistol", "lantern"]
const NAMES := ["barrel", "rum_barrel", "keg", "crate", "chest", "coil", "stove", "hammock", "desk", "bed", "table", "bench", "bell", "winch",
	"cannon", "swivel", "lantern", "ladder", "cage_wall", "cage_door", "door", "iron_door", "hatch_cover", "keys", "signal_book", "navy_coat",
	"bottle", "hook", "cutlass", "pistol", "planks", "bucket", "pump", "wheel", "compass", "chart_table", "rowboat_oars", "signal_lamp", "flag",
	"transfer_order", "powder", "whistle", "spyglass"]

## The one material shared by ships and props.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/materials/ship.gdshader")
		_mat.set_shader_parameter("grain", load("res://assets/textures/grain.png"))
	return _mat

static func make(name: String) -> Node3D:
	match name:
		"iron_keys": name = "keys"
		"shot": name = "pistol"
	match name:
		"hatch_cover": return hatch_cover(Vector2(1.6, 2.6))
		"cage_wall": return cage_wall(1.2)
		"cage_door": return cage_door(1.2)
		"door": return door(1.1, 2.1)
		"iron_door": return iron_door(1.1, 2.1)
		"flag": return flag("navy", Vector2(1.5, 0.95))
	var n := _node(name, {"Mesh": func(k): draw(k, name)})
	match name:
		"wheel": _part(n, "Spin", Vector3(0, 1.12, -0.18), func(k): _wheel_rim(k))
		"winch": _part(n, "Spin", Vector3(0, 0.46, 0), func(k): _winch_drum(k))
		"bell":
			_part(n, "Bell", Vector3(0, 1.62, 0), func(k): _bell_cup(k))
			_part(n, "Rope", Vector3(0, 1.2, 0), func(k): _bell_rope(k))
		"pump": _part(n, "Handle", Vector3(0, 0.98, 0.12), func(k): _pump_handle(k))
		"lantern": _part(n, "Glow", Vector3.ZERO, func(k): _lantern_glow(k, 1.0))
		"signal_lamp": _part(n, "Glow", Vector3(0, 0.9, 0), func(k): _lantern_glow(k, 1.7))
		"stove": _part(n, "Glow", Vector3.ZERO, func(k): _stove_glow(k))
	if n.has_node("Glow"):
		set_glow(n, false)
	return n

## Flame of a lantern, lamp or stove.
static func set_glow(n: Node3D, on: bool) -> void:
	if n.has_node("Glow"):
		n.get_node("Glow").visible = on

static func door(w: float, ht: float) -> Node3D:       ## leaf runs from the hinge toward +X
	return _node("door%.2f,%.2f" % [w, ht], {"Mesh": func(k): _door(k, w - 0.03, ht - 0.03)})

static func iron_door(w: float, ht: float) -> Node3D:
	return _node("iron%.2f,%.2f" % [w, ht], {"Mesh": func(k): _iron_door(k, w - 0.03, ht - 0.03)})

static func hatch_cover(size: Vector2) -> Node3D:      ## hinge along Z, leaf toward +X; size = (x, z)
	return _node("hatch%.2f,%.2f" % [size.x, size.y], {"Mesh": func(k): _hatch_cover(k, size)})

static func cage_wall(w: float, ht := 2.6) -> Node3D:  ## along +X from the origin
	return _node("cage%.2f,%.2f" % [w, ht], {"Mesh": func(k): _bars(k, w, ht, false)})

static func cage_door(w: float, ht := 2.6) -> Node3D:  ## hinge at the origin, leaf toward +X, fixed bars above 2 m not included
	return _node("cdoor%.2f,%.2f" % [w, ht], {"Mesh": func(k): _bars(k, w - 0.03, ht, true)})

static func flag(design: String, size := Vector2(1.5, 0.95), streaming := false) -> MeshInstance3D:
	if _flag_mesh == null:
		var k := MeshKit.new()
		var rows: Array = []
		for i in 25:
			var row: Array = []
			for j in 5:
				row.append(k.vert(Vector3(i / 24.0, -j / 4.0, 0), Vector3.BACK, i / 24.0, j / 4.0))
			rows.append(row)
		for i in 24:
			for j in 4:
				k.quad_i(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1])
		_flag_mesh = k.mesh()
	var n := MeshInstance3D.new()
	n.mesh = _flag_mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/materials/flag.gdshader")
	m.set_shader_parameter("atlas", load("res://assets/textures/flags.png"))
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("wind", 1.0 if streaming else 0.25)
	n.material_override = m
	n.custom_aabb = AABB(Vector3(-size.x, -size.y - size.x, -size.x), Vector3(size.x * 2, size.y + size.x * 1.5, size.x * 2))
	set_flag(n, design)
	return n

static func set_flag(n: MeshInstance3D, design: String) -> void:
	n.visible = design in ["navy", "merchant", "pirate"]
	n.material_override.set_shader_parameter("design", float(maxi(0, ["navy", "merchant", "pirate"].find(design))))

static func _node(key: String, parts: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = key.capitalize().replace(" ", "").validate_node_name()
	n.set_meta("prop", key)
	for p in parts:
		_part(n, p, Vector3.ZERO, parts[p])
	return n

static func _part(n: Node3D, part: String, at: Vector3, build: Callable) -> void:
	var key: String = n.get_meta("prop") + "/" + part
	if not _cache.has(key):
		var k := MeshKit.new()
		build.call(k)
		_ground(k)
		_cache[key] = k.mesh()
	var m := MeshInstance3D.new()
	m.name = part
	m.mesh = _cache[key]
	m.material_override = material()
	m.position = at
	Detail.until(m, clampf(_cache[key].get_aabb().get_longest_axis_size() * 80.0, 45.0, 150.0))
	n.add_child(m)

## Cheap contact shade: darker near the floor and on undersides.
static func _ground(k: MeshKit) -> void:
	for i in k.pos.size():
		var s := clampf(0.55 + k.pos[i].y * 1.1, 0.55, 1.0) * (0.75 if k.nrm[i].y < -0.5 else 1.0)
		k.col[i].a = s

# --- drawing --------------------------------------------------------------------
## Draw a prop into an existing kit, for scenery merged into a ship chunk.
static func draw(k: MeshKit, name: String) -> void:
	match name:
		"barrel": _barrel(k, 0.3, 0.86, Color(P.timber).lightened(0.05), P.iron)
		"rum_barrel":
			_barrel(k, 0.3, 0.86, ShipBuilder.hex("#8d5a2c"), P.brass)
			k.use(M.WOOD, P.dark)
			k.cyl(Vector3(0, 0.2, -0.29), Vector3(0, 0.2, -0.42), 0.03, 0.025, 8)
			k.use(M.BRASS, P.brass)
			k.cyl(Vector3(0, 0.17, -0.37), Vector3(0, 0.28, -0.37), 0.014, 0.014, 6)
			k.use(M.PLAIN, P.white)                                        # three chalked crosses
			for i in 3:
				for s in [-1.0, 1.0]:
					k.box(Transform3D(Basis(Vector3.BACK, s * 0.75), Vector3((i - 1) * 0.12, 0.55, -0.338 + 0.02 * absf(i - 1))), Vector3(0.018, 0.12, 0.008), 0.0)
		"keg": _keg(k)
		"crate": _crate(k)
		"chest": _chest(k)
		"coil": k.coil(Vector3.ZERO, 0.42, 0.035, 5, 3)
		"stove": _stove(k)
		"hammock": _hammock(k)
		"desk": _desk(k)
		"bed": _bed(k)
		"table": _table(k)
		"bench":
			k.use(M.WOOD, P.timber)
			k.block(Vector3(0, 0.43, 0), Vector3(1.6, 0.05, 0.3))
			for s in [-0.62, 0.62]:
				k.beam(Vector3(s * 1.05, 0, 0), Vector3(s, 0.42, 0), 0.28, 0.05, Vector3.BACK)
			k.beam(Vector3(-0.6, 0.2, 0), Vector3(0.6, 0.2, 0), 0.04, 0.06)
		"bell": _belfry(k)
		"winch": _winch_frame(k)
		"cannon": cannon(k, 1.0)
		"swivel": _swivel(k)
		"lantern": _lantern(k, 1.0)
		"ladder":
			k.use(M.WOOD, P.timber)
			for s in [-0.21, 0.21]:
				k.block(Vector3(s, 1.3, 0), Vector3(0.06, 2.6, 0.08))
			for i in 9:
				k.cyl(Vector3(-0.22, 0.22 + i * 0.28, 0), Vector3(0.22, 0.22 + i * 0.28, 0), 0.02, 0.02, 6)
		"keys": _keys(k)
		"signal_book": _book(k)
		"navy_coat": _coat(k)
		"bottle":
			k.use(M.PLAIN, ShipBuilder.hex("#25391f"))
			k.lathe(Transform3D(), [Vector2(0.05, 0), Vector2(0.056, 0.02), Vector2(0.052, 0.14), Vector2(0.018, 0.2), Vector2(0.015, 0.27), Vector2(0.02, 0.27), Vector2(0.02, 0.285)], 10, true)
			k.use(M.WOOD, P.rope)
			k.cyl(Vector3(0, 0.28, 0), Vector3(0, 0.3, 0), 0.013, 0.012, 6)
		"hook": _hook(k)
		"cutlass": _cutlass(k)
		"pistol": _pistol(k)
		"planks":
			for i in 5:
				k.use(M.WOOD, Color(P.timber).lerp(P.deck, 0.2 * i))
				k.box(Transform3D(Basis(Vector3.UP, (i % 3 - 1) * 0.05), Vector3((i % 2 - 0.5) * 0.22, 0.03 + (i / 2) * 0.05, (i % 3) * 0.05)), Vector3(0.22, 0.045, 1.9 - 0.1 * i), 0.01)
			k.use(M.ROPE, P.rope)
			for z in [-0.5, 0.5]:
				k.tube([Vector3(-0.24, 0.01, z), Vector3(-0.24, 0.12, z), Vector3(-0.1, 0.165, z), Vector3(0.12, 0.165, z), Vector3(0.24, 0.12, z), Vector3(0.24, 0.01, z)], 0.014)
		"bucket":
			k.use(M.PAINT, P.bulwark)
			k.lathe(Transform3D(), [Vector2(0, 0.02), Vector2(0.12, 0.02), Vector2(0.12, 0), Vector2(0.155, 0.28), Vector2(0.14, 0.28), Vector2(0.11, 0.05), Vector2(0, 0.05)], 12)
			k.use(M.IRON, P.iron)
			k.lathe(Transform3D(), [Vector2(0.142, 0.19), Vector2(0.149, 0.19), Vector2(0.153, 0.225), Vector2(0.146, 0.225)], 12)
			k.use(M.ROPE, P.rope)
			k.tube(range(9).map(func(i): return Vector3(cos(PI * i / 8.0) * 0.15, 0.27 + sin(PI * i / 8.0) * 0.17, 0)), 0.012)
		"pump": _pump(k)
		"wheel": _wheel_stand(k)
		"compass": _compass(k)
		"chart_table": _chart_table(k)
		"rowboat_oars":
			for s in [-0.09, 0.09]:
				oar(k, Vector3(s, 0.04, 1.2), Vector3(s * 1.4, 0.05, -1.2))
		"signal_lamp":
			k.use(M.IRON, P.iron)
			for i in 3:
				var a := TAU * i / 3.0
				k.cyl(Vector3(cos(a) * 0.3, 0, sin(a) * 0.3), Vector3(0, 0.88, 0), 0.018, 0.022, 6)
			k.xf = k.xf * Transform3D(Basis(), Vector3(0, 0.9, 0))
			_lantern(k, 1.7)
			k.use(M.IRON, P.iron)                                        # shutter paddle
			k.block(Vector3(0.21, 0.23, 0), Vector3(0.02, 0.36, 0.26), 0.005)
			k.cyl(Vector3(0.2, 0.3, 0.12), Vector3(0.34, 0.24, 0.16), 0.012, 0.016, 6)
		"transfer_order":                                                  # folded letter with a seal
			k.use(M.PLAIN, ShipBuilder.hex("#d9cba6"))
			k.box(Transform3D(Basis(Vector3.UP, 0.1), Vector3(0, 0.004, 0)), Vector3(0.16, 0.006, 0.22), 0.002)
			k.box(Transform3D(Basis(Vector3.UP, 0.1) * Basis(Vector3.BACK, 0.08), Vector3(0.0, 0.012, 0)), Vector3(0.155, 0.003, 0.11), 0.0)
			k.use(M.PLAIN, ShipBuilder.hex("#8e1f1a"))
			k.lathe(Transform3D(Basis(), Vector3(0, 0.014, 0.05)), [Vector2(0.024, 0), Vector2(0.022, 0.006), Vector2(0.012, 0.007), Vector2(0, 0.004)], 10)
			k.block(Vector3(0.0, 0.01, 0.1), Vector3(0.018, 0.002, 0.08), 0.0)
		"powder":                                                          # flask made of horn
			k.use(M.PLAIN, ShipBuilder.hex("#6d4f31"))
			k.limb([Vector3(0, 0.035, 0.1), Vector3(0, 0.045, 0.02), Vector3(0.02, 0.05, -0.07), Vector3(0.06, 0.055, -0.13)], [0.045, 0.045, 0.028, 0.013], 10)
			k.use(M.BRASS, P.brass)
			k.limb([Vector3(0, 0.035, 0.115), Vector3(0, 0.036, 0.095)], [0.048, 0.049], 10)
			k.limb([Vector3(0.06, 0.055, -0.13), Vector3(0.078, 0.057, -0.155)], [0.016, 0.009], 8)
			k.use(M.ROPE, P.rope)
			k.sag_rope(Vector3(0, 0.08, 0.09), Vector3(0.06, 0.06, -0.12), 0.004, -0.05, 8, 4)
		"whistle":                                                         # bosun's call
			k.use(M.IRON, ShipBuilder.hex("#b9bcc0"))
			k.cyl(Vector3(0, 0.012, 0.05), Vector3(0, 0.014, -0.045), 0.0045, 0.0035, 7)
			k.lathe(Transform3D(Basis(), Vector3(0, 0.002, -0.052)), [Vector2(0, 0), Vector2(0.009, 0.003), Vector2(0.011, 0.01), Vector2(0.008, 0.018), Vector2(0, 0.02)], 9)
			k.block(Vector3(0, 0.006, 0.0), Vector3(0.002, 0.012, 0.06), 0.0)
		"spyglass":
			k.use(M.WOOD, ShipBuilder.hex("#5a3520"))
			k.cyl(Vector3(0, 0.03, 0.02), Vector3(0, 0.03, -0.2), 0.026, 0.029, 12)
			k.use(M.BRASS, P.brass)
			for d in [[0.2, 0.02, 0.018, 0.019], [-0.2, -0.225, 0.032, 0.032], [0.03, 0.01, 0.028, 0.028], [0.215, 0.195, 0.022, 0.022]]:
				k.cyl(Vector3(0, 0.03, d[0]), Vector3(0, 0.03, d[1]), d[2], d[3], 12)
		_: push_error("no prop " + name)

static func _barrel(k: MeshKit, r: float, ht: float, wood: Color, hoop: Color) -> void:
	k.use(M.PLANK, wood)
	var top := ht * 0.965
	var rr := r * 0.84
	# plank V runs around the barrel, so the shader draws the staves
	var prof := [Vector2(rr, 0), Vector2(r * 0.95, ht * 0.2), Vector2(r, ht * 0.5), Vector2(r * 0.95, ht * 0.8), Vector2(rr, ht), Vector2(rr, ht), Vector2(rr - 0.025, ht), Vector2(rr - 0.025, ht), Vector2(rr - 0.03, top)]
	var first := k.pos.size()
	k.lathe(Transform3D(), prof, 16)
	for i in range(first, k.pos.size()):
		var j := (i - first) % 17
		k.uv[i].y = j                                               # one stave per side
	for y in [top, 0.03]:
		var a := k.pos.size()
		k.disc(Transform3D(Basis(), Vector3(0, y, 0)), rr - 0.028, 14, 1.0 if y == top else -1.0)
		for i in range(a, k.pos.size()):
			k.uv[i].y /= 0.12
	k.use(M.IRON if hoop != P.brass else M.BRASS, hoop)
	for y in [0.04, 0.25, 0.69, 0.9]:
		var t: float = absf(y - 0.46) / 0.5
		var hr: float = lerpf(r, rr, t * t) + 0.007
		k.lathe(Transform3D(), [Vector2(hr - 0.01, ht * y), Vector2(hr, ht * y), Vector2(hr, ht * y), Vector2(hr, ht * y + 0.05), Vector2(hr, ht * y + 0.05), Vector2(hr - 0.01, ht * y + 0.05)], 16)

static func _keg(k: MeshKit) -> void:
	_barrel(k, 0.19, 0.46, ShipBuilder.hex("#6e4527"), ShipBuilder.hex("#a9743c"))
	k.use(M.PAINT, P.bulwark)                                       # red band and black mark: powder
	k.lathe(Transform3D(), [Vector2(0.188, 0.17), Vector2(0.196, 0.17), Vector2(0.196, 0.17), Vector2(0.196, 0.29), Vector2(0.196, 0.29), Vector2(0.188, 0.29)], 16)
	k.use(M.ROPE, P.rope)
	k.tube(range(7).map(func(i): return Vector3(cos(PI * i / 6.0) * 0.13, 0.45 + sin(PI * i / 6.0) * 0.08, 0)), 0.012)

static func _crate(k: MeshKit) -> void:
	k.use(M.PLANK, ShipBuilder.hex("#8a6a42"))
	k.block(Vector3(0, 0.35, 0), Vector3(0.74, 0.62, 0.74), 0.01, 0.17)
	k.use(M.WOOD, P.timber)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.block(Vector3(x * 0.36, 0.35, z * 0.36), Vector3(0.09, 0.7, 0.09), 0.015)
		for y in [0.045, 0.655]:
			k.block(Vector3(0, y, x * 0.37), Vector3(0.7, 0.09, 0.06), 0.012)
			k.block(Vector3(x * 0.37, y, 0), Vector3(0.06, 0.09, 0.7), 0.012)
		k.beam(Vector3(-0.3, 0.1, x * 0.375), Vector3(0.3, 0.6, x * 0.375), 0.035, 0.08, Vector3.UP, 0.01)
	k.use(M.ROPE, P.rope)
	for x in [-1.0, 1.0]:
		k.tube(range(6).map(func(i): return Vector3(x * (0.41 + sin(PI * i / 5.0) * 0.04), 0.5 - sin(PI * i / 5.0) * 0.1, -0.12 + 0.048 * i)), 0.014)

static func _chest(k: MeshKit) -> void:
	k.use(M.PLANK, ShipBuilder.hex("#64422a"))
	k.block(Vector3(0, 0.2, 0), Vector3(0.9, 0.36, 0.46), 0.015, 0.15)
	var lid: Array = []
	var n := 7
	for i in n:                                                     # barrel-topped lid
		var a := PI * i / (n - 1)
		lid.append(Vector3(0, 0.39 + sin(a) * 0.14, -cos(a) * 0.235))
	for i in n - 1:
		var c: Vector3 = (lid[i] + lid[i + 1]) * 0.5
		var d: Vector3 = (lid[i + 1] - lid[i])
		k.box(Transform3D(Basis(Vector3.RIGHT, -atan2(d.y, d.z)), c - Vector3(0, 0.012, 0)), Vector3(0.92, 0.03, d.length() + 0.012), 0.008)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.44, 0.43, 0), Vector3(0.03, 0.11, 0.38), 0.01)
	k.use(M.IRON, P.iron)
	for x in [-0.3, 0.3]:
		k.block(Vector3(x, 0.2, -0.236), Vector3(0.055, 0.36, 0.012), 0.004)
		for i in n - 1:
			var c: Vector3 = (lid[i] + lid[i + 1]) * 0.5
			var d: Vector3 = (lid[i + 1] - lid[i])
			k.box(Transform3D(Basis(Vector3.RIGHT, -atan2(d.y, d.z)), c + Vector3(x, 0.006, 0)), Vector3(0.055, 0.016, d.length() + 0.012), 0.003)
	k.use(M.BRASS, P.brass)
	k.block(Vector3(0, 0.33, -0.245), Vector3(0.12, 0.15, 0.025), 0.01)
	for s in [-1.0, 1.0]:
		k.ring(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(s * 0.465, 0.22, 0)), 0.06, 0.01, 10, 4)

static func _stove(k: MeshKit) -> void:
	# brick hearth, iron firehearth, copper, pan rail and flue to the deck above
	k.use(M.PLAIN, ShipBuilder.hex("#7a4632"))
	for i in 5:
		for j in 5:
			k.block(Vector3(-0.44 + i * 0.22 + (0.03 if j % 2 else -0.03), 0.04, -0.44 + j * 0.22), Vector3(0.2, 0.08, 0.205), 0.012)
	k.use(M.IRON, P.iron)
	k.block(Vector3(0, 0.62, 0.08), Vector3(0.88, 0.5, 0.72), 0.03)
	k.block(Vector3(0, 0.88, 0), Vector3(1.02, 0.05, 0.94), 0.015)
	for x in [-0.4, 0.4]:
		k.block(Vector3(x, 0.24, -0.3), Vector3(0.08, 0.34, 0.08))
		k.block(Vector3(x, 0.24, 0.38), Vector3(0.08, 0.34, 0.08))
	k.block(Vector3(0, 0.62, -0.3), Vector3(0.62, 0.36, 0.05), 0.02)
	for i in 4:
		k.block(Vector3(-0.18 + i * 0.12, 0.62, -0.335), Vector3(0.045, 0.24, 0.03), 0.008)
	k.cyl(Vector3(0.24, 0.9, 0.28), Vector3(0.24, 2.6, 0.28), 0.11, 0.1, 10, false)
	k.lathe(Transform3D(Basis(), Vector3(0.24, 0, 0.28)), [Vector2(0.12, 1.5), Vector2(0.14, 1.52), Vector2(0.14, 1.58), Vector2(0.12, 1.6)], 10)
	k.use(M.BRASS, ShipBuilder.hex("#b56a3c"))
	k.lathe(Transform3D(Basis(), Vector3(-0.2, 0.9, 0.05)), [Vector2(0.2, 0), Vector2(0.24, 0.08), Vector2(0.23, 0.26), Vector2(0.25, 0.28), Vector2(0.25, 0.28), Vector2(0.21, 0.28), Vector2(0.21, 0.28), Vector2(0.2, 0.2), Vector2(0, 0.2)], 14)
	k.use(M.IRON, P.iron)
	k.lathe(Transform3D(Basis(), Vector3(0.24, 0.905, -0.22)), [Vector2(0.0, 0.012), Vector2(0.12, 0.012), Vector2(0.15, 0.05), Vector2(0.14, 0.05), Vector2(0.11, 0.0)], 12)
	k.beam(Vector3(0.24, 0.95, -0.36), Vector3(0.24, 0.97, -0.62), 0.03, 0.015)

static func _stove_glow(k: MeshKit) -> void:
	k.use(M.GLOW, Color(1.0, 0.28, 0.05))
	for i in 5:
		k.block(Vector3(-0.24 + i * 0.12, 0.62, -0.328), Vector3(0.07, 0.22, 0.01), 0.0)
	k.use(M.GLOW, Color(1.0, 0.45, 0.1) * 0.6)
	k.block(Vector3(0, 0.3, 0.05), Vector3(0.6, 0.05, 0.5), 0.02)

static func _hammock(k: MeshKit) -> void:            ## origin where the sleeper's back is, slung along Z
	k.use(M.CLOTH, ShipBuilder.hex("#a59a7c"))
	var nu := 10
	var rows: Array = []
	for i in nu + 1:
		var t := float(i) / nu
		var z := (t - 0.5) * 2.0
		var w := 0.1 + 0.3 * sin(PI * t)
		var sag := 0.42 * pow(absf(z), 2.0)
		var row: Array = []
		for j in 7:
			var a := (j / 6.0 - 0.5) * 2.0
			var n := Vector3(-a * 0.8, 1, -z * 0.5).normalized()
			row.append(k.vert(Vector3(a * w, sag + a * a * 0.3 * sin(PI * t) - 0.04, z), n, z, a))
		rows.append(row)
	for i in nu:
		for j in 6:
			k.quad_i(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1])
	k.use(M.CLOTH, ShipBuilder.hex("#5a5f66"))                      # rolled blanket
	k.lathe(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.24, 0.2, 0.62)), [Vector2(0.02, 0), Vector2(0.09, 0.02), Vector2(0.1, 0.24), Vector2(0.09, 0.46), Vector2(0.02, 0.48)], 9)
	k.use(M.ROPE, P.rope)
	for s in [-1.0, 1.0]:
		var ring := Vector3(0, 0.8, s * 1.25)
		for j in 5:
			k.cyl(Vector3((j - 2) * 0.05, 0.4, s * 1.0), ring, 0.006, 0.006, 3, false)
		k.cyl(ring, Vector3(0, 1.32, s * 1.42), 0.014, 0.014, 5, false)

static func _desk(k: MeshKit) -> void:
	k.use(M.WOOD, ShipBuilder.hex("#5e3a24"))
	k.block(Vector3(0, 0.79, 0), Vector3(1.6, 0.05, 0.8), 0.018)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.55, 0.4, 0), Vector3(0.42, 0.74, 0.7), 0.02)
		for i in 3:
			k.use(M.WOOD, ShipBuilder.hex("#6d452b"))
			k.block(Vector3(s * 0.55, 0.17 + i * 0.23, 0.355), Vector3(0.36, 0.2, 0.02), 0.008)
			k.use(M.BRASS, P.brass)
			k.cyl(Vector3(s * 0.55, 0.17 + i * 0.23, 0.36), Vector3(s * 0.55, 0.17 + i * 0.23, 0.395), 0.018, 0.024, 8)
		k.use(M.WOOD, ShipBuilder.hex("#5e3a24"))
	k.block(Vector3(0, 0.5, -0.32), Vector3(0.7, 0.5, 0.03), 0.01)
	k.use(M.CLOTH, ShipBuilder.hex("#3b5240"))                      # baize
	k.block(Vector3(0, 0.817, 0), Vector3(1.4, 0.006, 0.62), 0.0)
	k.use(M.PLAIN, P.white)
	for i in 3:
		k.box(Transform3D(Basis(Vector3.UP, 0.3 - i * 0.35), Vector3(0.36 + i * 0.05, 0.824 + i * 0.004, 0.08 * i - 0.1)), Vector3(0.22, 0.004, 0.3), 0.0)
	k.use(M.IRON, P.iron)
	k.lathe(Transform3D(Basis(), Vector3(0.62, 0.82, -0.22)), [Vector2(0.045, 0), Vector2(0.05, 0.03), Vector2(0.025, 0.06), Vector2(0.03, 0.07)], 8, true)
	k.use(M.PLAIN, P.white)
	k.beam(Vector3(0.62, 0.87, -0.22), Vector3(0.7, 1.06, -0.28), 0.012, 0.03, Vector3.UP, 0.003)

static func _bed(k: MeshKit) -> void:
	k.use(M.WOOD, ShipBuilder.hex("#5e3a24"))
	k.block(Vector3(0, 0.3, 0), Vector3(0.98, 0.3, 1.98), 0.02)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.48, 0.52, 0), Vector3(0.05, 0.2, 1.98), 0.015)
		k.block(Vector3(0, 0.6 if s > 0 else 0.55, s * 0.98), Vector3(1.0, 0.7 if s > 0 else 0.45, 0.06), 0.025)
		k.block(Vector3(s * 0.44, 0.08, 0.9), Vector3(0.09, 0.16, 0.09))
		k.block(Vector3(s * 0.44, 0.08, -0.9), Vector3(0.09, 0.16, 0.09))
	k.use(M.CLOTH, P.white)
	k.block(Vector3(0, 0.53, 0), Vector3(0.88, 0.18, 1.86), 0.07)
	k.block(Vector3(0, 0.66, 0.68), Vector3(0.6, 0.13, 0.36), 0.06)
	k.use(M.CLOTH, ShipBuilder.hex("#7a2f2a"))
	k.block(Vector3(0, 0.575, -0.27), Vector3(0.93, 0.15, 1.3), 0.06)
	k.use(M.CLOTH, P.white)
	k.block(Vector3(0, 0.62, 0.36), Vector3(0.91, 0.07, 0.14), 0.03)

static func _table(k: MeshKit) -> void:
	k.use(M.PLANK, ShipBuilder.hex("#8a6a45"))
	k.block(Vector3(0, 0.72, 0), Vector3(1.5, 0.06, 0.75), 0.018, 0.25)
	k.use(M.WOOD, P.timber)
	for x in [-0.6, 0.6]:
		k.beam(Vector3(x, 0, -0.28), Vector3(x, 0.7, 0.2), 0.07, 0.07)
		k.beam(Vector3(x, 0, 0.28), Vector3(x, 0.7, -0.2), 0.065, 0.07)
	k.beam(Vector3(-0.6, 0.35, 0), Vector3(0.6, 0.35, 0), 0.05, 0.08)

static func _belfry(k: MeshKit) -> void:
	k.use(M.WOOD, P.rail)
	for x in [-0.36, 0.36]:
		k.lathe(Transform3D(Basis(), Vector3(x, 0, 0)), [Vector2(0.09, 0), Vector2(0.09, 0.2), Vector2(0.09, 0.2), Vector2(0.055, 0.26), Vector2(0.07, 0.7), Vector2(0.05, 1.1), Vector2(0.075, 1.2), Vector2(0.06, 1.7)], 10)
		k.beam(Vector3(x, 0.1, -0.35), Vector3(x, 0.55, 0), 0.07, 0.07)
		k.beam(Vector3(x, 0.1, 0.35), Vector3(x, 0.55, 0), 0.07, 0.07)
	for i in 7:                                                     # arched canopy
		var a := PI * (i + 0.5) / 7
		k.box(Transform3D(Basis(Vector3.BACK, a - PI / 2), Vector3(cos(a) * 0.44, 1.68 + sin(a) * 0.24, 0)), Vector3(0.21, 0.05, 0.42), 0.015)
	k.use(M.GILT, P.gilt)
	k.lathe(Transform3D(Basis(), Vector3(0, 1.93, 0)), [Vector2(0.02, 0), Vector2(0.05, 0.05), Vector2(0.045, 0.1), Vector2(0.0, 0.17)], 8)
	k.use(M.IRON, P.iron)
	k.cyl(Vector3(-0.36, 1.64, 0), Vector3(0.36, 1.64, 0), 0.02, 0.02, 6)

static func _bell_cup(k: MeshKit) -> void:
	k.use(M.BRASS, ShipBuilder.hex("#cf9f45"))
	k.lathe(Transform3D(), [Vector2(0.02, 0.0), Vector2(0.03, -0.05), Vector2(0.095, -0.08), Vector2(0.115, -0.15), Vector2(0.13, -0.27), Vector2(0.185, -0.37), Vector2(0.185, -0.37), Vector2(0.19, -0.39), Vector2(0.165, -0.38), Vector2(0.11, -0.25), Vector2(0.09, -0.1), Vector2(0, -0.08)], 16)
	k.use(M.IRON, P.iron)
	k.cyl(Vector3(0, -0.1, 0), Vector3(0, -0.36, 0), 0.01, 0.012, 5)
	k.lathe(Transform3D(Basis(), Vector3(0, -0.41, 0)), [Vector2(0, 0), Vector2(0.035, 0.02), Vector2(0.035, 0.05), Vector2(0, 0.07)], 8)

static func _bell_rope(k: MeshKit) -> void:
	k.use(M.ROPE, P.white)
	k.tube([Vector3(0, 0, 0), Vector3(0.01, -0.2, 0.01), Vector3(-0.01, -0.45, 0)], 0.016, 6)
	k.lathe(Transform3D(Basis(), Vector3(-0.01, -0.62, 0)), [Vector2(0.035, 0), Vector2(0.02, 0.08), Vector2(0.035, 0.12), Vector2(0.0, 0.18)], 7)

static func _winch_frame(k: MeshKit) -> void:
	k.use(M.WOOD, P.rail)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.72, 0.36, 0), Vector3(0.14, 0.72, 0.34), 0.03)
		k.beam(Vector3(s * 0.72, 0.08, -0.42), Vector3(s * 0.72, 0.5, 0), 0.12, 0.12)
	k.block(Vector3(0, 0.03, 0), Vector3(1.6, 0.07, 0.5), 0.02)

static func _winch_drum(k: MeshKit) -> void:
	k.use(M.WOOD, P.timber)
	var t := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.95, 0, 0))
	k.lathe(t, [Vector2(0.1, 0), Vector2(0.12, 0.02), Vector2(0.08, 0.14), Vector2(0.12, 0.22), Vector2(0.12, 0.31), Vector2(0.2, 0.31), Vector2(0.2, 0.31), Vector2(0.17, 0.5), Vector2(0.16, 0.95), Vector2(0.17, 1.4), Vector2(0.2, 1.59), Vector2(0.2, 1.59), Vector2(0.12, 1.59), Vector2(0.12, 1.68), Vector2(0.08, 1.76), Vector2(0.12, 1.88), Vector2(0.1, 1.9)], 12, true)
	for i in 6:
		var a := TAU * i / 6
		k.block(Vector3(0, cos(a) * 0.17, sin(a) * 0.17), Vector3(1.0, 0.05, 0.05), 0.012)
	k.use(M.ROPE, P.rope)
	for i in 6:
		k.ring(Transform3D(Basis(Vector3.BACK, PI / 2 + 0.06), Vector3(-0.28 + i * 0.09, 0, 0)), 0.225, 0.042, 14, 5)

## Naval gun on a truck carriage, muzzle to -Z. Scale 1 is about 1.9 m long.
static func cannon(k: MeshKit, s: float) -> void:
	var keep := k.xf
	k.xf = keep * Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO)
	k.use(M.PAINT, P.bulwark)
	for x in [-1.0, 1.0]:                                           # stepped cheeks
		k.block(Vector3(x * 0.23, 0.33, -0.12), Vector3(0.09, 0.3, 0.72), 0.02)
		k.block(Vector3(x * 0.23, 0.29, 0.4), Vector3(0.09, 0.22, 0.36), 0.02)
		k.block(Vector3(x * 0.23, 0.24, 0.66), Vector3(0.09, 0.13, 0.22), 0.02)
	k.block(Vector3(0, 0.24, 0.1), Vector3(0.4, 0.08, 0.8), 0.015)
	k.use(M.WOOD, P.dark)
	for z in [-0.32, 0.52]:
		k.block(Vector3(0, 0.12, z), Vector3(0.72, 0.09, 0.1), 0.015)
		for x in [-1.0, 1.0]:
			k.cyl(Vector3(x * 0.29, 0.12, z), Vector3(x * 0.39, 0.12, z), 0.12, 0.12, 12)
	k.use(M.IRON, ShipBuilder.hex("#34353a"))
	var g := Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.02), Vector3(0, 0.56, 0.62))
	k.lathe(g, [Vector2(0.0, -0.17), Vector2(0.045, -0.15), Vector2(0.05, -0.09), Vector2(0.03, -0.06), Vector2(0.09, -0.03), Vector2(0.165, 0.0), Vector2(0.175, 0.03), Vector2(0.175, 0.07), Vector2(0.155, 0.08), Vector2(0.15, 0.4), Vector2(0.165, 0.41), Vector2(0.165, 0.46), Vector2(0.14, 0.47), Vector2(0.125, 0.9), Vector2(0.138, 0.91), Vector2(0.138, 0.95), Vector2(0.118, 0.96), Vector2(0.098, 1.45), Vector2(0.12, 1.52), Vector2(0.135, 1.58), Vector2(0.115, 1.62), Vector2(0.115, 1.62), Vector2(0.06, 1.62), Vector2(0.06, 1.62), Vector2(0.055, 1.4), Vector2(0, 1.4)], 14)
	k.cyl(Vector3(-0.3, 0.54, -0.18), Vector3(0.3, 0.54, -0.18), 0.05, 0.05, 8)
	k.use(M.IRON, P.iron)
	for x in [-1.0, 1.0]:
		k.beam(Vector3(x * 0.23, 0.5, -0.3), Vector3(x * 0.23, 0.6, -0.18), 0.095, 0.02, Vector3.UP, 0.004)
		k.beam(Vector3(x * 0.23, 0.6, -0.18), Vector3(x * 0.23, 0.5, -0.06), 0.095, 0.02, Vector3.UP, 0.004)
		k.ring(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x * 0.29, 0.34, 0.3)), 0.045, 0.01, 8, 4)
	k.use(M.WOOD, P.timber)
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 0.36, 0.55)), Vector3(0.14, 0.08, 0.34), 0.01)
	k.use(M.ROPE, P.rope)                                           # breeching rope
	for x in [-1.0, 1.0]:
		k.tube([Vector3(0, 0.6, 0.74), Vector3(x * 0.2, 0.56, 0.7), Vector3(x * 0.34, 0.42, 0.35), Vector3(x * 0.42, 0.4, -0.1), Vector3(x * 0.62, 0.45, -0.62)], 0.022, 5)
	k.xf = keep

static func _swivel(k: MeshKit) -> void:
	k.use(M.WOOD, P.rail)
	k.block(Vector3(0, 0.45, 0), Vector3(0.18, 0.9, 0.18), 0.03)
	k.use(M.IRON, P.iron)
	k.block(Vector3(0, 0.86, 0), Vector3(0.2, 0.05, 0.2), 0.01)
	k.cyl(Vector3(0, 0.88, 0), Vector3(0, 0.98, 0), 0.025, 0.02, 6)
	for x in [-1.0, 1.0]:
		k.beam(Vector3(0, 0.97, 0), Vector3(x * 0.09, 1.12, 0), 0.03, 0.025)
	k.use(M.BRASS, P.brass)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 1.13, 0.28)), [Vector2(0, -0.08), Vector2(0.03, -0.05), Vector2(0.075, 0), Vector2(0.075, 0.05), Vector2(0.062, 0.06), Vector2(0.045, 0.62), Vector2(0.065, 0.7), Vector2(0.055, 0.74), Vector2(0.028, 0.74), Vector2(0.028, 0.74), Vector2(0.024, 0.6)], 12)
	k.use(M.IRON, P.iron)
	k.beam(Vector3(0, 1.13, 0.34), Vector3(0, 1.16, 0.68), 0.02, 0.025)

static func _lantern(k: MeshKit, s: float) -> void:              ## hangs from its ring at y = 0.52 * s
	k.use(M.BRASS, ShipBuilder.hex("#8c6a34"))
	var b := Basis().scaled(Vector3.ONE * s)
	k.lathe(Transform3D(b, Vector3.ZERO), [Vector2(0.0, 0.0), Vector2(0.095, 0.0), Vector2(0.1, 0.015), Vector2(0.1, 0.035), Vector2(0.075, 0.05), Vector2(0, 0.05)], 8)
	k.lathe(Transform3D(b, Vector3.ZERO), [Vector2(0, 0.25), Vector2(0.098, 0.25), Vector2(0.105, 0.265), Vector2(0.06, 0.34), Vector2(0.03, 0.36), Vector2(0.03, 0.39), Vector2(0.045, 0.395), Vector2(0, 0.42)], 8)
	for i in 6:
		var a := TAU * (i + 0.5) / 6
		k.cyl(Vector3(cos(a) * 0.084, 0.04, sin(a) * 0.084) * s, Vector3(cos(a) * 0.084, 0.26, sin(a) * 0.084) * s, 0.007 * s, 0.007 * s, 4, false)
	k.ring(Transform3D(b, Vector3(0, 0.15 * s, 0)), 0.086, 0.005, 12, 4)
	k.use(M.IRON, P.iron)
	k.ring(Transform3D(b * Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.47 * s, 0)), 0.05, 0.006, 10, 4)
	k.use(M.PLAIN, P.white)
	k.cyl(Vector3(0, 0.045, 0) * s, Vector3(0, 0.12, 0) * s, 0.018 * s, 0.017 * s, 6)

static func _lantern_glow(k: MeshKit, s: float) -> void:
	k.use(M.GLOW, Color(1.0, 0.62, 0.24))
	k.lathe(Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO), [Vector2(0.0, 0.115), Vector2(0.022, 0.135), Vector2(0.016, 0.165), Vector2(0.0, 0.205)], 6)
	k.use(M.GLOW, Color(0.95, 0.42, 0.12) * 0.55)                  # lit horn panes
	k.lathe(Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO), [Vector2(0.074, 0.05), Vector2(0.074, 0.25)], 6)

static func _bars(k: MeshKit, w: float, ht: float, is_door: bool) -> void:
	k.use(M.IRON, ShipBuilder.hex("#4b4742"))
	var top := 2.1 if is_door else ht
	var n := maxi(2, int(round(w / 0.135)))
	for i in range(1, n):
		k.cyl(Vector3(w * i / n, 0.02, 0), Vector3(w * i / n, top, 0), 0.015, 0.015, 5, false)
	for x in [0.03, w - 0.03]:
		k.block(Vector3(x, top * 0.5, 0), Vector3(0.055, top, 0.055), 0.008)
	for y in ([0.05, 0.75, 1.4, top - 0.04] if is_door else [0.05, 0.75, 1.4, 2.08, ht - 0.04]):
		k.block(Vector3(w * 0.5, y, 0), Vector3(w, 0.06, 0.03), 0.006)
	if is_door:
		k.block(Vector3(w - 0.16, 1.08, 0), Vector3(0.24, 0.26, 0.07), 0.015)
		k.use(M.BRASS, P.brass)
		k.cyl(Vector3(w - 0.16, 1.08, -0.055), Vector3(w - 0.16, 1.08, 0.055), 0.035, 0.035, 10)
		k.use(M.IRON, P.iron)
		for y in [0.3, 1.8]:
			k.cyl(Vector3(0, y - 0.07, 0), Vector3(0, y + 0.07, 0), 0.04, 0.04, 8)
		if ht > top + 0.1:                                          # fixed bars over the opening travel with the leaf
			pass

static func _door(k: MeshKit, w: float, ht: float) -> void:
	k.use(M.PLANK, ShipBuilder.hex("#7d5835"))
	k.block(Vector3(w * 0.5 + 0.015, ht * 0.5 + 0.02, 0), Vector3(w, ht, 0.05), 0.01, 0.21)
	k.use(M.WOOD, P.dark)
	for y in [0.32, ht - 0.28]:
		k.block(Vector3(w * 0.5 + 0.015, y, 0.04), Vector3(w - 0.08, 0.15, 0.035), 0.01)
	k.beam(Vector3(0.12, 0.42, 0.04), Vector3(w - 0.08, ht - 0.38, 0.04), 0.03, 0.13, Vector3.UP, 0.008)
	k.use(M.IRON, P.iron)
	for y in [0.32, ht - 0.28]:
		k.block(Vector3(w * 0.36, y, -0.03), Vector3(w * 0.72, 0.055, 0.014), 0.004)
		k.cyl(Vector3(0.005, y - 0.05, -0.02), Vector3(0.005, y + 0.05, -0.02), 0.022, 0.022, 7)
		for i in 3:
			k.cyl(Vector3(0.12 + i * 0.2, y, -0.03), Vector3(0.12 + i * 0.2, y, -0.045), 0.014, 0.008, 6)
	for s in [-1.0, 1.0]:
		k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(w - 0.1, 0.98, s * 0.05)), 0.05, 0.009, 10, 4)
		k.block(Vector3(w - 0.1, 1.04, s * 0.03), Vector3(0.07, 0.1, 0.015), 0.005)

static func _iron_door(k: MeshKit, w: float, ht: float) -> void:
	k.use(M.IRON, ShipBuilder.hex("#4d4a48"))
	var c := Vector3(w * 0.5 + 0.015, ht * 0.5 + 0.02, 0)
	k.block(c - Vector3(0, 0.22, 0), Vector3(w, ht - 0.44, 0.045), 0.008)
	k.block(Vector3(c.x, ht - 0.06, 0), Vector3(w, 0.16, 0.045), 0.008)
	for s in [-1.0, 1.0]:
		k.block(Vector3(c.x + s * w * 0.36, ht - 0.29, 0), Vector3(w * 0.28, 0.32, 0.045), 0.008)
	for i in 4:
		k.cyl(Vector3(c.x - 0.165 + i * 0.11, ht - 0.46, 0), Vector3(c.x - 0.165 + i * 0.11, ht - 0.12, 0), 0.014, 0.014, 5, false)
	k.use(M.IRON, ShipBuilder.hex("#5a5754"))
	for s in [-1.0, 1.0]:
		for y in [0.12, ht * 0.5 - 0.1, ht - 0.52]:
			k.block(Vector3(c.x, y, s * 0.028), Vector3(w - 0.02, 0.09, 0.016), 0.004)
			for i in 6:
				k.cyl(Vector3(0.09 + i * (w - 0.16) / 5, y, s * 0.03), Vector3(0.09 + i * (w - 0.16) / 5, y, s * 0.048), 0.018, 0.009, 6)
		k.block(Vector3(w - 0.15, 1.12, s * 0.045), Vector3(0.2, 0.28, 0.05), 0.012)
		k.cyl(Vector3(w - 0.3, 0.9, s * 0.09), Vector3(w - 0.08, 0.9, s * 0.09), 0.014, 0.014, 6)
	for y in [0.35, ht - 0.5]:
		k.cyl(Vector3(0, y - 0.09, 0), Vector3(0, y + 0.09, 0), 0.036, 0.036, 8)

static func _hatch_cover(k: MeshKit, size: Vector2) -> void:
	k.use(M.PLANK, ShipBuilder.hex("#86683f"))
	k.block(Vector3(size.x * 0.5, 0.05, 0), Vector3(size.x + 0.06, 0.06, size.y + 0.06), 0.012, 0.22)
	k.use(M.WOOD, P.dark)
	for z in [-0.36, 0.0, 0.36]:
		k.block(Vector3(size.x * 0.5, 0.095, size.y * z), Vector3(size.x - 0.06, 0.04, 0.12), 0.012)
	k.use(M.IRON, P.iron)
	k.ring(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(size.x - 0.2, 0.13, 0)), 0.075, 0.012, 10, 5)
	for z in [-0.36, 0.36]:
		k.block(Vector3(0.18, 0.12, size.y * z), Vector3(0.4, 0.015, 0.05), 0.004)

static func _keys(k: MeshKit) -> void:
	k.use(M.IRON, ShipBuilder.hex("#8a8580"))
	k.ring(Transform3D(Basis(), Vector3(0, 0.015, 0)), 0.06, 0.007, 14, 4)
	for i in 3:
		var d := Vector3(sin(0.5 - i * 0.5), 0, -cos(0.5 - i * 0.5))
		var a := d * 0.06 + Vector3(0, 0.012 + i * 0.006, 0)
		k.ring(Transform3D(Basis(), a + d * 0.02), 0.018, 0.005, 8, 4)
		k.cyl(a + d * 0.035, a + d * 0.14, 0.006, 0.006, 5)
		var side := Vector3(-d.z, 0, d.x)
		k.beam(a + d * 0.125, a + d * 0.125 + side * 0.03, 0.022, 0.006, Vector3.UP, 0.001)

static func _book(k: MeshKit) -> void:
	k.use(M.PLAIN, ShipBuilder.hex("#1f2f52"))
	k.block(Vector3(0, 0.006, 0), Vector3(0.2, 0.01, 0.28), 0.003)
	k.block(Vector3(0, 0.052, 0), Vector3(0.2, 0.01, 0.28), 0.003)
	k.block(Vector3(-0.098, 0.029, 0), Vector3(0.012, 0.055, 0.28), 0.005)
	k.use(M.PLAIN, P.white)
	k.block(Vector3(0.004, 0.029, 0), Vector3(0.186, 0.038, 0.262), 0.0)
	k.use(M.GILT, P.gilt)
	for z in [-0.1, 0.1]:
		k.block(Vector3(0, 0.058, z), Vector3(0.17, 0.002, 0.008), 0.0)
	k.lathe(Transform3D(Basis(), Vector3(0, 0.057, 0)), [Vector2(0.035, 0), Vector2(0.03, 0.003), Vector2(0.0, 0.004)], 8)
	k.use(M.PLAIN, P.bulwark)
	k.block(Vector3(0.05, 0.05, 0.16), Vector3(0.02, 0.003, 0.07), 0.0)

static func _coat(k: MeshKit) -> void:                            ## officer's coat and hat on a stand
	k.use(M.WOOD, P.timber)
	k.cyl(Vector3(0, 0.05, 0), Vector3(0, 1.62, 0), 0.03, 0.022, 7)
	for i in 3:
		var a := TAU * i / 3 + 0.5
		k.beam(Vector3(0, 0.12, 0), Vector3(cos(a) * 0.28, 0.02, sin(a) * 0.28), 0.045, 0.045)
	var navy := ShipBuilder.hex("#24365f")
	k.use(M.CLOTH, navy)
	var rows: Array = []
	var prof := [[1.46, 0.1, 0.07], [1.42, 0.24, 0.1], [1.25, 0.25, 0.14], [1.0, 0.21, 0.13], [0.8, 0.26, 0.17], [0.5, 0.33, 0.22]]
	for r in prof:
		var row: Array = []
		for i in 17:
			var a := TAU * i / 16
			var fold: float = 1.0 + 0.09 * sin(a * 6.0) * smoothstep(1.1, 0.5, r[0])
			row.append(k.vert(Vector3(sin(a) * r[1] * fold, r[0], cos(a) * r[2] * fold), Vector3(sin(a), 0.1, cos(a)), a, r[0] * 2.0))
		rows.append(row)
	for i in rows.size() - 1:
		for j in 16:
			k.quad_i(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j])
	for s in [-1.0, 1.0]:
		k.use(M.CLOTH, navy)
		k.cyl(Vector3(s * 0.22, 1.38, 0), Vector3(s * 0.3, 0.92, -0.03), 0.075, 0.085, 9)
		k.use(M.CLOTH, P.white)
		k.cyl(Vector3(s * 0.297, 0.98, -0.03), Vector3(s * 0.305, 0.87, -0.032), 0.095, 0.1, 9)
		k.block(Vector3(s * 0.05, 1.12, -0.135), Vector3(0.05, 0.56, 0.025), 0.01)
		k.use(M.BRASS, P.brass)
		for i in 5:
			k.cyl(Vector3(s * 0.05, 0.9 + i * 0.11, -0.145), Vector3(s * 0.05, 0.9 + i * 0.11, -0.158), 0.014, 0.01, 6)
	hat(k, Vector3(0, 1.6, 0))

static func hat(k: MeshKit, at: Vector3) -> void:                 ## tricorne
	k.use(M.CLOTH, ShipBuilder.hex("#211f22"))
	k.lathe(Transform3D(Basis(), at), [Vector2(0.095, 0), Vector2(0.1, 0.06), Vector2(0.07, 0.1), Vector2(0, 0.11)], 10)
	for i in 3:
		var a := TAU * i / 3 + PI / 2
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var tip0 := at + o.rotated(Vector3.UP, PI / 3) * 0.2 + Vector3(0, 0.03, 0)
		var tip1 := at + o.rotated(Vector3.UP, -PI / 3) * 0.2 + Vector3(0, 0.03, 0)
		k.quad(tip0, tip1, at + o * 0.13 - side * 0.05 + Vector3(0, 0.12, 0), at + o * 0.13 + side * 0.05 + Vector3(0, 0.12, 0), o)
		k.quad(tip0, tip1, at - side * 0.05 + Vector3(0, 0.0, 0), at + side * 0.05 + Vector3(0, 0.0, 0), Vector3.UP)
	k.use(M.GILT, P.gilt)
	for i in 3:
		var a := TAU * i / 3 + PI / 2
		var o := Vector3(cos(a), 0, sin(a))
		k.cyl(at + o.rotated(Vector3.UP, PI / 3) * 0.2 + Vector3(0, 0.03, 0), at + o * 0.13 + Vector3(0, 0.12, 0), 0.006, 0.006, 4, false)
		k.cyl(at + o.rotated(Vector3.UP, -PI / 3) * 0.2 + Vector3(0, 0.03, 0), at + o * 0.13 + Vector3(0, 0.12, 0), 0.006, 0.006, 4, false)

static func _hook(k: MeshKit) -> void:                            ## grapnel, held at the shank
	k.use(M.IRON, P.iron)
	k.cyl(Vector3(0, 0, 0.12), Vector3(0, 0, -0.14), 0.013, 0.016, 7)
	k.ring(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0, 0.145)), 0.025, 0.006, 8, 4)
	for i in 4:
		var o := Vector3(cos(TAU * i / 4), sin(TAU * i / 4), 0)
		k.tube([Vector3(0, 0, -0.12), o * 0.04 + Vector3(0, 0, -0.18), o * 0.1 + Vector3(0, 0, -0.17), o * 0.135 + Vector3(0, 0, -0.1), o * 0.14 + Vector3(0, 0, -0.05)], 0.011, 5)
	k.use(M.ROPE, P.rope)
	for i in 3:
		k.ring(Transform3D(Basis(Vector3.BACK, PI / 2 + 0.2 * (i - 1)), Vector3(0.02 * (i - 1), -0.13, 0.17)), 0.13, 0.011, 14, 4)

static func _cutlass(k: MeshKit) -> void:
	k.use(M.IRON, ShipBuilder.hex("#a9adb3"))
	var prev := Vector3(0, 0, -0.09)
	for i in 7:
		var t := (i + 1) / 7.0
		var p := Vector3(0, 0.07 * t * t, -0.09 - 0.62 * t)
		k.beam(prev, p + (p - prev) * 0.03, 0.007, lerpf(0.04, 0.03 if i < 6 else 0.012, t), Vector3.UP, 0.003)
		prev = p
	k.use(M.WOOD, P.dark)
	k.cyl(Vector3(0, 0, 0.055), Vector3(0, 0, -0.08), 0.017, 0.015, 7)
	k.use(M.BRASS, P.brass)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.085)), [Vector2(0, 0), Vector2(0.055, 0.008), Vector2(0.05, 0.02), Vector2(0, 0.014)], 10)
	k.tube([Vector3(0, -0.05, -0.08), Vector3(0, -0.065, -0.02), Vector3(0, -0.045, 0.045), Vector3(0, 0, 0.065)], 0.006, 5)

static func _pistol(k: MeshKit) -> void:
	k.use(M.WOOD, ShipBuilder.hex("#5a3520"))
	k.beam(Vector3(0, 0.045, -0.02), Vector3(0, 0.05, -0.27), 0.032, 0.035)
	k.tube([Vector3(0, 0.045, -0.02), Vector3(0, 0.03, 0.04), Vector3(0, -0.02, 0.075), Vector3(0, -0.07, 0.09)], 0.02, 7)
	k.use(M.BRASS, P.brass)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.095, 0.092)), [Vector2(0, 0), Vector2(0.024, 0.008), Vector2(0.026, 0.02), Vector2(0.02, 0.035)], 8)
	k.tube([Vector3(0, 0.03, -0.09), Vector3(0, -0.005, -0.075), Vector3(0, -0.005, -0.03), Vector3(0, 0.025, -0.01)], 0.004, 4)
	k.use(M.IRON, ShipBuilder.hex("#73757a"))
	k.cyl(Vector3(0, 0.068, -0.03), Vector3(0, 0.068, -0.32), 0.015, 0.012, 9)
	k.block(Vector3(0.02, 0.055, -0.04), Vector3(0.012, 0.03, 0.09), 0.003)
	k.beam(Vector3(0.024, 0.065, -0.015), Vector3(0.024, 0.11, -0.03), 0.01, 0.014)
	k.beam(Vector3(0.024, 0.07, -0.08), Vector3(0.024, 0.105, -0.07), 0.012, 0.01)

static func _pump(k: MeshKit) -> void:
	k.use(M.PLANK, P.timber)
	k.lathe(Transform3D(), [Vector2(0.17, 0), Vector2(0.15, 0.12), Vector2(0.15, 0.95), Vector2(0.17, 0.95), Vector2(0.17, 0.95), Vector2(0.17, 1.02), Vector2(0.17, 1.02), Vector2(0.11, 1.02), Vector2(0.11, 1.02), Vector2(0.1, 0.8)], 8)
	k.use(M.IRON, P.iron)
	for y in [0.14, 0.5, 0.86]:
		k.lathe(Transform3D(), [Vector2(0.15, y), Vector2(0.162, y), Vector2(0.162, y + 0.05), Vector2(0.15, y + 0.05)], 8)
	k.use(M.WOOD, P.timber)
	k.beam(Vector3(0, 0.72, -0.12), Vector3(0, 0.66, -0.34), 0.12, 0.09)
	k.block(Vector3(0, 1.0, 0.16), Vector3(0.06, 0.32, 0.07), 0.015)

static func _pump_handle(k: MeshKit) -> void:
	k.use(M.IRON, P.iron)
	k.tube([Vector3(0, 0.1, -0.16), Vector3(0, 0.12, 0.05), Vector3(0, 0.02, 0.4), Vector3(0, -0.05, 0.62)], 0.018, 6)
	k.cyl(Vector3(0, 0.1, -0.13), Vector3(0, -0.2, -0.13), 0.012, 0.012, 5)
	k.use(M.WOOD, P.dark)
	k.cyl(Vector3(-0.12, -0.05, 0.62), Vector3(0.12, -0.05, 0.62), 0.022, 0.022, 7)

static func _wheel_stand(k: MeshKit) -> void:
	k.use(M.WOOD, P.rail)
	k.block(Vector3(0, 0.05, 0), Vector3(0.62, 0.1, 0.5), 0.02)
	for z in [-0.1, 0.18]:
		k.lathe(Transform3D(Basis(), Vector3(0, 0.1, z)), [Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0.06, 0.16), Vector2(0.075, 0.5), Vector2(0.055, 0.85), Vector2(0.085, 0.93), Vector2(0.085, 1.08), Vector2(0.03, 1.16)], 10)
	k.use(M.ROPE, P.rope)
	for i in 4:
		k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.12, -0.04 + i * 0.05)), 0.1, 0.02, 10, 4)
	k.use(M.WOOD, P.timber)
	k.cyl(Vector3(0, 1.12, -0.2), Vector3(0, 1.12, 0.22), 0.08, 0.08, 10)

static func _wheel_rim(k: MeshKit) -> void:
	k.use(M.WOOD, P.timber)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [Vector2(0.38, -0.03), Vector2(0.47, -0.035), Vector2(0.47, -0.035), Vector2(0.48, 0.0), Vector2(0.47, 0.035), Vector2(0.47, 0.035), Vector2(0.38, 0.03), Vector2(0.38, 0.03), Vector2(0.38, -0.03)], 24)
	for i in 8:
		var o := Vector3(cos(TAU * i / 8), sin(TAU * i / 8), 0)
		var t := Transform3D(MeshKit.frame(o), Vector3.ZERO)
		k.use(M.WOOD, P.timber if i else P.white)                    # the king spoke is marked
		k.lathe(t, [Vector2(0.024, 0.06), Vector2(0.018, 0.12), Vector2(0.027, 0.22), Vector2(0.018, 0.36), Vector2(0.02, 0.48), Vector2(0.014, 0.5), Vector2(0.024, 0.57), Vector2(0.018, 0.65), Vector2(0, 0.67)], 6)
	k.use(M.BRASS, P.brass)
	k.cyl(Vector3(0, 0, -0.06), Vector3(0, 0, 0.05), 0.09, 0.1, 12)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), [Vector2(0.41, 0.036), Vector2(0.445, 0.036), Vector2(0.445, 0.04), Vector2(0.41, 0.04)], 24)

static func _compass(k: MeshKit) -> void:                         ## binnacle
	k.use(M.WOOD, P.timber)
	k.lathe(Transform3D(), [Vector2(0.2, 0), Vector2(0.2, 0.06), Vector2(0.13, 0.1), Vector2(0.12, 0.7), Vector2(0.18, 0.78), Vector2(0.18, 0.86)], 8, true)
	k.use(M.BRASS, P.brass)
	k.lathe(Transform3D(), [Vector2(0.15, 0.86), Vector2(0.17, 0.88), Vector2(0.17, 0.95), Vector2(0.15, 0.95), Vector2(0.145, 0.91), Vector2(0, 0.91)], 14)
	k.use(M.PLAIN, P.white)
	k.disc(Transform3D(Basis(), Vector3(0, 0.918, 0)), 0.14, 16, 1.0)
	k.use(M.PLAIN, P.bulwark)
	k.quad(Vector3(-0.02, 0.924, 0), Vector3(0, 0.924, -0.12), Vector3(0.02, 0.924, 0), Vector3(0, 0.924, 0.03), Vector3.UP)

static func _chart_table(k: MeshKit) -> void:
	k.use(M.WOOD, P.timber)
	k.block(Vector3(0, 0.78, 0), Vector3(1.0, 0.05, 0.66), 0.018)
	for x in [-0.42, 0.42]:
		for z in [-0.26, 0.26]:
			k.lathe(Transform3D(Basis(), Vector3(x, 0, z)), [Vector2(0.03, 0), Vector2(0.045, 0.05), Vector2(0.028, 0.12), Vector2(0.04, 0.6), Vector2(0.04, 0.76)], 7)
	k.block(Vector3(0, 0.68, 0), Vector3(0.9, 0.1, 0.56), 0.012)
	k.use(M.PLAIN, ShipBuilder.hex("#cdb98c"))
	k.box(Transform3D(Basis(Vector3.UP, 0.06), Vector3(-0.03, 0.809, 0)), Vector3(0.78, 0.005, 0.52), 0.0)
	k.use(M.PLAIN, ShipBuilder.hex("#8c7a50"))                      # islands on the chart
	for p in [Vector3(-0.25, 0.812, -0.1), Vector3(-0.2, 0.812, 0.14), Vector3(0.16, 0.812, -0.12), Vector3(0.24, 0.812, 0.06), Vector3(0.0, 0.812, 0.02)]:
		k.lathe(Transform3D(Basis().scaled(Vector3(1.3, 1, 0.8)), p), [Vector2(0.045, 0), Vector2(0.0, 0.001)], 7)
	k.use(M.BRASS, P.brass)
	k.beam(Vector3(0.12, 0.816, 0.16), Vector3(0.24, 0.816, 0.02), 0.008, 0.006)
	k.beam(Vector3(0.12, 0.816, 0.16), Vector3(0.28, 0.816, 0.12), 0.008, 0.006)
	k.use(M.PLAIN, ShipBuilder.hex("#cdb98c"))
	k.cyl(Vector3(0.44, 0.83, -0.25), Vector3(0.44, 0.83, 0.25), 0.022, 0.022, 7)
	k.use(M.WOOD, P.dark)
	k.cyl(Vector3(-0.42, 0.8, -0.24), Vector3(-0.42, 0.9, -0.24), 0.022, 0.02, 7)

static func oar(k: MeshKit, grip: Vector3, blade: Vector3) -> void:
	k.use(M.WOOD, ShipBuilder.hex("#a98d60"))
	var d := (blade - grip).normalized()
	k.cyl(grip, grip + d * 0.14, 0.018, 0.018, 6)
	k.cyl(grip + d * 0.14, blade - d * 0.6, 0.03, 0.022, 6)
	k.beam(blade - d * 0.65, blade, 0.13, 0.025, Vector3.UP, 0.01)
