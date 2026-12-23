class_name Npc extends Person
## STUB. Owned by the people module.
var role := "guard"                        ## guard, officer, cook, captain, sleeper, marine, sailor, prisoner, crew
var awareness := Awareness.new()
var post := Vector3.ZERO                   ## ship-local home position
var routine: Array = []                    ## see docs/CONTRACTS.md
var _path := PackedVector3Array()
func go_to(local_pos: Vector3) -> bool:
	_path = ship.nav.path(ship.to_local(global_position), local_pos)
	return not _path.is_empty()
func _physics_process(delta: float) -> void:
	wish = Vector3.ZERO
	if ship and not _path.is_empty():
		var here := ship.to_local(global_position)
		var d := _path[0] - here
		if Vector2(d.x, d.z).length() < 0.22:
			_path.remove_at(0)
		else:
			d.y = 0
			wish = ship.global_basis * d.normalized() * 1.5
			face(wish)
	move(delta)
