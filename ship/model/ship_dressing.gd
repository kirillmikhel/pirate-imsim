class_name ShipDressing extends RefCounted
## Everything on a ship that is not walls and floors: bow, stern, ports, anchors, deck furniture, room contents.
## Rule: inside, decoration stays within 0.4 m of the sides, above 2 m, or inside a layout solid, so it never blocks a path.

var b: ShipBuilder
var l: ShipLayout
var h: float
var pal: Dictionary

func _init(builder: ShipBuilder) -> void:
	b = builder
	l = b.l
	h = b.h
	pal = b.pal

func build() -> void:
	match l.id:
		"rowboat": _rowboat()
		"sloop": _sloop()
		"prison": _prison()
		"frigate": _frigate()
	if l.id != "rowboat":
		ShipRig.draw(b)

func inner(z: float) -> float:               ## x of the inside face of the planking
	return l.half_beam(z) - 0.1

func floor_y(i: int) -> float:
	return l.floors[i].y

# --- vessels ----------------------------------------------------------------------
func _rowboat() -> void:
	_transom([], [["deck", 0.0, b.rail(h - 0.1)]])
	var k := b.kit("hull")
	k.use(MeshKit.WOOD, pal.bulwark)
	for z in [-0.75, 0.62, 1.5]:               # thwarts
		k.block(Vector3(0, 0.27, z), Vector3(l.half_beam(z) * 2 - 0.16, 0.045, 0.24 if z < 1.0 else 0.45), 0.015)
	k.use(MeshKit.WOOD, pal.rail)
	for i in 7:
		var z := -1.5 + i * 0.5
		for s in [-1.0, 1.0]:
			k.block(Vector3(s * (inner(z) - 0.02), 0.24, z), Vector3(0.05, 0.46, 0.06), 0.01)
	k.beam(Vector3(0, -0.35, -2.25), Vector3(0, 0.62, -2.42), 0.1, 0.16, Vector3.BACK)
	k.block(Vector3(0, 0.1, h + 0.05), Vector3(0.06, 0.7, 0.24), 0.015)
	for s in [-1.0, 1.0]:
		k.use(MeshKit.IRON, pal.iron)
		for dz in [-0.05, 0.05]:
			k.cyl(Vector3(s * l.half_beam(0.0), 0.5, dz), Vector3(s * l.half_beam(0.0), 0.65, dz), 0.012, 0.012, 5)
	k.coil(Vector3(0.0, 0.0, -1.45), 0.2, 0.018, 3, 2)
	k.use(MeshKit.IRON, pal.iron)
	k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.45, -2.5)), 0.05, 0.01, 10, 4)

func _sloop() -> void:
	var deck := floor_y(0)
	var hold := floor_y(1)
	_stem(0.7, 2.6)
	_stern_sloop()
	_rudder(1.1)
	_rungs(l.marks.ladder_p, 2.3)
	_rungs(l.marks.ladder_s, 2.3)
	_draft_marks()
	for g in b.gun_ports():
		_open_port(g[0], g[1], g[2], g[3])
	_bow_anchor(Vector3(1, 2.1, -6.6), 0.75)
	var k := b.kit("deck")
	_pin_rails("deck", deck, -4.6, -2.9)
	_pin_rails("deck", deck, 3.0, 5.0)
	_fife_rail(Vector3(0, deck, -2.95), 0.9)
	_grating(Vector3(0, deck, -5.0), Vector2(1.0, 1.3))
	_grating(Vector3(0, deck, 3.4), Vector2(1.0, 0.8))
	k.use(MeshKit.WOOD, pal.rail)                  # bitts at the heel of the bowsprit
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.26, deck + 0.35, -7.75), Vector3(0.16, 0.7, 0.16), 0.03)
	k.block(Vector3(0, deck + 0.52, -7.75), Vector3(0.95, 0.12, 0.13), 0.03)
	k.coil(Vector3(-1.55, deck, -5.6), 0.3, 0.028, 4, 2)
	k.coil(Vector3(1.75, deck, 7.7), 0.28, 0.026, 4, 2)
	k.coil(Vector3(-2.2, deck, 0.4), 0.2, 0.024, 3, 2)
	_cleat(k, Vector3(-1.95, deck, 6.9)); _cleat(k, Vector3(1.95, deck, 6.9)); _cleat(k, Vector3(0, deck, 8.3))
	_lamp_iron(Vector3(0, b.rail(8.7) + 0.05, 8.98), Vector3(0, 3.0 + 0.52, 8.7))
	# shot garlands beside the guns
	for z in [0.55, -0.75]:
		for s in [-1.0, 1.0]:
			_shot_rack(k, Vector3(s * (inner(z) - 0.09), deck, z), 5)
	# below
	var hk := b.kit("hold")
	_hang_ropes("hold", hold + 2.0, -5.2, -3.4, 1)
	_hang_ropes("hold", hold + 2.0, 0.6, 3.0, -1)
	hk.use(MeshKit.WOOD, pal.dark)
	for s in [-1.0, 1.0]:                          # battens that hold cargo off the hull
		for y in [0.45, 0.95, 1.45]:
			var pts: Array = []
			for z in b.zsteps(-5.6, 3.5):
				pts.append(Vector3(s * (inner(z) - 0.15), hold + y, z))
			hk.sweep(pts, 0.04, 0.12)
	_ring_bolts("hold", hold + 1.2, [-4.2, -1.8, 1.2])
	var ck := b.kit("cabin")
	_shelf("cabin", -1, hold + 1.35, 6.5, 7.7, ["book", "book", "bottle", "book"])
	_shelf("cabin", 1, hold + 1.5, 4.2, 5.6, ["bottle", "book", "tin", "book", "book"])
	ck.use(MeshKit.WOOD, pal.timber)               # narrow bunk against the port side, on a solid
	var bx := -(l.half_beam(5.2) - 0.46)
	ck.block(Vector3(bx, hold + 0.28, 5.15), Vector3(0.74, 0.5, 1.86), 0.02)
	ck.block(Vector3(bx + 0.36, hold + 0.6, 5.15), Vector3(0.05, 0.2, 1.86), 0.015)
	ck.use(MeshKit.CLOTH, pal.white)
	ck.block(Vector3(bx, hold + 0.58, 5.15), Vector3(0.64, 0.13, 1.74), 0.05)
	ck.block(Vector3(bx, hold + 0.68, 5.82), Vector3(0.5, 0.12, 0.3), 0.05)
	ck.use(MeshKit.CLOTH, ShipBuilder.hex("#3f5360"))
	ck.block(Vector3(bx, hold + 0.62, 4.85), Vector3(0.68, 0.12, 1.15), 0.05)

func _prison() -> void:
	var d1 := floor_y(0)
	var q := floor_y(1)
	var d2 := floor_y(2)
	_stem(1.5, 5.0)
	_figurehead(Vector3(0, 4.35, -h - 2.75))
	_headrails(4.6, 2.9)
	_stern_navy(0.0)
	_quarter_galleries(2.5, 15.4)
	_rudder(2.0)
	_rungs(l.marks.ladder_side, 4.75, true)
	_draft_marks()
	for side in [-1.0, 1.0]:
		for z in [-11.0, -7.6, -4.2, -0.8, 2.6, 6.4, 9.8, 13.0]:
			if absf(z + 1.0) < 1.0 and side > 0:        # the ladder is here
				continue
			if side < 0 and is_equal_approx(z, 2.6):
				_way_in_port(side, z)
			else:
				_port_lid(side, z, 2.25, 1.0, 0.92)
	_anchor_cable()
	_hawse()
	_bow_anchor(Vector3(-1, 4.4, -15.6), 1.15)
	# foredeck
	_pin_rails("foredeck", d1, -8.6, -6.4)
	_pin_rails("main_deck", d1, 2.0, 4.0)
	_fife_rail(Vector3(0, d1, -8.0), 1.2)
	_fife_rail(Vector3(0, d1, 3.15), 0.9)
	_grating(Vector3(0, d1, -4.0), Vector2(1.6, 2.2))
	_grating(Vector3(1.3, q, 15.4), Vector2(1.2, 1.4))
	_quarter_rail(6.0, q, 2.5)
	var f := b.kit("foredeck")
	f.use(MeshKit.WOOD, pal.rail)
	for s in [-1.0, 1.0]:
		f.block(Vector3(s * 0.5, d1 + 0.42, -16.1), Vector3(0.24, 0.84, 0.24), 0.04)
	f.block(Vector3(0, d1 + 0.6, -16.1), Vector3(1.7, 0.18, 0.18), 0.04)
	f.coil(Vector3(-2.5, d1, -11.6), 0.42, 0.036, 5, 2)
	f.coil(Vector3(2.9, d1, -9.2), 0.36, 0.034, 4, 3)
	var m := b.kit("main_deck")
	m.coil(Vector3(-4.1, d1, 1.6), 0.36, 0.034, 4, 3)
	m.coil(Vector3(4.05, d1, -3.6), 0.36, 0.034, 4, 2)
	for z in [-4.6, 0.6]:
		for s in [-1.0, 1.0]:
			_shot_rack(m, Vector3(s * (inner(z) - 0.1), d1, z), 9)
	_buckets(Vector3(0, d1 + 0.32, 5.9), 5)
	var qk := b.kit("quarterdeck")
	qk.coil(Vector3(-3.3, q, 12.0), 0.34, 0.034, 4, 2)
	_cleat(qk, Vector3(-3.7, q, 9.0)); _cleat(qk, Vector3(3.7, q, 13.0))
	_lamp_iron(Vector3(0, b.rail(17.6) + 0.05, h), Vector3(0, q + 2.52, 17.6))
	_skylight(Vector3(-1.2, q, 14.7))
	# gun room
	for g in [[-1.0, -4.2], [1.0, -0.8], [1.0, 2.6]]:
		var x: float = g[0] * (inner(g[1]) - 0.95)
		_cannon("gun_room", Vector3(x, d2, g[1]), g[0], 0.92)
	for z in [-5.2, 0.6, 4.4]:
		_shot_rack(b.kit("gun_room"), Vector3(-(inner(z) - 0.18), d2, z), 7)
	_shot_rack(b.kit("gun_room"), Vector3(inner(4.6) - 0.18, d2, 4.6), 9)
	_overhead_tools("gun_room", d1 - 0.42, [-4.8, 0.2, 4.6])
	_hang_ropes("gun_room", d2 + 2.2, 3.7, 5.4, -1)
	_ring_bolts("gun_room", d2 + 0.75, [-5.0, -3.4, 3.8])
	# crew quarters
	_shelf("crew_quarters", 1, d2 + 1.4, -9.4, -7.9, ["bowl", "bowl", "tin", "bowl", "bottle"])
	_shelf("crew_quarters", -1, d2 + 1.75, -12.2, -11.0, ["bowl", "tin", "bottle"])
	_pegs("crew_quarters", d2 + 1.75, -6.12, [-3.6, -3.1, 0.6, 1.1, 2.6])
	_sea_bags("crew_quarters", d2, [[1, -11.7], [1, -12.4], [-1, -9.2], [-1, -14.0]])
	_hang_ropes("crew_quarters", d2 + 2.2, -14.6, -13.2, 1)
	# captain's cabin
	_cabin_fittings(d2, q)
	# cable store
	var d3 := floor_y(3)
	_cable_tier(d2, d3)
	_hang_ropes("cable_store", d3 + 2.15, -12.8, -9.2, 1)
	_hang_ropes("cable_store", d3 + 2.15, -7.4, -6.6, -1)
	_shelf("cable_store", 1, d3 + 1.35, -12.2, -10.8, ["block", "tin", "block"])
	# cell
	_ring_bolts("cell", d3 + 1.3, [-5.0, -3.0, -1.0, 0.8, 3.4, 4.8], true)
	_straw(Vector3(3.2, d3, 0.3), 1.2)
	_tally(d3)
	_buckets(Vector3(-3.4, d3 + 0.3, 5.88), 2)
	# powder store
	_powder_racks(d3)

func _frigate() -> void:
	var d := floor_y(0)
	var q := floor_y(1)
	_stem(1.8, 5.6)
	_figurehead(Vector3(0, 4.9, -h - 3.1))
	_headrails(5.1, 3.2)
	_stern_navy(0.4)
	_quarter_galleries(2.9, 18.2)
	_rudder(2.4)
	_rungs(l.marks.ladder_side, 5.2, true)
	_draft_marks()
	for side in [-1.0, 1.0]:
		for i in 10:
			var z := -14.4 + i * 3.2
			if side > 0 and absf(z - 2.0) < 1.0:
				continue
			_port_lid(side, z, 2.6, 1.0, 0.95)
	for g in b.gun_ports():
		var m: Vector3 = g[0]
		var s := signf(m.x)
		_open_port(m, g[1], g[2], g[3])
		_cannon("deck", Vector3(s * (l.half_beam(m.z) + 0.3 - 0.95), d, m.z), s, 0.95)
		_shot_rack(b.kit("deck"), Vector3(s * (inner(m.z + 1.6) - 0.1), d, m.z + 1.6), 7)
	_bow_anchor(Vector3(-1, 5.0, -18.4), 1.3)
	_bow_anchor(Vector3(1, 5.0, -18.4), 1.3)
	_pin_rails("deck", d, -11.5, -8.6)
	_pin_rails("deck", d, 6.0, 7.2)
	_fife_rail(Vector3(0, d, -10.9), 1.3)
	_fife_rail(Vector3(0, d, 1.4), 1.3)
	for z in [-13.2, -6.6, -4.2, 5.2]:
		_grating(Vector3(0, d, z), Vector2(1.8, 1.9))
	_grating(Vector3(0, q, 17.6), Vector2(1.4, 1.5))
	_quarter_rail(9.0, q, 2.9)
	_buckets(Vector3(0, d + 0.32, 8.88), 6)
	var k := b.kit("deck")
	k.coil(Vector3(-3.4, d, -12.4), 0.42, 0.038, 5, 3)
	k.coil(Vector3(3.6, d, -8.4), 0.4, 0.036, 4, 2)
	k.coil(Vector3(-4.6, d, 2.6), 0.36, 0.034, 4, 3)
	k.use(MeshKit.WOOD, pal.rail)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 0.55, d + 0.45, -18.0), Vector3(0.26, 0.9, 0.26), 0.04)
	k.block(Vector3(0, d + 0.62, -18.0), Vector3(1.8, 0.2, 0.2), 0.04)
	var qk := b.kit("quarterdeck")
	qk.coil(Vector3(-3.9, q, 14.0), 0.36, 0.034, 4, 3)
	_cleat(qk, Vector3(4.2, q, 12.0)); _cleat(qk, Vector3(-4.2, q, 17.0))
	_lamp_iron(Vector3(0, b.rail(20.6) + 0.05, h), Vector3(0, q + 2.52, 20.6))
	_skylight(Vector3(0, q, 14.0))

# --- outside of the hull --------------------------------------------------------------
func _stem(reach: float, top: float) -> void:
	var k := b.kit("hull")
	var tip := Vector3(0, top - 0.5, -h - reach)
	var pts := [Vector3(0, l.keel_y, -h + 0.9), Vector3(0, l.keel_y * 0.55, -h + 0.1), Vector3(0, 0.0, -h - 0.2), Vector3(0, top * 0.35, -h - 0.42 - reach * 0.12), Vector3(0, top * 0.65, -h - 0.5 - reach * 0.45), tip]
	k.use(MeshKit.WOOD, pal.wale)
	for i in pts.size() - 1:
		k.beam(pts[i], pts[i + 1] + (pts[i + 1] - pts[i]).normalized() * 0.06, 0.24, 0.34, Vector3.BACK, 0.04)
	k.beam(Vector3(0, -0.8, -h + 0.08), Vector3(0, top - 0.1, -h - 0.1), 0.3, 0.42, Vector3.BACK, 0.04)     # stem post covers the plank ends
	if l.id == "sloop":                                              # simple scroll
		k.use(MeshKit.GILT, pal.gilt.darkened(0.3))
		k.ring(Transform3D(Basis(Vector3.BACK, PI / 2), tip + Vector3(0, 0.08, 0.02)), 0.13, 0.05, 12, 6)
	# knee of the head: planked web between stem and cutwater
	k.use(MeshKit.WOOD, pal.tar)
	for i in range(2, pts.size() - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		for s in [-1.0, 1.0]:
			k.quad(Vector3(s * 0.09, a.y, -h), Vector3(s * 0.09, a.y, a.z), Vector3(s * 0.09, c.y, c.z), Vector3(s * 0.09, c.y, -h), Vector3(s, 0, 0))

func _headrails(top: float, reach: float) -> void:
	var k := b.kit("hull")
	for s in [-1.0, 1.0]:
		for j in 3:
			var pts: Array = []
			var z0 := -h + 1.4 - j * 0.3
			var a := Vector3(s * (l.half_beam(z0) + 0.15), top - 0.1 - j * 0.62, z0)
			var c := Vector3(s * 0.2, top - 0.55 - j * 0.3, -h - reach + 0.25 + j * 0.25)
			for i in 9:
				var t := i / 8.0
				pts.append(a.lerp(c, t) + Vector3(s * sin(PI * t) * 0.3, -sin(PI * t) * (0.55 - j * 0.12), 0))
			k.use(MeshKit.GILT if j == 0 else MeshKit.PAINT, pal.gilt if j == 0 else pal.band)
			k.tube(pts, 0.07, 7)
		k.use(MeshKit.WOOD, pal.wale)
		for i in 4:                                                    # head timbers
			var t := 0.2 + i * 0.2
			var z := lerpf(-h + 1.0, -h - reach + 0.4, t)
			var x := lerpf(l.half_beam(-h + 1.0) + 0.1, 0.2, t) + sin(PI * t) * 0.25
			k.beam(Vector3(s * x, top - 0.35 - sin(PI * t) * 0.5, z), Vector3(s * x * 0.45, top - 1.95 + t * 0.7, z), 0.09, 0.09, Vector3.BACK)
	k.use(MeshKit.GRATE, pal.timber)                                  # beakhead grating
	k.quad(Vector3(-1.1, top - 0.95, -h - 0.1), Vector3(-0.3, top - 0.95, -h - reach + 0.7), Vector3(0.3, top - 0.95, -h - reach + 0.7), Vector3(1.1, top - 0.95, -h - 0.1), Vector3.UP)

## A crowned sea lion: lion's head and breast, the body curling away under the headrails.
func _figurehead(at: Vector3) -> void:
	var k := b.kit("hull")
	var keep := k.xf
	k.xf = Transform3D(Basis(Vector3.RIGHT, 0.3), at)
	var gold: Color = pal.gilt
	k.use(MeshKit.GILT, gold)
	k.limb([Vector3(0, 0.42, 0.06), Vector3(0, 0.1, -0.12), Vector3(0, -0.35, -0.08), Vector3(0, -0.85, 0.3), Vector3(0, -1.25, 0.85), Vector3(0, -1.3, 1.3), Vector3(0, -1.0, 1.45), Vector3(0, -0.92, 1.2)],
		[0.15, 0.25, 0.27, 0.23, 0.17, 0.11, 0.07, 0.03], 11)
	k.limb([Vector3(0, 0.5, 0.12), Vector3(0, 0.5, -0.08), Vector3(0, 0.42, -0.26), Vector3(0, 0.39, -0.38), Vector3(0, 0.38, -0.43)], [0.05, 0.19, 0.14, 0.1, 0.03], 10)     # head
	k.limb([Vector3(0, 0.33, -0.2), Vector3(0, 0.29, -0.33), Vector3(0, 0.28, -0.36)], [0.1, 0.07, 0.02], 8)                     # jaw
	for i in 13:                                                                 # mane, two ranks of locks swept back
		var a := lerpf(-0.75, PI + 0.75, i / 12.0)
		for r in 2:
			var o := Vector3(cos(a + r * 0.12), sin(a + r * 0.12), 0)
			var root := Vector3(0, 0.44, 0.02 + r * 0.1) + o * (0.13 + r * 0.03)
			k.limb([root, root + o * 0.12 + Vector3(0, -0.02, 0.03), root + o * (0.2 + r * 0.05) + Vector3(0, -0.08, 0.16)], [0.045, 0.055, 0.008], 5)
	for s in [-1.0, 1.0]:
		k.limb([Vector3(s * 0.12, 0.66, 0.0), Vector3(s * 0.16, 0.74, 0.02)], [0.05, 0.015], 6)                                    # ears
		k.limb([Vector3(s * 0.2, 0.0, -0.05), Vector3(s * 0.27, -0.2, -0.24), Vector3(s * 0.2, -0.14, -0.46), Vector3(s * 0.17, -0.06, -0.56)], [0.1, 0.09, 0.06, 0.075], 7)     # paws raised
		k.limb([Vector3(s * 0.2, -0.75, 0.2), Vector3(s * 0.34, -0.8, 0.5), Vector3(s * 0.42, -0.62, 0.85)], [0.05, 0.1, 0.01], 6)   # fins
	k.use(MeshKit.GILT, gold.lightened(0.2))
	k.lathe(Transform3D(Basis(), Vector3(0, 0.64, 0.0)), [Vector2(0.12, 0), Vector2(0.13, 0.05), Vector2(0.12, 0.05), Vector2(0.12, 0.08), Vector2(0.05, 0.14), Vector2(0, 0.14)], 10)
	for i in 6:
		var o := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6))
		k.limb([Vector3(0, 0.7, 0) + o * 0.12, Vector3(0, 0.82, 0) + o * 0.15], [0.03, 0.006], 5)
	k.xf = keep

func _rudder(top: float) -> void:
	var k := b.kit("hull")
	k.use(MeshKit.WOOD, pal.wale)
	k.block(Vector3(0, (l.keel_y + top) * 0.5, h + 0.16), Vector3(0.24, top - l.keel_y, 0.24), 0.04)
	k.block(Vector3(0, (l.keel_y + 0.6) * 0.5, h + 0.55), Vector3(0.18, 0.6 - l.keel_y, 0.62), 0.04)
	k.use(MeshKit.IRON, pal.iron)
	for y in [-0.9, 0.3]:
		k.block(Vector3(0, y, h + 0.45), Vector3(0.25, 0.1, 0.7), 0.01)

## Battens to climb, with man-ropes. Pale and worn so they read as a way up at night.
func _rungs(at: Vector3, top: float, ropes := false) -> void:
	var k := b.kit("hull")
	var s := signf(at.x)
	k.use(MeshKit.WOOD, ShipBuilder.hex("#c2ab80"))
	var y := -0.75
	while y < top - 0.15:
		k.block(Vector3(s * (b.hull_x(at.z, y) + 0.07), y, at.z), Vector3(0.17, 0.075, 0.62), 0.02)
		y += 0.31
	if ropes:
		k.use(MeshKit.ROPE, ShipBuilder.hex("#b8a47c"))
		for e in [-0.38, 0.38]:
			var pts: Array = []
			for i in 10:
				var yy := lerpf(top + 0.5, -0.4, i / 9.0)
				pts.append(Vector3(s * (b.hull_x(at.z, minf(yy, top)) + 0.17), yy, at.z + e))
			k.tube(pts, 0.022, 5)
			k.use(MeshKit.WOOD, pal.rail)
			k.lathe(Transform3D(Basis(), Vector3(s * (b.hull_x(at.z, top) + 0.02), top, at.z + e)), [Vector2(0.05, 0), Vector2(0.04, 0.3), Vector2(0.06, 0.5), Vector2(0.03, 0.6)], 8, true)
			k.use(MeshKit.ROPE, ShipBuilder.hex("#b8a47c"))

## Roman numerals cut at the stem and sternpost. They sink as the ship loads.
func _draft_marks() -> void:
	var k := b.kit("hull")
	var base := roundi(-l.keel_y / 0.3048)
	var roman := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI", "XXII"]
	k.use(MeshKit.PLAIN, ShipBuilder.hex("#ded3b8"))
	for z in [-h + 1.9, h - 0.7]:
		for s in [-1.0, 1.0]:
			for i in range(-1, 5):
				var y := i * 0.3048 * 1.0
				var word: String = roman[base + i]
				var u := 0.0
				for ch in word:
					var strokes: Array = {"I": [[0, 0, 0, 1]], "V": [[-0.5, 1, 0, 0], [0.5, 1, 0, 0]], "X": [[-0.5, 1, 0.5, 0], [0.5, 1, -0.5, 0]]}[ch]
					var w := 0.045 if ch == "I" else 0.11
					u += w * 0.5
					for st in strokes:
						var p := func(a: float, c: float) -> Vector3:
							var zz: float = z - s * (u + a * 0.09)
							var yy: float = y + c * 0.17
							return Vector3(s * (b.hull_x(zz, yy) + 0.012), yy, zz)
						k.beam(p.call(st[0], st[1]), p.call(st[2], st[3]), 0.012, 0.02, Vector3(s, 0, 0), 0.0)
					u += w * 0.5 + 0.025

func _port_lid(side: float, z: float, y: float, w: float, ht: float) -> void:
	var k := b.kit("hull")
	var x := func(yy): return side * (b.hull_x(z, yy) + 0.035)
	k.use(MeshKit.WOOD, pal.wale)
	var c := Vector3((x.call(y - ht * 0.5) + x.call(y + ht * 0.5)) * 0.5, y, z)
	var lean := atan2(x.call(y + ht * 0.5) - x.call(y - ht * 0.5), ht)
	var yawed := atan2(side * (b.hull_x(z - 0.3, y) - b.hull_x(z + 0.3, y)), 0.6)
	var t := Transform3D(Basis(Vector3.UP, -yawed) * Basis(Vector3.BACK, -lean), c)
	k.box(t, Vector3(0.07, ht, w), 0.02)
	k.box(t * Transform3D(Basis(), Vector3(side * 0.03, 0, 0)), Vector3(0.05, ht - 0.16, w - 0.16), 0.015)
	k.use(MeshKit.IRON, pal.iron)
	for e in [-0.28, 0.28]:
		k.box(t * Transform3D(Basis(), Vector3(side * 0.055, 0.1, e * w)), Vector3(0.025, ht * 0.75, 0.06), 0.006)
	k.ring(t * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(side * 0.07, -ht * 0.32, 0)), 0.045, 0.01, 8, 4)

## The one port left open: lid triced up, red inside face showing, a loose rope trailing to the water.
func _way_in_port(side: float, z: float) -> void:
	var k := b.kit("hull")
	var o: Array = l.hull_openings.filter(func(e): return e[5] == "gunport")[0]
	var y1: float = o[3]
	var w: float = o[4]
	var hinge := Vector3(side * (b.hull_x(z, y1) + 0.06), y1 + 0.05, z)
	var t := Transform3D(Basis(Vector3.BACK, side * 1.25), hinge)
	k.use(MeshKit.WOOD, pal.wale)
	k.box(t * Transform3D(Basis(), Vector3(0, -0.55, 0)), Vector3(0.07, 1.1, w), 0.02)
	k.use(MeshKit.PAINT, ShipBuilder.hex("#a03a28"))
	k.box(t * Transform3D(Basis(), Vector3(-side * 0.045, -0.55, 0)), Vector3(0.03, 0.96, w - 0.14), 0.01)
	k.use(MeshKit.IRON, pal.iron)
	for e in [-0.45, 0.45]:
		k.box(t * Transform3D(Basis(), Vector3(side * 0.045, -0.4, e)), Vector3(0.025, 0.8, 0.07), 0.006)
	k.use(MeshKit.ROPE, ShipBuilder.hex("#b8a47c"))
	for e in [-0.5, 0.5]:
		k.cyl(t * Vector3(side * 0.05, -0.95, e), Vector3(side * (b.hull_x(z, 3.9) + 0.02), 3.95, z + e * 0.7), 0.016, 0.016, 5, false)
	var pts: Array = []
	for i in 10:
		var y := lerpf(o[2] + 0.02, -0.3, i / 9.0)
		pts.append(Vector3(side * (b.hull_x(z, y) + 0.07 + 0.02 * sin(i * 1.7)), y, z + 0.45 + 0.03 * sin(i * 2.3)))
	pts.push_front(Vector3(side * (l.half_beam(z) - 0.2), o[2] + 0.05, z + 0.45))
	k.tube(pts, 0.024, 5)

## A port cut through the bulwark for a deck gun.
func _open_port(mark: Vector3, w: float, ht: float, y: float) -> void:
	var s := signf(mark.x)
	var k := b.kit("hull")
	for z in [mark.z - w * 0.5 - 0.05, mark.z + w * 0.5 + 0.05]:
		k.use(MeshKit.WOOD, pal.rail)
		k.block(Vector3(s * (l.half_beam(z)), y + ht * 0.5, z), Vector3(0.36, ht + 0.1, 0.09), 0.02)
	k.block(Vector3(s * l.half_beam(mark.z), y - 0.03, mark.z), Vector3(0.38, 0.07, w + 0.18), 0.02)

func _cannon(chunk: String, at: Vector3, side: float, size: float) -> void:
	var k := b.kit(chunk)
	k.xf = Transform3D(Basis(Vector3.UP, -side * PI / 2), at)
	Props.cannon(k, size)
	k.xf = Transform3D()

func _anchor(k: MeshKit, t: Transform3D, s: float) -> void:
	var keep := k.xf
	k.xf = t * Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO)
	k.use(MeshKit.IRON, pal.iron)
	k.lathe(Transform3D(), [Vector2(0.09, -1.6), Vector2(0.06, 0.6)], 8, true)
	for e in [-1.0, 1.0]:
		k.tube([Vector3(0, -1.62, 0), Vector3(e * 0.4, -1.5, 0), Vector3(e * 0.75, -1.18, 0), Vector3(e * 0.9, -0.8, 0)], 0.07, 6)
		k.box(Transform3D(Basis(Vector3.BACK, -e * 0.75), Vector3(e * 0.76, -1.05, 0)), Vector3(0.04, 0.45, 0.34), 0.015)
	k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.75, 0)), 0.17, 0.03, 12, 5)
	k.use(MeshKit.WOOD, pal.dark)
	k.beam(Vector3(0, 0.42, -1.05), Vector3(0, 0.42, 1.05), 0.17, 0.17)
	k.xf = keep

## Anchor hung from a cathead. at.x is only the side.
func _bow_anchor(at: Vector3, s: float) -> void:
	var k := b.kit("hull")
	var x := at.x * (l.half_beam(at.z) + 0.1)
	k.use(MeshKit.WOOD, pal.rail)
	var end := Vector3(x + at.x * 0.85, at.y + 0.42, at.z - 0.35)
	k.beam(Vector3(x - at.x * 0.7, at.y + 0.3, at.z + 0.1), end, 0.2, 0.2)
	k.use(MeshKit.ROPE, pal.rope)
	k.cyl(end, end + Vector3(0, -0.5, 0.1), 0.03, 0.03, 5, false)
	_anchor(k, Transform3D(Basis(Vector3.UP, PI / 2 + 0.25 * at.x) * Basis(Vector3.RIGHT, 0.0) * Basis(Vector3.BACK, 0.12), end + Vector3(-at.x * 0.12, -0.55 - 0.75 * s, 0.1)), s)

func _anchor_cable() -> void:
	var k := b.kit("cable")                                        # separate, so it can vanish when cut
	k.use(MeshKit.ROPE, ShipBuilder.hex("#a8946a"))
	var w: Vector3 = l.marks.cable_water
	var pts: Array = []
	for i in 16:
		var t := i / 15.0
		pts.append(Vector3(0.0, lerpf(2.25, w.y, t) - sin(PI * t) * 0.45, lerpf(-15.4, w.z, t)))
	for i in range(1, 6):
		pts.append(w + Vector3(0, -1.6 * i, -1.7 * i))
	k.tube(pts, 0.11, 8)

func _hawse() -> void:                                            ## pale lining around the cable hole
	var k := b.kit("hull")
	k.use(MeshKit.WOOD, ShipBuilder.hex("#8d6f48"))
	for s in [-1.0, 1.0]:
		var x := l.half_beam(-h + 1.2)
		k.block(Vector3(s * (x + 0.03), 2.25, -h + 1.26), Vector3(0.36, 1.62, 0.14), 0.03)
		k.beam(Vector3(s * 0.1, 1.46, -h - 0.1), Vector3(s * (x + 0.12), 1.46, -h + 1.2), 0.3, 0.14)
		k.beam(Vector3(s * 0.1, 3.05, -h - 0.1), Vector3(s * (x + 0.12), 3.05, -h + 1.2), 0.3, 0.12)
	# manger floor between the hole and the crew's quarters
	k.use(MeshKit.PLANK, pal.timber)
	k.quad(Vector3(-1.9, 1.42, -h + 0.1), Vector3(-2.4, 1.42, -16.0), Vector3(2.4, 1.42, -16.0), Vector3(1.9, 1.42, -h + 0.1), Vector3.UP, 0.25)

# --- sterns ----------------------------------------------------------------------------
func _window(center: Vector3, w: float, ht: float, out := Vector3.BACK) -> void:
	var g := b.kit("glass")
	var side := Vector3.UP.cross(out).normalized()
	g.use(MeshKit.PLAIN, Color(1, 1, 1) if out.z >= 0.0 or absf(out.x) > 0.5 else Color(0, 0, 0))   # black: seen from the cabin, never glows
	var a := center - side * w * 0.5 - Vector3.UP * ht * 0.5
	var i0 := g.vert(a, out, 0, 0)
	var i1 := g.vert(a + side * w, out, w, 0)
	var i2 := g.vert(a + side * w + Vector3.UP * ht, out, w, ht)
	var i3 := g.vert(a + Vector3.UP * ht, out, 0, ht)
	for i in [i0, i1, i2, i3]:
		g.uv2[i] = Vector2(w, ht)
	g.quad_i(i0, i1, i2, i3)
	var k := b.kit("hull")
	k.use(MeshKit.GILT if l.id != "sloop" else MeshKit.WOOD, pal.gilt if l.id != "sloop" else pal.rail)
	for s in [-1.0, 1.0]:
		k.beam(center + side * s * (w * 0.5 + 0.03) - Vector3.UP * (ht * 0.5 + 0.05) + out * 0.03, center + side * s * (w * 0.5 + 0.03) + Vector3.UP * (ht * 0.5 + 0.05) + out * 0.03, 0.07, 0.07, out, 0.012)
		k.beam(center + Vector3.UP * s * (ht * 0.5 + 0.03) - side * (w * 0.5 + 0.06) + out * 0.03, center + Vector3.UP * s * (ht * 0.5 + 0.03) + side * (w * 0.5 + 0.06) + out * 0.03, 0.08, 0.07, Vector3.UP, 0.012)

func _transom(cuts: Array, inside: Array) -> void:                ## cuts = [x0, x1, y0, y1]
	var hb := l.half_beam(h)
	var top := b.rail(h - 0.1)
	var skip := func(x, y):
		for c in cuts:
			if x > c[0] and x < c[1] and y > c[2] and y < c[3]:
				return true
		return false
	var xe: Array = []
	var ye: Array = []
	for c in cuts:
		xe.append_array([c[0], c[1]]); ye.append_array([c[2], c[3]])
	for band in b.bands():
		if band[0] >= top: continue
		var k := b.kit("hull")
		k.use(band[2], band[3])
		# below the waterline the stern narrows to the sternpost
		var half := func(y): return b.hull_x(h - 0.01, y)
		var ys := b.steps(band[0], minf(band[1], top), 0.6, ye)
		if cuts.is_empty() or band[1] <= cuts[0][2] or band[0] >= cuts[0][3]:
			b.patch(k, b.steps(-1.0, 1.0, 0.16), ys, func(u, y): return Vector3(u * half.call(y), y, h + 0.1), Vector3.BACK, func(u, y): return Vector2(u * hb, y / 0.27))
		else:
			b.patch(k, b.steps(-hb - 0.12, hb + 0.12, 0.6, xe), ys, func(x, y): return Vector3(x, y, h + 0.1), Vector3.BACK, func(x, y): return Vector2(x, y / 0.27), skip)
	for r in inside:                                                # [room, y0, y1]
		var k := b.kit(r[0])
		var lining := b.interior(r[0]) if l.rooms[r[0]].indoors else [MeshKit.PAINT if l.id != "sloop" else MeshKit.PLANK, pal.bulwark]
		k.use(lining[0], lining[1])
		b.patch(k, b.steps(-hb, hb, 0.6, xe), b.steps(r[1], r[2], 0.6, ye), func(x, y): return Vector3(x, y, h - 0.1), Vector3.FORWARD, func(x, y): return Vector2(x, y / 0.24), skip)
	var k := b.kit("hull")
	for c in cuts:                                                  # thickness of the stern planking
		k.use(MeshKit.WOOD, pal.rail)
		for x in [c[0], c[1]]:
			k.quad(Vector3(x, c[2], h - 0.11), Vector3(x, c[3], h - 0.11), Vector3(x, c[3], h + 0.12), Vector3(x, c[2], h + 0.12), Vector3(1 if x == c[0] else -1, 0, 0))
		for y in [c[2], c[3]]:
			k.quad(Vector3(c[0], y, h - 0.11), Vector3(c[1], y, h - 0.11), Vector3(c[1], y, h + 0.12), Vector3(c[0], y, h + 0.12), Vector3(0, 1 if y == c[2] else -1, 0))
	k.use(MeshKit.WOOD, pal.rail)
	k.block(Vector3(0, top + 0.03, h), Vector3(hb * 2 + 0.36, 0.1, 0.36), 0.03)
	for s in [-1.0, 1.0]:                                          # corner posts
		k.beam(Vector3(s * (b.hull_x(h, 0.2) + 0.0), 0.2, h + 0.06), Vector3(s * (hb + 0.12), top, h + 0.06), 0.18, 0.16, Vector3.BACK, 0.03)

func _stern_sloop() -> void:
	_transom([], [["deck", floor_y(0), b.rail(h - 0.1)]])
	for x in [-1.1, 0.0, 1.1]:
		_window(Vector3(x, 0.82, h + 0.12), 0.62, 0.5)
	var k := b.kit("hull")
	k.use(MeshKit.WOOD, pal.rail)
	k.block(Vector3(0, 0.42, h + 0.14), Vector3(3.6, 0.1, 0.12), 0.03)
	k.block(Vector3(0, 1.3, h + 0.14), Vector3(3.9, 0.12, 0.14), 0.03)
	k.use(MeshKit.PAINT, ShipBuilder.hex("#5c2a20"))
	k.block(Vector3(0, 1.75, h + 0.13), Vector3(2.7, 0.5, 0.06), 0.02)
	k.use(MeshKit.GILT, pal.gilt.darkened(0.25))
	for s in [-1.0, 1.0]:
		k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 1.62, 1.75, h + 0.15)), 0.16, 0.035, 14, 5)

func _stern_navy(lift: float) -> void:
	var hb := l.half_beam(h)
	var top := b.rail(h - 0.1)
	var open: bool = l.id == "prison"
	var y0 := 2.0 if open else 2.6
	var y1 := 3.6 if open else 4.1
	var cuts := [[-1.3, 1.3, y0, y1]] if open else []
	var q: float = floor_y(1)
	_transom(cuts, [["captains_cabin", floor_y(2), q - ShipBuilder.DECK_T], ["quarterdeck", q, top]] if open else [["quarterdeck", q, top]])
	var cy := (y0 + y1) * 0.5
	var ww := 0.86
	for s in [-1.0, 1.0]:
		for i in 2:
			_window(Vector3(s * (1.86 + i * 1.02), cy, h + 0.12), ww, y1 - y0 - 0.1)
			if open:                                                # the same light seen from the cabin
				_window(Vector3(s * (1.86 + i * 1.02), cy, h - 0.12), ww, y1 - y0 - 0.1, Vector3.FORWARD)
	if open:                                                        # middle casements stand open, swung right back
		for s in [-1.0, 1.0]:
			var out := Vector3(s * 0.45, 0, 1).normalized()
			var side := Vector3.UP.cross(out).normalized()
			_window(Vector3(s * 1.36, cy, h + 0.14) + side * s * 0.0 + Vector3(s * 0.28, 0, 0.42) * 1.0, 0.92, y1 - y0 - 0.12, Vector3(-s, 0, 0.55).normalized())
	else:
		for i in 3:
			_window(Vector3((i - 1) * 0.9, cy, h + 0.12), 0.78, y1 - y0 - 0.1)
	var k := b.kit("hull")
	# pilasters, sill, cornice, taffrail
	for x in [-3.46, -2.37, -1.34, 1.34, 2.37, 3.46]:
		if absf(x) > hb - 0.05: x = signf(x) * (hb - 0.02)
		k.use(MeshKit.PAINT, pal.band)
		k.block(Vector3(x, cy, h + 0.2), Vector3(0.14, y1 - y0 + 0.2, 0.2), 0.03)
		k.use(MeshKit.GILT, pal.gilt)
		k.block(Vector3(x, y1 + 0.06, h + 0.24), Vector3(0.2, 0.12, 0.26), 0.04)
		k.block(Vector3(x, y0 - 0.06, h + 0.22), Vector3(0.18, 0.1, 0.24), 0.04)
	for r in [[y0 - 0.17, 0.16, 0.42], [y1 + 0.2, 0.18, 0.44]]:
		k.use(MeshKit.WOOD, pal.wale)
		k.block(Vector3(0, r[0], h + 0.2), Vector3(hb * 2 + 0.5, r[1], r[2]), 0.04)
	k.use(MeshKit.GILT, pal.gilt)
	k.block(Vector3(0, y1 + 0.33, h + 0.28), Vector3(hb * 2 + 0.36, 0.06, 0.3), 0.02)
	k.block(Vector3(0, y0 - 0.29, h + 0.26), Vector3(hb * 2 + 0.3, 0.05, 0.28), 0.02)
	k.use(MeshKit.PAINT, ShipBuilder.hex("#23324f"))               # name panel
	k.block(Vector3(0, y1 + 0.72 + lift * 0.3, h + 0.16), Vector3(4.4, 0.58, 0.1), 0.03)
	k.use(MeshKit.GILT, pal.gilt)
	for s in [-1.0, 1.0]:                                          # carved scrolls and swags
		var c := Vector3(s * 2.62, y1 + 0.74 + lift * 0.3, h + 0.17)
		for i in 3:
			k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + Vector3(s * i * 0.26, -0.02 * i, 0)), 0.2 - i * 0.05, 0.05 - i * 0.01, 12, 5)
	for i in 9:                                                    # arched taffrail
		var t := (i - 4) / 4.5
		var x := t * hb
		var y := top + 0.1 + 0.55 * (1.0 - t * t)
		k.box(Transform3D(Basis(Vector3.BACK, -t * 0.28), Vector3(x, y, h + 0.02)), Vector3(hb * 2 / 9 + 0.06, 0.13, 0.2), 0.035)
		k.use(MeshKit.PAINT, ShipBuilder.hex("#23324f"))
		k.block(Vector3(x, (top + y) * 0.5, h), Vector3(hb * 2 / 9 + 0.04, y - top + 0.06, 0.12), 0.0)
		k.use(MeshKit.GILT, pal.gilt)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, top + 0.32, h + 0.04)), [Vector2(0, 0.09), Vector2(0.12, 0.09), Vector2(0.2, 0.05), Vector2(0.24, 0.06), Vector2(0.26, 0.0)], 14)

func _quarter_galleries(ylow: float, z: float) -> void:
	var k := b.kit("hull")
	for s in [-1.0, 1.0]:
		var x := b.hull_x(z + 0.6, ylow)
		var c := Vector3(s * (x + 0.12), ylow + 0.42, z + 0.7)
		k.use(MeshKit.PAINT, pal.band)
		k.block(c, Vector3(0.62, 1.25, 1.7), 0.06)
		k.use(MeshKit.WOOD, pal.wale)
		k.block(c + Vector3(0, 0.7, 0), Vector3(0.8, 0.14, 1.9), 0.04)
		k.block(c + Vector3(0, -0.68, 0), Vector3(0.76, 0.12, 1.86), 0.04)
		k.lathe(Transform3D(Basis().scaled(Vector3(0.45, 1, 1)), c + Vector3(0, 0.76, 0)), [Vector2(0.86, 0), Vector2(0.72, 0.18), Vector2(0.4, 0.38), Vector2(0.1, 0.5), Vector2(0, 0.52)], 12)
		k.use(MeshKit.GILT, pal.gilt)
		k.lathe(Transform3D(Basis().scaled(Vector3(0.45, 1, 1)), c + Vector3(-s * 0.03, -1.4, 0)), [Vector2(0.0, 0), Vector2(0.14, 0.08), Vector2(0.22, 0.24), Vector2(0.5, 0.46), Vector2(0.8, 0.68)], 12)
		for e in [-0.4, 0.4]:
			_window(c + Vector3(s * 0.32, 0.05, e), 0.62, 0.95, Vector3(s, 0, 0))

# --- deck furniture -----------------------------------------------------------------------
func _pin_rails(chunk: String, y: float, z0: float, z1: float) -> void:
	var k := b.kit(chunk)
	for s in [-1.0, 1.0]:
		var a := Vector3(s * (inner(z0) - 0.13), y + 0.72, z0)
		var c := Vector3(s * (inner(z1) - 0.13), y + 0.72, z1)
		k.use(MeshKit.WOOD, pal.rail)
		k.beam(a, c, 0.17, 0.06)
		var n := int(absf(z1 - z0) / 0.3)
		for i in n:
			var p := a.lerp(c, (i + 0.5) / n)
			_pin(k, p)
			if i % 2 == 0:                                        # hanks of rope on every other pin
				k.use(MeshKit.ROPE, pal.rope.darkened(0.1 * (i % 3)))
				for j in 2:
					var w := 0.075 + 0.02 * j
					k.tube([p + Vector3(-s * 0.05, 0.06, -w * 0.4), p + Vector3(-s * 0.09, -0.2, -w), p + Vector3(-s * 0.08, -0.46 + j * 0.06, 0), p + Vector3(-s * 0.09, -0.2, w), p + Vector3(-s * 0.05, 0.06, w * 0.4)], 0.017, 4)

func _pin(k: MeshKit, p: Vector3) -> void:
	k.use(MeshKit.WOOD, ShipBuilder.hex("#a5804e"))
	k.lathe(Transform3D(Basis(), p + Vector3(0, -0.17, 0)), [Vector2(0.012, 0), Vector2(0.015, 0.17), Vector2(0.024, 0.2), Vector2(0.026, 0.28), Vector2(0.012, 0.34)], 6, true)

func _fife_rail(c: Vector3, w: float) -> void:                     ## pin rack at the foot of a mast
	var k := b.at(c + Vector3(0, 0.5, 0))
	k.use(MeshKit.WOOD, pal.rail)
	for s in [-1.0, 1.0]:
		k.lathe(Transform3D(Basis(), c + Vector3(s * w * 0.5, 0, 0)), [Vector2(0.07, 0), Vector2(0.07, 0.12), Vector2(0.045, 0.2), Vector2(0.06, 0.5), Vector2(0.06, 0.8), Vector2(0.03, 0.9)], 8)
	k.block(c + Vector3(0, 0.72, 0), Vector3(w + 0.3, 0.07, 0.17), 0.02)
	for i in int(w / 0.2):
		var p := c + Vector3(-w * 0.5 + 0.2 + i * 0.2, 0.72, 0)
		_pin(k, p)
		k.use(MeshKit.ROPE, pal.rope)
		k.tube([p + Vector3(-0.03, 0.06, -0.07), p + Vector3(-0.07, -0.2, -0.12), p + Vector3(0, -0.44, -0.1), p + Vector3(0.07, -0.2, -0.12), p + Vector3(0.03, 0.06, -0.07)], 0.018, 4)

func _grating(c: Vector3, s: Vector2) -> void:
	var k := b.at(c + Vector3(0, 0.5, 0))
	k.use(MeshKit.GRATE, pal.timber)
	var y := c.y + 0.055
	k.quad(Vector3(c.x - s.x * 0.5, y, c.z - s.y * 0.5), Vector3(c.x + s.x * 0.5, y, c.z - s.y * 0.5), Vector3(c.x + s.x * 0.5, y, c.z + s.y * 0.5), Vector3(c.x - s.x * 0.5, y, c.z + s.y * 0.5), Vector3.UP)
	k.use(MeshKit.WOOD, pal.rail)
	for e in [-1.0, 1.0]:
		k.block(Vector3(c.x + e * (s.x * 0.5 + 0.05), c.y + 0.04, c.z), Vector3(0.12, 0.09, s.y + 0.22), 0.025)
		k.block(Vector3(c.x, c.y + 0.04, c.z + e * (s.y * 0.5 + 0.05)), Vector3(s.x, 0.09, 0.12), 0.025)

func _cleat(k: MeshKit, c: Vector3) -> void:
	k.use(MeshKit.WOOD, pal.dark)
	k.block(c + Vector3(0, 0.05, 0), Vector3(0.09, 0.1, 0.14), 0.02)
	k.tube([c + Vector3(0, 0.12, -0.2), c + Vector3(0, 0.1, -0.08), c + Vector3(0, 0.1, 0.08), c + Vector3(0, 0.12, 0.2)], 0.026, 6)
	k.use(MeshKit.ROPE, pal.rope)
	k.tube([c + Vector3(0.03, 0.14, -0.14), c + Vector3(-0.04, 0.13, -0.02), c + Vector3(0.05, 0.13, 0.12), c + Vector3(-0.03, 0.15, 0.12), c + Vector3(0.05, 0.15, -0.1), c + Vector3(0.12, 0.02, -0.2)], 0.016, 4)

func _shot_rack(k: MeshKit, c: Vector3, n: int) -> void:
	k.use(MeshKit.WOOD, pal.dark)
	k.block(c + Vector3(0, 0.035, 0), Vector3(0.17, 0.07, n * 0.105 + 0.06), 0.015)
	k.use(MeshKit.IRON, ShipBuilder.hex("#303136"))
	for i in n:
		k.lathe(Transform3D(Basis(), c + Vector3(0, 0.1, (i - (n - 1) * 0.5) * 0.105)), [Vector2(0, -0.048), Vector2(0.034, -0.034), Vector2(0.048, 0), Vector2(0.034, 0.034), Vector2(0, 0.048)], 7)

func _lamp_iron(foot: Vector3, ring: Vector3) -> void:             ## bracket a stern lantern hangs from
	var k := b.kit("hull")
	k.use(MeshKit.IRON, pal.iron)
	k.tube([foot, foot + Vector3(0, (ring.y - foot.y) * 0.7, 0.05), Vector3(foot.x, ring.y + 0.1, foot.z), Vector3(ring.x, ring.y + 0.12, (foot.z + ring.z) * 0.5), ring], 0.024, 6)
	k.tube([foot + Vector3(-0.25, 0, 0), foot + Vector3(0, (ring.y - foot.y) * 0.5, 0.03), foot + Vector3(0.25, 0, 0)], 0.016, 5)

func _quarter_rail(z: float, q: float, w: float) -> void:           ## balustrade at the break of the quarterdeck
	var k := b.kit("quarterdeck")
	k.use(MeshKit.WOOD, pal.rail)
	k.block(Vector3(0, q + 0.93, z + 0.05), Vector3(w * 2 + 0.16, 0.08, 0.17), 0.025)
	k.block(Vector3(0, q + 0.04, z + 0.05), Vector3(w * 2, 0.08, 0.15), 0.02)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * w, q + 0.47, z + 0.05), Vector3(0.16, 0.98, 0.16), 0.025)
	k.use(MeshKit.PAINT, pal.band)
	var n := int(w * 2 / 0.24)
	for i in range(1, n):
		k.lathe(Transform3D(Basis(), Vector3(-w + i * w * 2 / n, q + 0.07, z + 0.05)), [Vector2(0.035, 0), Vector2(0.03, 0.08), Vector2(0.055, 0.26), Vector2(0.026, 0.5), Vector2(0.035, 0.82)], 7)

func _skylight(c: Vector3) -> void:
	var k := b.kit("quarterdeck")
	k.use(MeshKit.WOOD, pal.rail)
	k.block(c + Vector3(0, 0.12, 0), Vector3(1.1, 0.24, 0.9), 0.03)
	for s in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.BACK, -s * 0.5), c + Vector3(s * 0.27, 0.34, 0)), Vector3(0.6, 0.05, 0.9), 0.015)
	k.use(MeshKit.IRON, pal.iron)
	for s in [-1.0, 1.0]:
		for i in 5:
			k.beam(c + Vector3(s * 0.5, 0.26, -0.32 + i * 0.16), c + Vector3(s * 0.04, 0.51, -0.32 + i * 0.16), 0.02, 0.02)

func _buckets(c: Vector3, n: int) -> void:                         ## fire buckets on a rail
	var k := b.at(c + Vector3(0, 0.3, -0.3))
	k.use(MeshKit.WOOD, pal.dark)
	k.block(c + Vector3(0, 0.34, 0.03), Vector3(n * 0.36, 0.06, 0.06), 0.015)
	for i in n:
		var p := c + Vector3((i - (n - 1) * 0.5) * 0.36, -0.12, -0.13)
		if l.id == "prison" and absf(p.x) < 0.7 and c.y > 3.5: continue
		k.xf = Transform3D(Basis(), p)
		Props.draw(k, "bucket")
		k.xf = Transform3D()

# --- below deck ----------------------------------------------------------------------------
func _hang_ropes(chunk: String, y: float, z0: float, z1: float, side: int) -> void:
	var k := b.kit(chunk)
	k.use(MeshKit.WOOD, pal.dark)
	var n := int(absf(z1 - z0) / 0.42) + 1
	for i in n:
		var z := lerpf(z0, z1, (i + 0.5) / n)
		var x := side * (inner(z) - 0.14)
		k.use(MeshKit.WOOD, pal.dark)
		k.cyl(Vector3(side * inner(z), y, z), Vector3(x - side * 0.05, y + 0.04, z), 0.022, 0.018, 6)
		k.use(MeshKit.ROPE, Color(pal.rope).darkened(0.12 * (i % 3)))
		var drop := 0.55 + 0.12 * (i % 2)
		for j in 3:
			var w := 0.1 + 0.022 * j
			var pts: Array = []
			for q in 12:
				var a := TAU * q / 12
				pts.append(Vector3(x + side * 0.03 * (j - 1), y - drop * 0.5 + cos(a) * (drop * 0.5 + 0.015 * j), z + sin(a) * w))
			k.tube(pts, 0.016, 4, true)

func _shelf(chunk: String, side: int, y: float, z0: float, z1: float, things: Array) -> void:
	var k := b.kit(chunk)
	var a := Vector3(side * (inner(z0) - 0.16), y, z0)
	var c := Vector3(side * (inner(z1) - 0.16), y, z1)
	k.use(MeshKit.WOOD, pal.timber)
	k.beam(a, c, 0.26, 0.035)
	k.beam(a + Vector3(-side * 0.12, 0.08, 0), c + Vector3(-side * 0.12, 0.08, 0), 0.02, 0.035)       # fiddle rail
	for p in [a.lerp(c, 0.08), a.lerp(c, 0.92)]:
		k.beam(p + Vector3(side * 0.1, -0.24, 0), p + Vector3(-side * 0.1, -0.02, 0), 0.04, 0.05)
	for i in things.size():
		var p := a.lerp(c, (i + 0.6) / (things.size() + 0.2)) + Vector3(0, 0.018, 0)
		match things[i]:
			"book":
				for j in 4:
					k.use(MeshKit.PLAIN, [ShipBuilder.hex("#5e2f26"), ShipBuilder.hex("#2f4038"), ShipBuilder.hex("#4b3a24"), ShipBuilder.hex("#26324a")][(i + j) % 4])
					k.box(Transform3D(Basis(Vector3.RIGHT, 0.12 if j == 3 else 0.0), p + Vector3(0, 0.12, j * 0.055 - 0.08)), Vector3(0.15, 0.23 - 0.02 * (j % 2), 0.045), 0.006)
			"bottle":
				k.xf = Transform3D(Basis(), p)
				Props.draw(k, "bottle")
				k.xf = Transform3D()
			"bowl":
				k.use(MeshKit.WOOD, ShipBuilder.hex("#9a7a4d"))
				for j in 3:
					k.lathe(Transform3D(Basis(), p + Vector3(0, 0.03 * j, 0)), [Vector2(0.03, 0), Vector2(0.08, 0.045), Vector2(0.075, 0.045), Vector2(0, 0.015)], 9)
			"tin":
				k.use(MeshKit.IRON, ShipBuilder.hex("#85857f"))
				k.lathe(Transform3D(Basis(), p), [Vector2(0.05, 0), Vector2(0.045, 0.11), Vector2(0.045, 0.11), Vector2(0.04, 0.11), Vector2(0.04, 0.02)], 9)
			"block":
				k.use(MeshKit.WOOD, pal.dark)
				k.lathe(Transform3D(Basis(Vector3.BACK, PI / 2), p + Vector3(0.05, 0.1, 0)), [Vector2(0.06, 0), Vector2(0.1, 0.02), Vector2(0.1, 0.09), Vector2(0.06, 0.11)], 9, true)

func _pegs(chunk: String, y: float, z: float, xs: Array) -> void:   ## clothes hung on a bulkhead
	var k := b.kit(chunk)
	for i in xs.size():
		var p := Vector3(xs[i], y, z)
		k.use(MeshKit.WOOD, pal.dark)
		k.cyl(p, p + Vector3(0, 0.03, -0.12), 0.018, 0.014, 6)
		k.use(MeshKit.CLOTH, [ShipBuilder.hex("#4c5a63"), ShipBuilder.hex("#8c8265"), ShipBuilder.hex("#6b3a2c")][i % 3])
		var rows: Array = []
		for r in [[0.02, 0.05], [-0.1, 0.17], [-0.4, 0.19], [-0.75, 0.23]]:
			var row: Array = []
			for j in 9:
				var a := PI * j / 8.0
				var f: float = 1.0 + 0.16 * sin(j * 2.6 + i) * clampf(-r[0] * 2.0, 0.0, 1.0)
				row.append(k.vert(p + Vector3(cos(a) * r[1] * f, r[0], -0.03 - sin(a) * 0.1 * f), Vector3(cos(a), 0, -sin(a)), j * 0.06, r[0]))
			rows.append(row)
		for r in 3:
			for j in 8:
				k.quad_i(rows[r][j], rows[r][j + 1], rows[r + 1][j + 1], rows[r + 1][j])
		if i % 2 == 0:
			k.use(MeshKit.CLOTH, ShipBuilder.hex("#3a3430"))
			k.lathe(Transform3D(Basis(Vector3.RIGHT, -0.5), p + Vector3(0, 0.03, -0.12)), [Vector2(0.17, 0), Vector2(0.16, 0.02), Vector2(0.09, 0.03), Vector2(0.08, 0.1), Vector2(0, 0.12)], 10)

func _sea_bags(chunk: String, y: float, spots: Array) -> void:
	var k := b.kit(chunk)
	for i in spots.size():
		var z: float = spots[i][1]
		var p := Vector3(spots[i][0] * (inner(z) - 0.27), y, z)
		k.use(MeshKit.CLOTH, ShipBuilder.hex(["#8d8365", "#6f6a58", "#7d5a44", "#59606a"][i % 4]))
		k.lathe(Transform3D(Basis(Vector3.BACK, spots[i][0] * 0.12), p), [Vector2(0, 0), Vector2(0.17, 0.01), Vector2(0.22, 0.14), Vector2(0.2, 0.42), Vector2(0.17, 0.56), Vector2(0.06, 0.64), Vector2(0.1, 0.72), Vector2(0, 0.7)], 11)
		k.use(MeshKit.ROPE, pal.rope)
		k.ring(Transform3D(Basis(Vector3.BACK, spots[i][0] * 0.12), p + Vector3(-spots[i][0] * 0.075, 0.635, 0)), 0.068, 0.014, 9, 4)

func _ring_bolts(chunk: String, y: float, zs: Array, chains := false) -> void:
	var k := b.kit(chunk)
	for i in zs.size():
		for s in [-1.0, 1.0]:
			if chains and s < 0 and i % 2: continue
			var p := Vector3(s * (inner(zs[i]) - 0.02), y, zs[i])
			k.use(MeshKit.IRON, pal.iron)
			k.block(p, Vector3(0.03, 0.14, 0.14), 0.01)
			k.ring(Transform3D(Basis(Vector3.BACK, PI / 2 + s * 0.25), p + Vector3(-s * 0.05, -0.06, 0)), 0.065, 0.012, 10, 4)
			if chains:
				for j in 7:
					var a := Transform3D(Basis(Vector3.UP, PI / 2 * (j % 2)) * Basis(Vector3.BACK, PI / 2), p + Vector3(-s * (0.07 + 0.006 * j), -0.15 - j * 0.062, 0))
					k.ring(a, 0.03, 0.008, 7, 3)
				k.ring(Transform3D(Basis(Vector3.RIGHT, 0.3), p + Vector3(-s * 0.12, -0.62, 0)), 0.055, 0.013, 10, 4)

func _overhead_tools(chunk: String, y: float, zs: Array) -> void:   ## rammers and sponges stowed under the beams
	var k := b.kit(chunk)
	for i in zs.size():
		for j in 2:
			var a := Vector3(-2.4 + j * 0.16, y, zs[i])
			if zs[i] > -1.6 and zs[i] < 1.6: a.x += 3.6
			k.use(MeshKit.WOOD, ShipBuilder.hex("#a08355"))
			k.cyl(a, a + Vector3(1.7, 0, 0), 0.02, 0.02, 6)
			k.use(MeshKit.CLOTH if j else MeshKit.WOOD, ShipBuilder.hex("#b5aa8e") if j else pal.dark)
			k.cyl(a + Vector3(1.6, 0, 0), a + Vector3(1.85, 0, 0), 0.06, 0.06, 9)

func _cabin_fittings(d2: float, q: float) -> void:
	var k := b.kit("captains_cabin")
	# painted canvas floor cloth
	var s := 0.55
	for i in 8:
		for j in 9:
			k.use(MeshKit.PLAIN, ShipBuilder.hex("#8f8468") if (i + j) % 2 else ShipBuilder.hex("#43312a"))
			var x := (i - 4) * s + 0.0
			var z := 7.2 + j * s
			if x + s > 1.35 and z + s > 7.9 and z < 11.8:            # the stairs from the quarterdeck land here
				continue
			k.quad(Vector3(x, d2 + 0.012, z), Vector3(x + s, d2 + 0.012, z), Vector3(x + s, d2 + 0.012, z + s), Vector3(x, d2 + 0.012, z + s), Vector3.UP)
	# window seat, on a solid
	k.use(MeshKit.WOOD, ShipBuilder.hex("#6b4a30"))
	k.block(Vector3(0, d2 + 0.24, 17.55), Vector3(6.6, 0.48, 0.66), 0.02)
	k.use(MeshKit.CLOTH, ShipBuilder.hex("#7a2f2a"))
	for i in 4:
		k.block(Vector3(-2.4 + i * 1.6, d2 + 0.53, 17.52), Vector3(1.54, 0.12, 0.6), 0.045)
	# curtains drawn back from the open windows
	for e in [-1.0, 1.0]:
		for x in [1.36, 3.32]:
			for j in 4:
				k.use(MeshKit.CLOTH, ShipBuilder.hex("#6f2a26"))
				k.cyl(Vector3(e * (x + (j - 1.5) * 0.06), 3.72, 17.76), Vector3(e * (x + (j - 1.5) * 0.045), 1.95, 17.78), 0.05, 0.045, 7)
	k.use(MeshKit.BRASS, pal.brass)
	k.cyl(Vector3(-3.5, 3.74, 17.76), Vector3(3.5, 3.74, 17.76), 0.018, 0.018, 6)
	# panel mouldings along the sides
	for e in [-1.0, 1.0]:
		k.use(MeshKit.PAINT, ShipBuilder.hex("#b9ab88"))
		for y in [d2 + 0.12, d2 + 0.95, q - 0.62]:
			var pts: Array = []
			for z in b.zsteps(6.3, 17.6):
				pts.append(Vector3(e * (inner(z) - 0.03), y, z))
			k.sweep(pts, 0.07, 0.1)
	_shelf("captains_cabin", -1, d2 + 1.5, 7.0, 9.6, ["book", "book", "tin", "book", "bottle", "book"])
	_shelf("captains_cabin", 1, d2 + 1.75, 13.0, 15.4, ["book", "bottle", "book", "tin"])
	# crossed swords and a portrait on the forward bulkhead
	k.use(MeshKit.GILT, pal.gilt)
	k.block(Vector3(-2.3, d2 + 1.75, 6.13), Vector3(0.66, 0.82, 0.05), 0.02)
	k.use(MeshKit.PLAIN, ShipBuilder.hex("#2b2a24"))
	k.block(Vector3(-2.3, d2 + 1.75, 6.15), Vector3(0.52, 0.68, 0.05), 0.0)
	k.use(MeshKit.PLAIN, ShipBuilder.hex("#a57c5c"))
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled_local(Vector3(0.8, 1, 1)), Vector3(-2.3, d2 + 1.85, 6.17)), [Vector2(0.09, 0), Vector2(0.09, 0.012), Vector2(0, 0.014)], 10)
	k.use(MeshKit.PLAIN, ShipBuilder.hex("#6b231c"))
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-2.3, d2 + 1.6, 6.17)), [Vector2(0.15, 0), Vector2(0.14, 0.01), Vector2(0, 0.011)], 10)
	for e in [-1.0, 1.0]:
		k.use(MeshKit.IRON, ShipBuilder.hex("#a9adb3"))
		k.beam(Vector3(1.6 - e * 0.32, d2 + 1.55, 6.12), Vector3(1.6 + e * 0.36, d2 + 2.1, 6.12), 0.035, 0.01, Vector3.BACK, 0.003)
		k.use(MeshKit.BRASS, pal.brass)
		k.beam(Vector3(1.6 - e * 0.42, d2 + 1.47, 6.12), Vector3(1.6 - e * 0.3, d2 + 1.57, 6.12), 0.05, 0.04, Vector3.BACK)

func _cable_tier(d2: float, d3: float) -> void:                     ## spare cable faked down along the port side, inside 0.4 m
	var k := b.kit("cable_store")
	k.use(MeshKit.ROPE, ShipBuilder.hex("#8e7a52"))
	for y in 5:
		var pts: Array = []
		for i in 9:
			var z := -13.0 + i * 0.62
			pts.append(Vector3(-(inner(z) - 0.16 - 0.03 * sin(i * 1.3 + y)), d3 + 0.09 + y * 0.165, z))
		k.tube(pts, 0.085, 7)
	# the working cable comes down from the hawse, beside the hatch
	k.use(MeshKit.WOOD, pal.dark)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * 2.9, d3 + 0.18, -13.3), Vector3(0.5, 0.36, 0.5), 0.03)
	var c := b.kit("crew_quarters")
	c.use(MeshKit.WOOD, pal.rail)                                   # framed crawlway to the cable hole
	for s in [-1.0, 1.0]:
		c.block(Vector3(s * 0.84, d2 + 1.15, -15.9), Vector3(0.16, 1.5, 0.12), 0.025)
	c.block(Vector3(0, d2 + 1.95, -15.9), Vector3(1.9, 0.16, 0.12), 0.025)
	c.block(Vector3(0, d2 + 0.42, -15.9), Vector3(1.9, 0.14, 0.14), 0.025)

func _straw(c: Vector3, r: float) -> void:
	var k := b.kit("cell")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 130:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		k.use(MeshKit.PLAIN, ShipBuilder.hex("#a08a4d").darkened(rng.randf() * 0.45))
		var p := c + Vector3(cos(a) * d, 0.015 + rng.randf() * 0.03, sin(a) * d * 0.9)
		var q := p + Vector3(cos(a * 5.0), 0.08 * rng.randf(), sin(a * 5.0)) * (0.14 + rng.randf() * 0.16)
		var side := (q - p).cross(Vector3.UP).normalized() * 0.008
		k.quad(p - side, q - side, q + side, p + side, Vector3.UP)

func _tally(d3: float) -> void:                                     ## days scratched into the planks beside the cage
	var k := b.kit("cell")
	k.use(MeshKit.PLAIN, ShipBuilder.hex("#b9a888"))
	for r in 3:
		for i in 11 - r * 3:
			var z := 0.9 + i * 0.07 + int(i / 5) * 0.05
			k.block(Vector3(inner(z) - 0.004, d3 + 1.5 - r * 0.2, z), Vector3(0.006, 0.13, 0.012), 0.0)

func _powder_racks(d3: float) -> void:
	var k := b.kit("powder_store")
	for s in [-1.0, 1.0]:
		for y in [0.75, 1.45]:
			var z0 := 6.4 if s > 0 else 6.5
			var z1 := 14.4 if s > 0 else 12.0
			var a := Vector3(s * (inner(z1) - 0.2), d3 + y, z0)
			var c := Vector3(s * (inner(z1) - 0.2), d3 + y, z1)
			k.use(MeshKit.WOOD, pal.timber)
			k.beam(a, c, 0.36, 0.05)
			k.beam(a + Vector3(-s * 0.17, 0.09, 0), c + Vector3(-s * 0.17, 0.09, 0), 0.03, 0.05)
			var n := int((z1 - z0) / 0.33)
			for i in n:
				if (i * 7 + int(y * 10)) % 5 == 0: continue
				var p := a.lerp(c, (i + 0.5) / n) + Vector3(0, 0.03, 0)
				k.use(MeshKit.CLOTH, ShipBuilder.hex("#c9bfa2").darkened(0.08 * (i % 3)))      # flannel cartridges
				k.lathe(Transform3D(Basis(), p), [Vector2(0, 0), Vector2(0.075, 0.0), Vector2(0.08, 0.02), Vector2(0.08, 0.24), Vector2(0.06, 0.28), Vector2(0.022, 0.295), Vector2(0.045, 0.34), Vector2(0, 0.33)], 9)
		k.use(MeshKit.WOOD, pal.dark)
		for z in [6.5, 9.0, 11.6]:
			k.block(Vector3(s * (inner(11.6) - 0.36), d3 + 0.95, z), Vector3(0.07, 1.9, 0.08), 0.015)
	# wet hide curtain beside the door
	k.use(MeshKit.CLOTH, ShipBuilder.hex("#5a4a3a"))
	for j in 5:
		k.cyl(Vector3(2.36 + j * 0.09, d3 + 2.2, 6.2), Vector3(2.36 + j * 0.08, d3 + 0.1, 6.2), 0.06, 0.055, 7)
