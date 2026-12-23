extends RefCounted
## Loads every script of the people module, so a mistake shows up by name.
func run(p) -> void:
	for d in ["res://people/npc/", "res://people/crew/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var s: GDScript = load(d + f)
				p.check(s != null and s.can_instantiate(), f)
