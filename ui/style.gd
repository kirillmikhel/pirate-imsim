class_name UiStyle extends RefCounted
## One look for everything: a 1720s printed sheet on paper, and quiet paper-coloured lettering over the night.
const PAPER := Color("ece0c8")
const PAPER_DIM := Color("b9ae98")
const INK := Color("231d1a")
const INK_SOFT := Color("5c5046")
const RUBRIC := Color("d9482f")           ## printer's red: danger, and nothing else
const RUBRIC_INK := Color("9c2c1c")
const AMBER := Color("eca23a")
const STRAW := Color("f3dc96")
const SEA := Color("9cc3cc")
const NIGHT := Color("0a0f15")
const LADDER := [Color("ece0c8"), Color("f3dc96"), Color("eca23a"), Color("e5492f")]

static var _fonts := {}

static func _font(file: String) -> Font:
	if not _fonts.has(file):
		_fonts[file] = load("res://ui/fonts/%s.woff2" % file)
	return _fonts[file]
static func fell() -> Font: return _font("fell")
static func fell_i() -> Font: return _font("fell_italic")
static func fell_sc() -> Font: return _font("fell_sc")
static func text() -> Font: return _font("text")
static func bold() -> Font: return _font("text_bold")
static func text_i() -> Font: return _font("text_italic")

static func spaced(base: Font, px: int) -> Font:
	var key := "%s+%d" % [base.resource_path, px]
	if not _fonts.has(key):
		var v := FontVariation.new()
		v.base_font = base
		v.spacing_glyph = px
		_fonts[key] = v
	return _fonts[key]

static func width(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Lettering over the world: a soft dark edge instead of a box. `align` 0 left, 0.5 centre, 1 right.
static func say(c: CanvasItem, f: Font, at: Vector2, s: String, size: int, col: Color, align := 0.0, edge := 5) -> void:
	at.x -= width(f, s, size) * align
	if edge > 0:
		c.draw_string_outline(f, at + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, Color(NIGHT, 0.55 * col.a))
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.5, edge := true) -> void:
	if edge:
		c.draw_line(a, b, Color(NIGHT, 0.45 * col.a), w + 2.5, true)
	c.draw_line(a, b, col, w, true)

static func arc(c: CanvasItem, at: Vector2, r: float, a0: float, a1: float, col: Color, w := 1.5, edge := true) -> void:
	var n := clampi(int(absf(a1 - a0) * r * 0.35), 6, 64)
	if edge:
		c.draw_arc(at, r, a0, a1, n, Color(NIGHT, 0.45 * col.a), w + 2.5, true)
	c.draw_arc(at, r, a0, a1, n, col, w, true)

static func poly(c: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	c.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, col, 1.0, true)

## A key cap. Returns its width.
static func key(c: CanvasItem, at: Vector2, name: String, size := 15, col := PAPER, ink := false) -> float:
	var f := bold()
	var w := maxf(size * 1.55, width(f, name, size) + size * 0.8)
	var h := size * 1.55
	var box := StyleBoxFlat.new()
	box.bg_color = Color(NIGHT, 0.5 * col.a) if not ink else Color(0, 0, 0, 0)
	box.border_color = col
	box.set_border_width_all(1)
	box.border_width_bottom = 2
	box.set_corner_radius_all(4)
	box.anti_aliasing = true
	c.draw_style_box(box, Rect2(at.x, at.y - h * 0.5, w, h))
	c.draw_string(f, Vector2(at.x + (w - width(f, name, size)) * 0.5, at.y + size * 0.34), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

## Printer's rule: a thick and a thin line with a small lozenge.
static func rule(c: CanvasItem, a: Vector2, w: float, col: Color, lozenge := true) -> void:
	if not lozenge:
		c.draw_line(a, a + Vector2(w, 0), col, 1.0, true)
		return
	var m := a.x + w * 0.5
	c.draw_line(a, Vector2(m - 10, a.y), col, 1.2, true)
	c.draw_line(Vector2(m + 10, a.y), a + Vector2(w, 0), col, 1.2, true)
	poly(c, PackedVector2Array([Vector2(m - 5, a.y), Vector2(m, a.y - 3.5), Vector2(m + 5, a.y), Vector2(m, a.y + 3.5)]), col)

static func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return {"Escape": "Esc", "Control": "Ctrl"}.get(OS.get_keycode_string(e.physical_keycode), OS.get_keycode_string(e.physical_keycode))
		if e is InputEventMouseButton:
			return {1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel", 5: "Wheel"}.get(e.button_index, "Mouse")
	return "?"

## A sheet of old paper with a deckled edge. `light` 0..1 dims it when there is no lamp to read by.
static func paper_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/paper.gdshader")
	return m

## Compass points for speech: "to the north-west".
static func bearing(dir: Vector3) -> String:
	var a := fposmod(rad_to_deg(atan2(dir.x, -dir.z)) + 22.5, 360.0)
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(a / 45.0)]
