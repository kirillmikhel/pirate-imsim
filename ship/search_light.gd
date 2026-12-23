class_name SearchLight extends SpotLight3D
## A great lantern with a tin mirror, swung round the horizon by hand. Whatever stands in the beam is seen by all;
## whoever holds it is seen from everywhere.
const REACH := 190.0
const HALF := 0.17                         ## radians either side of the beam
static var all: Array = []
var ship: Ship
var sweep := 0.0

static func rig(s: Ship) -> SearchLight:
	var l := SearchLight.new()
	l.ship = s
	l.position = s.layout.marks.get("lookout", s.layout.marks.helm) + Vector3.UP * 3.5
	s.add_child(l)
	return l

func _ready() -> void:
	spot_range = REACH
	spot_angle = rad_to_deg(HALF)
	spot_attenuation = 0.6
	light_energy = 5.0
	light_color = Color("ffe2b0")
	add_child(World.halo(1.6))
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)

func _physics_process(delta: float) -> void:
	sweep += delta * 0.32                  # once round in twenty seconds
	rotation = Vector3(-0.09, sweep, 0)

static func light_on(pos: Vector3) -> bool:
	for l in all:
		var to: Vector3 = (pos - l.global_position) * Vector3(1, 0, 1)
		var d := to.length()
		if d < REACH and d > 4.0 and (-l.global_basis.z * Vector3(1, 0, 1)).angle_to(to) < HALF + 6.0 / d:
			return true
	return false
