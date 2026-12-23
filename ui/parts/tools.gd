extends Control
## The strip of tools, bottom right. It shows itself when you change hands, then only the thing you hold remains.
var hud: Hud
const LABEL := {"lantern": "Lantern", "hook": "Hook and line", "powder": "Powder flask", "cutlass": "Cutlass", "pistol": "Pistol", "rum": "Rum"}
const IDS := ["lantern", "hook", "powder", "cutlass", "pistol", "rum"]
var _show := 0.0
var _left := 0.0
var _last := "none"

func _process(delta: float) -> void:
	var c := Hud.captain()
	if c == null:
		return
	var t := str(c.get("tool"))
	if t != _last:
		_last = t
		_left = 2.6
		Sfx.play_ui("ui_tick", 0.5)
	_left -= delta
	_show = move_toward(_show, 1.0 if _left > 0.0 else 0.0, delta * 4.0)
	queue_redraw()

func flash(seconds := 3.0) -> void:
	_left = seconds

func _count(c: Captain, id: String) -> int:
	match id:
		"pistol": return int(c.items.get("shot", 0)) if c.items.get("pistol", 0) else -1
		"powder": return int(Hud.num(c, "powder_charges", c.items.get("powder", 0)))
	return int(c.items.get(id, 0)) - (0 if id == "rum" else 1)

func _draw() -> void:
	var c := Hud.captain()
	if c == null or not c.get("items") is Dictionary or str(c.get("at_station")) != "":
		return
	var y := size.y - 50.0
	var x := size.x - 62.0
	for i in range(IDS.size() - 1, -1, -1):
		var id: String = IDS[i]
		var held := id == _last
		var own: bool = c.items.get(id, 0) > 0 or id == _last
		var a := _show if not held else maxf(_show, 0.9)
		var at := Vector2(lerpf(size.x - 62.0, x, ease(_show, 0.4)) if held else x, y)
		x -= 58.0
		if a <= 0.01:
			continue
		var col := Color(UiStyle.STRAW if held else UiStyle.PAPER, a * (1.0 if held else (0.75 if own else 0.22)))
		draw_circle(at, 23.0, Color(UiStyle.NIGHT, (0.55 if held else 0.38) * a), true, -1.0, true)
		draw_arc(at, 23.0, 0, TAU, 48, Color(col, col.a * (0.9 if held else 0.3)), 1.4, true)
		icon(self, id, at, 1.0, col)
		var n := _count(c, id)
		if own and (n > 0 or id in ["pistol", "powder", "rum"]):
			UiStyle.say(self, UiStyle.bold(), at + Vector2(16, 21), str(maxi(n, 0)), 15, Color(UiStyle.PAPER if n > 0 else UiStyle.RUBRIC, a), 0.5)
		if _show > 0.05:
			UiStyle.say(self, UiStyle.bold(), at + Vector2(0, -29), str(i + 1), 13, Color(UiStyle.PAPER_DIM, _show * 0.9), 0.5)
		if held and id == "pistol":
			var r := Hud.num(c, "reload_progress", 1.0)
			if r < 1.0:
				draw_arc(at, 23.0, -PI / 2, -PI / 2 + TAU * r, 40, Color(UiStyle.AMBER, a), 3.0, true)
		if held and _show > 0.05:
			UiStyle.say(self, UiStyle.fell_i(), Vector2(size.x - 38, y - 48), LABEL[id], 18, Color(UiStyle.PAPER, _show), 1.0)

## Small engraved signs, drawn in a 24 px circle.
static func icon(c: CanvasItem, id: String, at: Vector2, s: float, col: Color) -> void:
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * s
	var ln := func(pts: Array, w := 1.7) -> void:
		var v := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			v.append(at + Vector2(pts[i], pts[i + 1]) * s)
		c.draw_polyline(v, col, w * s, true)
	match id:
		"lantern":
			ln.call([-5, 9, 5, 9, 5, -4, 2, -8, -2, -8, -5, -4, -5, 9])
			c.draw_arc(p.call(0, -10), 3.2 * s, PI, TAU, 12, col, 1.6 * s, true)
			c.draw_colored_polygon(PackedVector2Array([p.call(0, -4), p.call(2.6, 2), p.call(0, 5.5), p.call(-2.6, 2)]), col)
		"hook":
			ln.call([0, 11, 0, -3])
			for d in [-1.0, 1.0]:
				ln.call([0, 1, 5 * d, -1, 8 * d, -7])
				ln.call([8 * d, -7, 5 * d, -5])
			ln.call([0, -3, 0, -10])
			c.draw_arc(p.call(0, 10), 2.4 * s, 0, TAU, 14, col, 1.5 * s, true)
		"powder":
			ln.call([-2, -10, 2, -10, 2, -5, 7, 3, 5, 9, -5, 9, -7, 3, -2, -5, -2, -10])
			for q in [[-2, 4], [2, 5], [0, 1]]:
				c.draw_circle(p.call(q[0], q[1]), 1.2 * s, col, true, -1.0, true)
		"cutlass":
			ln.call([-9, 9, -5, 5])
			ln.call([-7, 3, -3, 7], 2.2)
			ln.call([-5, 5, 2, -1, 7, -7, 9, -10, 9, -5, 5, 1, -2, 7])
		"pistol":
			ln.call([10, -6, -4, -6, -8, -3, -10, 5, -7, 7, -4, 0, 1, -1, 10, -3, 10, -6])
			ln.call([-3, -6, -5, -10])
			c.draw_arc(p.call(-1, 1), 2.5 * s, 0, PI, 12, col, 1.4 * s, true)
		"rum":
			ln.call([-2, -11, 2, -11, 2, -5, 5, -1, 5, 10, -5, 10, -5, -1, -2, -5, -2, -11])
			ln.call([-5, 3, 5, 3])
		"sail":
			ln.call([-7, 9, -7, -10])
			ln.call([-7, -9, 8, 5, -7, 5])
			ln.call([-1, -3, 2, 1, -1, 5], 1.3)
		"rudder":
			ln.call([-3, -10, -3, 10, 5, 10, 5, 0, -3, -4])
		"mast":
			ln.call([0, 10, 0, 1, 7, -8])
			ln.call([-7, -2, 6, 1], 1.4)
		"hole":
			ln.call([-8, -2, -4, -6, -2, -3, 2, -7, 4, -2, 8, 0, 4, 3, 5, 7, 0, 4, -4, 7, -4, 2, -8, -2])
		"flood":
			for i in 3:
				ln.call([-9, -4 + i * 5, -5, -6 + i * 5, -1, -4 + i * 5, 3, -6 + i * 5, 8, -4 + i * 5], 1.6)
