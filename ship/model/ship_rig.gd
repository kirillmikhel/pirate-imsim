class_name ShipRig extends Node3D
## Masts, yards, booms and sails. `plan` holds the measurements; the builder draws the fixed parts, and at run time
## this node swings the spars and tells the sail shader where the corners of each sail are.

var ship: Ship
var p := {}
var swing := 0.0                            ## boom angle, + is to starboard
var brace := 0.0                            ## yard angle
var luffing := 0.0                          ## 0 full .. 1 shaking
var filled := 0.0
var _set := -1.0
var _boom: Node3D
var _gaff: Node3D
var _yards: Array = []                      ## [Node3D, mast index]
var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _corners: Array = []
var _states: Array = []

## squares: [mast, yard y, half width, foot y, foot half width]. stays: [tack, head, foot length, clew height above tack].
static func plan(id: String) -> Dictionary:
	match id:
		"sloop": return {"cloth": "#7b6a55", "bowsprit": [Vector3(0, 1.95, -7.6), Vector3(0, 3.5, -13.4), 0.13],
			"masts": [{"z": -2.08, "y0": -1.1, "deck": 1.35, "top": 10.7, "tip": 15.0, "r": 0.17}],
			"gaff": {"mast": 0, "y": 3.75, "boom": 9.7, "gaff": 6.0, "hoist": 5.7}, "squares": [],
			"stays": [[Vector3(0, 2.25, -9.3), Vector3(0, 9.9, -2.4), 4.9, 0.75], [Vector3(0, 3.5, -13.0), Vector3(0, 13.0, -2.3), 5.6, 0.5]],
			"flag": [Vector3(0, 14.8, -2.0), Vector2(2.5, 1.55)], "pennant": null}
		"prison": return {"cloth": "#c3b798", "bowsprit": [Vector3(0, 4.7, -16.4), Vector3(0, 9.6, -27.0), 0.24],
			"masts": [{"z": -7.1, "y0": 0.95, "deck": 3.7, "top": 13.6, "tip": 22.5, "r": 0.28}, {"z": 2.5, "y0": 0.95, "deck": 3.7, "top": 14.8, "tip": 25.0, "r": 0.29}, {"z": 12.85, "y0": 4.9, "deck": 4.9, "top": 13.0, "tip": 20.0, "r": 0.23}],
			"gaff": {"mast": 2, "y": 8.0, "boom": 5.0, "gaff": 4.2, "hoist": 3.9},
			"squares": [[0, 12.2, 6.2, 6.6, 6.0], [0, 18.9, 4.7, 12.9, 5.9], [1, 13.2, 6.8, 7.0, 6.5], [1, 21.0, 5.2, 14.0, 6.5], [2, 17.6, 3.8, 13.1, 4.4]],
			"stays": [[Vector3(0, 7.6, -22.6), Vector3(0, 16.5, -7.6), 6.4, 0.6], [Vector3(0, 9.5, -26.6), Vector3(0, 20.5, -7.6), 7.4, 0.4]],
			"flag": [Vector3(0, 10.6, 18.35), Vector2(4.0, 2.5)], "pennant": Vector3(0, 25.4, 2.5)}
		"frigate": return {"cloth": "#cfc4a6", "bowsprit": [Vector3(0, 5.3, -19.4), Vector3(0, 11.0, -31.5), 0.27],
			"masts": [{"z": -9.65, "y0": 4.2, "deck": 4.2, "top": 15.4, "tip": 29.5, "r": 0.31}, {"z": 2.35, "y0": 4.2, "deck": 4.2, "top": 16.8, "tip": 32.0, "r": 0.33}, {"z": 15.7, "y0": 5.4, "deck": 5.4, "top": 14.6, "tip": 23.5, "r": 0.27}],
			"gaff": {"mast": 2, "y": 8.6, "boom": 5.3, "gaff": 4.8, "hoist": 4.6},
			"squares": [[0, 13.8, 7.2, 7.4, 7.0], [0, 21.4, 5.6, 14.6, 6.9], [0, 27.2, 3.9, 22.0, 5.3], [1, 15.1, 7.9, 7.8, 7.6], [1, 23.4, 6.1, 16.0, 7.5], [1, 29.6, 4.2, 24.1, 5.8], [2, 20.4, 4.4, 14.9, 5.0]],
			"stays": [[Vector3(0, 8.7, -26.4), Vector3(0, 18.6, -10.2), 7.0, 0.6], [Vector3(0, 10.9, -31.0), Vector3(0, 24.0, -10.2), 8.4, 0.4]],
			"flag": [Vector3(0, 11.6, 21.35), Vector2(4.8, 3.0)], "pennant": Vector3(0, 32.4, 2.35)}
	return {}

# --- fixed and swinging geometry, drawn by the builder ------------------------------
static func draw(b: ShipBuilder) -> void:
	var pl := plan(b.l.id)
	if pl.is_empty():
		return
	var k := b.kit("rig")
	var l := b.l
	var wood := ShipBuilder.hex("#96784f") if l.id != "sloop" else ShipBuilder.hex("#84694a")
	for mi in pl.masts.size():
		var m: Dictionary = pl.masts[mi]
		_mast(b, k, m, wood)
		_shrouds(b, k, m, l)
	var bs: Array = pl.bowsprit
	k.use(MeshKit.WOOD, wood)
	k.cyl(bs[0], bs[1], bs[2], bs[2] * 0.5, 10)
	k.use(MeshKit.ROPE, b.pal.tarred)
	for i in 3:
		k.ring(Transform3D(MeshKit.frame(bs[1] - bs[0]), bs[0].lerp(bs[1], 0.22 + i * 0.03)), bs[2] * 0.95, 0.03, 10, 4)
	# standing rigging fore and aft
	var masts: Array = pl.masts
	var fore: Dictionary = masts[0]
	_line(k, Vector3(0, fore.top - 0.3, fore.z), bs[0].lerp(bs[1], 0.55) if masts.size() > 1 else Vector3(0, 2.25, -9.3), 0.03)
	_line(k, Vector3(0, fore.tip - (4.0 if masts.size() > 1 else 2.0), fore.z), bs[1] - (bs[1] - bs[0]).normalized() * 0.25, 0.022)
	_line(k, bs[0].lerp(bs[1], 0.85), Vector3(0, 0.7, -b.h - 0.35), 0.028)
	for s in [-1.0, 1.0]:
		_line(k, bs[0].lerp(bs[1], 0.8), Vector3(s * l.half_beam(-b.h + 1.6), l.wall_top - 0.5, -b.h + 1.6), 0.02)
	for i in range(1, masts.size()):
		var a: Dictionary = masts[i]
		var c: Dictionary = masts[i - 1]
		_line(k, Vector3(0, a.top - 0.4, a.z - 0.2), Vector3(0, c.deck + 2.6, c.z + 0.35), 0.028)
		_line(k, Vector3(0, a.tip - 4.0, a.z), Vector3(0, c.top + 0.2, c.z), 0.018)
	for m in masts:
		for s in [-1.0, 1.0]:                        # backstays
			var z: float = m.z + (3.4 if masts.size() > 1 else 4.4)
			_line(k, Vector3(0, m.tip - (4.2 if masts.size() > 1 else 2.2), m.z), Vector3(s * (l.half_beam(z) + 0.18), b.rail(z) - 0.1, z), 0.018)
	# yards turn around their mast, so each mast has its own chunk
	for mi in masts.size():
		var y := b.kit("yards%d" % mi)
		for q in pl.squares:
			if q[0] == mi:
				_yard(b, y, q, wood, masts[mi])
	var g: Dictionary = pl.gaff
	var r: float = 0.11 if l.id == "sloop" else 0.13
	var bk := b.kit("boom")                          # both hinge at the mast and point aft
	bk.use(MeshKit.WOOD, wood)
	bk.lathe(Transform3D(MeshKit.frame(Vector3.BACK), Vector3.ZERO), [Vector2(r * 0.7, 0.15), Vector2(r, 1.5), Vector2(r, g.boom * 0.7), Vector2(r * 0.65, g.boom)], 9, true)
	bk.use(MeshKit.IRON, b.pal.iron)
	bk.block(Vector3(0, 0, 0.12), Vector3(0.1, 0.16, 0.3), 0.02)
	bk.ring(Transform3D(MeshKit.frame(Vector3.BACK), Vector3(0, 0, g.boom * 0.92)), r * 0.85, 0.02, 10, 4)
	var gk := b.kit("gaff")
	gk.use(MeshKit.WOOD, wood)
	gk.lathe(Transform3D(MeshKit.frame(Vector3.BACK), Vector3.ZERO), [Vector2(r * 0.85, 0.1), Vector2(r * 0.85, g.gaff * 0.6), Vector2(r * 0.5, g.gaff + 0.3)], 8, true)
	for s in [-1.0, 1.0]:                            # jaws around the mast
		gk.beam(Vector3(s * 0.12, 0, 0.3), Vector3(s * (0.1 + r * 2), 0, -0.25), 0.07, 0.12)
	_sail_mesh(b.kit("sails"), pl)
	if pl.pennant != null:
		k.use(MeshKit.WOOD, wood)
		var f: Vector3 = pl.flag[0]
		k.cyl(Vector3(0, b.rail(f.z) - 1.2, f.z - 0.15), f + Vector3(0, 0.15, 0), 0.07, 0.04, 8)
		k.use(MeshKit.GILT, b.pal.gilt)
		k.lathe(Transform3D(Basis(), f + Vector3(0, 0.12, 0)), [Vector2(0.03, 0), Vector2(0.1, 0.08), Vector2(0.1, 0.12), Vector2(0, 0.2)], 8)

static func _line(k: MeshKit, a: Vector3, b: Vector3, r: float) -> void:
	k.use(MeshKit.ROPE, ShipBuilder.hex("#2c2723"))
	k.cyl(a, b, r, r, 4, false)

static func _mast(b: ShipBuilder, k: MeshKit, m: Dictionary, wood: Color) -> void:
	var z: float = m.z
	var r: float = m.r
	k.use(MeshKit.WOOD, wood)
	k.lathe(Transform3D(Basis(), Vector3(0, m.deck, z)), [Vector2(r, 0), Vector2(r * 0.98, 3), Vector2(r * 0.8, m.top - m.deck + 0.9)], 12)
	if m.y0 < m.deck:                                # the same mast passes through the room below
		var kb := b.at(Vector3(0, m.y0 + 1.0, z))
		kb.use(MeshKit.WOOD, wood)
		kb.cyl(Vector3(0, m.y0, z), Vector3(0, m.deck, z), r, r, 12, false)
		kb.use(MeshKit.WOOD, b.pal.dark)
		kb.lathe(Transform3D(Basis(), Vector3(0, m.y0, z)), [Vector2(r + 0.12, 0), Vector2(r + 0.12, 0.1), Vector2(r + 0.12, 0.1), Vector2(r, 0.14)], 8)
	var kd := b.at(Vector3(0, m.deck + 1.0, z))
	kd.use(MeshKit.WOOD, b.pal.rail)                 # mast coat and wedges
	kd.lathe(Transform3D(Basis(), Vector3(0, m.deck, z)), [Vector2(r + 0.13, 0), Vector2(r + 0.13, 0.08), Vector2(r + 0.13, 0.08), Vector2(r + 0.01, 0.2)], 12)
	k.use(MeshKit.IRON, b.pal.iron)
	for i in 4:
		var y: float = m.deck + 1.4 + i * (m.top - m.deck - 2.0) / 4.0
		k.lathe(Transform3D(Basis(), Vector3(0, y, z)), [Vector2(r * 0.96, 0), Vector2(r + 0.02, 0.01), Vector2(r + 0.02, 0.09), Vector2(r * 0.94, 0.1)], 12)
	k.use(MeshKit.WOOD, wood)                         # topmast, fidded ahead of the lower mast
	var tz: float = z - r * 1.5
	k.cyl(Vector3(0, m.top - 0.7, tz), Vector3(0, m.tip, tz + r * 0.6), r * 0.62, r * 0.26, 9)
	k.use(MeshKit.GILT, b.pal.gilt)
	k.lathe(Transform3D(Basis(), Vector3(0, m.tip, tz + r * 0.6)), [Vector2(0.04, 0), Vector2(0.09, 0.03), Vector2(0.09, 0.07), Vector2(0, 0.1)], 8)
	k.use(MeshKit.WOOD, b.pal.rail)
	if b.l.id == "sloop":
		for s in [-1.0, 1.0]:
			k.block(Vector3(0, m.top - 0.55, z + s * 0.24), Vector3(1.3, 0.07, 0.08))
			k.block(Vector3(s * 0.2, m.top - 0.62, z), Vector3(0.08, 0.1, 0.9))
		k.block(Vector3(0, m.top + 0.75, z - 0.12), Vector3(0.3, 0.16, 0.62), 0.03)
	else:                                            # the round top, planked, with a rail
		k.lathe(Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.8)), Vector3(0, m.top - 0.5, z)), [Vector2(0.3, -0.35), Vector2(1.25, -0.08), Vector2(1.45, -0.05), Vector2(1.45, -0.05), Vector2(1.45, 0.06), Vector2(1.45, 0.06), Vector2(0.2, 0.06)], 14)
		k.block(Vector3(0, m.top + 0.85, z - 0.2), Vector3(0.42, 0.2, 0.95), 0.04)
		k.block(Vector3(0, m.tip - (m.tip - m.top) * 0.42, tz), Vector3(1.5, 0.07, 0.1))

static func _shrouds(b: ShipBuilder, k: MeshKit, m: Dictionary, l: ShipLayout) -> void:
	var n := 4 if l.id == "sloop" else 6
	var span := 1.9 if l.id == "sloop" else 3.0
	for s in [-1.0, 1.0]:
		var feet: Array = []
		var top := Vector3(s * 0.12, m.top - 0.5, m.z)
		for i in n:
			var z: float = m.z + 0.15 + span * i / (n - 1)
			var y := b.rail(z) + 0.12
			feet.append(Vector3(s * (b.hull_x(z, y) + 0.16), y, z))
			_line(k, feet[i], top, 0.022)
			k.use(MeshKit.WOOD, b.pal.wale)                       # deadeyes and lanyards
			for dy in [-0.02, 0.4]:
				var c: Vector3 = feet[i].move_toward(top, dy + 0.02)
				k.lathe(Transform3D(MeshKit.frame(Vector3(s, 0.1, 0)), c - Vector3(s * 0.035, 0, 0)), [Vector2(0.05, 0), Vector2(0.075, 0.02), Vector2(0.075, 0.05), Vector2(0.05, 0.07)], 8, true)
			k.use(MeshKit.IRON, b.pal.iron)
			k.beam(feet[i], Vector3(s * (b.hull_x(z, y - 1.0) + 0.06), y - 1.0, z), 0.04, 0.02)
		k.use(MeshKit.WOOD, b.pal.wale)                           # channel
		k.beam(feet[0] + Vector3(-s * 0.02, -0.1, -0.25), feet[-1] + Vector3(-s * 0.02, -0.1, 0.25), 0.34, 0.07)
		var y: float = feet[0].y + 0.75
		while y < top.y - 0.9:                                    # ratlines
			var t: float = (y - feet[0].y) / (top.y - feet[0].y)
			k.use(MeshKit.ROPE, b.pal.rope)
			var mid: Vector3 = (feet[0].lerp(top, t) + feet[-1].lerp(top, t)) * 0.5 + Vector3(0, -0.03, 0)
			k.cyl(feet[0].lerp(top, t), mid, 0.011, 0.011, 3, false)
			k.cyl(mid, feet[-1].lerp(top, t), 0.011, 0.011, 3, false)
			y += 0.4
		if l.id != "sloop":                                        # topmast shrouds
			var ttop := Vector3(0, m.tip - (m.tip - m.top) * 0.42, m.z - m.r)
			for i in 3:
				_line(k, Vector3(s * 1.4, m.top - 0.45, m.z - 0.3 + i * 0.5), ttop, 0.016)
			for i in range(1, 11):
				var t := i / 12.0
				k.use(MeshKit.ROPE, b.pal.rope)
				k.cyl(Vector3(s * 1.4, m.top - 0.45, m.z - 0.3).lerp(ttop, t), Vector3(s * 1.4, m.top - 0.45, m.z + 0.7).lerp(ttop, t), 0.01, 0.01, 3, false)

## Drawn around the mast axis: x across, z = 0 at the mast.
static func _yard(b: ShipBuilder, k: MeshKit, q: Array, wood: Color, m: Dictionary) -> void:
	var y: float = q[1]
	var w: float = q[2] + 0.45
	var off: float = -m.r - 0.16
	var r: float = 0.05 + w * 0.017
	k.use(MeshKit.WOOD, wood.darkened(0.25))
	for s in [-1.0, 1.0]:
		k.lathe(Transform3D(MeshKit.frame(Vector3(s, 0, 0)), Vector3(0, y, off)), [Vector2(r, 0), Vector2(r * 0.95, w * 0.4), Vector2(r * 0.5, w), Vector2(0, w + 0.02)], 8)
		k.use(MeshKit.ROPE, b.pal.tarred)
		k.cyl(Vector3(s * (w - 0.15), y, off), Vector3(0, y + w * 0.42, off + 0.1), 0.014, 0.014, 3, false)   # lift
		k.sag_rope(Vector3(s * (w - 0.3), y, off + 0.05), Vector3(s * 0.4, y - 0.2, off + 0.1), 0.012, 0.35, 5, 3)   # footrope
		k.use(MeshKit.WOOD, wood.darkened(0.25))
	k.use(MeshKit.IRON, b.pal.iron)
	k.block(Vector3(0, y, off * 0.5), Vector3(0.24, 0.16, absf(off)), 0.02)

static func sail_count(pl: Dictionary) -> int:
	return pl.squares.size() + pl.stays.size() + 1

static func _sail_mesh(k: MeshKit, pl: Dictionary) -> void:
	var c := ShipBuilder.hex(pl.cloth)
	for s in sail_count(pl):
		var drop := 5.0
		if s < pl.squares.size():
			drop = pl.squares[s][1] - pl.squares[s][3]
		var nu := 14
		var nv := 10
		var ids: Array = []
		k.use(MeshKit.CLOTH, c)
		for i in nu + 1:
			var row: Array = []
			for j in nv + 1:
				var id := k.vert(Vector3(i * 0.1, j * 0.1, s), Vector3.BACK, float(i) / nu, float(j) / nv)
				k.uv2[id] = Vector2(s, drop)
				row.append(id)
			ids.append(row)
		for i in nu:
			for j in nv:
				k.idx.append_array([ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j], ids[i + 1][j + 1], ids[i][j + 1]])

# --- run time -----------------------------------------------------------------------
func setup(s: Ship, meshes: Dictionary, wood: Material, sail_mat: ShaderMaterial) -> void:
	ship = s
	p = plan(s.layout_id)
	_mat = sail_mat
	_mat.set_shader_parameter("patched", 0.16 if s.layout_id == "sloop" else 0.02)
	_corners.resize(48)
	_corners.fill(Vector4.ZERO)
	_states.resize(12)
	_states.fill(Vector4.ZERO)
	for mi in p.masts.size():
		if meshes.has("yards%d" % mi):
			_yards.append(_mesh(meshes["yards%d" % mi], wood, Vector3(0, 0, p.masts[mi].z)))
	var g: Dictionary = p.gaff
	var mz: float = p.masts[g.mast].z + p.masts[g.mast].r
	_boom = _mesh(meshes.boom, wood, Vector3(0, g.y, mz))
	_gaff = _mesh(meshes.gaff, wood, Vector3(0, g.y, mz))
	var sails := _mesh(meshes.sails, sail_mat, Vector3.ZERO)
	var top: float = p.masts[0].tip
	sails.custom_aabb = AABB(Vector3(-10, 0, -s.layout.length * 0.5 - 14), Vector3(20, top + 6, s.layout.length + 20))
	sails.name = "Sails"
	_sheet = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.018; c.bottom_radius = 0.018; c.height = 1.0; c.radial_segments = 5; c.rings = 1
	_sheet.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#8c7450")
	m.roughness = 1.0
	_sheet.material_override = m
	add_child(_sheet)
	update(1.0)

func _mesh(m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = at
	add_child(n)
	return n

## Wind direction seen from the deck (toward), ship-local.
func wind_local() -> Vector3:
	return ship.global_basis.inverse() * Sea.wind_dir

func update(delta: float) -> void:
	var first := _set < 0.0
	var k := 1.0 if first else 1.0 - exp(-delta * 1.6)
	_set = lerpf(maxf(_set, 0.0), ship.sail_set, k)
	var w := wind_local()
	var lee := 1.0 if w.x > 0.0 else -1.0
	var off := rad_to_deg(absf(atan2(w.x, w.z)))     # angle off the wind, 0 = head to wind
	var out := lerpf(8.0, 80.0, ship.sail_trim)
	var stream := minf(out, off)                                                     # a loose sail streams down wind
	var fill := smoothstep(3.0, 20.0, off - out)
	filled = lerpf(filled, fill, k)
	luffing = lerpf(luffing, (1.0 - fill) * clampf(Sea.wind_speed / 8.0, 0.4, 1.4), k)
	var idle := 1.0 - smoothstep(0.0, 0.08, _set)
	swing = lerpf(swing, deg_to_rad(stream) * lee * (1.0 - idle), k * 0.8)
	brace = lerpf(brace, -deg_to_rad(lerpf(52.0, 0.0, clampf(ship.sail_trim, 0.0, 1.0))) * lee * (1.0 - idle), k * 0.6)
	var press := clampf(Sea.wind_speed / 9.0, 0.3, 1.5)
	var flap := luffing * (1.0 - idle)
	var n := 0
	# square sails
	for q in p.squares:
		var m: Dictionary = p.masts[q[0]]
		var b := Basis(Vector3.UP, brace)
		var at := Vector3(0, 0, m.z)
		var z: float = -m.r - 0.24
		var drop: float = (q[1] - q[3]) * smoothstep(0.05, 1.0, _set)
		var foot := lerpf(q[2], q[4], _set)
		var y: float = q[1] - 0.08
		var forward := b * Vector3.FORWARD
		var gain := clampf(forward.dot(Vector3(w.x, 0, w.z)) * 1.6, -0.5, 1.0) * press
		_sail(n, at + b * Vector3(-q[2], y, z), at + b * Vector3(q[2], y, z), at + b * Vector3(foot, y - drop, z - 0.1), at + b * Vector3(-foot, y - drop, z - 0.1),
			gain * q[2] * 0.4 * _set, flap * (1.0 - clampf(gain, 0.0, 1.0)), 0.2)
		n += 1
	for y in _yards.size():
		_yards[y].rotation.y = brace
	# gaff sail: foot on the boom, head on the gaff, which comes down as sail is taken in
	var g: Dictionary = p.gaff
	var mast: Dictionary = p.masts[g.mast]
	var root := Vector3(0, g.y, mast.z + mast.r)
	var hoist: float = lerpf(0.4, g.hoist, _set)
	var peak := lerpf(0.02, 0.62, _set)
	_boom.basis = Basis(Vector3.UP, swing)
	_gaff.basis = Basis(Vector3.UP, swing * 1.12) * Basis(Vector3.RIGHT, -peak)
	_gaff.position = root + Vector3(0, hoist, 0)
	var end := root + _boom.basis * Vector3(0, 0.1, g.boom - 0.35)
	_sail(n, root + Vector3(0, 0.12, 0.05), end, _gaff.position + _gaff.basis * Vector3(0, -0.1, g.gaff), _gaff.position + Vector3(0, -0.1, 0.05),
		-lee * filled * press * g.boom * 0.085 * _set, flap, -0.2)
	n += 1
	for s in p.stays:
		var tack: Vector3 = s[0]
		var head: Vector3 = tack.lerp(s[1], smoothstep(0.0, 1.0, _set))
		var len: float = s[2] * lerpf(0.25, 1.0, _set)
		var clew: Vector3 = tack + Basis(Vector3.UP, swing * 0.75 + 0.1 * lee) * Vector3(0, s[3] * _set, len)
		_sail(n, tack, clew, head, head, -lee * filled * press * s[2] * 0.11 * _set, flap, -0.13)
		n += 1
	_mat.set_shader_parameter("corners", _corners)
	_mat.set_shader_parameter("states", _states)
	var dmg = ship.get("sail_damage")
	_mat.set_shader_parameter("damage", float(dmg) if dmg != null else 0.0)
	# main sheet
	var a := root + _boom.basis * Vector3(0, -0.1, g.boom * 0.92)
	var deck := Vector3(0, ShipCollision.rail_top(ship.layout, mast.z + g.boom) - 0.85, minf(root.z + g.boom * 0.92, ship.layout.length * 0.5 - 0.4))
	_sheet.transform = Transform3D(MeshKit.frame(a - deck) * Basis().scaled(Vector3(1, a.distance_to(deck), 1)), (a + deck) * 0.5)

func _sail(i: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, belly: float, flap: float, roll: float) -> void:
	for e in [[0, a], [1, b], [2, c], [3, d]]:
		_corners[i * 4 + e[0]] = Vector4(e[1].x, e[1].y, e[1].z, 0)
	_states[i] = Vector4(_set, belly, flap, roll)
