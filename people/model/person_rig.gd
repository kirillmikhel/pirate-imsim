class_name PersonRig extends RefCounted
## Poses the shared skeleton while clips are being baked. Not used per frame.
## Every bone rests with no rotation, so a pose reads directly in the person's own axes: +X right, +Y up, -Z forward. Degrees.
## `s` is the side: +1 right, -1 left.

const NAMES: Array[String] = ["hips", "spine", "chest", "neck", "head", "hair", "arm_R", "fore_R", "hand_R", "fing_R", "arm_L", "fore_L", "hand_L", "fing_L",
	"leg_R", "shin_R", "foot_R", "leg_L", "shin_L", "foot_L", "skirt_FR", "skirt_FL", "skirt_BR", "skirt_BL"]
const PARENT: Array[int] = [-1, 0, 1, 2, 3, 4, 2, 6, 7, 8, 2, 10, 11, 12, 0, 14, 15, 0, 17, 18, 0, 0, 0, 0]
enum {HIPS, SPINE, CHEST, NECK, HEAD, HAIR, ARM_R, FORE_R, HAND_R, FING_R, ARM_L, FORE_L, HAND_L, FING_L, LEG_R, SHIN_R, FOOT_R, LEG_L, SHIN_L, FOOT_L, SKIRT_FR, SKIRT_FL, SKIRT_BR, SKIRT_BL}
const COUNT := 24
## Rest positions in model space. The mesh builder (tools/characters/meshkit.py) uses the same numbers.
const REST: Array[Vector3] = [Vector3(0, .95, .01), Vector3(0, 1.06, .01), Vector3(0, 1.24, .015), Vector3(0, 1.465, .02), Vector3(0, 1.555, .01), Vector3(0, 1.60, .10),
	Vector3(.185, 1.405, .015), Vector3(.365, 1.1905, .015), Vector3(.529, .995, .005), Vector3(.583, .930, .0),
	Vector3(-.185, 1.405, .015), Vector3(-.365, 1.1905, .015), Vector3(-.529, .995, .005), Vector3(-.583, .930, .0),
	Vector3(.095, .92, .01), Vector3(.102, .50, .0), Vector3(.108, .085, .02), Vector3(-.095, .92, .01), Vector3(-.102, .50, .0), Vector3(-.108, .085, .02),
	Vector3(.12, 1.0, -.07), Vector3(-.12, 1.0, -.07), Vector3(.09, 1.0, .10), Vector3(-.09, 1.0, .10)]

var q: Array[Quaternion] = []
var hip := Vector3.ZERO                     ## offset of the hips from rest

func _init() -> void:
	q.resize(COUNT)
	clear()

func clear() -> void:
	for i in COUNT:
		q[i] = Quaternion.IDENTITY
	hip = Vector3.ZERO

static func rot(x: float, y := 0.0, z := 0.0) -> Quaternion:   # yaw, then pitch, then roll
	return Quaternion.from_euler(Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z)))

# --- trunk: lean forward, turn left, tilt left are positive ---------------------------
func hips(offset: Vector3, lean := 0.0, turn := 0.0, tilt := 0.0) -> void:
	hip = offset
	q[HIPS] = rot(-lean, turn, tilt)

func torso(lean: float, turn := 0.0, tilt := 0.0) -> void:
	q[SPINE] = rot(-lean * 0.55, turn * 0.45, tilt * 0.5)
	q[CHEST] = rot(-lean * 0.45, turn * 0.55, tilt * 0.5)

func head(lean: float, turn := 0.0, tilt := 0.0) -> void:
	q[NECK] = rot(-lean * 0.45, turn * 0.4, tilt * 0.5)
	q[HEAD] = rot(-lean * 0.55, turn * 0.6, tilt * 0.5)

# --- limbs, forward kinematics -----------------------------------------------------------
static func hang(s: int) -> Quaternion:           # takes the arm from its rest direction to straight down
	return Quaternion((REST[FORE_R if s > 0 else FORE_L] - REST[ARM_R if s > 0 else ARM_L]).normalized(), Vector3.DOWN)

func arm(s: int, fwd: float, out: float, bend: float, twist := 0.0) -> void:
	var a := hang(s)
	var i := ARM_R if s > 0 else ARM_L
	q[i] = (Quaternion(Vector3.RIGHT, deg_to_rad(fwd)) * Quaternion(Vector3.BACK, deg_to_rad(out * s)) * Quaternion(Vector3.UP, deg_to_rad(twist * s))) * a
	q[i + 1] = a.inverse() * Quaternion(Vector3.RIGHT, deg_to_rad(bend)) * a

func hand(s: int, flex := 0.0, turn := 0.0, dev := 0.0) -> void:
	var a := hang(s)
	q[HAND_R if s > 0 else HAND_L] = a.inverse() * rot(dev, turn * s, -flex * s) * a

func grip(s: int, amount: float) -> void:         # 0 open, 1 fist
	var a := hang(s)
	q[FING_R if s > 0 else FING_L] = a.inverse() * rot(0, 0, -(8.0 + 88.0 * amount) * s) * a

func leg(s: int, fwd: float, out: float, bend: float, foot := 0.0, twist := 0.0) -> void:
	var i := LEG_R if s > 0 else LEG_L
	q[i] = Quaternion(Vector3.RIGHT, deg_to_rad(fwd)) * Quaternion(Vector3.BACK, deg_to_rad(out * s)) * Quaternion(Vector3.UP, deg_to_rad(twist * s))
	q[i + 1] = rot(-bend)
	q[i + 2] = rot(foot)

# --- limbs, inverse kinematics ------------------------------------------------------------
func global_of(bone: int) -> Transform3D:
	var t := Transform3D(Basis(q[bone]), REST[bone] - (REST[PARENT[bone]] if bone else Vector3.ZERO))
	if bone == HIPS:
		t.origin += hip
		return t
	return global_of(PARENT[bone]) * t

static func _frame(a: Vector3, h: Vector3) -> Basis:
	return Basis(a, h, a.cross(h))

func _two_bone(i: int, target: Vector3, pole: Vector3, rest_pole: Vector3) -> void:
	var root := global_of(i)
	var parent := Basis(global_of(PARENT[i]).basis)
	var l1 := REST[i].distance_to(REST[i + 1])
	var l2 := REST[i + 1].distance_to(REST[i + 2])
	var d := target - root.origin
	var far := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	d = d.normalized()
	var k := (pole - d * pole.dot(d)).normalized()
	var ca := clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1, 1)
	var u := d * ca + k * sqrt(1.0 - ca * ca)
	var v := (d * far - u * l1).normalized()
	var ku := (k - u * k.dot(u)).normalized()
	var h := u.cross(ku)
	var r1 := (REST[i + 1] - REST[i]).normalized()
	var rh := r1.cross((rest_pole - r1 * rest_pole.dot(r1)).normalized())
	var g1 := _frame(u, h) * _frame(r1, rh).inverse()
	var r2 := (REST[i + 2] - REST[i + 1]).normalized()
	var rh2 := (rh - r2 * rh.dot(r2)).normalized()
	var h2 := (h - v * h.dot(v)).normalized()
	var g2 := _frame(v, h2) * _frame(r2, rh2).inverse()
	q[i] = (parent.inverse() * g1).get_rotation_quaternion()
	q[i + 1] = (g1.inverse() * g2).get_rotation_quaternion()

## Ankle offset from its rest place, foot pitch (toes up positive) and turn-out.
func foot(s: int, offset: Vector3, pitch := 0.0, out := 8.0, knee := Vector3.ZERO) -> void:
	var i := LEG_R if s > 0 else LEG_L
	var pole := knee if knee != Vector3.ZERO else Vector3(sin(deg_to_rad(out)) * s, 0, -1)
	_two_bone(i, REST[i + 2] + offset, pole, Vector3.FORWARD)
	q[i + 2] = Quaternion(global_of(i + 1).basis.orthonormalized()).inverse() * rot(pitch, -out * s)

## Foot that rolls on the floor: heel down when pitch > 0, ball down when pitch < 0. `at` is where the flat foot would stand.
func plant(s: int, at: Vector3, pitch := 0.0, out := 6.0, knee := Vector3.ZERO) -> void:
	var ankle := REST[FOOT_R] * Vector3(s, 1, 1)
	var pivot := Vector3(ankle.x, 0, 0.09 if pitch > 0.0 else -0.105)
	var turned := pivot + Quaternion(Vector3.RIGHT, deg_to_rad(pitch)) * (ankle - pivot)
	foot(s, turned - ankle + at, pitch, out, knee)

## Wrist to a point. `blade`: where the thumb side points (a held blade points there). `palm`: where the palm faces.
func reach(s: int, wrist: Vector3, elbow: Vector3, blade: Vector3, palm: Vector3) -> void:
	var i := ARM_R if s > 0 else ARM_L
	_two_bone(i, wrist, elbow, hang(s).inverse() * Vector3.BACK)
	var b := blade.normalized()
	var p := (palm - b * palm.dot(b)).normalized()
	var f := (p.cross(b) if s > 0 else b.cross(p))
	var g := Basis(f.cross(b), -f, -b)
	q[i + 2] = (Quaternion(global_of(i + 1).basis.orthonormalized()).inverse() * g.get_rotation_quaternion() * hang(s)).normalized()

func copy() -> Array:
	return [q.duplicate(), hip]
