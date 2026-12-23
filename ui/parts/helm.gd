extends Control
## At the wheel: a compass that turns under a small plan of your ship, water under the keel, sail aloft, and what is broken.
var hud: Hud
var _a := 0.0
var _st := {}
var _warn_dir := Vector3.ZERO
var _warn_left := 0.0
var _ship: Ship
var _wind := 0.0
var _broken := false
const R := 62.0
const NAMES := {"light": "Light", "laden": "Laden", "overloaded": "Overloaded"}

func _ready() -> void:
	Sea.wind_shift_warned.connect(func(d: Vector3, s: float):
		_warn_dir = d
		_warn_left = s)

func height() -> float:
	return (138.0 + (34.0 if _broken else 0.0)) * _a

func active() -> bool:
	return _a > 0.5

func _process(delta: float) -> void:
	var c := Hud.captain()
	var st := str(c.get("at_station")) if c else ""
	var on := c != null and c.ship != null and (st in ["helm", "sails", "anchor", "lookout"] or st.begins_with("gun") or st == "chaser" or (st != "" and c.ship.layout_id == "rowboat"))
	_a = move_toward(_a, 1.0 if on else 0.0, delta * 3.0)
	_warn_left -= delta
	if on:
		_ship = c.ship
		_st = state(_ship)
		var w := (_ship.global_basis.inverse() * -Sea.wind_dir)
		_wind = lerp_angle(_wind, atan2(w.x, -w.z), 1.0 - exp(-delta * 8.0))
	queue_redraw()

## Ship.manoeuvre_state() when there is one, or the same numbers worked out here.
static func state(s: Ship) -> Dictionary:
	var out := {"wind_angle": s.wind_angle(), "speed": s.speed, "best_trim": -1.0, "depth": Sea.depth(s.global_position.x, s.global_position.z), "draft": s.draft(), "load_state": "", "luffing": s.polar(s.wind_angle()) <= 0.02}
	if s.has_method("manoeuvre_state"):
		out.merge(s.call("manoeuvre_state"), true)
	return out

func _draw() -> void:
	if _a <= 0.01 or not is_instance_valid(_ship):
		return
	var e := ease(_a, 0.4)
	var at := Vector2(size.x * 0.5, size.y - R - 44.0 + (1.0 - e) * 30.0)
	draw_texture_rect(Fx.soft(), Rect2(at - Vector2(330, 130), Vector2(660, 260)), false, Color(UiStyle.NIGHT, 0.75 * _a))
	_compass(at)
	_depth(at + Vector2(-R - 96.0, 0))
	if _ship.layout_id != "rowboat":
		_sail(at + Vector2(R + 92.0, 0))
	_gun(at)
	_damage(at)

func _compass(at: Vector2) -> void:
	var p := UiStyle.PAPER
	var f := _ship.forward()
	var head := atan2(f.x, -f.z)
	draw_circle(at, R, Color(UiStyle.NIGHT, 0.42 * _a), true, -1.0, true)
	# where she will not sail, hatched like an engraving
	if _ship.layout_id != "rowboat":
		var half: float = _st.get("no_go", 0.0)
		if half <= 0.0:
			for d in range(20, 90, 2):
				if _ship.polar(float(d)) > 0.25:
					half = d
					break
		var hr := deg_to_rad(half)
		var luff: bool = _st.luffing
		var zc := Color(UiStyle.RUBRIC if luff else p, (0.75 if luff else 0.32) * _a)
		var n := int(half / 3.2)
		for i in n + 1:
			var a := _wind - hr + 2.0 * hr * i / n
			var d := Vector2(sin(a), -cos(a))
			draw_line(at + d * 36.0, at + d * (R - 2.0), zc, 1.1, true)
		draw_arc(at, 36.0, _wind - hr - PI / 2, _wind + hr - PI / 2, 24, zc, 1.1, true)
	draw_arc(at, R, 0, TAU, 72, Color(p, 0.85 * _a), 1.6, true)
	draw_arc(at, R + 3.5, 0, TAU, 72, Color(p, 0.35 * _a), 1.0, true)
	for i in 32:
		var a := i * TAU / 32.0 - head
		var d := Vector2(sin(a), -cos(a))
		draw_line(at + d * R, at + d * (R - (8.0 if i % 8 == 0 else (5.0 if i % 4 == 0 else 3.0))), Color(p, (0.9 if i % 4 == 0 else 0.5) * _a), 1.3 if i % 8 == 0 else 1.0, true)
	for i in 4:
		var a := i * PI / 2 - head
		var d := Vector2(sin(a), -cos(a))
		UiStyle.say(self, UiStyle.fell_sc(), at + d * (R - 17.0) + Vector2(0, 5.0), ["N", "E", "S", "W"][i], 16, Color(UiStyle.RUBRIC.lightened(0.15) if i == 0 else p, _a), 0.5)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -R + 1), at + Vector2(-4.5, -R - 7), at + Vector2(4.5, -R - 7)]), Color(p, _a))
	# the course you marked on the chart
	var mark = hud.parts.chart.get("mark")
	if mark is Vector3:
		var v: Vector3 = _ship.global_basis.inverse() * (mark - _ship.global_position)
		var d := Vector2(v.x, v.z).normalized()
		var q := at + d * (R - 13.0)
		UiStyle.poly(self, PackedVector2Array([q + Vector2(0, -5), q + Vector2(4, 0), q + Vector2(0, 5), q + Vector2(-4, 0)]), Color(UiStyle.STRAW, _a))
	# the ship from above, her boom out at the present trim, a pale boom where it ought to be
	var hull := PackedVector2Array()
	for q in [[0, -23], [5, -14], [6.5, -2], [6, 10], [4.5, 18], [-4.5, 18], [-6, 10], [-6.5, -2], [-5, -14]]:
		hull.append(at + Vector2(q[0], q[1]))
	UiStyle.poly(self, hull, Color(p, 0.22 * _a))
	hull.append(hull[0])
	draw_polyline(hull, Color(p, 0.9 * _a), 1.4, true)
	if _ship.layout_id != "rowboat":
		var lee := 1.0 if sin(_wind) < 0.0 else -1.0
		var mast := at + Vector2(0, -7)
		var best: float = _st.best_trim
		var off := absf(best - _ship.sail_trim) if best >= 0.0 else 0.0
		if best >= 0.0:
			var b := lee * lerpf(0.12, 1.35, best)
			for i in 5:                      # dashed: a suggestion, not a needle
				draw_line(mast + Vector2(sin(b), cos(b)) * (4.0 + i * 5.6), mast + Vector2(sin(b), cos(b)) * (7.0 + i * 5.6), Color(p, 0.75 * _a), 1.4, true)
		var t := lee * lerpf(0.12, 1.35, _ship.sail_trim)
		var good := 1.0 - clampf((off - 0.06) / 0.3, 0.0, 1.0)
		draw_line(mast, mast + Vector2(sin(t), cos(t)) * 31.0, Color(UiStyle.AMBER.lerp(UiStyle.SEA, good), _a), 3.0, true)
	# rudder
	var rd := -_ship.rudder * 0.7
	draw_line(at + Vector2(0, 18), at + Vector2(sin(rd) * 9.0, 18 + cos(rd) * 9.0), Color(p, _a), 2.0, true)
	_wind_arrow(at, _wind, 1.0, UiStyle.SEA)
	if _warn_left > 0.0:
		var w := _ship.global_basis.inverse() * -_warn_dir
		var blink := 0.45 + 0.3 * sin(Time.get_ticks_msec() * 0.005)
		_wind_arrow(at, atan2(w.x, -w.z), blink, UiStyle.STRAW)

func _wind_arrow(at: Vector2, angle: float, a: float, col: Color) -> void:
	var d := Vector2(sin(angle), -cos(angle))
	var n := d.orthogonal()
	var tip := at + d * (R - 1.0)
	var c := Color(col, a * _a)
	draw_line(tip + d * 30.0, tip + d * 10.0, Color(UiStyle.NIGHT, 0.5 * c.a), 5.0, true)
	draw_line(tip + d * 30.0, tip + d * 8.0, c, 2.4, true)
	draw_colored_polygon(PackedVector2Array([tip, tip + d * 13.0 + n * 6.5, tip + d * 13.0 - n * 6.5]), c)
	for i in 2:                              # feathers grow with the wind
		if Sea.wind_speed > 6.0 + 4.0 * i:
			draw_line(tip + d * (30.0 - i * 5.0), tip + d * (35.0 - i * 5.0) + n * 7.0, c, 1.8, true)
			draw_line(tip + d * (30.0 - i * 5.0), tip + d * (35.0 - i * 5.0) - n * 7.0, c, 1.8, true)

## A cut through hull and seabed. The gap is what you have left.
func _depth(at: Vector2) -> void:
	var p := UiStyle.PAPER
	var depth: float = _st.depth
	var draft: float = _st.draft
	var left := depth - draft
	var warn := left < 1.2
	var col := UiStyle.RUBRIC if left < 0.5 else (UiStyle.AMBER if warn else p)
	var w := 44.0
	var top := at.y - 30.0
	var k := 9.0                             # pixels per metre
	for i in 4:                              # water line
		draw_arc(Vector2(at.x - w + 11 + i * 22, top), 11.0, 0.35, PI - 0.35, 8, Color(UiStyle.SEA, 0.8 * _a), 1.4, true)
	var hw := 17.0
	var kd := top + 6.0 + draft * k
	var hull := PackedVector2Array([Vector2(at.x - hw - 3, top - 9), Vector2(at.x + hw + 3, top - 9), Vector2(at.x + hw, top + 6), Vector2(at.x + hw * 0.55, lerpf(top, kd, 0.75)), Vector2(at.x + 2, kd), Vector2(at.x - 2, kd), Vector2(at.x - hw * 0.55, lerpf(top, kd, 0.75)), Vector2(at.x - hw, top + 6)])
	UiStyle.poly(self, hull, Color(p, 0.3 * _a))
	var bed := top + 6.0 + minf(depth, draft + 4.6) * k
	var deep := depth > draft + 4.6
	if not deep:
		var line := PackedVector2Array()
		for i in 13:
			line.append(Vector2(at.x - w + i * w / 6.0, bed + 1.5 * sin(i * 1.9)))
		draw_polyline(line, Color(col, _a), 1.8, true)
		for i in 10:
			var x := at.x - w + 5 + i * (w * 2 - 8) / 10.0
			draw_line(Vector2(x, bed + 4), Vector2(x - 4, bed + 10), Color(col, 0.6 * _a), 1.1, true)
	else:
		for i in 3:
			draw_circle(Vector2(at.x - 8 + i * 8, kd + 9), 1.3, Color(p, 0.55 * _a), true, -1.0, true)
	var words := "aground" if _ship.aground else ("deep water" if left > 15.0 else "%.1f m to spare" % maxf(left, 0.0))
	UiStyle.say(self, UiStyle.text(), Vector2(at.x, at.y + 54), words, 17, Color(col, _a), 0.5)
	var ls := str(_st.load_state)
	if ls == "":
		ls = "light" if _ship.load_tons < 4.0 else ("laden" if _ship.load_tons < 11.0 else "overloaded")
	UiStyle.say(self, UiStyle.fell_i(), Vector2(at.x, at.y + 71), "%s, draws %.1f m" % [NAMES.get(ls, ls.capitalize()), draft], 16, Color(UiStyle.AMBER if ls == "overloaded" else UiStyle.PAPER_DIM, _a), 0.5)

func _sail(at: Vector2) -> void:
	var p := UiStyle.PAPER
	var set_: float = clampf(_ship.sail_set, 0.0, 1.0)
	var base := at + Vector2(-14, 26)
	draw_line(base + Vector2(0, 8), base + Vector2(0, -62), Color(p, _a), 2.0, true)
	var whole := PackedVector2Array([base + Vector2(2, -58), base + Vector2(20, -44), base + Vector2(38, 0), base + Vector2(2, 0)])
	var out := whole.duplicate()
	out.append(whole[0])
	draw_polyline(out, Color(p, 0.4 * _a), 1.1, true)
	if set_ > 0.02:
		var h := 58.0 * set_
		var y := -h
		var x := 38.0 + (20.0 - 38.0) * minf(h, 44.0) / 44.0
		var shape := PackedVector2Array([base + Vector2(2, y), base + Vector2(x, y if h <= 44.0 else -44.0), base + Vector2(38, 0), base + Vector2(2, 0)])
		var flap := sin(Time.get_ticks_msec() * 0.03) * 2.5 if _st.luffing else 0.0
		shape[1].x += flap
		draw_colored_polygon(shape, Color(UiStyle.AMBER if _st.luffing else p, 0.72 * _a))
	for i in [1, 2]:
		draw_line(base + Vector2(2, -19.3 * i), base + Vector2(38.0 - 8.0 * i, -19.3 * i), Color(UiStyle.NIGHT, 0.6 * _a), 1.0, true)
	var knots := absf(_ship.speed) * 1.94
	UiStyle.say(self, UiStyle.fell(), at + Vector2(38, 2), "%d" % int(round(knots)), 36, Color(p, _a))
	UiStyle.say(self, UiStyle.fell_i(), at + Vector2(38, 19), "knots", 16, Color(UiStyle.PAPER_DIM, _a))
	var words: String = "Weighing anchor" if float(_st.get("weighing", -1.0)) >= 0.0 else "Anchored" if _ship.anchor_down else ("In irons, luffing" if _st.luffing and set_ > 0.05 else ["Bare masts", "Reefed", "Half sail", "Full sail"][clampi(int(ceil(set_ * 3.0 - 0.05)), 0, 3)])
	UiStyle.say(self, UiStyle.text(), at + Vector2(16, 52), words, 17, Color(UiStyle.AMBER if words.begins_with("In") else p, _a), 0.5)
	if Hud.num(_ship, "load_tons") >= 0.0 and _st.best_trim >= 0.0 and set_ > 0.05 and not _st.luffing:
		var off: float = _st.best_trim - _ship.sail_trim
		if absf(off) > 0.13:
			var x := at.x + 16.0 - 34.0
			x += UiStyle.key(self, Vector2(x, at.y + 66), UiStyle.key_name("trim_out" if off > 0.0 else "trim_in"), 12, Color(UiStyle.AMBER, _a)) + 6.0
			UiStyle.say(self, UiStyle.fell_i(), Vector2(x, at.y + 71), "let out" if off > 0.0 else "haul in", 16, Color(UiStyle.AMBER, _a))

## Standing at a gun: is she loaded, and how much powder is left for her.
func _gun(at: Vector2) -> void:
	var c := Hud.captain()
	var st := str(c.get("at_station")) if c else ""
	var guns = _ship.get("guns")
	if not guns is Dictionary or not (st.begins_with("gun") or st == "chaser"):
		return
	var g: Dictionary = guns.get(st, guns.get(st + "_p", {}))
	if g.is_empty():
		return
	var words := "Loaded" if g.get("loaded", false) else "Loading, %d s" % int(ceil(g.get("t", 0.0)))
	words += "  ·  powder for %d" % int(Hud.num(_ship, "powder"))
	var mid := size * 0.5
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2)
		UiStyle.line(self, mid + d * 9.0, mid + d * 19.0, Color(UiStyle.PAPER, 0.85 * _a), 1.6)
	UiStyle.say(self, UiStyle.text(), Vector2(at.x, mid.y + 48.0), words, 18, Color(UiStyle.PAPER if g.get("loaded", false) else UiStyle.AMBER, _a), 0.5)

func _damage(at: Vector2) -> void:
	var bad: Array = []
	var open := _ship.holes.filter(func(h): return not h.patched).size()
	if open > 0: bad.append(["hole", "Holed" if open == 1 else "Holed, %d places" % open])
	if _ship.flood_total() > 0.08: bad.append(["flood", "Water in the hold"])
	if Hud.num(_ship, "sail_damage") > 0.2: bad.append(["sail", "Sail torn"])
	if _ship.get("rudder_ok") != null and Hud.num(_ship, "rudder_ok") < 0.5: bad.append(["rudder", "Spare tiller" if _ship.get("rudder_jury") else "Rudder gone"])
	if _ship.get("mast_ok") != null and Hud.num(_ship, "mast_ok") < 0.5: bad.append(["mast", "Mast down"])
	_broken = not bad.is_empty()
	if bad.is_empty():
		return
	var f := UiStyle.text()
	var w := 0.0
	for b in bad: w += 30.0 + UiStyle.width(f, b[1], 16) + 20.0
	var x := at.x - (w - 20.0) * 0.5
	var y := at.y - R - 54.0
	for b in bad:
		var box := StyleBoxFlat.new()
		var bw := 30.0 + UiStyle.width(f, b[1], 16) + 10.0
		box.bg_color = Color(UiStyle.NIGHT, 0.6 * _a)
		box.set_corner_radius_all(3)
		draw_style_box(box, Rect2(x - 5, y - 13, bw, 26))
		load("res://ui/parts/tools.gd").icon(self, b[0], Vector2(x + 10, y), 0.8, Color(UiStyle.RUBRIC.lightened(0.15), _a))
		draw_string(f, Vector2(x + 26, y + 5.5), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.PAPER, _a))
		x += bw + 10.0
