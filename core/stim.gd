extends Node
## Autoload `Stim`. Five signals; every effect travels through here.
## fire, water, force act on nodes in group "reactive"; noise and light live in Sim.
## A reactive node implements: func receive_stim(kind: String, amount: float, from: Vector3, source: Node) -> void

const FIRE := "fire"
const WATER := "water"
const FORCE := "force"

func emit(kind: String, pos: Vector3, radius: float, amount: float, source: Node = null, through_walls := false) -> void:
	for n in get_tree().get_nodes_in_group("reactive"):
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var p: Vector3 = n.global_position
		var d := p.distance_to(pos)
		if d > radius:
			continue
		if not through_walls:
			var s := Ship.containing(p)
			if s and s.sound_loss(pos, p) > 9.0:
				continue
		n.receive_stim(kind, amount * (1.0 - 0.7 * d / radius), pos, source)

## A powder blast: force + fire + noise together. power 1 = one keg.
func explode(pos: Vector3, power: float, source: Node = null) -> void:
	Sim.make_noise(pos, "blast", source)
	emit(FORCE, pos, 4.0 + 2.5 * power, 100.0 * power, source, true)
	emit(FIRE, pos, 3.0 + 1.5 * power, 3.0, source, true)
	Game.fx.emit("explosion", pos, power)
	var s := Ship.containing(pos)
	if s:
		s.breach(pos, power)
