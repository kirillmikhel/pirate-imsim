extends RefCounted
## Run with the empty stage: tools/play.sh tests/chars_lineup.gd tests/chars_stage.tscn --shots
## Renders every outfit in a row: front, back, close-ups, by moonlight and by lamplight. Look at shots/chars_*.jpg.
var root: Node3D
var sun: DirectionalLight3D
var env: Environment
func stage(p) -> void:
	var old = p.get_tree().current_scene
	old.queue_free()
	await p.get_tree().process_frame
	root = Node3D.new()
	p.get_tree().root.add_child(root)
	p.get_tree().current_scene = root
	Game.world = root
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.36, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.8, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 155, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20
	root.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 12)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.30, 0.25, 0.19)
	pm.material = fm
	fl.mesh = pm
	root.add_child(fl)
func person(outfit: String, sd: int, at: Vector3) -> PersonModel:
	var m := PersonModel.create(outfit, sd)
	root.add_child(m)
	m.position = at
	return m
func night() -> void:
	sun.light_color = Color(0.55, 0.68, 1.0); sun.light_energy = 0.35
	env.ambient_light_energy = 0.10; env.background_color = Color(0.03, 0.045, 0.07)
func run(p) -> void:
	await stage(p)
	var i := 0
	for o in PersonModel.OUTFITS:
		var m := person(o, 1, Vector3((i % 6) * 0.95 - 2.4, 0, -6.0 * (i / 6)))
		p.check(m.body.mesh.surface_get_array_index_len(0) / 3 < 7500, "%s: %d triangles near, %d far" % [o, m.body.mesh.surface_get_array_index_len(0) / 3, m.far_body.mesh.surface_get_array_index_len(0) / 3])
		i += 1
	for row in 2:
		var z := -6.0 * row
		p.camera(Vector3(0, 1.25, z - 4.6), Vector3(0, 0.95, z), 48)
		await p.shot("chars_front_%d" % row)
		p.camera(Vector3(0, 1.25, z + 4.6), Vector3(0, 0.95, z), 48)
		await p.shot("chars_back_%d" % row)
