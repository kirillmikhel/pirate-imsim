extends RefCounted
## Shows every HUD state with fake data. Run with --shots and look at shots/ui_*.jpg.
var p
func run(probe) -> void:
	p = probe
	var c := Game.captain
	var hud := Hud.instance()
	if hud == null:
		hud = Hud.new()
		p.get_tree().current_scene.add_child(hud)
	p.check(hud != null, "hud exists")
	await p.wait(0.6)
	c.set_physics_process(false)
	var s := Game.player_ship
	Game.set_goal("Free Ambrose Vey from the Penance before she sails at five.")
	Game.hint.emit("Hold [Tab] to give orders. Keep low with [Ctrl] and you are harder to see.")
	var who := _person("Corporal Finch", "navy", s, Vector3(1.5, 1.4, -5.0))
	var other := _person("Tam Rook", "crew", s, Vector3(-1.4, 1.4, -3.0))
	var a := Awareness.new()
	who.set_meta("a", a)
	Game.say(other, "Tam Rook", "Keep your voice down. Their lookout has ears like a bat.")
	Game.say(who, "Corporal Finch", "Who's there? Show yourself, or I'll wake the officer and we shall all have a bad night of it.")
	await p.wait(1.2)
	await p.shot("ui_talk")
	hud.parts.parley.ask(who, [{"id": "a", "text": "Transfer order for the prisoner. Read it yourself."}, {"id": "b", "text": "Relief watch, come early. It's cold in the boat."}, {"id": "c", "text": "Two white over one."}])
	await p.wait(2.0)
	await p.shot("ui_challenge")
	hud.parts.parley.choose(0)
	c.at_station = "helm"
	s.anchor_down = false
	s.sail_set = 0.8
	s.sail_trim = 0.2
	s.holes.append({"pos": Vector3(1, -0.5, 0), "size": 1.0, "patched": false})
	Sea.wind_shift_warned.emit(Vector3(0.7, 0, 0.7), 60.0)
	await p.wait(2.0)
	await p.shot("ui_helm")
	hud.parts.wheel.open()
	hud.parts.wheel._aim = Vector2(80, 30)
	await p.wait(0.6)
	await p.shot("ui_orders")
	hud.parts.wheel.close(false)
	p.check(Engine.time_scale == 1.0, "time runs again after the wheel")
	c.at_station = ""
	c.health = 35.0
	hud.parts.tools.flash(5.0)
	await p.wait(1.0)
	await p.shot("ui_hurt")

func _person(n: String, side: String, s: Ship, at: Vector3) -> Person:
	var q: Person = load("res://people/person.gd").new()
	q.person_name = n
	q.faction = side
	s.add_child(q)
	q.position = at
	return q
