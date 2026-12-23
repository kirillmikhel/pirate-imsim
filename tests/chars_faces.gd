extends "res://tests/chars_lineup.gd"
## Portraits: every fixed face and a sample of the generic ones.
func run(p) -> void:
	await stage(p)
	var list := [["captain", 0], ["pilot", 0], ["gunner", 0], ["carpenter", 0], ["lookout", 0], ["prisoner", 0], ["cook", 0], ["officer", 0], ["navy_captain", 0], ["marine", 1], ["marine", 2], ["navy", 1], ["navy", 2], ["navy", 3], ["pirate", 1], ["pirate", 2], ["pirate", 3], ["pirate", 6]]
	for i in list.size():
		person(list[i][0], list[i][1], Vector3((i % 6) * 0.62 - 1.55, 0, -4.0 * (i / 6)))
	for row in 3:
		var z := -4.0 * row
		p.camera(Vector3(0.5, 1.62, z - 2.6), Vector3(0, 1.50, z), 38)
		await p.shot("chars_faces_%d" % row)
