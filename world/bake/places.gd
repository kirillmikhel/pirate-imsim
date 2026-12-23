class_name BakePlaces extends RefCounted
## Buildings of every settlement. Everything here is static scenery baked into one mesh per place.
var ground: Callable                       ## func(x, z) -> float
var lamps: Array = []
var glows := PackedVector3Array()
var rng := RandomNumberGenerator.new()

const STONE := Color(0.50, 0.49, 0.46, 0.0)
const PLASTER := Color(0.78, 0.72, 0.60, 0.0)
const WOOD := Color(0.36, 0.25, 0.16, 0.0)
const DARKWOOD := Color(0.20, 0.14, 0.10, 0.0)
const TILE := Color(0.48, 0.22, 0.14, 0.0)
const THATCH := Color(0.45, 0.36, 0.20, 0.0)
const SLATE := Color(0.24, 0.27, 0.33, 0.0)
const WARM := Color(1.0, 0.62, 0.26, 1.0)

func col(c: Color, vary := 0.08) -> Color:
	var d := rng.randf_range(-vary, vary)
	return Color(clampf(c.r + d, 0, 1), clampf(c.g + d, 0, 1), clampf(c.b + d, 0, 1), 0.0)

func h(x: float, z: float) -> float:
	return ground.call(x, z)

## Lit or dark window on a wall. `out` is the wall normal.
func window(k: BakeKit, at: Vector3, out: Vector3, w: float, ht: float, lit: bool) -> void:
	var yaw := atan2(out.x, out.z)
	k.box(at - Vector3(0, 0.12, 0) + out * 0.02, Vector3(w + 0.3, ht + 0.24, 0.12), col(WOOD, 0.02), yaw)
	var g := WARM if lit else Color(0.05, 0.07, 0.10, 0.0)
	if lit: g.a = rng.randf_range(0.55, 1.0)
	k.box(at + out * 0.05, Vector3(w * 0.45, ht, 0.12), g, yaw)
	var side := out.cross(Vector3.UP) * w * 0.27
	k.box(at + out * 0.055 + side, Vector3(w * 0.42, ht, 0.12), g, yaw)
	k.box(at + out * 0.055 - side, Vector3(w * 0.42, ht, 0.12), g, yaw)

func house(k: BakeKit, x: float, z: float, yaw: float, w: float, d: float, ht: float, wall: Color, top: Color, lit: float, storeys := 1) -> void:
	var y := INF
	var b := Basis(Vector3.UP, yaw)
	for q in [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d), Vector3.ZERO]:
		var o: Vector3 = b * (q * 0.5)
		y = minf(y, h(x + o.x, z + o.z))
	var floor_y := maxf(h(x, z), y + 0.15) + 0.2
	var at := Vector3(x, floor_y, z)
	k.box(Vector3(x, y - 0.5, z), Vector3(w + 0.4, floor_y - y + 0.5, d + 0.4), col(STONE), yaw)
	k.box(at, Vector3(w, ht, d), col(wall), yaw)
	k.roof(at + Vector3(0, ht, 0), w, d, d * rng.randf_range(0.34, 0.46), col(top), yaw)
	for i in 4:                                    # corner posts
		var q := Vector3((w * 0.5) * (1 if i & 1 else -1), 0, (d * 0.5) * (1 if i & 2 else -1))
		k.box(at + b * q, Vector3(0.24, ht, 0.24), col(WOOD), yaw)
	k.box(at + b * Vector3(-w * 0.28, 0, d * 0.5), Vector3(1.0, 2.05, 0.16), col(DARKWOOD, 0.03), yaw)
	k.box(at + b * Vector3(-w * 0.28, -0.2, d * 0.5 + 0.4), Vector3(1.4, 0.2, 0.7), col(STONE), yaw)
	k.box(at + b * Vector3(w * 0.3, ht, -d * 0.2), Vector3(0.7, d * 0.55, 0.7), col(STONE), yaw)
	for s in storeys:
		var wy := 1.0 + s * (ht / storeys)
		for side in [[Vector3(0, 0, 1), d, w], [Vector3(0, 0, -1), d, w], [Vector3(1, 0, 0), w, d], [Vector3(-1, 0, 0), w, d]]:
			var cnt := int(side[2] / 2.7)
			var along: Vector3 = b * Vector3(side[0].z, 0, side[0].x)
			for i in cnt:
				var off: float = (i + 0.5) / cnt * side[2] - side[2] * 0.5
				if s == 0 and side[0].z > 0.5 and absf(off * signf(side[0].z) + w * 0.28) < 1.2:
					continue
				var out: Vector3 = b * side[0]
				window(k, at + out * (side[1] * 0.5) + along * off + Vector3(0, wy, 0), out, 0.9, 1.05, rng.randf() < lit)

func lamp_post(k: BakeKit, at: Vector3, reach := 13.0, tall := 2.9) -> void:
	k.box(at, Vector3(0.16, tall, 0.16), col(DARKWOOD))
	k.box(at + Vector3(0.25, tall - 0.12, 0), Vector3(0.6, 0.08, 0.08), col(DARKWOOD))
	k.box(at + Vector3(0.45, tall - 0.62, 0), Vector3(0.24, 0.04, 0.24), col(DARKWOOD))
	k.box(at + Vector3(0.45, tall - 0.2, 0), Vector3(0.28, 0.08, 0.28), col(DARKWOOD), 0.0, 0.4)
	lamps.append({"pos": at + Vector3(0.45, tall - 0.42, 0), "reach": reach})

func pier(k: BakeKit, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a)
	var L := d.length()
	var yaw := atan2(d.x, d.z)
	var bs := Basis(Vector3.UP, yaw)
	for i in int(L / 0.6):
		k.box(a + bs * Vector3(rng.randf_range(-0.06, 0.06), -0.16 + rng.randf_range(-0.02, 0.02), (i + 0.5) * 0.6), Vector3(w, 0.14, 0.52), col(WOOD, 0.05), yaw)
	for i in int(L / 4.0) + 1:
		for s in [-1.0, 1.0]:
			var p: Vector3 = a + bs * Vector3(s * (w * 0.5 - 0.05), 0, minf(i * 4.0 + 0.3, L - 0.2))
			var foot := minf(h(p.x, p.z) - 0.5, -0.5)
			k.tube(Vector3(p.x, foot, p.z), Vector3(p.x, p.y + (0.75 if i % 2 == 0 else -0.05), p.z), 0.2, 0.17, col(DARKWOOD, 0.04), 6)
		k.box(a + bs * Vector3(0, -0.42, minf(i * 4.0 + 0.3, L - 0.2)), Vector3(w, 0.24, 0.24), col(DARKWOOD), yaw)

func barrel(k: BakeKit, at: Vector3, s := 1.0) -> void:
	k.tube(at, at + Vector3(0, 0.45 * s, 0), 0.27 * s, 0.34 * s, col(WOOD), 8)
	k.tube(at + Vector3(0, 0.45 * s, 0), at + Vector3(0, 0.9 * s, 0), 0.34 * s, 0.27 * s, col(WOOD), 8)

func clutter(k: BakeKit, at: Vector3, r: float, cnt: int) -> void:
	for i in cnt:
		var p := at + Vector3(rng.randf_range(-r, r), 0, rng.randf_range(-r, r))
		if rng.randf() < 0.5: barrel(k, p, rng.randf_range(0.8, 1.1))
		else: k.box(p, Vector3.ONE * rng.randf_range(0.55, 1.0), col(WOOD, 0.1), rng.randf() * 3.0)

func boat(k: BakeKit, x: float, z: float, yaw: float, length: float, mast: bool) -> void:
	var keep := k.xf
	k.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.05, z))
	k.hull(length, length * 0.3, 0.45, 0.75, 0.35, col(Color(0.32, 0.30, 0.27), 0.1), col(Color(0.45, 0.3, 0.2), 0.12), 9)
	for i in 3:
		k.box(Vector3(0, 0.42, (i - 1) * length * 0.22), Vector3(length * 0.26, 0.06, 0.3), col(WOOD))
	if mast:
		k.tube(Vector3(0, 0.2, -length * 0.12), Vector3(0, length * 0.95, -length * 0.12), 0.09, 0.05, col(WOOD), 5)
		k.tube(Vector3(0, 1.3, -length * 0.12), Vector3(0, 1.5, length * 0.38), 0.17, 0.12, col(Color(0.62, 0.58, 0.48)), 5)
	k.xf = keep

func cannon(k: BakeKit, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.box(at, Vector3(0.9, 0.6, 1.6), col(DARKWOOD), yaw)
	k.tube(at + b * Vector3(0, 0.85, 0.9), at + b * Vector3(0, 0.95, -1.7), 0.26, 0.17, Color(0.08, 0.08, 0.09, 0), 8)

# ------------------------------------------------------------------------------------------------
func free_port() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 11
	# stone quay, face at x = -668, top 1.4
	for i in 14:
		var z := 294.5 + i * 5.0
		k.box(Vector3(-679.0, -10.0, z), Vector3(22.0, 11.4 + rng.randf_range(-0.03, 0.03), 5.0), col(STONE, 0.05))
		k.box(Vector3(-668.3, 1.36, z), Vector3(0.9, 0.16, 4.9), col(STONE.lightened(0.12), 0.05))
		if i % 2 == 0:
			k.tube(Vector3(-668.9, 1.4, z), Vector3(-668.9, 2.05, z), 0.2, 0.26, Color(0.1, 0.1, 0.11, 0), 8)
		k.box(Vector3(-667.85, -1.4, z + 2.5), Vector3(0.24, 3.0, 0.3), col(DARKWOOD))
	for i in 9:                                    # ladder up from the water
		k.box(Vector3(-667.8, -1.4 + i * 0.36, 309.5), Vector3(0.1, 0.07, 0.7), col(WOOD))
	for z in [297.0, 317.0, 337.0, 357.0]:
		lamp_post(k, Vector3(-670.6, 1.4, z), 14.0)
	clutter(k, Vector3(-675, 1.4, 303), 2.5, 9)
	clutter(k, Vector3(-674, 1.4, 346), 3.0, 11)
	k.box(Vector3(-677.5, 1.4, 352), Vector3(0.4, 6.0, 0.4), col(WOOD))   # crane
	k.tube(Vector3(-677.5, 7.0, 352), Vector3(-670.5, 8.6, 352), 0.16, 0.12, col(WOOD), 5)
	k.tube(Vector3(-677.5, 4.0, 352), Vector3(-673.0, 8.0, 352), 0.1, 0.1, col(WOOD), 5)
	k.tube(Vector3(-670.6, 8.5, 352), Vector3(-670.6, 3.4, 352), 0.03, 0.03, col(THATCH), 4)
	k.box(Vector3(-670.6, 2.6, 352), Vector3(1.0, 0.8, 1.0), col(WOOD), 0.4)
	# tavern: the brightest thing in the harbour
	house(k, -693, 326, PI * 0.5, 15.0, 9.5, 5.8, PLASTER, TILE, 0.95, 2)
	var ty := h(-693, 326)
	k.box(Vector3(-686.4, ty, 326), Vector3(3.2, 0.25, 13.0), col(WOOD))
	for i in 5:
		k.box(Vector3(-685.1, ty, 320 + i * 3.0), Vector3(0.18, 3.0, 0.18), col(WOOD))
	k.box(Vector3(-686.5, ty + 3.0, 326), Vector3(3.6, 0.14, 13.6), col(TILE))
	k.box(Vector3(-684.6, ty + 2.4, 331.5), Vector3(0.1, 0.9, 1.3), Color(0.7, 0.4, 0.15, 0.25))
	for i in 5:                                    # string of lanterns
		var p := Vector3(-684.9, ty + 2.65 - 0.12 * (i % 2), 320 + i * 3.0)
		k.box(p, Vector3(0.22, 0.28, 0.22), WARM)
		if i % 2 == 0: glows.append(p)
	lamps.append({"pos": Vector3(-684.9, ty + 2.5, 326), "reach": 15.0})
	# huts up the terrace
	var spots := [[-690, 306, 1.5, 7, 5.5], [-692, 346, 1.65, 8, 6], [-690, 361, 1.4, 6.5, 5], [-706, 300, 1.2, 7, 5.5], [-712, 316, 1.6, 9, 6.5],
		[-712, 338, 1.7, 8, 6], [-707, 356, 1.9, 7, 5.5], [-728, 306, 1.3, 7.5, 6], [-732, 326, 1.55, 8, 6], [-730, 346, 1.8, 7, 5.5], [-746, 318, 1.5, 7, 5.5], [-748, 338, 1.6, 9, 7], [-722, 366, 2.0, 6.5, 5], [-694, 288, 1.0, 6, 5]]
	for s in spots:
		house(k, s[0], s[1], s[2] + rng.randf_range(-0.15, 0.15), s[3], s[4], 2.9, [PLASTER, WOOD.lightened(0.2), WOOD.lightened(0.1)][rng.randi() % 3], [THATCH, THATCH, TILE][rng.randi() % 3], 0.5)
	for s in [[-699, 316], [-720, 332], [-737, 312]]:
		lamp_post(k, Vector3(s[0], h(s[0], s[1]) - 0.1, s[1]), 11.0)
	# market awnings on the quay
	for z in [311.0, 329.0]:
		for q in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(1.6, 1.6), Vector2(-1.6, 1.6)]:
			k.box(Vector3(-679 + q.x, 1.4, z + q.y), Vector3(0.1, 2.3 - q.x * 0.15, 0.1), col(WOOD))
		k.quad(Vector3(-681, 4.05, z - 1.9), Vector3(-681, 4.05, z + 1.9), Vector3(-677, 3.45, z + 1.9), Vector3(-677, 3.45, z - 1.9), Color(0.55, 0.2, 0.15, 0))
		k.quad(Vector3(-677, 3.44, z - 1.9), Vector3(-677, 3.44, z + 1.9), Vector3(-681, 4.04, z + 1.9), Vector3(-681, 4.04, z - 1.9), Color(0.3, 0.12, 0.1, 0))
		k.box(Vector3(-679, 1.4, z), Vector3(1.0, 0.9, 2.8), col(WOOD))
		clutter(k, Vector3(-679, 1.4, z), 1.6, 3)
	# small wooden pier with boats
	pier(k, Vector3(-672, 1.2, 384), Vector3(-642, 1.2, 379), 2.4)
	lamp_post(k, Vector3(-643.2, 1.2, 380), 10.0, 2.5)
	boat(k, -650, 384.5, 1.4, 6.5, true); boat(k, -659, 377.0, 1.5, 4.6, false); boat(k, -651, 374.5, 1.8, 5.5, true)
	boat(k, -632, 268, 0.5, 7.0, true); boat(k, -640, 400, 2.2, 7.5, true); boat(k, -625, 395, 2.7, 6.0, true)
	# beacon on the north arm so the entrance can be found
	var by := h(-662, 236)
	k.box(Vector3(-662, by - 0.5, 236), Vector3(3.2, 7.0, 3.2), col(STONE), 0.3, 0.75)
	k.box(Vector3(-662, by + 6.5, 236), Vector3(2.9, 0.3, 2.9), col(STONE), 0.3)
	k.box(Vector3(-662, by + 6.8, 236), Vector3(0.7, 0.8, 0.7), WARM, 0.3)
	k.box(Vector3(-662, by + 8.4, 236), Vector3(2.2, 1.2, 2.2), col(SLATE), 0.3, 0.1)
	for q in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)]:
		k.box(Vector3(-662 + q.x, by + 6.8, 236 + q.y), Vector3(0.14, 1.7, 0.14), col(DARKWOOD))
	glows.append(Vector3(-662, by + 7.3, 236)); lamps.append({"pos": Vector3(-662, by + 7.4, 236), "reach": 18.0})
	return k

func navy_base() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 21
	var white := Color(0.74, 0.74, 0.70)
	house(k, 545, -478, 0.1, 26, 8.5, 5.6, white, SLATE, 0.45, 2)
	house(k, 556, -440, PI * 0.5 + 0.05, 20, 8, 3.4, white, SLATE, 0.35)
	house(k, 532, -424, PI, 18, 7.5, 3.4, white, SLATE, 0.25)
	house(k, 516, -470, 0.7, 8, 6, 3.0, white, SLATE, 0.8)
	house(k, 566, -462, 2.0, 7, 6, 3.0, STONE, SLATE, 0.0)
	# signal tower
	var t := Vector3(508, h(508, -487) - 1.0, -487)
	k.box(t, Vector3(5.5, 15.0, 5.5), col(STONE), 0.2, 0.72)
	k.box(t + Vector3(0, 15, 0), Vector3(5.4, 0.4, 5.4), col(STONE), 0.2)
	for i in 4:
		var q := Vector3(2.4 * (1 if i & 1 else -1), 15.4, 2.4 * (1 if i & 2 else -1))
		k.box(t + Basis(Vector3.UP, 0.2) * q, Vector3(0.24, 2.6, 0.24), col(WOOD), 0.2)
	k.box(t + Vector3(0, 18.0, 0), Vector3(6.0, 2.2, 6.0), col(SLATE), 0.2, 0.05)
	k.box(t + Vector3(0, 15.9, 0), Vector3(0.9, 1.0, 0.9), WARM, 0.2)
	glows.append(t + Vector3(0, 16.5, 0))
	lamps.append({"pos": t + Vector3(0, 16.6, 0), "reach": 16.0})
	for i in 3:
		window(k, t + Vector3(0, 3.5 + i * 3.6, 0) + Basis(Vector3.UP, 0.2) * Vector3(-2.75 + 0.18 * (i + 1), 0, 0), Basis(Vector3.UP, 0.2) * Vector3.LEFT, 0.6, 1.0, i != 1)
	# flagstaff
	var f := Vector3(529, h(529, -450), -450)
	k.tube(f, f + Vector3(0, 14, 0), 0.16, 0.07, col(white), 6)
	k.quad(f + Vector3(0, 13.8, 0), f + Vector3(3.4, 13.3, 0.5), f + Vector3(3.4, 11.4, 0.5), f + Vector3(0, 11.9, 0), Color(0.12, 0.2, 0.5, 0))
	k.quad(f + Vector3(0, 11.9, 0), f + Vector3(3.4, 11.4, 0.5), f + Vector3(3.4, 13.3, 0.5), f + Vector3(0, 13.8, 0), Color(0.12, 0.2, 0.5, 0))
	# jetty toward the anchorage
	var root := Vector3(502, 1.5, -450)
	pier(k, root, Vector3(450, 1.5, -450), 3.6)
	pier(k, Vector3(453, 1.5, -455), Vector3(453, 1.5, -445), 3.6)
	k.box(Vector3(505, 0.6, -450), Vector3(8, 1.0, 4.4), col(STONE))
	for x in [452.0, 471.0, 492.0]:
		lamp_post(k, Vector3(x, 1.5, -451.6), 13.0)
	clutter(k, Vector3(454, 1.5, -449), 1.2, 4)
	boat(k, 466, -446.3, 1.6, 6.0, false); boat(k, 480, -454.0, 1.5, 6.0, false)
	# sentry battery facing west
	for z in [-466.0, -459.0, -441.0, -434.0]:
		var gx := 505.0
		var gy := h(gx, z)
		k.box(Vector3(gx - 1.8, gy - 0.8, z), Vector3(1.2, 1.7, 5.0), col(STONE))
		cannon(k, Vector3(gx, gy, z), PI * 0.5)
	for s in [[520, -446], [540, -462], [536, -434]]:
		lamp_post(k, Vector3(s[0], h(s[0], s[1]) - 0.1, s[1]), 12.0)
	return k

func main_port() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 31
	# --- the fort on its headland
	var y := 19.0
	var o := Vector3(672, y - 6.0, 116)
	var yaw := 0.35
	var b := Basis(Vector3.UP, yaw)
	var S := 22.0
	for i in 4:
		var a := PI * 0.5 * i
		var out := b * Vector3(sin(a), 0, cos(a))
		var along := out.cross(Vector3.UP)
		k.box(o + out * S, Vector3(S * 2.0, 14.0, 3.4), col(STONE, 0.03), yaw + a, 0.97)
		for j in 14:
			if j % 7 != 3 or i == 1:
				k.box(o + out * (S + 1.0) + along * (-S + 1.6 + j * 3.15) + Vector3(0, 14, 0), Vector3(2.0, 1.1, 0.8), col(STONE), yaw + a)
		for j in 5:
			cannon(k, o + out * (S - 0.2) + along * (-14.0 + j * 7.0) + Vector3(0, 14, 0), yaw + a + PI)
	for i in 4:                                    # corner bastions
		var a := PI * 0.5 * i + PI * 0.25
		var p := o + b * Vector3(sin(a), 0, cos(a)) * S * 1.42
		k.tube(p - Vector3(0, 8, 0), p + Vector3(0, 15.5, 0), 7.0, 5.6, col(STONE, 0.03), 8)
		k.tube(p + Vector3(0, 15.5, 0), p + Vector3(0, 16.4, 0), 6.1, 6.1, col(STONE), 8)
		for j in 8:
			var q := TAU * (j + 0.5) / 8.0
			k.box(p + Vector3(cos(q) * 5.2, 16.4, sin(q) * 5.2), Vector3(1.6, 1.1, 1.0), col(STONE), -q + PI * 0.5)
		if i % 2 == 1 or i == 2:
			k.tube(p + Vector3(0, 16.4, 0), p + Vector3(0, 19.0, 0), 1.3, 1.3, col(STONE), 8)
			k.tube(p + Vector3(0, 19.0, 0), p + Vector3(0, 21.4, 0), 1.8, 0.05, col(SLATE), 8)
		var g := p + Vector3(0, 17.2, 0) + b * Vector3(sin(a), 0, cos(a)) * 5.4
		k.box(g, Vector3(0.3, 0.4, 0.3), WARM)
		glows.append(g + Vector3(0, 0.3, 0))
	# keep
	var keep_at := o + Vector3(4, 0, -2)
	k.box(keep_at, Vector3(16, 22, 13), col(STONE.lightened(0.05), 0.02), yaw, 0.95)
	for i in 5:
		for s in [-1.0, 1.0]:
			k.box(keep_at + b * Vector3(-6.4 + i * 3.2, 22, s * 5.8), Vector3(1.7, 1.2, 0.7), col(STONE), yaw)
			k.box(keep_at + b * Vector3(s * 7.2, 22, -5.0 + i * 2.5), Vector3(0.7, 1.2, 1.4), col(STONE), yaw)
	for i in 3:
		for j in 2:
			window(k, keep_at + b * Vector3(-4.6 + i * 4.6, 15.0 + j * 3.6, 6.3), b * Vector3(0, 0, 1), 0.8, 1.4, rng.randf() < 0.7)
			window(k, keep_at + b * Vector3(-7.85, 15.0 + j * 3.6, -3.6 + i * 3.6), b * Vector3(-1, 0, 0), 0.8, 1.4, rng.randf() < 0.75)
	k.tube(keep_at + Vector3(0, 22, 0), keep_at + Vector3(0, 33, 0), 0.18, 0.08, col(WOOD), 6)
	var fl := keep_at + Vector3(0, 33, 0)
	for s in 2:
		var q := [fl, fl + Vector3(4.6, -0.6, 0.8), fl + Vector3(4.6, -3.1, 0.8), fl + Vector3(0, -2.6, 0)]
		if s: q.reverse()
		k.quad(q[0], q[1], q[2], q[3], Color(0.45, 0.10, 0.10, 0))
	# --- the town round its beach
	for i in 34:
		for attempt in 30:
			var x := rng.randf_range(702, 792)
			var z := rng.randf_range(206, 298)
			var gy := h(x, z)
			var slope: float = maxf(absf(h(x + 4, z) - h(x - 4, z)), absf(h(x, z + 4) - h(x, z - 4)))
			if gy < 2.2 or slope > 3.2 or _near(k, x, z):
				continue
			var ang := atan2(690.0 - x, 246.0 - z)
			_used.append(Vector2(x, z))
			var two := rng.randf() < 0.4
			house(k, x, z, snappedf(ang, 0.4), rng.randf_range(7, 10), rng.randf_range(5.5, 7), 5.4 if two else 3.0, PLASTER if rng.randf() < 0.7 else STONE, TILE if rng.randf() < 0.75 else SLATE, 0.45, 2 if two else 1)
			break
	# church
	var c := Vector3(764, h(764, 252) - 0.5, 252)
	k.box(c, Vector3(5, 17, 5), col(PLASTER), 0.4)
	k.box(c + Vector3(0, 17, 0), Vector3(5.4, 9, 5.4), col(SLATE), 0.4, 0.03)
	window(k, c + Vector3(0, 12.5, 0) + Basis(Vector3.UP, 0.4) * Vector3(-2.5, 0, 0), Basis(Vector3.UP, 0.4) * Vector3.LEFT, 1.0, 2.0, true)
	house(k, 772, 248.5, 0.4, 15, 8, 6.5, PLASTER, SLATE, 0.2)
	pier(k, Vector3(706, 1.4, 246), Vector3(656, 1.4, 246), 4.0)
	for x in [658.0, 680.0, 702.0]:
		lamp_post(k, Vector3(x, 1.4, 247.6), 13.0)
		glows.append(Vector3(x + 0.45, 3.9, 247.6))
	clutter(k, Vector3(661, 1.4, 245.5), 1.2, 5)
	boat(k, 668, 252, 1.4, 7.5, true); boat(k, 676, 238, 1.7, 8.0, true); boat(k, 662, 232, 1.0, 6.0, true); boat(k, 690, 252, 1.5, 6, false)
	return k

var _used: Array[Vector2] = [Vector2(764, 252), Vector2(772, 248)]
func _near(_k: BakeKit, x: float, z: float) -> bool:
	for u in _used:
		if u.distance_to(Vector2(x, z)) < 10.5:
			return true
	return false

## The silver ship: a galleon seen only from afar, so shape and lights matter, not detail.
func silver_ship() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 41
	k.xf = Transform3D(Basis(Vector3.UP, 0.62), Vector3(485, 0, 144))
	var hullc := Color(0.20, 0.13, 0.09, 0); var gold := Color(0.62, 0.45, 0.16, 0.06)
	k.hull(46, 12.5, 3.2, 6.2, 2.6, hullc, gold, 18)
	k.box(Vector3(0, 6.0, 15.6), Vector3(9.6, 3.6, 13.0), hullc)
	k.box(Vector3(0, 9.6, 18.6), Vector3(8.6, 3.0, 7.6), hullc)
	k.box(Vector3(0, 9.5, 15.6), Vector3(10.0, 0.5, 13.2), gold)
	k.box(Vector3(0, 12.5, 18.6), Vector3(9.0, 0.5, 7.8), gold)
	k.box(Vector3(0, 6.0, -15.0), Vector3(8.0, 2.6, 7.0), hullc)
	for r in 3:                                    # great stern gallery
		for i in 5 - r:
			k.box(Vector3((i - (4 - r) * 0.5) * 1.55, 4.6 + r * 2.7, 22.4 + (0.5 if r < 2 else 0.1)), Vector3(1.15, 1.7, 0.35), WARM)
	for i in 9:
		for s in [-1.0, 1.0]:
			k.box(Vector3(s * 5.95, 3.0, -12.0 + i * 3.0), Vector3(0.4, 0.9, 0.9), Color(1.0, 0.55, 0.2, 0.75) if (i + int(s)) % 3 == 0 else Color(0.03, 0.03, 0.03, 0))
	for i in 3:
		for s in [-1.0, 1.0]:
			k.box(Vector3(s * 4.8, 7.4, 12.0 + i * 3.2), Vector3(0.25, 1.1, 0.9), WARM)
	var ropes := Color(0.10, 0.09, 0.08, 0); var canvas := Color(0.66, 0.62, 0.52, 0)
	for m in [[-12.5, 33.0, 13.0], [0.5, 39.0, 15.0], [13.5, 29.0, 10.0]]:
		k.tube(Vector3(0, 4, m[0]), Vector3(0, m[1], m[0] + 0.8), 0.5, 0.16, WOOD, 7)
		for y in 3:
			var yy: float = m[1] * (0.42 + 0.22 * y)
			var w: float = m[2] * (1.0 - 0.24 * y)
			k.tube(Vector3(-w * 0.5, yy, m[0] - 0.5), Vector3(w * 0.5, yy, m[0] - 0.5), 0.17, 0.17, WOOD, 5)
			for j in 6:                             # furled sail
				var x0 := -w * 0.46 + w * 0.92 * j / 6.0
				k.tube(Vector3(x0, yy + 0.32, m[0] - 0.4), Vector3(x0 + w * 0.92 / 6.0, yy + 0.32, m[0] - 0.4), 0.42 if j % 2 else 0.33, 0.33 if j % 2 else 0.42, canvas, 5)
		k.tube(Vector3(0, m[1] * 0.72, m[0]), Vector3(0, m[1] * 0.72 + 0.9, m[0]), 1.0, 1.2, WOOD, 8)
		for s in [-1.0, 1.0]:
			for j in 4:
				k.tube(Vector3(s * 5.6, 6.0, m[0] - 1.0 + j * 1.3), Vector3(s * 0.3, m[1] * 0.72, m[0] + 0.3), 0.05, 0.04, ropes, 3, false)
	k.tube(Vector3(0, 7.5, -20.0), Vector3(0, 14.0, -35.0), 0.4, 0.15, WOOD, 6)
	for q in [[Vector3(0, 33, -12), Vector3(0, 13.5, -34)], [Vector3(0, 24, -12), Vector3(0, 11, -28)], [Vector3(0, 39, 1), Vector3(0, 24, -12)], [Vector3(0, 29, 14), Vector3(0, 27, 1)]]:
		k.tube(q[0], q[1], 0.05, 0.05, ropes, 3, false)
	for x in [-2.6, 0.0, 2.6]:                     # three stern lanterns
		k.tube(Vector3(x, 13.0, 22.4), Vector3(x, 14.6, 22.8), 0.08, 0.08, gold, 4)
		k.box(Vector3(x, 14.6, 22.8), Vector3(0.7, 1.0, 0.7), WARM)
		glows.append(k.xf * Vector3(x, 15.1, 22.8))
	k.box(Vector3(0, 9.4, 0.5), Vector3(0.4, 0.5, 0.4), WARM)
	glows.append(k.xf * Vector3(0, 9.6, 0.5)); glows.append(k.xf * Vector3(0, 9.6, -14.0))
	k.box(Vector3(0, 9.4, -14), Vector3(0.4, 0.5, 0.4), WARM)
	k.quad(Vector3(0, 38.8, 1), Vector3(3.6, 38.2, 4.5), Vector3(3.6, 36.4, 4.5), Vector3(0, 37.0, 1), Color(0.6, 0.45, 0.1, 0))
	k.quad(Vector3(0, 37.0, 1), Vector3(3.6, 36.4, 4.5), Vector3(3.6, 38.2, 4.5), Vector3(0, 38.8, 1), Color(0.6, 0.45, 0.1, 0))
	k.tube(Vector3(0, 6.5, -21), Vector3(0, -12, -40), 0.12, 0.12, ropes, 4, false)
	return k

func wreck() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 51
	var gx := -566.0; var gz := -360.0
	k.xf = Transform3D(Basis(Vector3.UP, 2.35) * Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, 0.42), Vector3(gx, h(gx, gz) + 2.0, gz))
	var grey := Color(0.27, 0.24, 0.21, 0)
	k.hull(30, 8.4, 2.6, 4.0, 1.6, grey, grey.darkened(0.2), 16, -1.0)
	k.box(Vector3(0, -2.8, -1), Vector3(0.6, 0.6, 28), grey.darkened(0.2))
	k.tube(Vector3(0, 1.0, 4.0), Vector3(1.0, 13.5, 6.0), 0.42, 0.28, WOOD, 7)
	k.tube(Vector3(1.0, 13.4, 6.0), Vector3(7.5, 3.0, 9.0), 0.26, 0.16, WOOD, 6)
	k.tube(Vector3(-3.6, 9.5, 5.6), Vector3(4.8, 10.6, 5.4), 0.14, 0.14, WOOD, 5)
	var rag := Color(0.42, 0.40, 0.36, 0)
	for i in 6:
		var x := -3.2 + i * 1.3
		var a := Vector3(x, 9.55 + i * 0.17, 5.6); var b := Vector3(x + 1.3, 9.7 + i * 0.17, 5.6)
		var l1 := rng.randf_range(1.2, 4.2); var l2 := rng.randf_range(1.2, 4.2)
		k.quad(a, b, b - Vector3(0.1, l2, -0.4), a - Vector3(0, l1, -0.4), rag)
		k.quad(b, a, a - Vector3(0, l1, -0.4), b - Vector3(0.1, l2, -0.4), rag)
	k.xf = Transform3D.IDENTITY
	for i in 9:
		var p := Vector3(gx + rng.randf_range(-22, 6), 0, gz + rng.randf_range(-7, 9))
		p.y = h(p.x, p.z) + 0.05
		if p.y > 0.1:
			k.box(p, Vector3(rng.randf_range(1.5, 4.0), 0.12, 0.3), grey, rng.randf() * 3.0)
	return k

## Landmark detail on Lookout rock: a dead beacon and a gallows-like spar, black against the sky.
func lookout() -> BakeKit:
	var k := BakeKit.new()
	rng.seed = 61
	var t := Vector3(-86, h(-86, -94) - 1.0, -94)
	k.box(t, Vector3(3.6, 5.5, 3.6), col(STONE.darkened(0.3)), 0.5, 0.8)
	k.tube(t + Vector3(0, 5, 0), t + Vector3(0.3, 12.5, 0), 0.2, 0.12, col(DARKWOOD), 6)
	k.tube(t + Vector3(0.2, 11.2, 0), t + Vector3(-3.0, 11.6, 0.6), 0.12, 0.09, col(DARKWOOD), 5)
	k.tube(t + Vector3(0.2, 9.0, 0), t + Vector3(-1.8, 11.4, 0.4), 0.08, 0.08, col(DARKWOOD), 5)
	k.tube(t + Vector3(-2.8, 11.6, 0.55), t + Vector3(-2.8, 9.9, 0.55), 0.03, 0.03, col(DARKWOOD), 4)
	k.box(t + Vector3(-2.8, 8.7, 0.55), Vector3(0.7, 1.2, 0.7), Color(0.08, 0.08, 0.08, 0))
	return k
