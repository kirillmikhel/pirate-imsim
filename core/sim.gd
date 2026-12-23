extends Node
## Autoload `Sim`. Clock, senses (noise, light), and news. No system here ever checks "is it the player".

signal noise(ev: Dictionary)              ## {pos, loud, kind, source, ship, time}
signal hour_passed(hour: int)
signal report_landed(report: Dictionary)  ## {traits, place, by, time}

## Metres of audible range in the open for typical noises. Use these names as `kind`.
const LOUD := {
	"sneak": 1.5, "step": 6.0, "run": 13.0, "land": 9.0, "door": 7.0, "voice": 12.0, "whistle": 35.0,
	"shout": 45.0, "clang": 25.0, "break": 22.0, "splash": 14.0, "bell": 260.0, "pistol": 220.0, "cannon": 1200.0,
	"blast": 1500.0, "fire": 10.0, "thud": 10.0,
}

var hour := 20.5                          ## 0..24, night mission starts at dusk
var minutes_per_second := 0.45            ## game minutes per real second (dusk to dawn about 21 min)
var ambient_light := 0.12                 ## 0..1 moon/sky light outdoors. The sky module drives it.
var fog := 0.0                            ## 0..1 local fog density outdoors. The sky module drives it.
var reports: Array[Dictionary] = []

func _physics_process(delta: float) -> void:
	var before := int(hour)
	hour = fposmod(hour + delta * minutes_per_second / 60.0, 24.0)
	if int(hour) != before:
		hour_passed.emit(int(hour))

func clock_text() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)]

## Night progress: hours since 18:00. Dusk 2, midnight 6, small hours 8.5, dawn 11.
func night_hours() -> float:
	return fposmod(hour - 18.0, 24.0)

# --- Noise -----------------------------------------------------------------
func make_noise(pos: Vector3, kind: String, source: Node = null, scale := 1.0) -> void:
	noise.emit({"pos": pos, "loud": LOUD.get(kind, 10.0) * scale, "kind": kind, "source": source,
		"ship": Ship.containing(pos), "time": Sea.time})

## How well a listener at `ear` hears a noise: 0 = not at all, 1 = right next to it.
func hearing(ev: Dictionary, ear: Vector3, ear_ship: Ship = null) -> float:
	var d: float = ev.pos.distance_to(ear)
	var s: Ship = ev.ship if ev.ship else ear_ship
	if s and is_instance_valid(s):
		d += s.sound_loss(ev.pos, ear)
	return clampf(1.0 - d / maxf(ev.loud, 0.01), 0.0, 1.0)

## How fast lamplight fades: pools of light with gloom between them.
const LAMP_FALL := 1.7

# --- Light -----------------------------------------------------------------
## Lamps are nodes in group "lamp" with: `lit: bool`, `reach: float`, global_position.
func light_at(pos: Vector3) -> float:
	var s := Ship.containing(pos)
	var indoors := s != null and s.is_indoors(pos)
	var l := 0.03 if indoors else ambient_light
	for lamp in get_tree().get_nodes_in_group("lamp"):
		if not lamp.lit:
			continue
		var from: Vector3 = lamp.global_position
		var d := from.distance_to(pos)
		if d > lamp.reach:
			continue
		if s:
			d = s.light_path(from, pos)        # decks and bulkheads stop it, an open hatch lets a shaft through
			if d > lamp.reach:
				continue
		l += pow(1.0 - d / lamp.reach, LAMP_FALL)
	return clampf(l, 0.0, 1.0)

# --- News ------------------------------------------------------------------
## Call ONLY when a messenger physically reaches an officer or a port.
func file_report(traits: Dictionary, place: String, by: String) -> void:
	var r := {"traits": traits, "place": place, "by": by, "time": Sea.time}
	reports.append(r)
	report_landed.emit(r)
