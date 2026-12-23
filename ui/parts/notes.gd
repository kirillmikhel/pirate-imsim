extends Control
## The goal, shown when it changes, and hints that appear once, when they are of use.
var hud: Hud
var _goal := ""
var _goal_left := 0.0
var _goal_a := 0.0
var _hints: Array = []
var _hint: Dictionary = {}
var _told := {}

func _ready() -> void:
	Game.goal_changed.connect(_on_goal)
	Game.hint.connect(_on_hint)
	if Game.goal != "":
		_on_goal(Game.goal)

func _on_goal(t: String) -> void:
	_goal = t
	_goal_left = 9.0
	if t != "" and not get_tree().paused:
		Sfx.play_ui("goal", 0.6)

func _on_hint(t: String) -> void:
	if t == "" or _told.has(t):
		return
	_told[t] = true
	_hints.append(t)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_goal_left -= delta
	_goal_a = move_toward(_goal_a, 1.0 if _goal_left > 0.0 and _goal != "" else 0.0, delta * 1.6)
	if _hint.is_empty() and not _hints.is_empty():
		var t: String = _hints.pop_front()
		_hint = {"text": t, "left": clampf(3.5 + t.length() * 0.07, 5.0, 11.0), "a": 0.0}
		Sfx.play_ui("ui_quill", 0.7)
	if not _hint.is_empty():
		_hint.left -= delta
		_hint.a = move_toward(_hint.a, 1.0 if _hint.left > 0.0 else 0.0, delta * 2.5)
		if _hint.left <= 0.0 and _hint.a <= 0.0:
			_hint = {}
	queue_redraw()

func _draw() -> void:
	if _goal_a > 0.01:
		var x := 44.0
		draw_texture_rect(Fx.soft(), Rect2(-220, -110, 1000, 320), false, Color(UiStyle.NIGHT, 0.6 * _goal_a))
		UiStyle.say(self, UiStyle.fell_sc(), Vector2(x, 52), hour_words(), 16, Color(UiStyle.PAPER_DIM, _goal_a))
		var y := 82.0
		for r in _wrap(_goal, UiStyle.fell(), 26, 520.0):
			UiStyle.say(self, UiStyle.fell(), Vector2(x, y), r, 26, Color(UiStyle.PAPER, _goal_a))
			y += 31.0
		var w := 150.0 * ease(_goal_a, 0.4)
		UiStyle.line(self, Vector2(x, y - 14), Vector2(x + w, y - 14), Color(UiStyle.PAPER, 0.7 * _goal_a), 1.2)
	if not _hint.is_empty():
		_draw_hint(_hint.text, _hint.a)

func _wrap(t: String, f: Font, px: int, limit: float) -> PackedStringArray:
	var rows := PackedStringArray()
	var row := ""
	for w in t.split(" "):
		var n := (row + " " + w).strip_edges()
		if row != "" and UiStyle.width(f, n, px) > limit:
			rows.append(row)
			row = w
		else:
			row = n
	rows.append(row)
	return rows

## A slip on the right with key caps for anything in [square brackets].
func _draw_hint(t: String, a: float) -> void:
	var f := UiStyle.text()
	var px := 18
	var rows: Array = [[]]
	var x := 0.0
	var widest := 0.0
	var limit := 330.0
	for bit in t.replace("[", " [").replace("]", "] ").split(" ", false):
		# trailing punctuation belongs to the key before it
		var is_key := bit.begins_with("[") and bit.ends_with("]")
		var w := (maxf(px * 1.4, UiStyle.width(UiStyle.bold(), bit.trim_prefix("[").trim_suffix("]"), px - 3) + 12.0) if is_key else UiStyle.width(f, bit, px)) + 5.0
		if bit.length() == 1 and bit in ".,;:!?" and x > 0.0:
			x -= 4.0
		if x + w > limit and x > 0.0:
			rows.append([])
			x = 0.0
		rows[-1].append([bit, x, is_key])
		x += w
		widest = maxf(widest, x)
	var box := Vector2(widest + 30.0, rows.size() * 27.0 + 20.0)
	var at := Vector2(size.x - box.x - 36.0 + (1.0 - ease(a, 0.4)) * 24.0, 44.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(UiStyle.NIGHT, 0.62 * a)
	st.set_corner_radius_all(3)
	st.border_width_left = 2
	st.border_color = Color(UiStyle.STRAW, 0.9 * a)
	draw_style_box(st, Rect2(at, box))
	for r in rows.size():
		for b in rows[r]:
			var p := at + Vector2(16.0 + b[1], 28.0 + r * 27.0)
			if b[2]:
				UiStyle.key(self, p + Vector2(0, -6), b[0].trim_prefix("[").trim_suffix("]"), px - 3, Color(UiStyle.PAPER, a))
			else:
				draw_string(f, p, b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(UiStyle.PAPER, a))

static func hour_words() -> String:
	const NUM := ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
	var h := int(Sim.hour)
	var m := int(fmod(Sim.hour, 1.0) * 60.0)
	var s: String = [NUM[h % 12] + " o'clock", "A quarter past " + NUM[h % 12], "Half past " + NUM[h % 12], "A quarter to " + NUM[(h + 1) % 12]][int(m / 15.0)]
	if h == 0 and m < 15: s = "Midnight"
	return s[0].to_upper() + s.substr(1)
