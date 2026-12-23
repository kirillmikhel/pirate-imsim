extends Control
## "Who goes there?" A few answers and not much time. The world does not stop while you think.
var hud: Hud
var _npc: Node                      ## whoever asked: a person, or the captain of a ship
var _reply := Callable()             ## how a ship takes its answer; people have answer(id)
var _known_ships := {}
var _scan := 0.0
var _options: Array = []
var _a := 0.0
var _time := 0.0
var _limit := 9.0
var _borrowed := {}
var _quiet := 0.0

func _ready() -> void:
	Game.challenge.connect(func(npc: Node3D, _target: Node3D, options: Array): ask(npc, options))
	Game.challenge_over.connect(func(npc: Node3D, _ok: bool): if npc == _npc: _npc = null)

func ask(npc: Node, options: Array, seconds := 9.0, reply := Callable()) -> void:
	if options.is_empty():
		return
	_reply = reply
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
	var id: String = _options[i].id
	_npc = null
	if _reply.is_valid():
		_reply.call(id)
	elif npc.has_method("answer"):
		npc.call("answer", id)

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

## A ship that hails: any captain with a `challenge(ship, text)` signal and `hail(answer)`.
func _find_ships(delta: float) -> void:
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 1.5
	for s in Ship.all:
		if not is_instance_valid(s) or _known_ships.has(s):
			continue
		for n in s.get_children():
			if n.has_signal("challenge") and n.has_method("hail"):
				_known_ships[s] = true
				n.connect("challenge", func(target: Ship, _text: String): _hailed(n, target))

func _hailed(who: Node, target: Ship) -> void:
	var c := Hud.captain()
	if c == null or c.ship != target or not c.can_act():
		return
	var say := {}
	if c.get("knows") is Dictionary and c.knows.get("signal_tonight", false):
		say.signal_tonight = "Give tonight's signal"
	if target.flag == "navy":
		say.navy = "\"Navy sloop, with letters for the base!\""
	elif target.flag == "merchant":
		say.merchant = "\"Company sloop, bound for the main port!\""
	else:
		say.bluff = "\"Only fishermen. Our nets are fouled!\""
	say.silence = "Say nothing"
	var options: Array = say.keys().map(func(k): return {"id": k, "text": say[k]})
	ask(who, options, 15.0, func(id: String):
		if id != "silence":
			Sim.make_noise(c.global_position, "shout", c)
			who.call("hail", id))

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_find_ships(delta)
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
