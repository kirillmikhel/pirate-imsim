extends Node
## Autoload `Sfx`. Owned by the audio module. Others only call these functions.
func play(_name: String, _pos: Vector3, _volume := 1.0, _pitch := 1.0) -> void: pass
func play_ui(_name: String, _volume := 1.0) -> void: pass
