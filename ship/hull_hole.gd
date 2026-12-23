class_name HullHole extends Node3D
## The place where a hole is. Anyone with hands and planks can patch it.
var hole: Dictionary

static func make(h: Dictionary) -> HullHole:
	var n := HullHole.new()
	n.hole = h
	n.position = h.pos
	return n

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("visible_thing")

func oddity() -> Dictionary:
	return {} if hole.patched else {"what": "a hole in the hull", "weight": 0.8}

func interact_prompt(_who: Person) -> String:
	var s := get_parent() as Ship
	if s == null or hole.room == "" or (hole.patched and hole.patch_left > 60.0):
		return ""
	return "Patch the hole" if s.planks > 0 else ""

func interact_time() -> float:
	return 5.0

func interact_range() -> float:
	return 2.6

func interact(_who: Person) -> void:
	(get_parent() as Ship).patch(hole)
