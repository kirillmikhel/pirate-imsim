class_name Detail extends RefCounted
## Small things are not drawn from afar. Ranges are for the naked eye: a spyglass brings them back.
static var _zoom := 1.0

static func until(m: GeometryInstance3D, metres: float) -> void:
	m.set_meta("seen_to", metres)
	m.visibility_range_end = metres * _zoom
	m.add_to_group("detail")

## Call each frame with the lens in use.
static func look(cam: Camera3D) -> void:
	var z := 1.0 if cam.fov > 40.0 else 4.0
	if z != _zoom:
		_zoom = z
		for m in cam.get_tree().get_nodes_in_group("detail"):
			m.visibility_range_end = m.get_meta("seen_to") * z
