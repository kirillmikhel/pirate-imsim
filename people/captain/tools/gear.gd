class_name Gear extends RefCounted
## Looks for held things: the ship-art Props when they exist, plain shapes until then.
static var _props: Script
static var _asked := false

static func prop(what: String) -> Node3D:
	if not _asked:
		_asked = true
		for k in ProjectSettings.get_global_class_list():
			if k["class"] == "Props":
				_props = load(k.path)
	if _props and what != "powder":
		var n = _props.make(what)
		if n:
			return n
	var size: Vector3 = {"lantern": Vector3(0.14, 0.22, 0.14), "cutlass": Vector3(0.04, 0.06, 0.75), "pistol": Vector3(0.05, 0.1, 0.34),
		"hook": Vector3(0.18, 0.18, 0.18), "powder": Vector3(0.1, 0.2, 0.07), "bottle": Vector3(0.09, 0.26, 0.09)}.get(what, Vector3.ONE * 0.16)
	var b := BoxMesh.new()
	b.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = {"lantern": Color(0.25, 0.2, 0.12), "cutlass": Color(0.7, 0.72, 0.75), "bottle": Color(0.12, 0.25, 0.14)}.get(what, Color(0.3, 0.26, 0.2))
	b.material = m
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = b
	if what in ["cutlass", "pistol"]:
		mi.position.z = -size.z * 0.4
	elif what == "bottle":
		mi.position.y = size.y * 0.5
	root.add_child(mi)
	return root

static func glow(colour: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	return l
