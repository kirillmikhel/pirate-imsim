extends Control
## The morning after: a printed sheet that tells the night in words, from Game.facts. No score.
var hud: Hud
var _open := false
var _a := 0.0
var _t := 0.0
var _kind := ""
var _facts := {}
var _head := ""
var _paras: Array[String] = []
var _sheet: ColorRect
var _ink: Control
var _btn: Button
const SIZE := Vector2(1040, 676)
const TITLES := {"clean": "Nobody Saw a Thing", "known": "They Know Your Name", "hunted": "You Brought the Navy Home", "alone": "An Empty Place at the Table",
	"prisoner_dead": "The Channel Dies with Him", "fort": "Five O'Clock at the Fort"}

func _ready() -> void:
	_sheet = ColorRect.new()
	_sheet.size = SIZE
	_sheet.pivot_offset = SIZE * 0.5
	_sheet.material = UiStyle.paper_material()
	_sheet.material.set_shader_parameter("size", SIZE)
	_sheet.material.set_shader_parameter("seed", 11.0)
	_sheet.visible = false
	add_child(_sheet)
	_ink = Control.new()
	_ink.size = SIZE
	_ink.mouse_filter = MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_ink)
	_sheet.add_child(_ink)

func is_open() -> bool:
	return _open

func open(kind: String, facts: Dictionary) -> void:
	if _open:
		return
	_kind = kind
	_facts = facts
	_head = TITLES.get(kind, str(facts.get("title", "One Night at Sea")))
	_paras = story(kind, facts)
	_open = true
	_t = -2.2                                  # let the last moment be seen before the page turns
	if Sfx.music:
		Sfx.music.call("play_ending")

func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	if _t < 0.0:
		return
	if not _sheet.visible:
		_sheet.visible = true
		get_tree().paused = true
		Sfx.play_ui("ui_page", 1.0)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_buttons()
	_a = move_toward(_a, 1.0, delta * 1.4)
	var e := ease(_a, 0.3)
	_sheet.scale = Vector2.ONE * minf(size.x / 1280.0, size.y / 720.0)
	_sheet.position = size * 0.5 - SIZE * 0.5 + Vector2(0, (1.0 - e) * 80.0)
	_sheet.modulate.a = e
	_ink.queue_redraw()
	queue_redraw()

func skip() -> void:
	_t = 99.0
	_a = 1.0

func _input(e: InputEvent) -> void:
	if _open and _t > 0.4 and _t < 12.0 and (e is InputEventMouseButton or e is InputEventKey) and e.is_pressed() and not (e is InputEventMouseButton and _btn and _btn.get_global_rect().has_point(e.position)):
		skip()

func _buttons() -> void:
	_btn = load("res://ui/screens/word_button.gd").new()
	_btn.setup("Sail that night again", 24, true)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		_btn.add_theme_color_override(c, UiStyle.RUBRIC_INK)
	_btn.pressed.connect(func():
		Sfx.play_ui("ui_stamp")
		_open = false
		load("res://ui/screens/menu.gd").restart())
	_btn.size = Vector2(300, 40)
	_btn.position = Vector2(SIZE.x * 0.5 - 150, SIZE.y - 66)
	_sheet.add_child(_btn)
	_btn.grab_focus.call_deferred()

func _draw() -> void:
	if _a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NIGHT, 0.82 * _a))

func _draw_ink() -> void:
	var c := _ink
	var ink := UiStyle.INK
	var mid := SIZE.x * 0.5
	UiStyle.say(c, UiStyle.fell_i(), Vector2(mid, 56), "A True Relation of the Night, set down at %s" % _hour(), 19, UiStyle.INK_SOFT, 0.5, 0)
	UiStyle.say(c, UiStyle.fell(), Vector2(mid, 108), _head, 54, ink, 0.5, 0)
	UiStyle.rule(c, Vector2(64, 130), SIZE.x - 128, ink)
	var top := 166.0
	var bottom := SIZE.y - 84.0
	var col_w := (SIZE.x - 128.0 - 44.0) * 0.5
	for px in [21, 20, 19, 18, 17, 16]:
		if _typeset(px, col_w, top, bottom, false) or px == 16:
			_typeset(px, col_w, top, bottom, true)
			break
	c.draw_line(Vector2(mid, top - 14), Vector2(mid, bottom - 4), Color(ink, 0.35), 1.0, true)

## Sets the text in two columns. Returns false when it does not fit; draws only when asked.
func _typeset(px: int, w: float, top: float, bottom: float, really: bool) -> bool:
	var f := UiStyle.fell()
	var lead := px * 1.28
	var rows: Array = []                     # [text, x, para, last]
	for i in _paras.size():
		var indent := 0.0
		var words: PackedStringArray = _paras[i].split(" ")
		var row := ""
		var n := 0
		if i > 0:
			indent = px * 1.1
		var first := i == 0
		var cap_w := 0.0
		if first and words.size() > 0:
			cap_w = UiStyle.width(f, words[0][0], int(lead * 3.0)) + 6.0
			words[0] = words[0].substr(1)
		for word in words:
			var t := (row + " " + word).strip_edges()
			var room := w - (cap_w if first and n < 2 else 0.0) - (indent if n == 0 else 0.0)
			if row != "" and UiStyle.width(f, t, px) > room:
				rows.append([row, (cap_w if first and n < 2 else 0.0) + (indent if n == 0 else 0.0), i, false, room])
				row = word
				n += 1
			else:
				row = t
		rows.append([row, (cap_w if first and n < 2 else 0.0) + (indent if n == 0 else 0.0), i, true, 0.0])
	var per := int((bottom - top) / lead)
	if rows.size() > per * 2:
		if not really:
			return false
	if not really:
		return true
	var split := mini(per, int(ceil(rows.size() * 0.5)))
	for r in rows.size():
		var column := 0 if r < split else 1
		var y := top + px + (r - split * column) * lead
		var a := clampf((_t - 0.5 - r * 0.16) * 2.2, 0.0, 1.0)
		if a <= 0.0 or y > bottom + lead:
			continue
		var at := Vector2(64.0 + column * (w + 44.0) + rows[r][1], y)
		if r == 0:
			_ink.draw_string(f, Vector2(64, y + lead * 1.02), _paras[0][0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(lead * 2.75), Color(UiStyle.RUBRIC_INK, a))
		_justify(f, at, rows[r][0], px, rows[r][4], Color(UiStyle.INK, a))
	return true

func _hour() -> String:
	var w: String = load("res://ui/parts/notes.gd").hour_words()
	return w[0].to_lower() + w.substr(1)

func _justify(f: Font, at: Vector2, s: String, px: int, w: float, col: Color) -> void:
	var words := s.split(" ")
	var gap := UiStyle.width(f, " ", px)
	if w > 0.0 and words.size() > 1:
		var used := 0.0
		for q in words: used += UiStyle.width(f, q, px)
		gap = clampf((w - used) / (words.size() - 1), gap * 0.8, gap * 2.6)
	for q in words:
		_ink.draw_string(f, at, q, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		at.x += UiStyle.width(f, q, px) + gap

# --- the telling -------------------------------------------------------------------
static func count(n: int) -> String:
	return ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"][n] if n <= 12 else str(n)

static func names(list: Array) -> String:
	if list.is_empty(): return ""
	if list.size() == 1: return str(list[0])
	return ", ".join(list.slice(0, -1).map(func(x): return str(x))) + " and " + str(list[-1])

## A list whose items have commas of their own.
static func _list(items: Array) -> String:
	return str(items[0]) if items.size() == 1 else ", ".join(items.slice(0, -1)) + ", and " + str(items[-1])

static func cap(s: String) -> String:
	return s[0].to_upper() + s.substr(1) if s != "" else s

static func story(kind: String, f: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var who := str(f.get("prisoner_name", "the prisoner"))
	var killed: Array = f.get("killed", []) if f.get("killed") is Array else []
	var stunned: Array = f.get("stunned", []) if f.get("stunned") is Array else []
	var seen: Array = f.get("seen_by", []) if f.get("seen_by") is Array else []
	var reports: Array = f.get("reports", []) if f.get("reports") is Array else []
	var alarm: bool = f.get("alarm", false)
	var chased: bool = f.get("chased", false)
	# what became of the man you came for
	match str(f.get("prisoner", "")):
		"free": out.append("%s went over the side of a prison ship in the dark and came ashore at the free port before the day did. At the fort they had already swept the yard for him." % who)
		"dead": out.append("%s did not live to see the morning. He was the only man who knew the channel by heart, and he had never told it to paper." % who)
		"fort": out.append("At five the boat came out for %s, as it was always going to. He looked twice at the sea on the way in. Nobody was on it." % who)
		"left": out.append("You came home and %s did not. The lamp over his cage was still burning when you last looked back." % who)
		"adrift": out.append("%s was out of his cage, and then he was out of your sight. Somewhere behind you a man who draws charts is reading the stars without one." % who)
		_: out.append("The night is over, and the sea has kept most of what happened in it.")
	# who saw
	var alive: Array = seen.filter(func(s): return s is Dictionary and s.get("alive", true))
	if seen.is_empty() and not alarm:
		out.append("No one aboard could say who had been there. The watch swore to a quiet night, and believed it.")
	elif not reports.is_empty():
		out.append("Word of you got ashore. It is written in a clerk's round hand: %s. It will be in every port by the end of the week." % _likeness(seen, reports))
	elif alive.is_empty() and not seen.is_empty():
		out.append("%s saw you, and did not live to say so. The navy has a hole in its books this morning, and will come looking for the shape of it." % cap(names(seen.map(func(s): return s.who))))
	elif not alive.is_empty():
		out.append("%s saw %s, and will tell it for years. No officer has it on paper yet." % [cap(names(alive.slice(0, 3).map(func(s): return s.who))), _likeness(alive, [])])
	if alarm and kind != "fort":
		out.append("The bell was rung in earnest, and they heard it at the navy base.")
	# what it cost them
	if not killed.is_empty():
		out.append("%s %s dead. %s" % [cap(names(killed)) if killed.size() <= 4 else cap(count(killed.size())) + " of the prison ship's men", "is" if killed.size() == 1 else "are", "Somebody will have to write to the family." if killed.size() == 1 else "The next crew you meet will have heard, and will fight harder for it."])
	elif not stunned.is_empty():
		out.append("%s woke with a sore head and a story. You could have done worse to %s, and they know it." % [cap(names(stunned)) if stunned.size() <= 3 else cap(count(stunned.size())) + " men", "him" if stunned.size() == 1 else "them"])
	elif kind in ["clean", "known", "hunted"]:
		out.append("Nobody was hurt. That is rarer than silver.")
	# the way home
	var vessel := str(f.get("vessel", ""))
	var sloop := str(f.get("sloop", ""))
	var way := ""
	if f.get("navy_behind", false):
		way = "The frigate followed you to the harbour mouth and lies there now, with her ports open. The free port has let its lamps go out, one window after another."
	elif chased:
		way = "The frigate hunted you down the wind and across it, and lost you. She has gone home with whatever her lookout could read."
	if sloop == "sunk":
		way += (" " if way else "") + "Your ship is on the bottom, with everything in her. The wreck will keep."
	elif sloop == "taken by the navy":
		way += (" " if way else "") + "Your ship has a navy crew aboard tonight. You know every plank of her, which they do not."
	elif sloop == "left behind":
		way += (" " if way else "") + "You came in aboard %s. Your own ship is still out there, waiting to be fetched." % (vessel if vessel != "" else "another boat")
	if way != "":
		out.append(way)
	var times := int(f.get("captures", 0))
	if times > 0 and kind != "fort":
		out.append("They had you in irons %s, and could not keep you." % ("once" if times == 1 else count(times) + " times"))
	for n in f.get("notes", []):
		out.append(str(n))
	out.append_array(_crew(f))
	var secret := str(f.get("secret", ""))
	if secret != "":
		out.append("And this, which is worth more than the cargo. " + secret)
	out.append({"clean": "The silver ship is still at anchor under the fort. Nobody there has any reason to think of you.", "known": "The silver ship is still at anchor under the fort. They will know your sail when they see it.",
		"hunted": "The silver ship is still at anchor. You will want a new sail, a new name, and another harbour.", "alone": "The silver ship is still at anchor. So is the question of what you will tell the crew.",
		"prisoner_dead": "The silver ship is still at anchor. There must be another way in under those guns.", "fort": "The silver ship is still at anchor under the fort, and now the fort has him too."}.get(kind, "The silver ship is still at anchor."))
	return out

static func _likeness(seen: Array, reports: Array) -> String:
	var who := "somebody, moving fast"
	var bits: Array = []
	var t := {}
	for s in seen:
		if s is Dictionary and s.get("traits") is Dictionary:
			t.merge(s.traits, false)
	var clothes := str(t.get("clothes", ""))
	if clothes in ["navy", "officer"]: who = "a stranger in a navy coat"
	elif clothes != "": who = "a captain in no uniform"
	if t.get("weapon", false): who += " with a blade out"
	if t.get("face", false): bits.append("near enough to know the face again")
	for r in reports:
		if r is Dictionary and r.get("traits") is Dictionary and r.traits.has("hull"):
			bits.append("off a black sloop" if str(r.traits.hull).contains("black") else "off a sloop")
			if str(r.traits.get("name", "")) != "": bits.append("her name read from the stern")
			break
	return ", ".join([who] + bits)

static func _crew(f: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var state: Dictionary = f.get("crew_state", {}) if f.get("crew_state") is Dictionary else {}
	var promises: Dictionary = f.get("promises", {}) if f.get("promises") is Dictionary else {}
	if state.is_empty():
		return out
	var home: Array = []
	var bits: Array = []
	for id in state:
		var s := str(state[id])
		if s == "home with you": home.append(id)
		elif s == "dead": bits.append("The %s is dead, and it was your night." % id)
		elif s == "in navy hands": bits.append("The %s is in navy hands, and knows your name, your ship and your harbour." % id)
		else: bits.append("The %s was left behind and is waiting, with less faith each hour." % id)
	if home.size() == state.size():
		bits.append("All four of your people came home.")
	elif not home.is_empty():
		bits.append("Home with you: the %s." % names(home).replace(", ", ", the ").replace(" and ", " and the "))
	var kept: Array = []
	var broken: Array = []
	for id in promises:
		if state.get(id, "") == "dead":
			continue
		(kept if promises[id].get("kept", false) else broken).append("the %s %s" % [id, promises[id].get("promise", "")])
	if not promises.is_empty():
		if broken.is_empty(): bits.append("Every promise you made them was kept.")
		else:
			bits.append("You had promised %s. %s." % [_list(broken), "They have not forgotten" if kept.is_empty() else "That one is still owed" if broken.size() == 1 else "Those are still owed"])
	out.append(" ".join(bits))
	return out
