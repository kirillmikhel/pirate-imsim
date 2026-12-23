extends Node
## Four layers of one tune in the same key and tempo, started together and crossfaded by the state of the hunt.
const LAYERS := ["calm", "suspicion", "chase"]
const LEVEL := {"calm": 0.34, "suspicion": 0.42, "chase": 0.55, "ending": 0.6}
var tension := 0.0                 ## 0 calm, 1 somebody is searching, 2 chase
var forced := ""                   ## "ending" or "calm" set by the screens
var _p := {}
var _now := {}
var _scan := 0.0
var _hold := 0.0
var _want := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for n in LAYERS + ["ending"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		p.stream = Sfx.loop_stream("res://audio/music/%s.ogg" % n) if n != "ending" else load("res://audio/music/ending.ogg")
		add_child(p)
		_p[n] = p
		_now[n] = 0.0

func play_ending() -> void:
	forced = "ending"
	_p.ending.play()

func reset() -> void:
	forced = ""
	_p.ending.stop()
	_want = 0
	_hold = 0.0

func _process(delta: float) -> void:
	if not Sfx.unlocked:
		return
	if not _p.calm.playing:
		for n in LAYERS:
			_p[n].play()
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		var seen := hunt()
		if seen >= _want:
			_want = seen
			_hold = 9.0
	_hold -= delta
	if _hold <= 0.0 and _want > 0:
		_want -= 1                 # calm returns one step at a time
		_hold = 6.0
	tension = move_toward(tension, float(_want), delta * (0.8 if _want > tension else 0.25))
	var mix := {"calm": clampf(1.0 - tension, 0.0, 1.0), "suspicion": clampf(1.0 - absf(tension - 1.0), 0.0, 1.0), "chase": clampf(tension - 1.0, 0.0, 1.0), "ending": 0.0}
	if forced != "":
		for n in mix:
			mix[n] = 1.0 if n == forced else 0.0
	for n in mix:
		_now[n] = move_toward(_now[n], mix[n], delta * 0.5)
		_p[n].volume_db = linear_to_db(maxf(sin(_now[n] * PI * 0.5) * LEVEL[n], 0.0005))

## The worst anybody who matters thinks right now. A guard who is dead, asleep or out does not count.
func hunt() -> int:
	var worst := 0
	var at := Sfx.ear()
	for n in get_tree().get_nodes_in_group("person"):
		var a := n.get("awareness") as Awareness
		if a and a.level >= Awareness.SEARCHING and n.can_act() and n.global_position.distance_to(at) < 60.0:
			worst = maxi(worst, 2 if a.level == Awareness.HOSTILE else 1)
	for s in Ship.all:
		var h := Hud.hunter_of(s)
		if h and h.level >= Awareness.CURIOUS and s.global_position.distance_to(at) < 700.0:
			worst = maxi(worst, 2 if h.level == Awareness.HOSTILE else 1)
	return worst
