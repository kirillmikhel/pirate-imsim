extends SceneTree
## Adds the coarser distance versions to ships and islands that were baked without them. The bakes call Lods too,
## so this is only needed for older files:  ~/bin/godot --path . --headless --script res://tools/bake_lods.gd
func _init() -> void:
	for id in ["rowboat", "sloop", "prison", "frigate"]:
		var path := "res://assets/ships/%s.res" % id
		var r: Resource = load(path)
		var chunks: Dictionary = r.get_meta("chunks")
		for c in chunks:
			if c not in ["shadow", "sails", "glass"]:
				print(id, " ", c)
				chunks[c] = Lods.add(chunks[c])
		ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)
	var d: Resource = load("res://world/baked/world_data.res")
	for group in [d.islands, d.towns]:
		for q in group:
			print(q.name)
			q.mesh = Lods.add(q.mesh)
	ResourceSaver.save(d, "res://world/baked/world_data.res", ResourceSaver.FLAG_COMPRESS)
	quit()
