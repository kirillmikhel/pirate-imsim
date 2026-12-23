class_name Awareness extends RefCounted
## The four-step ladder, shared by people AND ships.
enum { CALM, CURIOUS, SEARCHING, HOSTILE }
const NAMES := ["calm", "curious", "searching", "hostile"]
signal changed(level: int, before: int)

var level := CALM
var meter := 0.0                 ## 0..3, integer part is the level it is heading for
var last_seen_pos := Vector3.ZERO
var last_seen_heading := Vector3.ZERO
var since_clue := 999.0
var floor_level := CALM          ## never drops below this (e.g. alarm raised)

## evidence > 0 raises. cap limits how high this kind of evidence can push (a noise can only reach SEARCHING = 2).
func add(evidence: float, pos: Vector3, heading := Vector3.ZERO, cap := 3.0) -> void:
	if evidence <= 0.0:
		return
	if meter < cap:
		meter = minf(cap, meter + evidence)
	last_seen_pos = pos
	last_seen_heading = heading
	since_clue = 0.0
	_sync()

func tick(delta: float, calm_rate := 0.05) -> void:
	since_clue += delta
	if since_clue > 3.0:
		meter = maxf(float(floor_level), meter - calm_rate * delta)
	_sync()

func force(l: int, pos := Vector3.INF) -> void:
	meter = maxf(meter, float(l))
	since_clue = 0.0
	if pos != Vector3.INF:
		last_seen_pos = pos
	_sync()

func calm() -> void:
	meter = float(floor_level)
	_sync()

func _sync() -> void:
	# rise at whole steps, fall only when well below (hysteresis)
	var target := level
	if meter >= float(level + 1) - 0.001 and level < HOSTILE:
		target = mini(HOSTILE, int(meter + 0.001))
	elif meter < float(level) - 0.75 and level > CALM:
		target = level - 1
	if target != level:
		var b := level
		level = target
		changed.emit(level, b)
