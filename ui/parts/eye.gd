extends Control
## One small sign for how easily you are seen and heard: an eye that opens with the light on you,
## and ripples either side of it for the noise you make.
var hud: Hud
var _open := 0.0
var _noise := 0.0
var _show := 0.0
var _hp := 0.0
var _breath := 0.0

func _process(delta: float) -> void:
	var c := Hud.captain()
	if c == null:
		return
	var v := Hud.num(c, "visibility", c.exposure() if c.has_method("exposure") else Sim.light_at(c.chest()))
	_open = lerpf(_open, v, 1.0 - exp(-delta * 7.0))
	_noise = maxf(Hud.num(c, "noise_level"), _noise - delta * 1.4)
	var station: bool = str(c.get("at_station")) != ""
	var want := 0.0 if station else (1.0 if c.sneaking or c.ship == null or c.ship != Game.player_ship or _enemy_near(c) else 0.0)
	_show = move_toward(_show, want, delta * 2.0)
	_hp = move_toward(_hp, 1.0 if c.health < 99.0 else 0.0, delta * (3.0 if c.health < 99.0 else 0.6))
	_breath = move_toward(_breath, 1.0 if Hud.num(c, "breath", 1.0) < 0.98 else 0.0, delta * 3.0)
	queue_redraw()

var _near := false
var _next := 0.0
func _enemy_near(c: Captain) -> bool:
	_next -= get_process_delta_time()
	if _next <= 0.0:
		_next = 0.5
		_near = false
		for p in get_tree().get_nodes_in_group("person"):
			if p.faction == "navy" and not p.dead and p.global_position.distance_to(c.global_position) < 45.0:
				_near = true
	return _near

func _draw() -> void:
	var c := Hud.captain()
	if c == null:
		return
	var at := Vector2(size.x * 0.5, size.y - 46.0)
	if _show > 0.01:
		_draw_eye(at, _show)
		for side in [-1.0, 1.0]:
			for i in 4:
				var lit := clampf(_noise * 4.4 - i, 0.0, 1.0)
				if lit <= 0.02:
					continue
				var r := 38.0 + i * 9.0
				var mid := 0.0 if side > 0 else PI
				UiStyle.arc(self, at, r, mid - 0.30 - i * 0.02, mid + 0.30 + i * 0.02, Color(UiStyle.PAPER.lerp(UiStyle.AMBER, i / 3.0), lit * _show * 0.95), 2.2)
	if _hp > 0.01:
		_bar(Vector2(at.x - 70, size.y - 18), 140, c.health / 100.0, Color(UiStyle.RUBRIC, _hp), _hp)
	if _breath > 0.01:
		_bar(Vector2(at.x - 70, size.y - 80), 140, Hud.num(c, "breath", 1.0), Color(UiStyle.SEA, _breath), _breath)

func _draw_eye(at: Vector2, a: float) -> void:
	var w := 25.0
	var h := lerpf(1.6, 15.0, clampf(_open * 1.15, 0.0, 1.0))
	var col := UiStyle.PAPER_DIM.lerp(UiStyle.STRAW, smoothstep(0.1, 0.45, _open)).lerp(UiStyle.AMBER, smoothstep(0.45, 0.85, _open))
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		var x := lerpf(-w, w, t)
		var y := sin(t * PI)
		up.append(at + Vector2(x, -h * pow(y, 0.9)))
		down.append(at + Vector2(x, h * 0.85 * pow(y, 0.9)))
	var lens := up.duplicate()
	for i in range(19, 0, -1):
		lens.append(down[i])
	if h > 2.5:
		draw_colored_polygon(lens, Color(UiStyle.NIGHT, 0.5 * a))
	for l in [up, down]:
		draw_polyline(l, Color(UiStyle.NIGHT, 0.45 * a), 4.5, true)
	# the iris is cut off by the lids
	var r := minf(8.5, 40.0)
	var iris := PackedVector2Array()
	for i in 24:
		var p := Vector2.from_angle(TAU * i / 24.0) * r
		var lim := h * pow(sin((p.x + w) / (2 * w) * PI), 0.9)
		p.y = clampf(p.y, -lim, lim * 0.85)
		iris.append(at + p)
	if h > 3.0:
		draw_colored_polygon(iris, Color(col, a * 0.95))
		if h > 6.0:
			draw_circle(at, 3.2, Color(UiStyle.NIGHT, a * 0.9), true, -1.0, true)
	for l in [up, down]:
		draw_polyline(l, Color(col, a), 1.8, true)
	if h > 5.0:                          # lashes, engraver's fashion
		for i in 5:
			var t := 0.18 + 0.16 * i
			var p := up[int(t * 20)]
			var d := Vector2((t - 0.5) * 1.3, -1.0).normalized()
			draw_line(p + d * 2.0, p + d * (4.0 + h * 0.22), Color(col, a * 0.75), 1.2, true)

func _bar(at: Vector2, w: float, v: float, col: Color, a: float) -> void:
	draw_line(at - Vector2(2, 0), at + Vector2(w + 2, 0), Color(UiStyle.NIGHT, 0.6 * a), 7.0, true)
	draw_line(at, at + Vector2(w, 0), Color(UiStyle.PAPER, 0.22 * a), 3.0, true)
	draw_line(at, at + Vector2(w * clampf(v, 0.0, 1.0), 0), col, 3.0, true)
