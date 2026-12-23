extends Control
## Orders to the crew. Hold the key, lean the mouse toward a word, let go. Time runs slowly meanwhile.
## What is offered depends on where you are and what is going on.
var hud: Hud
const LABEL := {
	"make_sail": "Make sail", "shorten_sail": "Shorten sail", "weigh_anchor": "Weigh anchor", "drop_anchor": "Drop anchor", "douse_lights": "Douse the lights", "light_lamps": "Light the lamps",
	"fire_guns": "Fire the guns", "hold_fire": "Hold fire", "patch": "Patch the holes", "dump_cargo": "Cargo overboard", "board": "Board them", "follow": "With me", "stay": "Stay here",
	"to_stations": "To your stations", "at_ease": "At ease", "steer": "Steer for my mark", "signal": "Now! The signal",
	"standing_hide": "Lie low", "standing_follow": "Shadow me offshore", "standing_signal": "Come at my signal", "standing_distract": "Make a noise at my signal"}
const NOTE := {
	"standing_hide": "while I am gone", "standing_follow": "while I am gone", "standing_signal": "while I am gone", "standing_distract": "while I am gone",
	"dump_cargo": "lighter, but it leaves a trail", "douse_lights": "hidden, but blind to reefs", "fire_guns": "every ship will hear it", "signal": "by lantern, or a whistle if they cannot see", "follow": "one of them", "steer": "as marked on the chart"}
var _open := false
var _a := 0.0
var _aim := Vector2.ZERO
var _items: Array = []
var _page := 0
var _since := 0.0
var _said := ""
var _said_left := 0.0
var _said_ok := true

func is_open() -> bool:
	return _open

func open() -> void:
	_items = pages()[_page % pages().size()]
	_aim = Vector2.ZERO
	_open = true
	_since = 0.0
	Engine.time_scale = 0.25
	Sfx.play_ui("ui_page", 0.5)

func close(give := true) -> void:
	if not _open:
		return
	_open = false
	Engine.time_scale = 1.0
	var i := _chosen()
	_page = 0
	if give and i >= 0:
		order(_items[i])

func order(id: String) -> void:
	Sfx.play_ui("ui_select", 0.8)
	var ok := true
	var script := _orders()
	if script:
		if id == "steer":
			ok = script.call("give", id, "all", Hud.captain(), hud.parts.chart.mark) != false
		else:
			ok = script.call("give", id, "all") != false
	_said = LABEL.get(id, id) if ok else "Nobody heard you"
	_said_ok = ok
	_said_left = 1.8

static func _orders() -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == "Orders":
			return load(c.path)
	return null

## First page: what matters now. Second: standing orders for while you are away.
func pages() -> Array:
	var c := Hud.captain()
	var ship := Game.player_ship if is_instance_valid(Game.player_ship) else null
	var standing := ["standing_hide", "standing_follow", "standing_signal", "standing_distract"]
	if c == null:
		return [standing]
	var home := ship != null and c.ship == ship
	if not home:
		var away: Array = ["signal", "follow", "stay"]
		if c.ship and c.ship.layout_id != "rowboat":
			away.append("board")
		return [away, standing]
	var now: Array = []
	now.append("weigh_anchor" if ship.anchor_down else ("shorten_sail" if ship.sail_set > 0.55 else "make_sail"))
	if not ship.anchor_down:
		now.append("drop_anchor" if ship.sail_set < 0.1 and ship.speed < 1.0 else ("make_sail" if ship.sail_set > 0.55 and ship.sail_set < 0.95 else "shorten_sail"))
	now.append("douse_lights" if ship.is_lit() else "light_lamps")
	if hud.parts.chart.get("mark") is Vector3 and not ship.anchor_down:
		now.append("steer")
	if ship.holes.any(func(h): return not h.patched):
		now.append("patch")
	if ship.load_tons > 0.5:
		now.append("dump_cargo")
	now.append("fire_guns")
	now.append("follow")
	now.append("to_stations")
	var seen := {}
	return [now.filter(func(x):
		var fresh := not seen.has(x)
		seen[x] = true
		return fresh).slice(0, 8), standing]

func _input(e: InputEvent) -> void:
	if get_tree().paused:
		return
	if not _open:
		if e.is_action_pressed("orders") and not Game.ui_open and Hud.captain() and Hud.captain().can_act():
			open()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		_aim = (_aim + e.relative).limit_length(120.0)
		get_viewport().set_input_as_handled()
	elif e.is_action_released("orders"):
		close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("attack"):
		close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pause"):
		close(false)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("aim") or e.is_action_pressed("tool_next") or e.is_action_pressed("tool_prev"):
		_page += 1
		_items = pages()[_page % pages().size()]
		_aim = Vector2.ZERO
		Sfx.play_ui("ui_tick")
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _open:
		close(false)

func _chosen() -> int:
	if _aim.length() < 34.0 or _items.is_empty():
		return -1
	var step := TAU / _items.size()
	return posmod(int(round((_aim.angle() + PI / 2) / step)), _items.size())

func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)
	_since += delta
	_a = move_toward(_a, 1.0 if _open else 0.0, delta * 7.0)
	_said_left -= delta
	queue_redraw()

func _draw() -> void:
	var mid := Vector2(size.x * 0.5, size.y * 0.46)
	if _said_left > 0.0 and not _open:
		var sa := clampf(_said_left * 1.6, 0.0, 1.0)
		UiStyle.say(self, UiStyle.fell_i(), Vector2(mid.x, size.y * 0.30), _said, 28, Color(UiStyle.PAPER if _said_ok else UiStyle.RUBRIC, sa), 0.5, 7)
	if _a <= 0.01:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NIGHT, 0.42 * _a))
	var pick := _chosen() if _open else -1
	var r := Vector2(215.0, 165.0) * lerpf(0.88, 1.0, ease(_a, 0.4))
	draw_circle(mid, 62.0, Color(UiStyle.NIGHT, 0.55 * _a), true, -1.0, true)
	draw_arc(mid, 62.0, 0, TAU, 72, Color(UiStyle.PAPER, 0.7 * _a), 1.4, true)
	draw_arc(mid, 57.0, 0, TAU, 72, Color(UiStyle.PAPER, 0.3 * _a), 1.0, true)
	var n := _items.size()
	for i in n:
		var a := i * TAU / n - PI / 2
		var d := Vector2(cos(a), sin(a))
		draw_line(mid + d * 62.0, mid + d * (72.0 if i != pick else 84.0), Color(UiStyle.STRAW if i == pick else UiStyle.PAPER, _a), 3.0 if i == pick else 1.3, true)
		var at := mid + d * r
		var al := 0.5 if absf(d.x) < 0.3 else (0.0 if d.x > 0.0 else 1.0)
		var on := i == pick
		var id: String = _items[i]
		var x := at.x - (0.0 if al == 0.5 else signf(d.x) * 60.0)
		UiStyle.say(self, UiStyle.fell(), Vector2(x, at.y + 8), LABEL.get(id, id.capitalize()), 29 if on else 25, Color(UiStyle.STRAW if on else UiStyle.PAPER, (1.0 if on or pick < 0 else 0.62) * _a), al, 7)
		if NOTE.has(id) and on:
			UiStyle.say(self, UiStyle.text_i(), Vector2(x, at.y + 29), NOTE[id], 16, Color(UiStyle.PAPER_DIM, _a), al)
	if _aim.length() > 6.0:
		var d := _aim.normalized()
		draw_colored_polygon(PackedVector2Array([mid + d * 50.0, mid + d * 36.0 + d.orthogonal() * 8.0, mid + d * 36.0 - d.orthogonal() * 8.0]), Color(UiStyle.STRAW, _a))
	var std := _page % 2 == 1
	UiStyle.say(self, UiStyle.fell_sc(), mid + Vector2(0, -2), "Standing" if std else "Orders", 20, Color(UiStyle.PAPER, _a), 0.5)
	var s := _standing()
	UiStyle.say(self, UiStyle.text_i(), mid + Vector2(0, 17), s if s != "" and not std else "for when I am away" if std else "to all hands", 13, Color(UiStyle.PAPER_DIM, _a), 0.5)
	var foot := Vector2(mid.x - 104.0, mid.y + 232.0)
	var kw := UiStyle.key(self, foot, "RMB", 13, Color(UiStyle.PAPER_DIM, _a))
	UiStyle.say(self, UiStyle.text(), foot + Vector2(kw + 9.0, 5), "orders for now" if std else "orders for when I am away", 16, Color(UiStyle.PAPER_DIM, _a))

func _standing() -> String:
	var o := _orders()
	if o == null:
		return ""
	var v = o.get("standing")
	return {"standing_hide": "lying low", "standing_follow": "shadowing you", "standing_signal": "awaiting signal", "standing_distract": "ready to make noise", "hide": "lying low", "follow": "shadowing you", "signal": "awaiting signal", "distract": "ready to make noise"}.get(str(v), "")
