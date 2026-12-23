extends Control
## What was said, by whom, from where. Up to three lines, each stays as long as it takes to read.
var hud: Hud
var _lines: Array = []          ## {speaker, text, node, left, a, rows}
const SIZE := 22

func _ready() -> void:
	Game.subtitle.connect(_on_subtitle)

## How much of a line reaches the captain, 0..1. Same rule as every ear in the game: distance, walls, doors.
func _heard(node: Node3D) -> float:
	var c := Hud.captain()
	if node == null or c == null or node == c:
		return 1.0
	var ev := {"pos": node.global_position, "loud": Sim.LOUD.get(Game.say_kind, 12.0) * 1.7 + 3.0, "ship": Ship.containing(node.global_position)}
	return Sim.hearing(ev, c.eye(), c.ship)

## Through a deck or from far off only some of the words arrive. Move closer to hear the rest.
static func _broken(words: String, share: float) -> String:
	var out := PackedStringArray()
	var gap := false
	for w in words.split(" "):
		if float(hash(w + words) % 100) / 100.0 < share:
			out.append(w)
			gap = false
		elif not gap:
			out.append("…")
			gap = true
	return " ".join(out)

func _on_subtitle(speaker: String, words: String, node: Node3D) -> void:
	var h := _heard(node)
	if h <= 0.0:
		return
	if h < 0.3:
		words = _broken(words, 0.25 + h * 2.0)
	for l in _lines:
		if l.speaker == speaker and speaker != "":
			l.left = minf(l.left, 0.25)          # nobody speaks over themselves
	_lines.append({"speaker": speaker, "text": words, "node": node, "left": clampf(1.6 + words.length() * 0.062, 2.4, 9.0), "a": 0.0, "rows": _wrap(words)})
	while _lines.size() > (2 if hud.parts.helm.active() else 3):
		_lines.pop_front()

func clear() -> void:
	_lines.clear()

func _wrap(words: String) -> PackedStringArray:
	var rows := PackedStringArray()
	var row := ""
	var limit := minf(760.0, size.x * 0.62)
	for w in words.split(" "):
		var t := (row + " " + w).strip_edges()
		if UiStyle.width(UiStyle.text(), t, SIZE) > limit and row != "":
			rows.append(row)
			row = w
		else:
			row = t
	rows.append(row)
	return rows

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	for i in range(_lines.size() - 1, -1, -1):
		var l: Dictionary = _lines[i]
		l.left -= delta
		l.a = move_toward(l.a, 1.0 if l.left > 0.0 else 0.0, delta * 5.0)
		if l.left <= 0.0 and l.a <= 0.0:
			_lines.remove_at(i)
	queue_redraw()

func _draw() -> void:
	var c := Hud.captain()
	var y: float = size.y - (92.0 + hud.parts.helm.height() + hud.parts.parley.height())
	for i in range(_lines.size() - 1, -1, -1):
		var l: Dictionary = _lines[i]
		var node: Node3D = l.node if is_instance_valid(l.node) else null
		var rows: PackedStringArray = l.rows
		y -= 27.0 * (rows.size() - 1)
		for r in rows.size():
			UiStyle.say(self, UiStyle.text(), Vector2(size.x * 0.5, y + 27.0 * r), rows[r], SIZE, Color(UiStyle.PAPER, l.a), 0.5, 6)
		y -= 25.0
		if l.speaker != "":
			var col := UiStyle.PAPER_DIM
			if node is Person:
				var aw := node.get("awareness") as Awareness
				if node.faction == "crew": col = UiStyle.SEA
				elif node.faction == "prisoner": col = UiStyle.STRAW
				elif aw: col = UiStyle.LADDER[aw.level] if aw.level > 0 else UiStyle.PAPER_DIM
			var tail := ""
			var d := 0.0
			if node and c and node != c:
				d = node.global_position.distance_to(c.global_position)
				tail = "%d m" % int(round(d))
			var f := UiStyle.fell_sc()
			var w := UiStyle.width(f, l.speaker, 18) + (30.0 + UiStyle.width(UiStyle.text(), tail, 15) if d > 4.0 else 0.0)
			var x := size.x * 0.5 - w * 0.5
			UiStyle.say(self, f, Vector2(x, y), l.speaker, 18, Color(col, l.a))
			if d > 4.0:
				x += UiStyle.width(f, l.speaker, 18) + 15.0
				_arrow(Vector2(x, y - 5.0), node.global_position, Color(col, l.a))
				UiStyle.say(self, UiStyle.text(), Vector2(x + 13.0, y - 0.5), tail, 15, Color(col, l.a * 0.85))
			y -= 30.0

## Points the way to turn: up = straight ahead.
func _arrow(at: Vector2, world: Vector3, col: Color) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var v := cam.global_basis.inverse() * (world - cam.global_position)
	var d := Vector2(v.x, v.z).normalized()
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([at + d * 8.0, at - d * 5.0 + n * 5.0, at - d * 2.0, at - d * 5.0 - n * 5.0]), col)
