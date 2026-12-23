extends RefCounted
## The supply boat reaches the ladder, unloads, and is clear of the prison ship soon after it leaves her.

func run(p) -> void:
	var night: Night = p.get_tree().current_scene
	var s: Ship = night.ships.prison
	var b: ShoreBoat = night.shore_boat
	Sim.hour = 20.8
	Engine.time_scale = 1.0
	p.check(await p.until(func() -> bool: return b.stage == ShoreBoat.OUT, 5.0), "it sets out")
	b.boat.global_position = b.boat.global_position.lerp(s.global_position, 0.6)
	p.check(await p.until(func() -> bool: return b.stage == ShoreBoat.ALONGSIDE, 60.0), "it lies at the ladder")
	Sim.hour = 22.55
	p.check(await p.until(func() -> bool: return b.stage == ShoreBoat.HOME, 60.0), "it goes home")
	var ok: bool = await p.until(func() -> bool: return b.boat.global_position.distance_to(s.global_position) > 35.0, 60.0)
	p.check(ok, "well clear of her within a minute (%s)" % s.to_local(b.boat.global_position))
