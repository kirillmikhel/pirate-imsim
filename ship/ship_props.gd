class_name ShipProps extends RefCounted
## Asks the art module for a prop if it is there; otherwise a plain box, so the simulation runs without art.
static var _art: Variant = null

static func make(prop: String, size: Vector3, colour := Color(0.35, 0.24, 0.14)) -> Node3D:
	if _art == null:
		_art = false
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == &"Props":
				_art = load(c.path)
	if _art:
		var n = _art.make(prop)
		if n:
			return n
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	b.material = mat
	m.mesh = b
	m.position.y = size.y * 0.5
	var root := Node3D.new()
	root.add_child(m)
	return root
