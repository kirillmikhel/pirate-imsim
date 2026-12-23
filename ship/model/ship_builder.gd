class_name ShipBuilder extends RefCounted
## Turns a ShipLayout into chunks of geometry: hull, one chunk per room, rigging, windows, shadow caster.
## One chunk = one draw call, and one set of the eight lamps the renderer allows per mesh.
## Slow on purpose (it is detailed); ShipModel loads the baked result and only falls back to this.

var l: ShipLayout
var chunks := {}                            ## name -> MeshKit
var h := 0.0                                ## half length
var low := 0.0                              ## lowest floor: the hull tucks in below it
var pal := {}
const DECK_T := 0.15                        ## deck thickness, as in ShipCollision

static func hex(s: String) -> Color:
	return Color(s).srgb_to_linear()

static func palette(id: String) -> Dictionary:
	var p := {"deck": hex("#b8a585"), "tar": hex("#443f3c"), "wale": hex("#33302e"), "band": hex("#c39343"), "below": hex("#8f907c"),
		"bulwark": hex("#8a4636"), "rail": hex("#51443a"), "timber": hex("#93795a"), "dark": hex("#65523f"), "ceiling": hex("#a48f72"),
		"iron": hex("#45464a"), "brass": hex("#c2963e"), "gilt": hex("#c99a3a"), "rope": hex("#94794f"), "tarred": hex("#2c2723"), "white": hex("#cfc5ad")}
	match id:
		"sloop":
			p.merge({"deck": hex("#a08d6f"), "tar": hex("#484441"), "wale": hex("#393533"), "band": hex("#5a4a3a"), "bulwark": hex("#75614a"),
				"rail": hex("#7a624a"), "timber": hex("#8d7354"), "ceiling": hex("#978064")}, true)
		"rowboat":
			p.merge({"tar": hex("#6a5138"), "wale": hex("#3b2d21"), "band": hex("#6a5138"), "deck": hex("#86694a"), "bulwark": hex("#86694a"), "rail": hex("#4d3725")}, true)
	return p

func _init(layout: ShipLayout) -> void:
	l = layout
	h = l.length * 0.5
	low = l.floors[-1].y if l.id != "frigate" else -2.0
	pal = palette(l.id)

func build() -> Dictionary:
	_hull()
	for f in l.floors:
		_deck(f)
	for w in l.walls:
		_bulkhead(w)
	for s in l.stairs:
		_stairs(s)
	ShipDressing.new(self).build()
	_shadow()
	for k in chunks.keys():
		if chunks[k].is_empty():
			chunks.erase(k)
	return chunks

func kit(chunk: String) -> MeshKit:
	if not chunks.has(chunk):
		chunks[chunk] = MeshKit.new()
	return chunks[chunk]

## Chunk for something visible from ship-local point p.
func chunk_at(p: Vector3) -> String:
	var best := "hull"
	for n in l.rooms:
		if l.rooms[n].aabb.grow(0.02).has_point(p):
			if l.rooms[n].indoors:
				return n
			best = n
	return best

func at(p: Vector3) -> MeshKit:
	return kit(chunk_at(p))

# --- helpers ------------------------------------------------------------------
## Grid surface. f(u,v) -> position, skip(u,v) -> bool on cell centres, uvs(u,v) -> Vector2. Normals face `out`.
func patch(k: MeshKit, us: Array, vs: Array, f: Callable, out: Vector3, uvs: Callable, skip := Callable()) -> void:
	var ids := {}
	for i in us.size() - 1:
		for j in vs.size() - 1:
			if skip.is_valid() and skip.call((us[i] + us[i + 1]) * 0.5, (vs[j] + vs[j + 1]) * 0.5):
				continue
			var q: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var key := Vector2i(c[0], c[1])
				if not ids.has(key):
					var u: float = us[c[0]]
					var v: float = vs[c[1]]
					var e := 0.03
					var p: Vector3 = f.call(u, v)
					var du: Vector3 = f.call(u + e, v) - f.call(u - e, v)
					var dv: Vector3 = f.call(u, v + e) - f.call(u, v - e)
					var n := du.cross(dv).normalized()
					if n.dot(out) < 0.0:
						n = -n
					var t: Vector2 = uvs.call(u, v)
					ids[key] = k.vert(p, n, t.x, t.y)
				q.append(ids[key])
			k.quad_i(q[0], q[1], q[2], q[3])

static func steps(a: float, b: float, step: float, extra: Array = []) -> Array:
	var out: Array = [a, b]
	var n := maxi(1, int(ceil((b - a) / step)))
	for i in n:
		out.append(a + (b - a) * i / n)
	for e in extra:
		if e > a and e < b:
			out.append(e)
	out.sort()
	var r: Array = []
	for v in out:
		if r.is_empty() or v - r[-1] > 0.04:
			r.append(v)
		elif extra.has(v):                    # opening edges must land exactly
			r[-1] = v
	r[-1] = b
	return r

func rail(z: float) -> float:
	if l.id == "rowboat":                    # collision is higher here, so nobody steps out by accident
		return l.wall_top
	return ShipCollision.rail_top(l, clampf(z, -h + 0.05, h - 0.05))

## Outer surface of the planking.
func hull_x(z: float, y: float) -> float:
	var hb := l.half_beam(z)
	var full := hb / l.half_beam_max
	if y >= low:
		var t := clampf((y - low) / (l.wall_top - low), 0.0, 1.0)
		return hb + 0.1 + l.half_beam_max * 0.045 * full * sin(PI * pow(t, 0.8))
	var t := clampf((low - y) / (low - l.keel_y), 0.0, 1.0)
	return (hb + 0.1) * (sqrt(1.0 - t * t) * 0.92 + 0.08)

func hull_points(side: float, y: float, z0: float, z1: float, off := 0.0, step := 0.8) -> Array:
	var pts: Array = []
	for z in steps(z0, z1, step):
		pts.append(Vector3(side * (hull_x(z, y) + off), y, z))
	return pts

func zsteps(a: float, b: float, extra: Array = []) -> Array:
	var e := extra.duplicate()
	var z := -h
	for d in [0.12, 0.3, 0.55, 0.85, 1.2, 1.7, 2.3, 3.0, 4.0, 5.0]:
		e.append(z + d)
	return steps(a, b, 1.0, e)

func openings(side: float) -> Array:         ## [z0, z1, y0, y1, name]
	var r: Array = []
	for o in l.hull_openings:
		if o[0] == int(side):
			r.append([o[1] - o[4] * 0.5, o[1] + o[4] * 0.5, o[2], o[3], o[5]])
		elif o[0] == 2:
			r.append([-h - 1.0, -h + 1.2, o[2], o[3], o[5]])
	for g in gun_ports():
		if signf(g[0].x) == side:
			r.append([g[0].z - g[1] * 0.5, g[0].z + g[1] * 0.5, g[3], g[3] + g[2], "gun"])
	return r

## Closed gunport lids: [side, z, y, width, height].
func lids() -> Array:
	var r: Array = []
	for side in [-1.0, 1.0]:
		if l.id == "prison":
			for z in [-11.0, -7.6, -4.2, -0.8, 2.6, 6.4, 9.8, 13.0]:
				if not (side > 0 and absf(z + 1.0) < 1.0) and not (side < 0 and is_equal_approx(z, 2.6)):   # ladder, open port
					r.append([side, z, 2.25, 1.0, 0.92])
		elif l.id == "frigate":
			for i in 10:
				var z := -14.4 + i * 3.2
				if not (side > 0 and absf(z - 2.0) < 1.0):
					r.append([side, z, 2.6, 1.0, 0.95])
	return r

## Ports cut through the bulwark for deck guns: [mark, width, height, bottom]. Too small to climb through.
func gun_ports() -> Array:
	var r: Array = []
	if l.id in ["sloop", "frigate"]:
		for n: String in l.marks:
			if n.begins_with("gun_"):
				r.append([l.marks[n], 0.66, 0.56, l.floors[0].y + 0.18] if l.id == "sloop" else [l.marks[n], 0.8, 0.66, l.floors[0].y + 0.2])
	return r

# --- hull ---------------------------------------------------------------------
## Colour bands from the keel up: [y0, y1, class, colour].
func bands() -> Array:
	match l.id:
		"prison": return [[l.keel_y, -0.6, MeshKit.PLANK, pal.below], [-0.6, 0.22, MeshKit.PLANK, pal.below], [0.22, 1.25, MeshKit.PLANK, pal.tar],
			[1.25, 3.2, MeshKit.PAINT, pal.band], [3.2, 3.75, MeshKit.PLANK, pal.tar], [3.75, 9.0, MeshKit.PAINT, pal.band]]
		"frigate": return [[l.keel_y, -0.6, MeshKit.PLANK, pal.below], [-0.6, 0.25, MeshKit.PLANK, pal.below], [0.25, 1.7, MeshKit.PLANK, pal.tar],
			[1.7, 3.5, MeshKit.PAINT, pal.band], [3.5, 4.2, MeshKit.PLANK, pal.tar], [4.2, 9.0, MeshKit.PAINT, pal.band]]
		"sloop": return [[l.keel_y, -0.5, MeshKit.PLANK, pal.below], [-0.5, 0.18, MeshKit.PLANK, pal.below], [0.18, 1.3, MeshKit.PLANK, pal.tar], [1.3, 9.0, MeshKit.PLANK, pal.wale]]
	return [[l.keel_y, 9.0, MeshKit.PLANK, pal.tar]]

func _hull() -> void:
	var k := kit("hull")
	var breaks: Array = []
	for f in l.floors:
		if f.z0 > -h + 2.0 and f.y > 1.0:
			breaks.append(f.z0)
	for side in [-1.0, 1.0]:
		var ops := openings(side)
		var ze: Array = breaks.duplicate()
		for o in ops:
			ze.append_array([o[0], o[1]])
		var fine := ze.duplicate()                            # tight grid round the lids, so their shade stays crisp
		var fine_y: Array = []
		for p in lids():
			if p[0] == side:
				fine.append_array([p[1] - p[3] * 0.5 - 0.1, p[1] - p[3] * 0.5 + 0.02, p[1] + p[3] * 0.5 - 0.02, p[1] + p[3] * 0.5 + 0.1])
				fine_y = [p[2] - p[4] * 0.5 - 0.1, p[2] - p[4] * 0.5 + 0.02, p[2] + p[4] * 0.5 - 0.02, p[2] + p[4] * 0.5 + 0.1]
		var zs := zsteps(-h, h, fine)
		var seg: Array = [-h] + breaks + [h]                  # the rail steps up at each break
		for si in seg.size() - 1:
			var top := rail((seg[si] + seg[si + 1]) * 0.5)
			var part := zs.filter(func(z): return z >= seg[si] - 0.001 and z <= seg[si + 1] + 0.001)
			for b in bands():
				if b[0] >= top:
					continue
				var ye: Array = fine_y.duplicate()
				for o in ops:
					ye.append_array([o[2], o[3]])
				k.use(b[2], b[3])
				patch(k, part, steps(b[0], minf(b[1], top), 0.7, ye), func(z, y): return Vector3(side * hull_x(z, y), y, z), Vector3(side, 0, 0),
					func(z, y): return Vector2(z, y / 0.27), func(z, y): return _in_op(ops, z, y))
		for o in ops:
			if o[0] > -h:
				_reveal(side, o)
		_inside(side, ops, ze)
		_wales(side, ops, breaks)
	# keel, stem and sternpost
	if l.id != "rowboat":
		k.use(MeshKit.WOOD, pal.wale)
		k.block(Vector3(0, l.keel_y - 0.12, 0.3), Vector3(0.34, 0.4, l.length - 1.0), 0.04)

static func _in_op(ops: Array, z: float, y: float) -> bool:
	for o in ops:
		if z > o[0] and z < o[1] and y > o[2] and y < o[3]:
			return true
	return false

## Thickness of the planking around an opening, plus a trim frame that catches the light.
func _reveal(side: float, o: Array) -> void:
	var k := kit("hull")
	k.use(MeshKit.WOOD, pal.bulwark)
	var z0: float = o[0]
	var z1: float = o[1]
	var y0: float = o[2]
	var y1: float = o[3]
	var xi := func(z): return side * (l.half_beam(z) - 0.12)
	var xo := func(z, y): return side * (hull_x(z, y) + 0.05)
	for y in [y0, y1]:
		var n := Vector3.UP if y == y0 else Vector3.DOWN
		k.quad(Vector3(xi.call(z0), y, z0), Vector3(xi.call(z1), y, z1), Vector3(xo.call(z1, y), y, z1), Vector3(xo.call(z0, y), y, z0), n)
		k.beam(Vector3(xo.call(z0, y), y, z0 - 0.06), Vector3(xo.call(z1, y), y, z1 + 0.06), 0.09, 0.1)
	for z in [z0, z1]:
		var n := Vector3(0, 0, 1 if z == z0 else -1)
		k.quad(Vector3(xi.call(z), y0, z), Vector3(xi.call(z), y1, z), Vector3(xo.call(z, y1), y1, z), Vector3(xo.call(z, y0), y0, z), n)
		k.beam(Vector3(xo.call(z, y0), y0, z), Vector3(xo.call(z, y1), y1, z), 0.1, 0.09, Vector3.BACK)

func _inside(side: float, ops: Array, ze: Array) -> void:
	for n in l.rooms:
		var r: Dictionary = l.rooms[n]
		var b: AABB = r.aabb
		var y0: float = r.floor
		var z0 := maxf(b.position.z, -h)
		var z1 := minf(b.end.z, h)
		var k := kit(n)
		var y1 := b.end.y
		if r.indoors:
			var lining := interior(n)
			k.use(lining[0], lining[1])
		else:
			y1 = rail((z0 + z1) * 0.5)
			k.use(MeshKit.PAINT if l.id in ["prison", "frigate"] else MeshKit.PLANK, pal.bulwark)
		var ye: Array = []
		for o in ops:
			ye.append_array([o[2], o[3]])
		var inner := func(z, y): return Vector3(side * maxf(l.half_beam(z) - 0.1, 0.02), y, z)
		patch(k, zsteps(z0, z1, ze), steps(y0, y1, 0.62, ye), inner, Vector3(-side, 0, 0), func(z, y): return Vector2(z, y / 0.24), func(z, y): return _in_op(ops, z, y))
		# ribs, with knees under the deck beams
		var step := 1.25 if r.indoors else 1.6
		var z := z0 + 0.6
		while z < z1 - 0.3 and l.id != "rowboat":
			var x: float = inner.call(z, 0).x
			if absf(x) > 0.9 and not ops.any(func(o): return z > o[0] - 0.12 and z < o[1] + 0.12 and o[3] > y0 and o[2] < y1):
				k.use(MeshKit.WOOD, interior(n)[2] if r.indoors else pal.bulwark.darkened(0.25))
				if r.indoors:
					k.block(Vector3(x - side * 0.05, (y0 + y1 - DECK_T) * 0.5, z), Vector3(0.14, y1 - y0 - DECK_T, 0.17), 0.025)
					k.beam(Vector3(x - side * 0.08, y1 - 0.72, z), Vector3(x - side * 0.5, y1 - 0.3, z), 0.13, 0.15)
				else:
					k.block(Vector3(x - side * 0.03, (y0 + y1) * 0.5, z), Vector3(0.09, y1 - y0, 0.14), 0.02)
			z += step
		if not r.indoors and l.id != "rowboat":     # waterway along the deck edge
			k.use(MeshKit.WOOD, pal.rail)
			var pts: Array = []
			for zz in zsteps(z0 + 0.1, z1):
				pts.append(inner.call(zz, y0 + 0.04) - Vector3(side * 0.06, 0, 0))
			k.sweep(pts, 0.16, 0.12)

func _wales(side: float, ops: Array, breaks: Array) -> void:
	var k := kit("hull")
	var lines: Array = {
		"prison": [[0.55, 0.3, 0.12, "wale"], [1.12, 0.26, 0.11, "wale"], [3.35, 0.2, 0.1, "wale"], [3.78, 0.09, 0.08, "gilt"]],
		"frigate": [[0.7, 0.34, 0.13, "wale"], [1.45, 0.3, 0.12, "wale"], [3.65, 0.22, 0.11, "wale"], [4.22, 0.09, 0.08, "gilt"]],
		"sloop": [[0.62, 0.24, 0.09, "wale"], [1.28, 0.12, 0.09, "rail"]],
		"rowboat": [[0.34, 0.07, 0.05, "wale"]]}[l.id]
	for w in lines:
		k.use(MeshKit.GILT if w[3] == "gilt" else MeshKit.WOOD, pal[w[3]])
		var run: Array = []
		for p: Vector3 in hull_points(side, w[0], -h + 0.03, h, w[2] * 0.3, 0.7):
			if _in_op(ops, p.z, w[0]):
				if run.size() > 1: k.sweep(run, w[2], w[1])
				run = []
			else:
				run.append(p)
		k.sweep(run, w[2], w[1])
	# cap rail, stepping up at each break with a scroll
	var seg: Array = [-h + 0.05] + breaks + [h]
	for i in seg.size() - 1:
		var top := rail((seg[i] + seg[i + 1]) * 0.5)
		var pts: Array = []
		for z in zsteps(seg[i], seg[i + 1]):
			pts.append(Vector3(side * l.half_beam(z), top + 0.03, z))
		k.use(MeshKit.WOOD, pal.rail)
		k.sweep(pts, 0.34 if l.id != "rowboat" else 0.16, 0.09 if l.id != "rowboat" else 0.05, 0.03)
		if i > 0:
			var x: float = side * l.half_beam(seg[i])
			var was := rail(seg[i] - 0.5)
			var curve: Array = []
			for j in 7:
				var t := j / 6.0
				curve.append(Vector3(side * l.half_beam(seg[i] - 1.1 * (1 - t)), lerpf(was + 0.03, top + 0.03, t * t), seg[i] - 1.1 * (1 - t)))
			k.sweep(curve, 0.3, 0.09, 0.03)
			for j in 6:                          # solid cheek below the scroll
				k.beam(Vector3(curve[j].x, was, curve[j].z + 0.09), Vector3(curve[j].x, curve[j].y, curve[j].z + 0.09), 0.14, 0.2, Vector3.BACK)
			k.block(Vector3(x, (was + top) * 0.5, seg[i]), Vector3(0.24, top - was + 0.1, 0.2))

# --- decks --------------------------------------------------------------------
func _deck(f: Dictionary) -> void:
	var ze: Array = []
	var xe: Array = []
	for r: Rect2 in f.holes:
		ze.append_array([r.position.y, r.end.y])
		xe.append_array([r.position.x, r.end.x])
	for n in l.rooms:
		ze.append_array([l.rooms[n].aabb.position.z, l.rooms[n].aabb.end.z])
	var top: bool = f == l.floors[0] or not l.rooms[chunk_at(Vector3(0, f.y + 0.5, (f.z0 + f.z1) * 0.5))].indoors
	var zs := zsteps(f.z0, f.z1, ze)
	# x is a fraction of the half beam near the sides and absolute near the holes, so edges follow both
	var hbm := l.half_beam_max
	var xs := steps(-hbm, hbm, 0.75, xe + [-hbm + 0.3, hbm - 0.3])
	var in_hole := func(z, x):
		for r: Rect2 in f.holes:
			if z > r.position.y and z < r.end.y and x > r.position.x and x < r.end.x:
				return true
		return false
	for i in zs.size() - 1:
		var zm: float = (zs[i] + zs[i + 1]) * 0.5
		for up in [true, false]:
			var probe := Vector3(0.0, f.y + (0.5 if up else -0.6), zm)
			var where := chunk_at(probe)
			if not up and (where == "hull" or not l.rooms[where].indoors):
				continue
			var k := kit(where)
			var y: float = f.y - (0.0 if up else DECK_T)
			if up:
				k.use(MeshKit.PLANK, pal.deck if top else (pal.deck as Color).lerp(pal.timber, 0.55))
			else:
				k.use(MeshKit.PAINT, interior(where)[3])
			var pw := 0.21 if up else 0.27
			var a: float = zs[i]
			var b: float = zs[i + 1]
			for j in xs.size() - 1:
				if in_hole.call(zm, (xs[j] + xs[j + 1]) * 0.5):
					continue
				var c := [[a, xs[j]], [b, xs[j]], [b, xs[j + 1]], [a, xs[j + 1]]]
				var q: Array = []
				var wide := 0.0
				for e in c:
					var lim := l.half_beam(e[0]) - 0.08
					var x: float = clampf(e[1], -lim, lim)
					q.append(Vector3(x, y, e[0]))
				wide = maxf(absf(q[0].x - q[3].x), absf(q[1].x - q[2].x))
				if wide < 0.02:
					continue
				var ids: Array = []
				for p: Vector3 in q:
					ids.append(k.vert(p, Vector3.UP if up else Vector3.DOWN, p.z, p.x / pw))
				k.quad_i(ids[0], ids[1], ids[2], ids[3])
	_beams(f, in_hole)
	for r: Rect2 in f.holes:
		_hatch(f, r, top)

func _beams(f: Dictionary, in_hole: Callable) -> void:
	var z: float = f.z0 + 0.6
	while z < f.z1 - 0.2:
		var y: float = f.y - DECK_T - 0.1
		var where := chunk_at(Vector3(0, y - 0.4, z))
		if where != "hull" and l.rooms[where].indoors and l.half_beam(z) > 0.8:
			var hb := l.half_beam(z) - 0.1
			var run := -hb
			var k := kit(where)
			k.use(MeshKit.WOOD, interior(where)[2])
			var cuts: Array = [-hb, hb]
			for r: Rect2 in f.holes:
				if z > r.position.y - 0.1 and z < r.end.y + 0.1:
					cuts.append_array([r.position.x, r.end.x])
			cuts.sort()
			for i in cuts.size() - 1:
				if cuts[i + 1] - cuts[i] > 0.1 and not in_hole.call(z, (cuts[i] + cuts[i + 1]) * 0.5) or cuts.size() == 2:
					k.block(Vector3((cuts[i] + cuts[i + 1]) * 0.5, y, z), Vector3(cuts[i + 1] - cuts[i], 0.2, 0.2), 0.03)
		z += 1.25

## Edge of a hatch: the cut deck thickness, a low coaming, and carlings below.
func _hatch(f: Dictionary, r: Rect2, weather: bool) -> void:
	var c := Vector3(r.get_center().x, f.y, r.get_center().y)
	var above := at(c + Vector3(0, 0.5, 0))
	var below := at(c - Vector3(0, 0.6, 0))
	below.use(MeshKit.WOOD, pal.dark)
	for s in [-1.0, 1.0]:
		below.block(c + Vector3(s * (r.size.x * 0.5 + 0.06), -0.16, 0), Vector3(0.12, 0.31, r.size.y + 0.24), 0.02)
		below.block(c + Vector3(0, -0.16, s * (r.size.y * 0.5 + 0.06)), Vector3(r.size.x, 0.31, 0.12), 0.02)
	above.use(MeshKit.WOOD, pal.rail)
	var hh := 0.13 if weather else 0.07
	for s in [-1.0, 1.0]:
		above.block(c + Vector3(s * (r.size.x * 0.5 + 0.08), hh * 0.5, 0), Vector3(0.16, hh, r.size.y + 0.32), 0.03)
		above.block(c + Vector3(0, hh * 0.5 - 0.02, s * (r.size.y * 0.5 + 0.08)), Vector3(r.size.x, hh, 0.16), 0.03)
	if weather:
		above.use(MeshKit.IRON, pal.iron)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				above.block(c + Vector3(sx * (r.size.x * 0.5 + 0.08), hh * 0.5, sz * (r.size.y * 0.5 + 0.08)), Vector3(0.19, hh + 0.015, 0.19), 0.02)

# --- bulkheads and stairs -------------------------------------------------------
func interior(room: String) -> Array:          ## [class, lining colour, frame colour, ceiling colour]
	match room:
		"captains_cabin": return [MeshKit.PAINT, hex("#8b9a84"), hex("#c9bd9e"), hex("#cfc6ab")]
		"powder_store": return [MeshKit.PAINT, hex("#bdb6a2"), hex("#7d6d5a"), hex("#aaa18c")]
		"cell": return [MeshKit.PLANK, hex("#75695a"), hex("#55493c"), hex("#7b6d5c")]
		"cable_store": return [MeshKit.PLANK, hex("#867461"), hex("#5e4f40"), hex("#8b7a65")]
		"crew_quarters": return [MeshKit.PAINT, hex("#b3a68a"), hex("#6d5a47"), hex("#b7ab92")]
		"gun_room": return [MeshKit.PAINT, hex("#9a5a48"), hex("#6d5a47"), hex("#b7ab92")]
		"cabin": return [MeshKit.PLANK, hex("#a68b68"), hex("#6d5a47"), hex("#b0a085")]
	return [MeshKit.PLANK, pal.timber, pal.dark, pal.ceiling]

func _bulkhead(w: Dictionary) -> void:
	var hb: float = l.half_beam(w.z) + 0.02
	var xe: Array = []
	for d in w.doors:
		xe.append_array([d[0] - d[1] * 0.5, d[0] + d[1] * 0.5])
	var ye: Array = []
	for d in w.doors:
		ye.append(w.y0 + d[2])
	for f in l.floors:
		ye.append(f.y)
	var crawl: bool = l.id == "prison" and w.z == -16.0            # the way in from the cable hole; climbing through is scripted
	if crawl:
		xe.append_array([-0.76, 0.76])
		ye.append_array([w.y0 + 0.5, w.y0 + 1.9])
	var skip := func(x, y):
		for d in w.doors:
			if absf(x - d[0]) < d[1] * 0.5 and y < w.y0 + d[2]:
				return true
		return crawl and absf(x) < 0.76 and y > w.y0 + 0.5 and y < w.y0 + 1.9
	var xs := steps(-hb, hb, 0.7, xe)
	var ys := steps(w.y0, w.y1, 0.65, ye)
	for s in [-1.0, 1.0]:
		var groups := {}                                   # a bulkhead can face two rooms, one above the other
		for j in ys.size() - 1:
			var where := chunk_at(Vector3(0, (ys[j] + ys[j + 1]) * 0.5, w.z + s * 0.4))
			if not groups.has(where): groups[where] = []
			groups[where].append(j)
		for where in groups:
			var k := kit(where)
			if where != "hull" and l.rooms[where].indoors:
				var lining := interior(where)
				k.use(lining[0], lining[1])
			else:
				k.use(MeshKit.PAINT, pal.band)
			var part: Array = ys.slice(groups[where][0], groups[where][-1] + 2)
			patch(k, xs, part, func(x, y): return Vector3(x, y, w.z + s * 0.07), Vector3(0, 0, s), func(x, y): return Vector2(y, x / 0.24), skip)
			k.use(MeshKit.WOOD, pal.dark)
			k.block(Vector3(0, part[0] + 0.07, w.z + s * 0.09), Vector3(hb * 2 - 0.1, 0.14, 0.05), 0.012) if w.doors.is_empty() else null
			for d in w.doors:
				var top: float = w.y0 + d[2]
				if top > part[-1] or part[0] > w.y0 + 0.1:
					continue
				for e in [-1.0, 1.0]:
					k.block(Vector3(d[0] + e * (d[1] * 0.5 + 0.06), w.y0 + d[2] * 0.5, w.z + s * 0.08), Vector3(0.14, d[2] + 0.02, 0.09), 0.02)
				k.block(Vector3(d[0], top + 0.07, w.z + s * 0.085), Vector3(d[1] + 0.32, 0.15, 0.1), 0.025)
	var k := at(Vector3(0, w.y0 + 0.5, w.z + 0.4))
	k.use(MeshKit.WOOD, pal.dark)
	for d in w.doors:                                       # jambs, lintel, sill
		for e in [-1.0, 1.0]:
			var x: float = d[0] + e * d[1] * 0.5
			k.quad(Vector3(x, w.y0, w.z - 0.09), Vector3(x, w.y0 + d[2], w.z - 0.09), Vector3(x, w.y0 + d[2], w.z + 0.09), Vector3(x, w.y0, w.z + 0.09), Vector3(-e, 0, 0))
		k.quad(Vector3(d[0] - d[1] * 0.5, w.y0 + d[2], w.z - 0.09), Vector3(d[0] + d[1] * 0.5, w.y0 + d[2], w.z - 0.09), Vector3(d[0] + d[1] * 0.5, w.y0 + d[2], w.z + 0.09), Vector3(d[0] - d[1] * 0.5, w.y0 + d[2], w.z + 0.09), Vector3.DOWN)
		k.block(Vector3(d[0], w.y0 + 0.02, w.z), Vector3(d[1], 0.05, 0.2), 0.015)

func _stairs(s: Dictionary) -> void:
	var a: Vector3 = s.bottom
	var b: Vector3 = s.top
	var k := at(a + Vector3(0, 0.6, 0))
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var n := int(round((b.y - a.y) / 0.24))
	var dir := run.normalized()
	var side := Vector3.UP.cross(dir).normalized()
	var turn := Basis(side, Vector3.UP, dir)
	k.use(MeshKit.WOOD, (pal.deck as Color).lerp(pal.timber, 0.4))
	for i in range(1, n):
		var t := (i + 0.25) / n
		var p := a.lerp(b, t)
		k.box(Transform3D(turn, Vector3(p.x, a.y + (b.y - a.y) * i / n - 0.02, p.z)), Vector3(s.width - 0.08, 0.05, maxf(0.26, run.length() / n * 0.95)), 0.018)
	k.use(MeshKit.WOOD, pal.dark)
	for e in [-1.0, 1.0]:
		var o: Vector3 = side * e * (s.width * 0.5 - 0.02) + Vector3(0, -0.05, 0)
		k.beam(a + o + Vector3(0, 0.02, 0) - dir * 0.03, b + o - Vector3(0, 0.05, 0), 0.06, 0.24, Vector3.UP, 0.015)
	if b.y - a.y > 1.6:                                      # rope handrails, kept over the stringers
		for e in [-1.0, 1.0]:
			var o: Vector3 = side * e * (s.width * 0.5 + 0.03)
			k.use(MeshKit.WOOD, pal.dark)
			var p0 := a.lerp(b, 0.06) + o
			var p1 := a.lerp(b, 0.7) + o
			k.cyl(p0, p0 + Vector3.UP * 0.85, 0.028, 0.022, 6)
			k.use(MeshKit.ROPE, pal.rope)
			k.sag_rope(p0 + Vector3.UP * 0.82, p1 + Vector3.UP * 0.62, 0.018, 0.05, 6)

# --- shadow caster --------------------------------------------------------------
## The visible hull is cut open around the captain, so a plain copy of the collision boxes throws the shadows.
func _shadow() -> void:
	var k := kit("shadow")
	var body := StaticBody3D.new()
	ShipCollision.build(body, l)
	for c in body.get_children():
		k.box(c.transform, c.shape.size, 0.0)
	body.free()
