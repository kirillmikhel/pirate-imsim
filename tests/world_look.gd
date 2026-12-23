extends RefCounted
## Beauty and readability shots. tools/play.sh tests/world_look.gd --shots   (SHOTS=a,b picks some)
func run(p) -> void:
	var n = p.get_tree().current_scene
	var want := OS.get_environment("SHOTS").split(",", false)
	Ship.all.map(func(s): s.anchor_down = true)
	var P := World.PLACES
	# name, hour, from, to, fov
	var shots := [
		["start", 20.55, Vector3(232, 5.5, -653), Vector3(420, 9, -500), 65],
		["prison_low", 21.0, Vector3(345, 1.7, -545), Vector3(420, 9, -500), 65],
		["reef_night", 23.5, Vector3(285, 6, -190), Vector3(345, 1, -260), 65],
		["channel", 0.5, Vector3(180, 8, 140), Vector3(485, 14, 144), 60],
		["silver", 22.0, Vector3(330, 5, 160), Vector3(485, 14, 144), 40],
		["lookout", 1.0, Vector3(80, 5, -130), Vector3(-88, 22, -94), 65],
		["coves", 1.5, Vector3(-40, 5, 380), Vector3(0, 14, 500), 70],
		["cove_in", 1.5, Vector3(-28, 6, 445), Vector3(-28, 9, 530), 75],
		["wreck", 2.5, Vector3(-500, 4, -330), Vector3(-590, 6, -370), 60],
		["freeport", 4.6, Vector3(-560, 7, 290), Vector3(-690, 8, 326), 65],
		["quay", 0.0, Vector3(-664, 4.2, 300), Vector3(-686, 3.5, 332), 70],
		["navy", 22.5, Vector3(400, 5, -430), Vector3(520, 9, -455), 65],
		["fog", 4.8, Vector3(420, 7, 480), Vector3(676, 8, 553), 70],
		["fog_in", 4.8, Vector3(640, 6, 540), Vector3(780, 20, 340), 70],
		["dawn", 5.4, Vector3(-540, 6, 250), Vector3(100, 30, 100), 70],
		["town", 23.0, Vector3(610, 9, 262), Vector3(745, 14, 235), 60],
		["fort", 23.0, Vector3(590, 7, 150), Vector3(680, 26, 112), 65],
		["high", 0.5, Vector3(150, 160, 420), Vector3(500, 0, -100), 70],
	]
	for s in shots:
		if want.size() and not want.has(s[0]):
			continue
		Sim.hour = s[1]
		p.camera(s[2], s[3], s[4])
		n.find_children("*", "DirectionalLight3D", false, false).map(func(l): l.visible = false)
		await p.wait(0.4)
		await p.shot("w_" + s[0])
