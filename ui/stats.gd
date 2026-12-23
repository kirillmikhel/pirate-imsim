extends Label
## F3: what a frame costs, for reports from real machines. Also written to the browser console.
var _t := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	visible = false
	position = Vector2(16, 12)
	add_theme_font_size_override("font_size", 15)
	add_theme_constant_override("outline_size", 6)
	add_theme_color_override("font_outline_color", Color.BLACK)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		visible = not visible
		_t = 0.0
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var size := get_viewport().get_visible_rect().size
	text = "%d fps   tick %.1f ms   frame %.1f ms   %d calls   %d k triangles   %s   window %s   scale %.2f   quality step %d" % [
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), get_viewport().scaling_3d_scale, Quality.level]
	print(text)
