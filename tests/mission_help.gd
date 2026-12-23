class_name MissionHelp extends RefCounted
## Shortcuts for the mission probes: put the captain somewhere, use a thing as a player would (in range, for as long as it takes).
var p
var n: Night
var c: Captain
var prison: Ship
func _init(probe) -> void:
	p = probe
	n = p.get_tree().current_scene
	c = Game.captain
	prison = n.ships.prison

## Everybody else out of the way, for probes that test objects and not guards.
func quiet() -> void:
	for f: Person in n.prison_kit.folk.values():
		f.unconscious = 99999.0
	for f in Kit.people(n.ships.frigate) + Kit.people(n.ships.shore_boat):
		f.unconscious = 99999.0

func at(ship: Ship, local: Vector3) -> void:
	c.go_aboard(ship)
	await p.wait(0.05)
	c.place(ship.to_global(local + Vector3.UP * 0.06))
	await p.wait(0.3)

func use(t: Node3D, must := "") -> bool:
	var d: float = c.global_position.distance_to(t.interact_at(c) if t.has_method("interact_at") else t.global_position)
	var text: String = t.interact_prompt(c)
	if text == "" or (must != "" and not must.to_lower() in text.to_lower()):
		print("    prompt was '", text, "', wanted '", must, "'")
		return false
	if d > t.interact_range() + 1.6:
		print("    out of reach: ", d)
		return false
	await p.wait(t.interact_time() if t.has_method("interact_time") else 0.0)
	t.interact(c)
	await p.wait(0.1)
	return true

func climb(route: Node3D, down := false) -> bool:
	if not await use(route):
		return false
	var key := "back" if down else "forward"
	p.hold(key)
	var ok: bool = await p.until(func(): return not c.climbing, 25.0)
	p.release(key)
	await p.wait(0.4)
	return ok

func room() -> String:
	return c.ship.room_at(c.global_position + Vector3.UP * 0.1) if c.ship else "outside"

func pose() -> String:
	return "%s %s" % [room(), prison.to_local(c.global_position).snapped(Vector3.ONE * 0.1)]

## Walk in a straight line with a stand-in body of the same size, so doors, stairs and walls count.
func walk(to: Vector3) -> void:
	var b := Person.new()
	b.collision_layer = 0
	n.add_child(b)
	b.go_aboard(c.ship)
	await p.wait(0.05)
	b.place(c.global_position)
	for i in 900:
		var d := c.ship.to_global(to) - b.global_position
		d.y = 0
		if d.length() < 0.2:
			break
		b.wish = d.normalized() * 1.5
		b.move(1.0 / 60.0)
		await p.get_tree().physics_frame
	c.place(b.global_position)
	b.queue_free()
	await p.wait(0.2)
