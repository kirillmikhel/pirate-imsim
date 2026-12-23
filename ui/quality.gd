class_name Quality extends Node
## Keeps the night running smoothly: when frames stay slow, draws the 3D picture coarser, then without the moon's shadows.
## Words and interface stay sharp. If none of it helps (the processor is the brake, not the picture) the looks come back.
const SLOW := 1.0 / 42.0
const LOOK := 180                          ## frames judged at a time, or what came in five seconds
const LEVELS := [[1.0, false], [0.8, false], [0.7, true], [0.55, true]]     ## render scale, low quality
static var level := 0                      ## kept when the night begins again
static var _shadowless := false            ## low quality because of us, not by the player's choice
var _times := PackedFloat32Array()
var _span := 0.0
var _last := 0
var _rest := 4.0                           ## seconds before judging: loading and first shaders do not count
var _first := 0.0                          ## typical frame at full quality
var _settled := false
static var _hands_off := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(apply)
	set_process(not Probe.active and DisplayServer.get_name() != "headless")
	apply()

## Also called when the player changes the settings.
func apply() -> void:
	var v := get_viewport()
	var most := 1080.0 if OS.has_feature("web") else 1440.0
	var s: float = LEVELS[level][0]
	if Game.settings.low_quality:
		s = minf(s, 0.7)
	v.scaling_3d_scale = s * minf(1.0, most / maxf(DisplayServer.window_get_size().y, 1.0))

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1e6
	_last = now
	if _rest > 0.0:
		_rest -= minf(dt, 0.1)
		return
	_times.append(dt)
	_span += dt
	if _times.size() < LOOK and (_span < 5.0 or _times.size() < 8):
		return
	_times.sort()
	var typical := _times[_times.size() / 2]
	_span = 0.0
	_times.clear()
	if not _settled and not _hands_off and typical > SLOW:
		_step(typical)

func _step(typical: float) -> void:
	if level == 0:
		_first = typical
	if level < LEVELS.size() - 1:
		level += 1
	else:
		_settled = true
		if _first > 0.0 and typical > _first * 0.85:
			level = 0
	if LEVELS[level][1] and not Game.settings.low_quality:
		_shadowless = true
		Game.settings.low_quality = true
	elif not LEVELS[level][1] and _shadowless:
		_shadowless = false
		Game.settings.low_quality = false
	print("picture quality step ", level, " (a frame took %.0f ms)" % (typical * 1000.0))
	_rest = 1.0
	apply()

## The player has touched the switch: from now on it is theirs alone.
static func players_choice() -> void:
	_shadowless = false
	level = 0
	_hands_off = true

## What the player chose, for the settings file.
static func chosen(key: String) -> Variant:
	return false if key == "low_quality" and _shadowless else Game.settings[key]
