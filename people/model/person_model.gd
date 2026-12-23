class_name PersonModel extends Node3D
## ROUGH FIRST VERSION: the API is final, the look is a placeholder. Feet at the origin, facing -Z.
const OUTFITS := ["captain", "pirate", "pilot", "gunner", "carpenter", "lookout", "navy", "marine", "officer", "navy_captain", "cook", "prisoner"]
var outfit := ""
var seed_value := 0
var pose := ""
var _mi: MeshInstance3D
var _hands := {}

static func create(outfit_name: String, seed_number := 0) -> PersonModel:
	var m := PersonModel.new()
	m.seed_value = seed_number
	m.outfit = outfit_name
	m._mi = MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.24; c.height = 1.75
	m._mi.mesh = c
	m._mi.position.y = 0.875
	m.add_child(m._mi)
	for h in ["R", "L"]:
		var n := Node3D.new()
		n.position = Vector3(0.35 if h == "R" else -0.35, 0.9, -0.1)
		m.add_child(n)
		m._hands[h] = n
	return m

func set_outfit(o: String) -> void: outfit = o
func update_motion(p: Person, _delta: float) -> void:
	_mi.rotation.x = PI / 2 if (p.dead or p.unconscious > 0.0 or p.asleep) else 0.0
func play(_name: String) -> void: pass
func set_pose(p: String) -> void: pose = p
func hold(prop: Node3D, hand := "R") -> void:
	for c in _hands[hand].get_children(): c.queue_free()
	if prop: _hands[hand].add_child(prop)
func hand_node(hand := "R") -> Node3D: return _hands[hand]
func head_position() -> Vector3: return to_global(Vector3(0, 1.62, 0))
func look_at_point(_p: Vector3) -> void: pass
func set_wet(_amount: float) -> void: pass
func set_bloody(_amount: float) -> void: pass
func set_ghost(_on: bool) -> void: pass
