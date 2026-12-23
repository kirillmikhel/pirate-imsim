extends Control
## "Who goes there?" A few answers and not much time. The world does not stop while you think.
var hud: Hud
var _npc: Node3D
var _options: Array = []
var _a := 0.0
var _time := 0.0
var _limit := 9.0
var _borrowed := {}
var _quiet := 0.0

func _ready() -> void:
	Game.challenge.connect(func(npc: Node3D, _target: Node3D, options: Array): ask(npc, options))
	Game.challenge_over.connect(func(npc: Node3D, _ok: bool): if npc == _npc: _npc = null)

func ask(npc: Node3D, options: Array, seconds := 9.0) -> void:
	if options.is_empty():
		return
	_npc = npc
	_options = options
	_limit = seconds
	_time = 0.0
	Sfx.play_ui("notice_curious", 0.6)

func is_open() -> bool:
	return is_instance_valid(_npc)

func height() -> float:
	return (_options.size() * 32.0 + 26.0) * _a if is_open() or _a > 0.0 else 0.0

func choose(i: int) -> void:
	if not is_open() or i < 0 or i >= _options.size():
		return
	Sfx.play_ui("ui_select", 0.7)
	var npc := _npc
	_npc = null
	if npc.has_method("answer"):
		npc.call("answer", _options[i].id)

func _input(e: InputEvent) -> void:
	if not is_open() or Game.ui_open or get_tree().paused or not e is InputEventKey or not e.pressed or e.echo:
		return
	var i: int = (e.physical_keycode if e.physical_keycode else e.keycode) - KEY_1
	if i >= 0 and i < _options.size():
		get_viewport().set_input_as_handled()
		choose(i)

## While a question hangs in the air the number keys answer it, and do not also change what is in your hands.
func _borrow_keys(on: bool) -> void:
	if on == not _borrowed.is_empty():
		return
	if on:
		for n in range(1, 7):
			var act := "tool_%d" % n
			_borrowed[act] = InputMap.action_get_events(act)
			InputMap.action_erase_events(act)
	else:
		for act in _borrowed:
			for e in _borrowed[act]:
				InputMap.action_add_event(act, e)
		_borrowed.clear()

func _exit_tree() -> void:
	_borrow_keys(false)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_quiet = 0.2 if is_open() else _quiet - delta
	_borrow_keys(_quiet > 0.0)             # a moment longer, so the answering key does nothing else
	_a = move_toward(_a, 1.0 if is_open() else 0.0, delta * 5.0)
	if is_open():
		_time += delta
		if _time > _limit + 0.5 or (_npc is Person and not _npc.can_act()):
			_npc = null
	queue_redraw()

func _draw() -> void:
	if _a <= 0.01:
		return
	var f := UiStyle.text()
	var w := 300.0
	for o in _options:
		w = maxf(w, UiStyle.width(f, o.text, 20) + 70.0)
	var x := size.x * 0.5 - w * 0.5
	var y: float = size.y - 74.0 - hud.parts.helm.height() - _options.size() * 32.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiStyle.NIGHT, 0.66 * _a)
	box.set_corner_radius_all(3)
	draw_style_box(box, Rect2(x - 14, y - 16, w + 28, _options.size() * 32.0 + 18))
	var left := clampf(1.0 - _time / _limit, 0.0, 1.0)
	var col := UiStyle.STRAW.lerp(UiStyle.RUBRIC, smoothstep(0.5, 0.05, left))
	draw_line(Vector2(size.x * 0.5 - (w + 28) * 0.5 * left, y - 16), Vector2(size.x * 0.5 + (w + 28) * 0.5 * left, y - 16), Color(col, _a), 2.5, true)
	for i in _options.size():
		var c := UiStyle.PAPER
		UiStyle.key(self, Vector2(x, y + 7), str(i + 1), 14, Color(UiStyle.STRAW, _a))
		draw_string(f, Vector2(x + 34, y + 14), _options[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(c, _a))
		y += 32.0
