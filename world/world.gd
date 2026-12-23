class_name World extends Node3D
## STUB. Owned by the world module: ocean, sky, islands, reef, ports.
## Map data every module may use. Metres, +X east, +Z south, wind usually blows toward +X.
const PLACES := {
	"navy_base": Vector3(529, 0, -447), "lookout_rock": Vector3(-88, 0, -94), "free_port": Vector3(-735, 0, 347),
	"coves": Vector3(0, 0, 523), "wreck_island": Vector3(-676, 0, -388), "main_port": Vector3(788, 0, 141),
	"silver_ship": Vector3(485, 0, 144), "fog_bank": Vector3(676, 0, 553),
	"prison_anchor": Vector3(420, 0, -500), "frigate_anchor": Vector3(500, 0, -330),
	"player_start": Vector3(250, 0, -640), "free_port_harbour": Vector3(-610, 0, 300),
}
## Reef polyline (x,z). Water over it is 2.5 m. The gap between the two parts is the channel.
const REEF_NORTH := [Vector2(395, -395), Vector2(350, -330), Vector2(330, -240), Vector2(335, -147), Vector2(294, 76)]
const REEF_SOUTH := [Vector2(294, 200), Vector2(310, 320), Vector2(353, 417)]

func _ready() -> void:
	Sea.terrain = func(_x, _z): return -30.0
