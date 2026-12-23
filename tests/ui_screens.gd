extends RefCounted
## Shows every full screen. Run with --shots and look at shots/ui_*.jpg.
func run(p) -> void:
	var hud := Hud.instance()
	if hud == null:
		hud = Hud.new()
		p.get_tree().current_scene.add_child(hud)
	Game.set_goal("Free Ambrose Vey from the Penance before she sails at five.")
	await p.wait(0.5)
	hud.title()
	var h := Sim.hour
	await p.wait(1.5)
	await p.shot("ui_title")
	p.check(is_equal_approx(Sim.hour, h), "the night waits behind the title")
	hud.parts.menu._go("settings")
	await p.wait(0.6)
	await p.shot("ui_settings")
	hud.parts.menu._back()
	hud.parts.menu.close()
	p.check(not p.get_tree().paused, "the night runs after the title")
	await p.wait(0.3)
	hud.parts.menu.open_pause()
	await p.wait(0.8)
	await p.shot("ui_pause")
	hud.parts.menu._go("controls")
	await p.wait(0.8)
	await p.shot("ui_controls")
	hud.parts.menu._back()
	hud.parts.menu.close()
	hud.parts.chart.mark = Vector3(-300, 0, 60)
	hud.parts.chart.toggle()
	Sim.ambient_light = 0.6
	await p.wait(1.0)
	await p.shot("ui_chart")
	Sim.ambient_light = 0.05
	for l in p.get_tree().get_nodes_in_group("lamp"): l.lit = false
	await p.wait(1.0)
	await p.shot("ui_chart_dark")
	hud.parts.chart.toggle()
	await p.wait(0.4)
	Game.ended.emit("known", {"prisoner_name": "Ambrose Vey", "prisoner": "free", "seen_by": [{"who": "Corporal Finch", "traits": {"clothes": "navy", "weapon": false, "face": true}, "alive": true}, {"who": "the cook", "traits": {"clothes": "navy"}, "alive": true}],
		"reports": [], "killed": [], "stunned": ["Private Hale"], "spared": 1, "crew_state": {"pilot": "home with you", "gunner": "home with you", "carpenter": "left behind", "lookout": "home with you"},
		"promises": {"pilot": {"promise": "a safe way home", "kept": true}, "gunner": {"promise": "a fair share, paid from the cargo", "kept": false}, "carpenter": {"promise": "the ship kept afloat", "kept": true}, "lookout": {"promise": "nobody left behind", "kept": false}},
		"vessel": "Sable Wren", "sloop": "afloat", "hour_text": "04:10", "captures": 1, "alarm": true, "chased": true, "secret": "East of the silver ship runs a channel two fathoms deep. The fort's guns cannot bear on it, and it is on no chart, because Ambrose Vey left it off.",
		"notes": ["The prison ship's anchor cable was cut."]})
	await p.wait(3.0)
	hud.parts.ledger.skip()
	await p.wait(0.4)
	await p.shot("ui_ledger")
	p.check(hud.parts.ledger.is_open(), "the ledger opens")
