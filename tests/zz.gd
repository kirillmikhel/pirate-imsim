extends RefCounted
func run(p) -> void:
	await p.wait(0.2)
	print("wind ", Sea.wind_dir, Sea.wind_speed)
	for z in range(-700, -180, 20):
		var l := "%5d " % z
		for x in range(200, 600, 16):
			var h := Sea.terrain_height(x, z)
			l += "#" if h > 0 else ("+" if h > -3 else ("o" if h > -6.0 else "."))
		print(l)
