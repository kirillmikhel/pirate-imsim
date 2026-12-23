extends Node3D
## An empty sea for the shipsim probes: tools/play.sh tests/shipsim_x.gd tests/shipsim_sea.tscn
func _enter_tree() -> void:
	Game.world = self
