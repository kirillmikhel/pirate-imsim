class_name Barrel extends Thing
## A cask of something: rum, powder or tar. The Reactive inside gives the material's answers.
var contents := "rum"
var stuff: Reactive
var spilled := false
var _view: Node3D

static func make(s: Ship, at: Vector3, what: String) -> Barrel:
	var b := Barrel.new()
	b.contents = what
	b._view = Kit.prop({"rum": "rum_barrel", "powder": "keg"}.get(what, "barrel"), Vector3(0.6, 0.85, 0.6), Color(0.35, 0.22, 0.12))
	b.add_child(b._view)
	b.stuff = Reactive.new()
	b.stuff.mat = Reactive.Mat.POWDER if what == "powder" else Reactive.Mat.RUM
	b.stuff.hp = 18.0
	b.stuff.fuel = 45.0 if what == "rum" else 70.0
	b.stuff.position.y = 0.4
	b.add_child(b.stuff)
	b.stuff.broken.connect(b._broke)
	b.on(s, at)
	return b

func prompt_for(who: Person) -> String:
	hold = 0.0
	if stuff.spent or stuff.burning:
		return ""
	match contents:
		"rum":
			if who.sneaking:
				hold = 1.0
				return "" if spilled else "Pull the bung and let the rum run"
			return "Fill a bottle with rum (crouch to pull the bung)"
		"powder":
			if who.sneaking:
				hold = 2.0
				return "" if stuff.wet > 0.0 else "Drown the powder with the water bucket"
			hold = 0.6
			return "Fill the powder flask (crouch to drown the keg)"
	return ""

func used_by(who: Person) -> void:
	if contents == "rum":
		if who.sneaking:
			spill()
		else:
			Kit.give(who, "rum", 1)
	elif contents == "powder":
		if who.sneaking:
			stuff.receive_stim(Stim.WATER, 1.0, global_position, who)
			Sim.make_noise(global_position, "sneak", who, 2.0)
		else:
			Kit.give(who, "powder", 2)

func _broke(_from: Vector3) -> void:
	_view.visible = false
	if contents != "powder" and not spilled and stuff.fuel > 0.0:
		spill()

## A pool on the deck. It burns where it lies, and burning pools light whatever stands beside them.
func spill() -> void:
	if spilled:
		return
	spilled = true
	var pool := Reactive.new()
	pool.mat = Reactive.Mat.RUM
	pool.hp = 1e9
	pool.fuel = 35.0
	pool.size = 1.6
	pool.position = position + Vector3(-0.5, 0.05, 0.3)
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.1
	c.bottom_radius = 1.1
	c.height = 0.015
	m.mesh = c
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.1, 0.02, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	m.material_override = mat
	pool.add_child(m)
	pool.broken.connect(func(_f): pool.queue_free())
	ship.add_child.call_deferred(pool)
	Sim.make_noise(global_position, "sneak", null, 2.0)
