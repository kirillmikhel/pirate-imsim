extends Control
## Who is becoming aware of you, and what you can hear but not see.
var hud: Hud
var _shown := {}                 ## Person or Ship -> {a, level, meter, pulse, seen}
var _sounds: Array = []          ## {pos, ship, local, kind, age, strength}
var _scan := 0.0
const ICON := {"step": "feet", "run": "feet", "sneak": "feet", "land": "feet", "voice": "voice", "shout": "voice", "whistle": "voice", "talk": "voice"}

func _ready() -> void:
	Sim.noise.connect(_heard)

func _process(delta: float) -> void:
	var c := Hud.captain()
	if c == null:
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.12
		for p in get_tree().get_nodes_in_group("person"):
			var a := p.get("awareness") as Awareness
			if a == null or p == c or p.faction == "crew" or p.faction == "prisoner":
				continue
			var reach := 90.0 if a.level >= Awareness.SEARCHING else 55.0
			if p.can_act() and (a.meter > 0.12 or a.level > 0) and p.global_position.distance_to(c.global_position) < reach:
				_track(p, a)
		for s in Ship.all:
			var h := Hud.hunter_of(s)
			if h and s != Game.player_ship and (h.meter > 0.12 or h.level > 0) and s.global_position.distance_to(c.global_position) < 900.0:
				_track(s, h)
	for k in _shown.keys():
		var m: Dictionary = _shown[k]
		var alive: bool = is_instance_valid(k) and k.is_inside_tree()
		var a: Awareness = m.aware
		var on: bool = alive and (a.meter > 0.12 or a.level > 0) and (k is Ship or k.can_act())
		m.a = move_toward(m.a, 1.0 if on else 0.0, delta * 3.0)
		m.pulse = maxf(0.0, m.pulse - delta * 1.6)
		if alive and a.level != m.level:
			if a.level > m.level:
				m.pulse = 1.0
				Sfx.play_ui("notice_" + Awareness.NAMES[a.level], 0.8 if k is Ship or a.level == 3 else 0.55)
			m.level = a.level
		if m.a <= 0.0 or not alive:
			_shown.erase(k)
	for i in range(_sounds.size() - 1, -1, -1):
		_sounds[i].age += delta
		if _sounds[i].age > 1.5:
			_sounds.remove_at(i)
	queue_redraw()

func _track(k: Node3D, a: Awareness) -> void:
	if not _shown.has(k):
		_shown[k] = {"a": 0.0, "level": 0, "pulse": 0.0, "aware": a}

func _heard(ev: Dictionary) -> void:
	var c := Hud.captain()
	if c == null or not ICON.has(ev.kind) or ev.source == c:
		return
	var who: Node = ev.source if is_instance_valid(ev.source) else null
	if who is Person and (who.faction == "crew" or Hud.in_sight(who)):
		return
	var strength := Sim.hearing(ev, c.eye(), c.ship)
	if strength < 0.04:
		return
	for s in _sounds:               # one walker leaves one mark, refreshed
		if s.who == who and who != null and s.icon == ICON[ev.kind]:
			s.age = minf(s.age, 0.25)
			s.pos = ev.pos
			s.strength = strength
			return
	_sounds.append({"pos": ev.pos, "icon": ICON[ev.kind], "age": 0.0, "strength": strength, "who": who})
	if _sounds.size() > 7:
		_sounds.pop_front()

func _draw() -> void:
	for s in _sounds:
		_draw_sound(s)
	# the worst first; a crowd in one direction shares one mark
	var keys: Array = _shown.keys().filter(func(k): return is_instance_valid(k))
	keys.sort_custom(func(a, b): return _shown[a].aware.meter > _shown[b].aware.meter)
	var c := Hud.captain()
	var inside: bool = c != null and c.ship != null and c.ship.is_indoors(c.global_position)
	var taken: Array[Vector2] = []
	for k in keys:
		var lvl: int = _shown[k].aware.level
		var seen: bool = not inside if k is Ship else Hud.in_sight(k)
		if not seen and lvl < (Awareness.HOSTILE if k is Ship else Awareness.SEARCHING):
			continue                  # what you cannot see and is not after you is not worth a mark
		var s := hud.project(k.global_position + Vector3.UP * (2.15 if k is Person else 15.0))
		if (not s.on or not seen) and taken.any(func(q): return q.distance_to(s.pos) < 46.0):
			continue
		taken.append(s.pos)
		_draw_mark(k, _shown[k], s, seen)

func _draw_mark(k: Node3D, m: Dictionary, s: Dictionary, seen: bool) -> void:
	var a: Awareness = m.aware
	var alpha: float = m.a * (1.0 if seen or not s.on else 0.55)
	var lvl: int = a.level
	var col: Color = UiStyle.LADDER[lvl if lvl > 0 else 1]
	var fill := clampf(a.meter - lvl, 0.0, 1.0) if lvl < 3 else 1.0
	var next: Color = UiStyle.LADDER[mini(lvl + 1, 3)]
	var r: float = (13.0 if lvl < 2 else 15.0) + 9.0 * m.pulse * m.pulse
	var at: Vector2 = s.pos
	draw_circle(at, r, Color(UiStyle.NIGHT, 0.55 * alpha), true, -1.0, true)
	draw_arc(at, r, 0, TAU, 40, Color(col, alpha * (0.35 if lvl < 3 else 1.0)), 1.5, true)
	if fill > 0.01:
		draw_arc(at, r, -PI / 2, -PI / 2 + TAU * fill, 40, Color(next if lvl < 3 else col, alpha), 3.0, true)
	var glyph: String = ["·", "?", "?", "!"][lvl]
	var f := UiStyle.fell()
	var px := 26 if lvl < 3 else 29
	if lvl > 0:
		draw_string(f, at + Vector2(-UiStyle.width(f, glyph, px) * 0.5, px * 0.33), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, alpha))
	else:
		draw_circle(at, 2.4, Color(col, alpha), true, -1.0, true)
	if m.pulse > 0.0:
		draw_arc(at, r + 26.0 * (1.0 - m.pulse), 0, TAU, 48, Color(col, m.pulse * 0.8 * alpha), 1.6, true)
	if not s.on:
		var d := Vector2(sin(s.angle), -cos(s.angle))
		var n := d.orthogonal()
		var tip: Vector2 = at + d * (r + 13.0)
		draw_colored_polygon(PackedVector2Array([tip, at + d * (r + 4.0) + n * 6.5, at + d * (r + 4.0) - n * 6.5]), Color(col, alpha))
	if k is Ship and (lvl > 0):
		var words := "%s  %d m" % [k.ship_name, int(round(k.global_position.distance_to(Hud.captain().global_position) / 10.0) * 10)]
		UiStyle.say(self, UiStyle.fell_i(), at + Vector2(0, r + 20.0), words, 16, Color(UiStyle.PAPER, 0.85 * alpha), 0.5)

func _draw_sound(s: Dictionary) -> void:
	var p := hud.project(s.pos + Vector3.UP * 0.6)
	var t: float = s.age / 1.5
	var a: float = (1.0 - t) * clampf(0.4 + s.strength * 1.2, 0.0, 0.95)
	var at: Vector2 = p.pos
	var col := Color(UiStyle.SEA, a)
	for i in 2:
		var w := fposmod(t * 1.6 + i * 0.4, 1.0)
		draw_arc(at, 11.0 + w * (12.0 + 16.0 * s.strength), 0, TAU, 40, Color(UiStyle.SEA, a * (1.0 - w) * 0.75), 1.4, true)
	draw_circle(at, 10.0, Color(UiStyle.NIGHT, 0.5 * a), true, -1.0, true)
	if s.icon == "feet":
		for side in [-1.0, 1.0]:
			var o := at + Vector2(side * 3.2, side * 1.8)
			draw_circle(o + Vector2(0, -1.8), 2.1, col, true, -1.0, true)
			draw_circle(o + Vector2(0, 3.2), 1.4, col, true, -1.0, true)
	else:
		for i in 3:
			var h := [3.0, 5.5, 3.6][i] as float
			draw_line(at + Vector2(-4 + i * 4, -h), at + Vector2(-4 + i * 4, h), col, 1.8, true)
	if not p.on:
		var d := Vector2(sin(p.angle), -cos(p.angle))
		draw_colored_polygon(PackedVector2Array([at + d * 21.0, at + d * 14.0 + d.orthogonal() * 4.5, at + d * 14.0 - d.orthogonal() * 4.5]), col)
