extends Control
## Title, pause, settings and the page of controls. Title sits over the living sea; the rest over the held moment.
var hud: Hud
var _page := ""                 ## "", title, pause, settings, controls
var _from := ""                 ## where Back leads
var _box: VBoxContainer
var _a := 0.0
var _confirm := ""
var _title_cam: Camera3D
var _cam_before: Camera3D
var _angle := 0.0
var _thawed: Array = []         ## nodes that keep moving behind the title
var _paused_at := 0
const SAVE := "user://settings.cfg"

const KEYS := [
	["On foot", [["forward/left/back/right", "walk, swim, climb"], ["run", "run: quick and loud"], ["sneak", "sneak: slow and quiet"], ["jump", "jump, or dive when swimming"], ["interact", "use what you look at, some things want a hold"], ["drop", "put down, let go"], ["coat", "hold to change your coat, unseen"]]],
	["Hands", [["tool_1/-/tool_6", "take a tool, again to put it away"], ["attack", "use it, or strike"], ["aim", "aim, or guard"], ["lantern", "open and shut the lantern"], ["whistle", "tap: a low whistle. Hold: a call to the crew"], ["spyglass", "spyglass"]]],
	["At the wheel", [["left/right", "steer"], ["forward/back", "more sail, less sail"], ["trim_in/trim_out", "haul the sail in, let it out"], ["interact", "leave the wheel"]]],
	["Captain's business", [["orders", "hold for orders, RMB for standing orders"], ["map", "the chart. Click it to mark a course"], ["pause", "pause"], ["help", "this page"]]],
]

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func is_open() -> bool:
	return _page != ""

func open_title() -> void:
	hud.at_title = true
	Sfx.music.set("forced", "calm") if Sfx.music else null
	_hold_the_night(true)
	_show("title")

func open_pause() -> void:
	get_tree().paused = true
	_from = ""
	_paused_at = Time.get_ticks_msec()
	Sfx.play_ui("ui_page", 0.7)
	_show("pause")

func open_controls() -> void:
	get_tree().paused = true
	_from = ""
	_show("controls")

func close() -> void:
	_page = ""
	_clear()
	if hud.at_title:
		hud.at_title = false
		_hold_the_night(false)
		if Sfx.music:
			Sfx.music.call("reset")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	save_settings()

# --- the sea behind the title ------------------------------------------------------
## Sea, sky and ships go on moving; people, clock and story wait for the captain to be ready.
func _hold_the_night(on: bool) -> void:
	if on:
		get_tree().paused = true
		_thaw(Sea)
		if is_instance_valid(Game.world):
			for c in Game.world.get_children():
				if c is World or c is Fx:
					_thaw(c)
		for s in Ship.all:
			_thaw(s)
			for c in s.get_children():
				if not (c is VisualInstance3D or c.get_script() and c.get_script().get_global_name() == "ShipModel"):
					_set_mode(c, PROCESS_MODE_PAUSABLE)
		_cam_before = get_viewport().get_camera_3d()
		_title_cam = Camera3D.new()
		_title_cam.fov = 46.0
		_title_cam.far = 5000.0
		_title_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		hud.add_child(_title_cam)
		_title_cam.make_current()
	else:
		for pair in _thawed:
			if is_instance_valid(pair[0]):
				pair[0].process_mode = pair[1]
		_thawed.clear()
		if is_instance_valid(_title_cam):
			_title_cam.queue_free()
		var back: Camera3D = Hud.captain().get("cam") as Camera3D if Hud.captain() else null
		if back == null:
			back = _cam_before
		if is_instance_valid(back):
			back.make_current()

func _thaw(n: Node) -> void:
	_set_mode(n, PROCESS_MODE_ALWAYS)

func _set_mode(n: Node, mode: ProcessMode) -> void:
	_thawed.append([n, n.process_mode])
	n.process_mode = mode

func _process(delta: float) -> void:
	_a = move_toward(_a, 1.0 if is_open() else 0.0, delta * 3.0)
	if is_open() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_title_cam) and is_instance_valid(Game.player_ship):
		_angle += delta * 0.012
		var s := Game.player_ship
		var side := s.global_basis.x.rotated(Vector3.UP, 0.55 + sin(_angle) * 0.25)
		var from := s.global_position + side * 31.0
		from.y = 3.4 + Sea.height(from.x, from.z) * 0.4
		var to := s.global_position + Vector3(0, 6.6, 0)
		var right := (to - from).cross(Vector3.UP).normalized()
		_title_cam.look_at_from_position(from, to - right * 9.0)       # she lies in the right half, the words in the left
	queue_redraw()

# --- building pages ---------------------------------------------------------------
func _clear() -> void:
	if _box:
		_box.queue_free()
		_box = null

func _show(page: String) -> void:
	_page = page
	_confirm = ""
	_clear()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	match page:
		"title":
			_place(96, 0.60)
			_item("Set sail", close, 34)
			_item("Controls", func(): _go("controls"))
			_item("Settings", func(): _go("settings"))
			if not OS.has_feature("web"):
				_item("Quit", func(): get_tree().quit())
		"pause":
			_place(96, 0.42)
			_item("Resume", close, 34)
			_item("Controls", func(): _go("controls"))
			_item("Settings", func(): _go("settings"))
			_item("Begin the night again", func(): _sure("again", restart))
			if not OS.has_feature("web"):
				_item("Quit", func(): _sure("leave", func(): get_tree().quit()))
		"settings":
			_place(96, 0.30)
			_slider("Sound", "volume", 0.0, 1.0)
			_slider("Mouse speed", "mouse", 0.2, 3.0)
			_toggle("Invert mouse up and down", "invert_y")
			_toggle("Low quality, for slower machines", "low_quality")
			_gap(16)
			_item("Back", _back)
		"controls":
			_place(0, 0.0)
			_box.set_anchors_preset(PRESET_BOTTOM_WIDE)
			_box.offset_top = -74
			_box.offset_left = 0
			_box.offset_right = 0
			_box.alignment = BoxContainer.ALIGNMENT_CENTER
			_item("Back" if _from != "" else "Resume", _back, 26, true)
	if _box.get_child_count() > 0:
		for c in _box.get_children():
			var f: Control = c if c is Button else (c.get_child(1) if c.get_child_count() > 1 else null)
			if f:
				f.grab_focus.call_deferred()
				break

func _go(page: String) -> void:
	_from = _page
	Sfx.play_ui("ui_page", 0.7)
	_show(page)

func _back() -> void:
	save_settings()
	Sfx.play_ui("ui_page_close", 0.7)
	if _from == "":
		close()
	else:
		var f := _from
		_from = ""
		_show(f)

func _sure(id: String, act: Callable) -> void:
	if _confirm == id:
		act.call()
		return
	_confirm = id
	for b in _box.get_children():
		if b is Button and b.has_focus():
			b.text = "Sure? The night is not saved"

func _place(x: float, y: float) -> void:
	_box.anchor_left = 0.0
	_box.anchor_top = y
	_box.offset_left = x
	_box.offset_right = x + 430

func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	_box.add_child(c)

func _item(words: String, act: Callable, px := 28, ink := false) -> void:
	var b: Button = load("res://ui/screens/word_button.gd").new()
	b.setup(words, px, ink)
	b.pressed.connect(func():
		Sfx.play_ui("ui_select", 0.8)
		act.call())
	b.focus_entered.connect(func(): Sfx.play_ui("ui_tick", 0.4))
	_box.add_child(b)

func _row(words: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(560, 42)
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font", UiStyle.text())
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", UiStyle.PAPER)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	_box.add_child(h)
	return h

func _slider(words: String, key: String, lo: float, hi: float) -> void:
	var h := _row(words)
	var s: HSlider = load("res://ui/screens/ink_slider.gd").new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = Game.settings[key]
	s.value_changed.connect(func(v: float):
		Game.settings[key] = v
		apply_settings()
		Sfx.play_ui("ui_tick", 0.6))
	h.add_child(s)

func _toggle(words: String, key: String) -> void:
	var h := _row(words)
	var b: Button = load("res://ui/screens/word_button.gd").new()
	b.setup("Yes" if Game.settings[key] else "No", 24, false)
	b.custom_minimum_size.x = 230
	b.pressed.connect(func():
		Game.settings[key] = not Game.settings[key]
		if key == "low_quality":
			Quality.players_choice()
		b.text = "Yes" if Game.settings[key] else "No"
		apply_settings()
		Sfx.play_ui("ui_select", 0.7))
	h.add_child(b)

func _unhandled_input(e: InputEvent) -> void:
	if not is_open():
		return
	if e.is_action_pressed("pause") or (e.is_action_pressed("help") and _page == "controls"):
		if _page in ["settings", "controls"]:
			_back()
		elif _page == "pause" and Time.get_ticks_msec() - _paused_at > 400:   # the Esc that freed the mouse may arrive late
			close()
	get_viewport().set_input_as_handled()

# --- settings ---------------------------------------------------------------------
func load_settings() -> void:
	var f := ConfigFile.new()
	if not Probe.active and f.load(SAVE) == OK:
		for k in Game.settings:
			Game.settings[k] = f.get_value("settings", k, Game.settings[k])
	apply_settings()

func save_settings() -> void:
	if Probe.active:
		return
	var f := ConfigFile.new()
	for k in Game.settings:
		f.set_value("settings", k, Quality.chosen(k))
	f.save(SAVE)

func apply_settings() -> void:
	hud.quality.apply()

static func restart() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Engine.time_scale = 1.0
	tree.paused = false
	Game.reset_night()
	if Sfx.music:
		Sfx.music.call("reset")
	tree.reload_current_scene()

# --- drawing ------------------------------------------------------------------------
func _draw() -> void:
	if _a <= 0.01:
		return
	match _page:
		"title": _draw_title()
		"pause", "settings": _draw_side("Settings" if _page == "settings" else "The night holds its breath", _page == "settings")
		"controls": _draw_controls()

## A dark wash from the left, so the words have ground to stand on and the ship keeps the light.
func _wash(strength: float, reach := 0.62) -> void:
	var c0 := Color(UiStyle.NIGHT, strength * _a)
	var c1 := Color(UiStyle.NIGHT, 0.0)
	var w := size.x * reach
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)]), PackedColorArray([c0, c1, c1, c0]))

func _draw_title() -> void:
	_wash(0.86, 0.68)
	var x := 96.0
	var y := size.y * 0.19
	var p := UiStyle.PAPER
	UiStyle.say(self, UiStyle.fell_i(), Vector2(x + 3, y), "A True Relation of One Night at Sea", 25, Color(UiStyle.PAPER_DIM, _a))
	var f := UiStyle.spaced(UiStyle.fell_sc(), 3)
	UiStyle.say(self, f, Vector2(x - 3, y + 92), "Under", 104, Color(p, _a), 0.0, 0)
	UiStyle.say(self, f, Vector2(x - 3, y + 184), "Dark Sail", 104, Color(p, _a), 0.0, 0)
	UiStyle.rule(self, Vector2(x, y + 214), 540, Color(p, 0.8 * _a))
	UiStyle.say(self, UiStyle.fell_i(), Vector2(x, y + 246), "wherein a Prisoner is fetched out of His Majesty's Ship before the Dawn", 21, Color(UiStyle.PAPER_DIM, _a))

func _draw_side(head: String, plain: bool) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NIGHT, 0.45 * _a))
	_wash(0.85, 0.75)
	var y := size.y * (0.30 if plain else 0.42) - 60.0
	UiStyle.say(self, UiStyle.fell(), Vector2(96, y), head, 46, Color(UiStyle.PAPER, _a), 0.0, 0)
	UiStyle.rule(self, Vector2(96, y + 24), 424, Color(UiStyle.PAPER, 0.75 * _a))
	if not plain:
		UiStyle.say(self, UiStyle.fell_i(), Vector2(98, y - 52), "%s. %s" % [load("res://ui/parts/notes.gd").hour_words(), Game.goal if Game.goal != "" else "at sea"], 21, Color(UiStyle.PAPER_DIM, _a))

func _draw_controls() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NIGHT, 0.93 * _a))
	var mid := size.x * 0.5
	UiStyle.say(self, UiStyle.fell(), Vector2(mid, 78), "What the Captain's Hands May Do", 40, Color(UiStyle.PAPER, _a), 0.5, 0)
	UiStyle.rule(self, Vector2(mid - 260, 100), 520, Color(UiStyle.PAPER, 0.8 * _a))
	var col_w := 540.0
	for col in 2:
		var x := mid - col_w - 10.0 + col * (col_w + 40.0)
		var y := 148.0
		for sec in ([KEYS[0], KEYS[2]] if col == 0 else [KEYS[1], KEYS[3]]):
			UiStyle.say(self, UiStyle.fell_sc(), Vector2(x, y), sec[0], 24, Color(UiStyle.STRAW, _a), 0.0, 0)
			y += 34.0
			for row in sec[1]:
				var kx := x
				for act in row[0].split("/"):
					if act == "-":
						draw_string(UiStyle.text(), Vector2(kx, y), "to", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(UiStyle.PAPER_DIM, _a))
						kx += 21.0
					else:
						kx += UiStyle.key(self, Vector2(kx, y - 6), UiStyle.key_name(act), 14, Color(UiStyle.PAPER, _a)) + 5.0
				draw_string(UiStyle.text(), Vector2(x + 142, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(UiStyle.PAPER, _a))
				y += 32.5
			y += 22.0
	if OS.has_feature("web"):
		UiStyle.say(self, UiStyle.fell_i(), Vector2(mid, size.y - 92), "In a browser sneaking is on C alone: Ctrl with W would close the page.", 19, Color(UiStyle.PAPER_DIM, _a), 0.5)
