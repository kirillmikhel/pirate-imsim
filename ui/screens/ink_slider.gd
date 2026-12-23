extends HSlider
func _init() -> void:
	custom_minimum_size = Vector2(230, 32)
	size_flags_vertical = SIZE_SHRINK_CENTER
	for s in ["slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var blank := ImageTexture.create_from_image(Image.create_empty(18, 18, false, Image.FORMAT_RGBA8))
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		add_theme_icon_override(i, blank)
func _draw() -> void:
	var on := has_focus()
	var col := UiStyle.STRAW if on else UiStyle.PAPER
	var y := size.y * 0.5
	var x := 9.0 + ratio * (size.x - 18.0)
	draw_line(Vector2(9, y), Vector2(size.x - 9, y), Color(UiStyle.PAPER, 0.35), 1.4, true)
	draw_line(Vector2(9, y), Vector2(x, y), col, 2.4, true)
	UiStyle.poly(self, PackedVector2Array([Vector2(x - 7, y), Vector2(x, y - 9), Vector2(x + 7, y), Vector2(x, y + 9)]), col)
func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
