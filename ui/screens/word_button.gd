extends Button
## A word you can press. The chosen one is marked by a drawn rule growing beside it.
var _on := 0.0
var _px := 28
var _mid := false
func setup(words: String, px: int, middle: bool) -> void:
	text = words
	_px = px
	_mid = middle
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_CENTER if middle else HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_override("font", UiStyle.fell())
	add_theme_font_size_override("font_size", px)
	for c in ["font_color", "font_disabled_color"]: add_theme_color_override(c, UiStyle.PAPER)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(c, UiStyle.STRAW)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_top = 3
		e.content_margin_bottom = 3
		add_theme_stylebox_override(s, e)
	mouse_entered.connect(grab_focus)
func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if has_focus() else 0.0, delta * 6.0)
	queue_redraw()
func _draw() -> void:
	if _on <= 0.0:
		return
	var w := UiStyle.width(UiStyle.fell(), text, _px)
	var y := size.y - 3.0
	var x := (size.x - w) * 0.5 if _mid else 0.0
	draw_line(Vector2(x, y), Vector2(x + w * ease(_on, 0.4), y), Color(UiStyle.STRAW, 0.85 * _on), 1.4, true)
