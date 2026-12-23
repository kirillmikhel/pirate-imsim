extends Control
## The captain's chart: inked coast, soundings, the reef, the wind, and where you believe you are.
## It is paper. Without a light you can barely make out the shapes. Click to mark a course.
var hud: Hud
var mark = null                          ## Vector3 or null, the course marked by the captain
var _open := false
var _a := 0.0
var _light := 1.0
var _sheet: ColorRect
var _ink: Control
var _coast: Array = []                   ## [Vector2 world a, b, seaward]
var _shoal: Array = []
var _dots: Array = []
var _hills: Array = []                   ## [Vector2 world, height]
var _built := -1                         ## row being surveyed, for building over several frames
var _drift := Vector2.ZERO               ## dead reckoning error in metres
var _heights := PackedFloat32Array()
const STEP := 17.0
const NX := 137
const NZ := 101
const SIZE := Vector2(1080, 664)
const MAP := Rect2(34, 34, 790, 584)     ## on the sheet
const LABEL := {"navy_base": ["Navy Base", 0, -46], "lookout_rock": ["Lookout Rock", 0, 44], "free_port": ["Free Port", -6, 76], "coves": ["The Coves", 0, 58], "wreck_island": ["Wreck Island", 0, 56], "main_port": ["Main Port & Fort", 0, 92], "fog_bank": ["Fog Bank", 0, 4]}

func _ready() -> void:
	_sheet = ColorRect.new()
	_sheet.size = SIZE
	_sheet.pivot_offset = SIZE * 0.5
	_sheet.material = UiStyle.paper_material()
	_sheet.material.set_shader_parameter("size", SIZE)
	_sheet.material.set_shader_parameter("seed", 4.0)
	_sheet.visible = false
	add_child(_sheet)
	_ink = Control.new()
	_ink.size = SIZE
	_ink.mouse_filter = MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_ink)
	_sheet.add_child(_ink)
	_sheet.gui_input.connect(_on_click)
	_heights.resize(NX * NZ)

func is_open() -> bool:
	return _open

func toggle() -> void:
	_open = not _open
	Sfx.play_ui("ui_page" if _open else "ui_page_close")
	if _open:
		_sheet.visible = true
		if _built < NZ:
			while _built < NZ:
				_survey()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not hud.parts.menu.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func reading_light() -> float:
	var c := Hud.captain()
	if c == null:
		return 1.0
	var l := Sim.light_at(c.chest())
	if c.has_method("lantern_open") and c.call("lantern_open"):
		l = maxf(l, 0.8)
	return smoothstep(0.13, 0.42, l)

func _process(delta: float) -> void:
	if _built < NZ and Sea.terrain.is_valid():
		_survey()
	_reckon(delta)
	_a = move_toward(_a, 1.0 if _open else 0.0, delta * 5.0)
	_sheet.visible = _a > 0.01
	if not _sheet.visible:
		queue_redraw()
		return
	_light = lerpf(_light, reading_light(), 1.0 - exp(-delta * 5.0))
	_sheet.material.set_shader_parameter("light", _light)
	var k := minf(size.x / 1280.0, size.y / 720.0)
	var e := ease(_a, 0.35)
	_sheet.scale = Vector2.ONE * k
	_sheet.position = size * 0.5 - SIZE * 0.5 + Vector2(0, (1.0 - e) * 60.0)
	_sheet.rotation = deg_to_rad((1.0 - e) * 2.0)
	_sheet.modulate.a = e
	_ink.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if _a > 0.01:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NIGHT, 0.72 * _a))
		var m := size * 0.5
		if _light < 0.35:
			UiStyle.say(self, UiStyle.fell_i(), Vector2(m.x, size.y - 12), "Too dark to read. Open your lantern, or stand by a lamp.", 19, Color(UiStyle.STRAW, _a * (1.0 - _light / 0.35)), 0.5)

## Out of sight of land the reckoning wanders; a landmark close by sets it right.
func _reckon(delta: float) -> void:
	var c := Hud.captain()
	if c == null or get_tree().paused:
		return
	var near := INF
	for p in World.PLACES:
		if p in LABEL and p != "fog_bank":
			near = minf(near, c.global_position.distance_to(World.PLACES[p]))
	if near < 330.0:
		_drift = _drift.move_toward(Vector2.ZERO, delta * 6.0)
	else:
		var v: Vector2 = Vector2(sin(Sea.time * 0.013), cos(Sea.time * 0.017))
		_drift = (_drift + v * delta * 0.35).limit_length(70.0)

# --- survey: marching squares over the terrain, a few rows a frame --------------------
func _survey() -> void:
	if _built < 0:
		_built = 0
	var row := _built
	for i in NX:
		var w := _grid(i, row)
		_heights[row * NX + i] = Sea.terrain_height(w.x, w.y)
	_built += 1
	if _built == NZ:
		_trace(0.0, _coast)
		_trace(-3.2, _shoal)
		for z in range(1, NZ - 1):
			for x in range(1, NX - 1):
				var h := _heights[z * NX + x]
				if h > 9.0 and x % 3 == 0 and z % 2 == (x / 3) % 2:
					_hills.append([_grid(x, z) + Vector2(_n(x + z * 9), _n(z + x * 3)) * 8.0, h])
				if h < -0.5 and h > -3.2 and (x + z) % 2 == 0:
					_dots.append(_grid(x, z) + Vector2(_n(x * 7 + z), _n(z * 5 + x)) * 9.0)

func _grid(i: int, j: int) -> Vector2:
	return Vector2((i - (NX - 1) * 0.5) * STEP, (j - (NZ - 1) * 0.5) * STEP)

static func _n(i: int) -> float:
	return float(hash(i) % 1000) / 500.0 - 1.0

func _trace(level: float, into: Array) -> void:
	for j in NZ - 1:
		for i in NX - 1:
			var c := [_grid(i, j), _grid(i + 1, j), _grid(i + 1, j + 1), _grid(i, j + 1)]
			var h := [_heights[j * NX + i] - level, _heights[j * NX + i + 1] - level, _heights[(j + 1) * NX + i + 1] - level, _heights[(j + 1) * NX + i] - level]
			var pts: Array = []
			var out := Vector2.ZERO
			for e in 4:
				var a: float = h[e]
				var b: float = h[(e + 1) % 4]
				if (a > 0.0) != (b > 0.0):
					pts.append(c[e].lerp(c[(e + 1) % 4], a / (a - b)))
				if a <= 0.0:
					out += c[e] - (c[0] + c[2]) * 0.5
			for k in range(0, pts.size() - 1, 2):
				into.append([pts[k], pts[k + 1], out.normalized()])

# --- ink --------------------------------------------------------------------------------
func to_sheet(w: Vector2) -> Vector2:
	var k := minf(MAP.size.x / (Sea.WORLD_HALF.x * 2.0), MAP.size.y / (Sea.WORLD_HALF.y * 2.0))
	return MAP.get_center() + w * k

func to_world(p: Vector2) -> Vector3:
	var k := minf(MAP.size.x / (Sea.WORLD_HALF.x * 2.0), MAP.size.y / (Sea.WORLD_HALF.y * 2.0))
	var w := (p - MAP.get_center()) / k
	return Vector3(w.x, 0, w.y)

## The same small wobble for the same place, so lines stay joined but never ruler-straight.
func _hand(w: Vector2) -> Vector2:
	return to_sheet(w) + Vector2(sin(w.x * 0.071 + w.y * 0.113), cos(w.x * 0.097 - w.y * 0.061)) * 1.1

func _on_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and MAP.has_point(e.position):
		if e.button_index == MOUSE_BUTTON_LEFT:
			mark = to_world(e.position)
			Sfx.play_ui("ui_quill", 1.0)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			mark = null
		_sheet.accept_event()

func _draw_ink() -> void:
	var c := _ink
	var k := lerpf(0.1, 1.0, _light)                  # ink goes dark with the paper it lies on
	var ink := Color(UiStyle.INK * k, lerpf(0.6, 0.95, _light))
	var soft := Color(UiStyle.INK_SOFT * k, lerpf(0.3, 0.75, _light))
	var red := Color(UiStyle.RUBRIC_INK * k, lerpf(0.4, 0.95, _light))
	# neat line with a graduated edge
	c.draw_rect(MAP, ink, false, 1.6)
	c.draw_rect(MAP.grow(7), ink, false, 1.0)
	for i in 24:
		if i % 2 == 0:
			c.draw_rect(Rect2(MAP.position.x + i * MAP.size.x / 24.0, MAP.position.y - 6, MAP.size.x / 24.0, 5), ink)
			c.draw_rect(Rect2(MAP.position.x + i * MAP.size.x / 24.0, MAP.end.y + 1, MAP.size.x / 24.0, 5), ink)
	_rhumbs(c, Color(soft, soft.a * 0.28))
	for s in _dots:
		c.draw_circle(to_sheet(s), 0.8, soft)
	for s in _shoal:
		c.draw_line(_hand(s[0]), _hand(s[1]), Color(soft, soft.a * 0.5), 1.0, true)
	for i in _coast.size():
		var s: Array = _coast[i]
		var a := _hand(s[0])
		var b := _hand(s[1])
		var m := (a + b) * 0.5
		var n: float = 7.0 + 3.0 * _n(i)              # engraver's sea: short level strokes off the shore
		if absf(s[2].x) > 0.25:
			c.draw_line(m, m + Vector2(signf(s[2].x) * n, 0), soft, 1.0, true)
		c.draw_line(a, b, ink, 1.9, true)
	for h in _hills:                                  # hills seen from the side, shaded on the lee
		var p := _hand(h[0])
		var r := clampf(3.0 + h[1] * 0.09, 3.5, 9.0)
		c.draw_polyline(PackedVector2Array([p + Vector2(-r, 0), p + Vector2(-r * 0.45, -r * 0.8), p + Vector2(0, -r * 1.05), p + Vector2(r * 0.5, -r * 0.6), p + Vector2(r, 0)]), soft, 1.1, true)
		for i in 3:
			c.draw_line(p + Vector2(r * (0.2 + i * 0.25), -r * (0.8 - i * 0.25)), p + Vector2(r * (0.05 + i * 0.25), -r * 0.1), Color(soft, soft.a * 0.7), 0.9, true)
	_reef(c, red)
	for id in LABEL:
		var l: Array = LABEL[id]
		var at := to_sheet(Vector2(World.PLACES[id].x, World.PLACES[id].z))
		UiStyle.say(c, UiStyle.fell_i(), at + Vector2(l[1], l[2]), l[0], 20, ink, 0.5, 0)
	_anchor_sign(c, to_sheet(_flat(World.PLACES.prison_anchor)), ink)
	_word(c, _flat(World.PLACES.prison_anchor), Vector2(-14, -8), "prison ship", red, 1.0)
	_ship_sign(c, to_sheet(_flat(World.PLACES.frigate_anchor)), ink)
	_word(c, _flat(World.PLACES.frigate_anchor), Vector2(12, 4), "her frigate", red, 0.0)
	_ship_sign(c, to_sheet(_flat(World.PLACES.silver_ship)), ink)
	_word(c, _flat(World.PLACES.silver_ship), Vector2(0, -12), "the silver ship", ink, 0.5)
	if _built < NZ or _coast.is_empty():
		for id in ["navy_base", "lookout_rock", "free_port", "coves", "wreck_island", "main_port"]:
			c.draw_arc(to_sheet(_flat(World.PLACES[id])), 26.0, 0, TAU, 30, ink, 1.6, true)
	_me(c, red)
	_margin(c, ink, soft, red)

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _word(c: CanvasItem, w: Vector2, off: Vector2, s: String, col: Color, align: float) -> void:
	UiStyle.say(c, UiStyle.fell_i(), to_sheet(w) + off, s, 16, col, align, 0)

func _rhumbs(c: CanvasItem, col: Color) -> void:
	var o := to_sheet(Vector2(-120, 330))
	for i in 32:
		var d := Vector2.from_angle(i * TAU / 32.0)
		var far := 2000.0
		for q in [[MAP.position.x, MAP.end.x, o.x, d.x], [MAP.position.y, MAP.end.y, o.y, d.y]]:
			if absf(q[3]) > 0.0001:
				far = minf(far, ((q[1] if q[3] > 0.0 else q[0]) - q[2]) / q[3])
		c.draw_line(o, o + d * far, Color(col, col.a * (1.0 if i % 4 == 0 else 0.55)), 1.0, true)

func _reef(c: CanvasItem, col: Color) -> void:
	for line in [World.REEF_NORTH, World.REEF_SOUTH]:
		var k := 0
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 24.0))
			for j in n:
				k += 1
				var p := to_sheet(a.lerp(b, (j + 0.5) / n)) + Vector2(_n(k), _n(k + 90)) * 1.8
				var r := 3.0
				c.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), col, 1.3, true)
				c.draw_line(p - Vector2(0, r), p + Vector2(0, r), col, 1.3, true)
	var a := to_sheet(World.REEF_NORTH[3])
	UiStyle.say(c, UiStyle.fell_i(), a + Vector2(-12, 14), "the Reef, 2½ m", 16, col, 1.0, 0)
	var mine := Game.captain.ship if Game.captain and Game.captain.ship and not Game.captain.ship is Rowboat else Game.player_ship
	if is_instance_valid(mine):
		var over := mine.draft() < 2.4
		UiStyle.say(c, UiStyle.fell_i(), a + Vector2(-12, 31), "we draw %.1f m: %s" % [mine.draft(), "she would float across" if over else "too deep, unless lighter"], 14, Color(UiStyle.INK, col.a) if over else col, 1.0, 0)
	var gap: Vector2 = (World.REEF_NORTH[-1] + World.REEF_SOUTH[0]) * 0.5
	UiStyle.say(c, UiStyle.fell_i(), to_sheet(gap) + Vector2(-12, 5), "the Channel", 16, Color(UiStyle.INK, col.a), 1.0, 0)

func _anchor_sign(c: CanvasItem, p: Vector2, col: Color) -> void:
	c.draw_line(p + Vector2(0, -6), p + Vector2(0, 7), col, 1.5, true)
	c.draw_line(p + Vector2(-4, -3), p + Vector2(4, -3), col, 1.5, true)
	c.draw_arc(p + Vector2(0, 1), 6.0, 0.35, PI - 0.35, 12, col, 1.5, true)
	c.draw_arc(p + Vector2(0, -8), 2.0, 0, TAU, 10, col, 1.2, true)

func _ship_sign(c: CanvasItem, p: Vector2, col: Color) -> void:
	c.draw_polyline(PackedVector2Array([p + Vector2(-9, 2), p + Vector2(-6, 6), p + Vector2(6, 6), p + Vector2(9, 1), p + Vector2(-9, 2)]), col, 1.3, true)
	for x in [-4.0, 3.0]:
		c.draw_line(p + Vector2(x, 2), p + Vector2(x, -9), col, 1.1, true)
		c.draw_polyline(PackedVector2Array([p + Vector2(x, -8), p + Vector2(x + 4, -4), p + Vector2(x, 0)]), col, 1.1, true)

func _me(c: CanvasItem, red: Color) -> void:
	var cap := Hud.captain()
	if mark is Vector3:
		var m := to_sheet(_flat(mark))
		c.draw_line(m + Vector2(-5, -5), m + Vector2(5, 5), red, 2.0, true)
		c.draw_line(m + Vector2(-5, 5), m + Vector2(5, -5), red, 2.0, true)
	if cap == null:
		return
	var at := to_sheet(_flat(cap.global_position) + _drift)
	if mark is Vector3:
		var m := to_sheet(_flat(mark))
		var n := int(at.distance_to(m) / 9.0)
		for i in range(1, n):
			if i % 2 == 0:
				c.draw_line(at.lerp(m, float(i) / n), at.lerp(m, float(i + 1) / n), red, 1.4, true)
	var unsure := 7.0 + _drift.length() * 0.35
	c.draw_arc(at, unsure, 0, TAU, 36, Color(red, red.a * 0.7), 1.2, true)
	var f: Vector3 = cap.ship.forward() if cap.ship else cap.facing()
	var d := Vector2(f.x, f.z).normalized()
	var s := d.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([at + d * 9.0, at - d * 6.0 + s * 5.0, at - d * 3.0, at - d * 6.0 - s * 5.0]), red)

func _margin(c: CanvasItem, ink: Color, soft: Color, red: Color) -> void:
	var x := MAP.end.x + 30.0
	var w := SIZE.x - x - 34.0
	var mid := x + w * 0.5
	UiStyle.say(c, UiStyle.fell_i(), Vector2(mid, 62), "A Chart of", 20, ink, 0.5, 0)
	UiStyle.say(c, UiStyle.fell_sc(), Vector2(mid, 94), "The Six Isles", 31, ink, 0.5, 0)
	UiStyle.rule(c, Vector2(x + 10, 112), w - 20, ink)
	UiStyle.say(c, UiStyle.fell_i(), Vector2(mid, 136), "corrected by the Captain's own hand", 15, soft, 0.5, 0)
	# wind rose
	var o := Vector2(mid, 232)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0 - PI / 2)
		var r := 58.0 if i % 2 == 0 else 36.0
		var n := d.orthogonal() * (8.0 if i % 2 == 0 else 5.5)
		c.draw_colored_polygon(PackedVector2Array([o, o + d * r * 0.26 + n, o + d * r]), Color(ink, ink.a * 0.85))
		c.draw_polyline(PackedVector2Array([o + d * r, o + d * r * 0.26 - n, o]), ink, 1.0, true)
	UiStyle.say(c, UiStyle.fell_sc(), o + Vector2(0, -64), "N", 18, ink, 0.5, 0)
	var wd := Vector2(Sea.wind_dir.x, Sea.wind_dir.z).normalized()
	var a := o - wd * 100.0
	c.draw_line(a, o - wd * 72.0, red, 2.4, true)
	c.draw_colored_polygon(PackedVector2Array([o - wd * 62.0, o - wd * 75.0 + wd.orthogonal() * 6.0, o - wd * 75.0 - wd.orthogonal() * 6.0]), red)
	UiStyle.say(c, UiStyle.fell_i(), Vector2(mid, 338), "Wind out of the %s" % UiStyle.bearing(-Sea.wind_dir), 18, red, 0.5, 0)
	UiStyle.rule(c, Vector2(x + 10, 360), w - 20, ink)
	UiStyle.say(c, UiStyle.fell(), Vector2(mid, 390), load("res://ui/parts/notes.gd").hour_words(), 22, ink, 0.5, 0)
	var y := 424.0
	if Game.goal != "":
		for r in hud.parts.notes._wrap(Game.goal, UiStyle.fell_i(), 19, w - 6.0):
			UiStyle.say(c, UiStyle.fell_i(), Vector2(mid, y), r, 19, ink, 0.5, 0)
			y += 24.0
	var ky := MAP.end.y - 58.0
	for row in [["reef", "rocks, no depth to spare"], ["me", "you, near enough"], ["mark", "click to mark a course"]]:
		var p := Vector2(x + 10, ky - 5)
		match row[0]:
			"reef":
				c.draw_line(p - Vector2(4, 0), p + Vector2(4, 0), red, 1.4, true)
				c.draw_line(p - Vector2(0, 4), p + Vector2(0, 4), red, 1.4, true)
			"me":
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(5, 6), p + Vector2(0, 3), p + Vector2(-5, 6)]), red)
			"mark":
				c.draw_line(p - Vector2(4, 4), p + Vector2(4, 4), red, 1.8, true)
				c.draw_line(p + Vector2(-4, 4), p + Vector2(4, -4), red, 1.8, true)
		c.draw_string(UiStyle.text(), Vector2(x + 26, ky), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		ky += 25.0
