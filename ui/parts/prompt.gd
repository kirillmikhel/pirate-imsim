extends Control
## The word for what E does, beside the thing itself. A ring round the key fills while you hold it.
var hud: Hud
var _a := 0.0
var _text := ""
var _pos := Vector2.ZERO
var _hold := 0.0
var _long := false

func _process(delta: float) -> void:
	var c := Hud.captain()
	var focus: Node3D = c.get("focus") if c and is_instance_valid(c.get("focus")) else null
	var words := str(c.get("focus_text")) if focus else ""
	var on := focus != null and words != "" and words != "<null>"
	_a = move_toward(_a, 1.0 if on else 0.0, delta * (9.0 if on else 6.0))
	if on:
		_hold = Hud.num(c, "hold_progress")
		_long = focus.has_method("interact_time") and focus.call("interact_time") > 0.0
		var at: Vector3 = focus.call("interact_at", c) if focus.has_method("interact_at") else focus.global_position + Vector3.UP * (1.25 if focus is Person else 0.15)
		var s := hud.project(at)
		var w := UiStyle.width(UiStyle.text(), words, 19) + 50.0
		var want: Vector2 = s.pos + Vector2(20, 0) if s.on else Vector2(size.x * 0.5 - w * 0.5, size.y * 0.66)
		want.x = clampf(want.x, 34.0, size.x - w - 20.0)
		want.y = clampf(want.y, 60.0, size.y - 120.0)
		_pos = want if words != _text or _a < 0.2 else _pos.lerp(want, 1.0 - exp(-delta * 18.0))
		_text = words
	queue_redraw()

func _draw() -> void:
	if _a <= 0.01:
		return
	var at := _pos + Vector2(14, 0)
	draw_circle(at, 15.5, Color(UiStyle.NIGHT, 0.6 * _a), true, -1.0, true)
	draw_arc(at, 15.5, 0, TAU, 40, Color(UiStyle.PAPER, (0.35 if _long else 0.9) * _a), 1.6, true)
	if _hold > 0.0:
		draw_arc(at, 15.5, -PI / 2, -PI / 2 + TAU * _hold, 40, Color(UiStyle.AMBER, _a), 3.2, true)
	var k := UiStyle.key_name("interact")
	draw_string(UiStyle.bold(), at + Vector2(-UiStyle.width(UiStyle.bold(), k, 17) * 0.5, 6), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(UiStyle.PAPER, _a))
	UiStyle.say(self, UiStyle.text(), at + Vector2(25, 6.5), _text, 19, Color(UiStyle.PAPER, _a))
	if _long and _hold <= 0.0:
		UiStyle.say(self, UiStyle.fell_i(), at + Vector2(25, 24), "hold", 15, Color(UiStyle.PAPER_DIM, _a * 0.9))
