class_name HandLantern extends Node3D
## A lantern with a shutter. Open, it is a real lamp: it shows you the room and shows the room you.
var lit := false
var reach := 8.0
var holder: Person
var _light: OmniLight3D
var _dazzle_rest := 0.0

func _ready() -> void:
	add_to_group("lamp")
	var body := Gear.prop("lantern")
	if body is Node3D:
		add_child(body)
		body.position.y = -0.3
	_light = Gear.glow(Color(1.0, 0.72, 0.4), 1.7, reach)
	_light.position = Vector3(0, -0.12, -0.05)
	add_child(_light)
	set_lit(lit)

func set_lit(b: bool) -> void:
	lit = b
	if _light:
		_light.visible = b
	if b and holder and _dazzle_rest <= 0.0:
		_dazzle_rest = 6.0
		_dazzle()

## Opening the shutter in someone's face blinds them for a moment. Works on anyone who is looking this way.
func _dazzle() -> void:
	var beam: Vector3 = holder.cam.aim_dir() if holder is Captain and holder.cam else holder.facing()      # it shines where you look
	for p in get_tree().get_nodes_in_group("person"):
		if p == holder or p.asleep:
			continue
		var to: Vector3 = p.eye() - holder.chest()
		var d := to.length()
		# close to, the view from behind the shoulder and the lantern hand point quite different ways
		if d < 4.5 and beam.dot(to / d) > (0.75 if d > 2.4 else 0.4) and p.facing().dot(-to / d) > 0.4 and Sim.ambient_light < 0.5:
			p.dazzled = maxf(p.dazzled, 2.6 - d * 0.3)
			if holder == Game.captain and p.faction == "navy":
				Game.hint.emit("He is blinded. Close in and hold [E] to take him down, even from the front.")

func _process(delta: float) -> void:
	_dazzle_rest -= delta
	if lit:
		var t := Time.get_ticks_msec() * 0.001
		_light.light_energy = 1.7 + 0.12 * sin(t * 9.0) + 0.08 * sin(t * 23.0)
