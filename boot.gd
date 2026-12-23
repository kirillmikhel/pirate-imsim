extends Node
## First scene of the exported game. Loads the night piece by piece so that the bar moves, lets the first frames
## (and with them the shaders) happen behind the curtain, then gets out of the way.
## On the web the page itself (web/shell.html) is the curtain; elsewhere it is drawn here. Probes start main.tscn directly.
const STEPS := [
	["Filling the sea", "res://world/baked/world_data.res"], ["Raising the islands", "res://world/world.gd"],
	["Laying the keels", "res://assets/ships/sloop.res"], ["Laying the keels", "res://assets/ships/prison.res"], ["Laying the keels", "res://assets/ships/frigate.res"],
	["Mustering the crew", "res://assets/characters/people.glb"], ["Mustering the crew", ""], ["Setting the watch", "res://mission/night.gd"],
	["Lighting the lamps", "res://main.tscn"],
]
const FX := ["explosion", "splash", "sparks", "smoke", "blood", "splinters", "muzzle", "cannon", "dust", "bubbles", "drops", "lantern_flash"]
var _held: Array = []                      ## keeps what is loaded until the night uses it
var _curtain: Control
var _part := 0.0
var _words := "Bringing the ship round"

func _ready() -> void:
	if not OS.has_feature("web"):
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_curtain = Control.new()
		_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
		_curtain.draw.connect(_draw_curtain)
		layer.add_child(_curtain)
	_run.call_deferred()

func _run() -> void:
	var tree := get_tree()
	reparent(tree.root)                    # outlives the change of scene
	tree.current_scene = null
	for i in STEPS.size():
		await _tell(float(i) / (STEPS.size() + 2), STEPS[i][0])
		if STEPS[i][1] == "":
			PersonModel.warm_up()
		else:
			_held.append(load(STEPS[i][1]))
	tree.change_scene_to_packed(_held[-1])
	await _tell(0.85, "Waiting for dark")
	await tree.process_frame
	var cam := get_viewport().get_camera_3d()
	if cam:                                # every kind of effect once, under the sea, so that the first shot does not stutter
		var at := cam.global_position - cam.global_basis.z * 60.0
		for k: String in FX:
			Game.fx.emit(k, Vector3(at.x, -14.0, at.z), 0.5)
	for i in 4:
		await _tell(0.9 + 0.025 * i, "Waiting for dark")
	_js("darkSail.ready()")
	queue_free()

func _tell(part: float, words: String) -> void:
	_part = part
	_words = words
	if _curtain:
		_curtain.queue_redraw()
	_js("darkSail.progress(%f, '%s')" % [0.7 + 0.3 * part, words])
	for i in 2:                            # one frame to show it, one for the browser to paint
		await get_tree().process_frame

func _js(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.darkSail && " + what)

func _draw_curtain() -> void:
	var s := _curtain.size
	_curtain.draw_rect(Rect2(Vector2.ZERO, s), UiStyle.NIGHT)
	var f := UiStyle.spaced(UiStyle.fell_sc(), 3)
	var y := s.y * 0.19
	UiStyle.say(_curtain, f, Vector2(93, y + 92), "Under", 104, UiStyle.PAPER, 0.0, 0)
	UiStyle.say(_curtain, f, Vector2(93, y + 184), "Dark Sail", 104, UiStyle.PAPER, 0.0, 0)
	UiStyle.rule(_curtain, Vector2(96, y + 214), 540.0 * maxf(_part, 0.02), Color(UiStyle.PAPER, 0.8))
	UiStyle.say(_curtain, UiStyle.fell_i(), Vector2(96, y + 246), _words, 21, UiStyle.PAPER_DIM)
