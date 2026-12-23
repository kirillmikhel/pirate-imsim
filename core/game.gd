extends Node
## Autoload `Game`. Shared references, UI signals and input map.

signal subtitle(speaker: String, text: String, at: Node3D)
signal hint(text: String)                       ## short contextual teaching line
signal goal_changed(text: String)
signal fx(kind: String, pos: Vector3, power: float)  ## explosion, splash, sparks, smoke, blood, splinters, muzzle, cannon
signal challenge(npc: Node3D, target: Node3D, options: Array)  ## "who goes there?" options: [{id, text}], reply with npc.answer(id)
signal challenge_over(npc: Node3D, accepted: bool)
signal ended(kind: String, facts: Dictionary)   ## the night is over; ui shows the ledger

var captain: Captain
var player_ship: Ship
var world: Node3D
var goal := ""
var say_kind := "voice"                         ## loudness of the line being spoken, for the subtitles
var facts := {}                                 ## free-form record of what happened, for the ending ledger
var settings := {"mouse": 1.0, "invert_y": false, "volume": 0.8, "low_quality": false}
var ui_open := false                            ## true while a menu owns the mouse

## Forget the last night. The scene is then loaded anew.
func reset_night() -> void:
	goal = ""
	facts = {}
	ui_open = false
	captain = null
	player_ship = null
	Sim.hour = 20.5
	Sim.reports.clear()
	Ship.all.clear()
	Sea.terrain = Callable()
	Sea.wind_dir = Vector3(1, 0, 0)
	Sea.wind_speed = 8.0
	Sea.roughness = 1.0

func set_goal(t: String) -> void:
	if t != goal:
		goal = t
		goal_changed.emit(t)

func say(who: Node3D, speaker: String, text: String, kind := "voice") -> void:
	say_kind = kind
	subtitle.emit(speaker, text, who)
	if who:
		Sim.make_noise(who.global_position, kind, who)

const KEYS := {
	"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"run": [KEY_SHIFT], "sneak": [KEY_C, KEY_CTRL], "jump": [KEY_SPACE], "interact": [KEY_E], "drop": [KEY_G],
	"lantern": [KEY_F], "whistle": [KEY_V], "spyglass": [KEY_Z], "orders": [KEY_TAB, KEY_Q], "map": [KEY_M],
	"tool_1": [KEY_1], "tool_2": [KEY_2], "tool_3": [KEY_3], "tool_4": [KEY_4], "tool_5": [KEY_5], "tool_6": [KEY_6], "coat": [KEY_X],
	"trim_in": [KEY_R], "trim_out": [KEY_T], "pause": [KEY_ESCAPE, KEY_P], "help": [KEY_H],
}

var _keys := KEYS.duplicate()

func _enter_tree() -> void:
	if OS.has_feature("web"):
		_keys.sneak = [KEY_C]             # Ctrl + W, sneaking ahead, would close the browser tab
	for a in _keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in _keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for m in [["attack", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["tool_next", MOUSE_BUTTON_WHEEL_DOWN], ["tool_prev", MOUSE_BUTTON_WHEEL_UP]]:
		InputMap.add_action(m[0])
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		InputMap.action_add_event(m[0], e)
