extends Node
## Autoload `Sfx`. Every sound in the game. Names: see NAMES and docs/CONTRACTS.md.
## `Sim.make_noise` is already audible: this class listens to `Sim.noise` and plays the matching sound.
## Call `play` only for things that nobody in the world reacts to, or that need a sound of their own.
## Loudness follows the same rule as the guards' ears (distance plus walls), so what you hear is what they hear.

## name -> number of takes (0 = a single file).
const NAMES := {
	"step": 5, "run": 5, "sneak": 4, "wet": 4, "sand": 4, "land": 0, "thud": 0, "climb": 0, "rope": 0,
	"creak": 5, "door": 0, "door_close": 0, "door_locked": 0, "hatch": 0, "unlock": 0, "keys": 0, "break": 0, "chop": 0, "hammer": 0,
	"bell": 0, "clang": 0, "winch": 0, "pump": 0, "pickup": 0, "throw": 0, "coin": 0, "drink": 0, "pour": 0,
	"swing": 3, "clash": 4, "hit": 3, "stab": 0, "choke": 0, "draw": 0, "reload": 0, "dry_fire": 0, "fizz": 0, "hook_throw": 0, "hook_catch": 0,
	"pistol": 0, "musket": 0, "cannon": 0, "cannon_far": 0, "ball_pass": 0, "blast": 0, "blast_far": 0,
	"splash": 0, "splash_small": 0, "splash_big": 0, "swim": 3, "oar": 3, "sail_crack": 2, "sail_drop": 0,
	"whistle": 0, "whistle_navy": 0, "voice_calm": 4, "voice_curious": 4, "voice_angry": 4, "voice_scared": 4,
	"shout": 3, "grunt": 3, "whisper": 3, "die": 0, "snore": 0, "laugh": 0, "gull": 3,
	"ui_tick": 0, "ui_select": 0, "ui_page": 0, "ui_page_close": 0, "ui_quill": 0, "ui_stamp": 0, "goal": 0, "heartbeat": 0,
	"notice_calm": 0, "notice_curious": 0, "notice_searching": 0, "notice_hostile": 0,
}
const ALIAS := {"swish": "swing", "bucket": "pour", "cannon_near": "cannon", "explosion": "blast", "footstep": "step", "gun": "musket", "lamp": "ui_tick"}
const LOOPS := ["sea_calm", "sea_rough", "lapping", "bow_wash", "wind_low", "rigging", "below_deck", "crowd", "fire", "flood", "sail_flap"]
## Metres at which a sound fades out, when it is not simply its Sim.LOUD range.
const REACH := {
	"step": 16.0, "run": 26.0, "sneak": 7.0, "wet": 14.0, "sand": 12.0, "voice_calm": 26.0, "voice_curious": 30.0, "voice_angry": 45.0, "voice_scared": 30.0,
	"shout": 95.0, "grunt": 26.0, "whisper": 6.0, "whistle": 85.0, "whistle_navy": 120.0, "bell": 700.0, "pistol": 600.0, "musket": 700.0,
	"cannon": 2500.0, "cannon_far": 2500.0, "blast": 2500.0, "blast_far": 2500.0, "gull": 160.0, "clash": 60.0, "winch": 60.0, "break": 60.0,
	"clang": 60.0, "sail_crack": 60.0, "sail_drop": 50.0, "splash": 45.0, "splash_big": 220.0, "ball_pass": 60.0, "creak": 22.0, "snore": 14.0,
}
const SILENT := ["fire"]            ## noises that a loop already covers
const VOICES := 28

var unlocked := false               ## browsers allow sound only after a click or a key
var missing := {}                   ## names asked for that do not exist, for the tests
var music: Node
var _streams := {}
var _muffled := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _ui: Array[AudioStreamPlayer] = []
var _live := {}                     ## player -> {ship, at, reach, volume, node}
var _loops := {}                    ## key -> {player, node, reach, volume, now}
var _pending: Array = []            ## far bangs arrive late: {when, call}
var _recent := {}                   ## name -> [time, pos], the same event reported twice plays once
var _last_take := {}
var _listener: AudioListener3D
var _silent := false
var _scan := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	unlocked = not OS.has_feature("web")
	for b in ["Sound", "Music", "Ui"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in VOICES:
		_pool.append(_player3d())
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "Ui"
		add_child(p)
		_ui.append(p)
	Sim.noise.connect(_on_noise)
	if not _silent:
		_listener = AudioListener3D.new()
		add_child(_listener)
		var a: Node = load("res://audio/ambience.gd").new()
		add_child(a)
		music = load("res://audio/music.gd").new()
		add_child(music)

func _player3d() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Sound"
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED   # we do the falloff, so walls count
	p.attenuation_filter_cutoff_hz = 20500.0
	p.panning_strength = 0.85
	add_child(p)
	return p

func _input(e: InputEvent) -> void:
	if not unlocked and (e is InputEventMouseButton or e is InputEventKey) and e.is_pressed():
		unlocked = true

# --- calls for everybody --------------------------------------------------------
func has(sound: String) -> bool:
	return NAMES.has(sound) or LOOPS.has(sound) or ALIAS.has(sound)

## A one-shot in the world. `volume` 0..1 and more. It keeps its place on a moving ship.
func play(sound: String, pos: Vector3, volume := 1.0, pitch := 1.0) -> void:
	sound = ALIAS.get(sound, sound)
	if not NAMES.has(sound):
		_complain(sound)
		return
	if _silent or not unlocked:
		return
	var now := Time.get_ticks_msec() * 0.001
	if _recent.has(sound) and now - _recent[sound][0] < 0.09 and pos.distance_to(_recent[sound][1]) < 2.0:
		return
	_recent[sound] = [now, pos]
	var d := pos.distance_to(ear())
	if d > 90.0 and sound in ["cannon", "blast"]:
		sound += "_far"
	if d > 60.0:
		_pending.append({"when": now + minf(d / 340.0, 3.0), "args": [sound, pos, volume, pitch]})
		return
	_start(sound, pos, volume, pitch)

func play_ui(sound: String, volume := 1.0, pitch := 1.0) -> void:
	sound = ALIAS.get(sound, sound)
	if not NAMES.has(sound):
		_complain(sound)
		return
	if _silent or not unlocked:
		return
	for p in _ui:
		if not p.playing:
			p.stream = _stream(sound, false)
			p.volume_db = linear_to_db(maxf(volume, 0.0001))
			p.pitch_scale = pitch
			p.play()
			return

## A lasting sound that sticks to a node: fire, flood, crowd, sail_flap ... Volume 0 stops it. Safe to call every tick.
func loop(sound: String, node: Node3D, volume := 1.0, reach := 25.0) -> void:
	if not LOOPS.has(sound):
		_complain(sound)
		return
	if _silent:
		return
	var key := "%s:%d" % [sound, node.get_instance_id()]
	if _loops.has(key):
		_loops[key].volume = volume
	elif volume > 0.0:
		_loops[key] = {"sound": sound, "player": null, "node": node, "reach": reach, "volume": volume, "now": 0.0}

func ear() -> Vector3:
	if is_instance_valid(Game.captain) and Game.captain.is_inside_tree():
		return Game.captain.eye()
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3.ZERO

## 0..1, the captain's version of Sim.hearing. Longer tail than the guards get, because a player listens.
func loudness(pos: Vector3, reach: float) -> float:
	var h := clampf(1.0 - (pos.distance_to(ear()) + _loss(pos)) / reach, 0.0, 1.0)
	return h * h

func _loss(pos: Vector3) -> float:
	var s := Ship.containing(pos)
	if s == null and is_instance_valid(Game.captain):
		s = Game.captain.ship
	return s.sound_loss(pos, ear()) if s and is_instance_valid(s) else 0.0

# --- the world's own noises -------------------------------------------------------
func _on_noise(ev: Dictionary) -> void:
	if _silent or not unlocked or ev.kind in SILENT:
		return
	var who := ev.source as Person if is_instance_valid(ev.source) else null
	var size := clampf(ev.loud / maxf(Sim.LOUD.get(ev.kind, 10.0), 0.01), 0.3, 1.6)
	match ev.kind:
		"step", "run", "sneak":
			var aboard: bool = ev.ship != null or (who and who.ship)
			play(ev.kind if aboard or ev.kind == "sneak" else "sand", ev.pos, size * (0.55 if who is Captain else 0.8), randf_range(0.93, 1.07))
			if who and who.wet > 0.0:
				play("wet", ev.pos, 0.35, randf_range(0.9, 1.1))
		"voice", "talk", "bark":
			play("voice_" + mood(who), ev.pos, size, voice_pitch(who))
		"shout":
			play("shout", ev.pos, size, voice_pitch(who))
		"whistle":
			play("whistle_navy" if who and who.faction == "navy" else "whistle", ev.pos, size, 1.0)
		_:
			if NAMES.has(ev.kind):
				play(ev.kind, ev.pos, size, randf_range(0.95, 1.05))

static func mood(who: Person) -> String:
	if who == null or who is Captain:
		return "calm"
	if who.fear > 0.5:
		return "scared"
	var a := who.get("awareness") as Awareness
	return ["calm", "curious", "angry", "angry"][a.level] if a else "calm"

## Everybody keeps their own voice.
static func voice_pitch(who: Person) -> float:
	if who == null:
		return 1.0
	return 0.84 + 0.36 * float(hash(who.person_name + str(who.get("role"))) % 100) / 100.0

# --- inner workings ---------------------------------------------------------------
func _start(sound: String, pos: Vector3, volume: float, pitch: float) -> void:
	var reach: float = REACH.get(sound, Sim.LOUD.get(sound, 14.0) * 2.0)
	var loud := loudness(pos, reach) * volume
	if loud < 0.004:
		return
	var best := _pool[0]
	var least := INF
	for p in _pool:
		var v := db_to_linear(p.volume_db) if p.playing else -1.0
		if v < least:
			least = v
			best = p
	if least > loud:
		return                          # everything playing now is louder
	var s := Ship.containing(pos)
	best.stream = _stream(sound, _loss(pos) > 5.0)
	best.global_position = pos
	best.volume_db = linear_to_db(loud)
	best.pitch_scale = pitch
	best.play()
	_live[best] = {"ship": s, "at": s.to_local(pos) if s else pos, "reach": reach, "volume": volume}

func _stream(sound: String, muffled: bool) -> AudioStream:
	var file := sound
	var takes: int = NAMES.get(sound, 0)
	if takes > 0:
		var n := randi() % takes
		if n == _last_take.get(sound, -1):
			n = (n + 1) % takes
		_last_take[sound] = n
		file = "%s_%d" % [sound, n + 1]
	var cache := _muffled if muffled else _streams
	if not cache.has(file):
		var path := "res://audio/sfx/%s%s.ogg" % ["muffled/" if muffled else "", file]
		if muffled and not ResourceLoader.exists(path):
			return _stream(sound, false)
		cache[file] = load(path)
	return cache[file]

static func loop_stream(path: String) -> AudioStream:
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = true
	return s

func _process(delta: float) -> void:
	if _silent or not unlocked:
		return
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Game.settings.volume, 0.0001)))
	var cam := get_viewport().get_camera_3d()
	if cam:
		_listener.global_transform = Transform3D(cam.global_basis.orthonormalized(), ear())
		if not _listener.is_current():
			_listener.make_current()
	var now := Time.get_ticks_msec() * 0.001
	for i in range(_pending.size() - 1, -1, -1):
		if now >= _pending[i].when:
			var a: Array = _pending[i].args
			_pending.remove_at(i)
			_start(a[0], a[1], a[2], a[3])
	for p: AudioStreamPlayer3D in _live.keys():
		if not p.playing:
			_live.erase(p)
			continue
		var l: Dictionary = _live[p]
		if is_instance_valid(l.ship) and l.ship:
			p.global_position = l.ship.to_global(l.at)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.2
		_burning()
	_run_loops(delta)

func _run_loops(delta: float) -> void:
	for key in _loops.keys():
		var l: Dictionary = _loops[key]
		var alive: bool = is_instance_valid(l.node) and l.node.is_inside_tree()
		var want: float = loudness(l.node.global_position, l.reach) * l.volume if alive else 0.0
		l.now = move_toward(l.now, want, delta * 1.5)
		if l.now < 0.003:
			if l.player:
				l.player.queue_free()
				l.player = null
			if not alive or l.volume <= 0.0:
				_loops.erase(key)
			continue
		if l.player == null:
			l.player = _player3d()
			l.player.stream = loop_stream("res://audio/loops/%s.ogg" % l.sound)
			l.player.play(randf() * 4.0)
		if alive:
			l.player.global_position = l.node.global_position
		l.player.volume_db = linear_to_db(l.now)

## The three nearest fires crackle. More would only be louder mud.
func _burning() -> void:
	var fires: Array = get_tree().get_nodes_in_group("reactive").filter(func(n): return n is Reactive and n.burning and n.is_inside_tree())
	var e := ear()
	fires.sort_custom(func(a, b): return a.global_position.distance_squared_to(e) < b.global_position.distance_squared_to(e))
	var near := fires.slice(0, 3)
	for key in _loops:
		if key.begins_with("fire:") and not _loops[key].node in near:
			_loops[key].volume = 0.0
	for f in near:
		loop("fire", f, 0.9, 40.0)

func _complain(sound: String) -> void:
	if not missing.has(sound):
		missing[sound] = true
		push_warning("Sfx: no sound called '%s'. Names are listed in core/sfx.gd" % sound)
