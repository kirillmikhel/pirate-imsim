extends RefCounted
## Every sound and effect name used anywhere in the project exists, and every sound file is there.
func run(p) -> void:
	var n := 0
	for s in Sfx.NAMES:
		for i in maxi(1, Sfx.NAMES[s]):
			var file: String = s if Sfx.NAMES[s] == 0 else "%s_%d" % [s, i + 1]
			n += 1
			if not ResourceLoader.exists("res://audio/sfx/%s.ogg" % file):
				p.check(false, "missing file " + file)
	for l in Sfx.LOOPS:
		if not ResourceLoader.exists("res://audio/loops/%s.ogg" % l):
			p.check(false, "missing loop " + l)
	p.check(n > 100, "%d sound files" % n)
	var re_sfx := RegEx.create_from_string("Sfx\\.(play|play_ui|loop)\\(\\s*\"([a-z_0-9]+)\"\\s*([,)])")
	var re_fx := RegEx.create_from_string("Game\\.fx\\.emit\\(\\s*\"([a-z_0-9]+)\"")
	var uses := 0
	for path in _scripts("res://"):
		var src := FileAccess.get_file_as_string(path)
		for m in re_sfx.search_all(src):
			uses += 1
			if not Sfx.has(m.get_string(2)):
				p.check(false, "%s uses unknown sound '%s'" % [path, m.get_string(2)])
		for m in re_fx.search_all(src):
			uses += 1
			if not m.get_string(1) in Fx.KINDS:
				p.check(false, "%s uses unknown effect '%s'" % [path, m.get_string(1)])
	p.check(uses > 10, "%d uses of sounds and effects checked" % uses)
	p.check(Sfx.missing.is_empty(), "no unknown sound asked for at run time %s" % [Sfx.missing.keys()])

func _scripts(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."): out.append_array(_scripts(dir.path_join(d)))
	return out
