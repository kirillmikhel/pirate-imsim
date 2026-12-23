extends Node
## Autoload `Probe`. Test driver. Run:  tools/play.sh tests/xxx.gd   (see tools/play.sh)
## A probe script extends RefCounted and has  func run(p) -> void  (async). `p` is this node.
var active := false
var out_dir := "res://shots"
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe="):
			active = true
			var path := a.trim_prefix("--probe=")
			await get_tree().process_frame
			await get_tree().process_frame
			var s = load(path)
			if s == null or not s.can_instantiate():
				printerr("PROBE: cannot load ", path)
				get_tree().quit(2)
				return
			await s.new().run(self)
			print("PROBE DONE failures=", failures)
			get_tree().quit(1 if failures else 0)

func wait(seconds: float) -> void:              ## simulated seconds
	for i in int(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame

func until(cond: Callable, timeout: float) -> bool:
	for i in int(timeout * Engine.physics_ticks_per_second):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()

func check(ok: bool, what: String) -> bool:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1
	return ok

func press(action: String, seconds := 0.1) -> void:
	hold(action)
	await wait(seconds)
	release(action)
	await get_tree().physics_frame

func hold(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)

func release(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = false
	Input.parse_input_event(e)

func look(dx: float, dy: float) -> void:        ## mouse motion in pixels
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(dx, dy)
	e.screen_relative = e.relative               # `relative` gets scaled by the window stretch, this does not
	Input.parse_input_event(e)

## Screenshot. Not available with --headless.
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	FileAccess.open(ProjectSettings.globalize_path(out_dir + "/.gdignore"), FileAccess.WRITE)   # not assets
	get_viewport().get_texture().get_image().save_jpg(ProjectSettings.globalize_path(out_dir + "/" + name + ".jpg"), 0.88)
	print("  shot  ", name)

## Free camera for beauty/inspection shots. Pass INF to give control back.
var _cam: Camera3D
func camera(from: Vector3, to: Vector3, fov := 60.0) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 4000
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
	_cam.look_at_from_position(from, to)
	_cam.fov = fov
	_cam.make_current()

func camera_off() -> void:
	if _cam:
		_cam.clear_current()
