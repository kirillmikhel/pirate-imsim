class_name Hud extends CanvasLayer
## Everything drawn over the world. The world is the main display; this is the quiet backup.
## Every part reads state defensively, so the HUD works with whatever modules exist.

const PARTS := {"marks": "res://ui/parts/marks.gd", "prompt": "res://ui/parts/prompt.gd", "eye": "res://ui/parts/eye.gd", "helm": "res://ui/parts/helm.gd",
	"tools": "res://ui/parts/tools.gd", "notes": "res://ui/parts/notes.gd", "subs": "res://ui/parts/subs.gd", "parley": "res://ui/parts/parley.gd", "wheel": "res://ui/parts/wheel.gd"}
const SHEETS := {"chart": "res://ui/screens/chart.gd", "menu": "res://ui/screens/menu.gd", "ledger": "res://ui/screens/ledger.gd"}

var parts := {}
var play_layer: Control                 ## hidden while a full screen is up
var vignette: ColorRect
var at_title := false
var _hurt := 0.0
var _started_scan := 0.0

static func instance() -> Hud:
	var t := Engine.get_main_loop() as SceneTree
	return t.get_first_node_in_group("hud") as Hud

var quality: Quality
var _no_mouse := 0.0
var _held_mouse := false             ## the game had the mouse last frame

func _init() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS

func _ready() -> void:
	add_to_group("hud")
	quality = Quality.new()
	add_child(quality)
	add_child.call_deferred(load("res://ui/stats.gd").new())
	vignette = ColorRect.new()
	vignette.material = ShaderMaterial.new()
	vignette.material.shader = load("res://ui/vignette.gdshader")
	_full(vignette)
	add_child(vignette)
	play_layer = Control.new()
	_full(play_layer)
	add_child(play_layer)
	for n in PARTS:
		parts[n] = _part(PARTS[n], play_layer)
	for n in SHEETS:
		parts[n] = _part(SHEETS[n], self)
	Game.ended.connect(func(kind: String, facts: Dictionary): parts.ledger.open(kind, facts))
	if get_tree().get_nodes_in_group("fx").is_empty() and is_instance_valid(Game.world):
		Game.world.add_child.call_deferred(Fx.new())
	parts.menu.load_settings()
	if not Probe.active:
		title.call_deferred()

func _part(path: String, parent: Node) -> Control:
	var c: Control = load(path).new()
	c.set("hud", self)
	_full(c)
	parent.add_child(c)
	return c

func _full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

## The title page over the living sea. The night itself waits.
func title() -> void:
	parts.menu.open_title()

func _process(delta: float) -> void:
	play_layer.visible = not (parts.menu.is_open() or parts.ledger.is_open() or parts.chart.is_open())
	Game.ui_open = parts.menu.is_open() or parts.ledger.is_open() or parts.chart.is_open() or parts.wheel.is_open()
	_watch_mouse()
	var hush: float = parts.wheel._a               # the wheel has the floor
	for n in PARTS:
		if n != "wheel":
			parts[n].modulate.a = 1.0 - 0.92 * hush
	var c := captain()
	if c == null:
		return
	var want := clampf(1.0 - c.health / 95.0, 0.0, 1.0)
	_hurt = lerpf(_hurt, want, 1.0 - exp(-delta * 4.0))
	var beat := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.006) if _hurt > 0.5 else 1.0
	var m: ShaderMaterial = vignette.material
	m.set_shader_parameter("hurt", clampf(_hurt * beat, 0.0, 1.0))
	m.set_shader_parameter("dark", lerpf(m.get_shader_parameter("dark") if m.get_shader_parameter("dark") else 0.0, 1.0 if c.dead or c.unconscious > 0.0 else 0.0, 1.0 - exp(-delta * 2.5)))
	m.set_shader_parameter("dazzle", clampf(c.dazzled * 0.5, 0.0, 1.0))
	vignette.visible = _hurt > 0.01 or c.dazzled > 0.0 or c.unconscious > 0.0 or c.dead or float(m.get_shader_parameter("dark")) > 0.01

## In a browser Esc takes the mouse away and the game never hears the key: losing the mouse means pause.
func _watch_mouse() -> void:
	var held := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _held_mouse and not held and not Game.ui_open and OS.has_feature("web"):
		parts.menu.open_pause()
	_held_mouse = held
	_no_mouse = 0.0 if held or Game.ui_open else _no_mouse + get_process_delta_time()
	if _no_mouse > 1.0 and OS.has_feature("web"):
		Game.hint.emit("Click the picture to look around with the mouse.")

func _unhandled_input(e: InputEvent) -> void:
	if parts.menu.is_open() or parts.ledger.is_open():
		return
	if e.is_action_pressed("map"):
		parts.chart.toggle()
	elif e.is_action_pressed("pause"):
		if parts.chart.is_open():
			parts.chart.toggle()
		else:
			parts.menu.open_pause()
	elif e.is_action_pressed("help") and not parts.chart.is_open():
		parts.menu.open_controls()
	else:
		return
	get_viewport().set_input_as_handled()

# --- shared readings ------------------------------------------------------------
static func captain() -> Captain:
	return Game.captain if is_instance_valid(Game.captain) and Game.captain.is_inside_tree() else null

static func num(o: Object, prop: String, fallback := 0.0) -> float:
	var v = o.get(prop) if o else null
	return float(v) if v is float or v is int or v is bool else fallback

## The mind that steers a ship: an `awareness` on the ship or on a child of it that is not a person.
static func hunter_of(ship: Ship) -> Awareness:
	if not is_instance_valid(ship):
		return null
	if ship.has_meta("hunter"):
		var h = ship.get_meta("hunter")
		if is_instance_valid(h):
			return h.get("awareness") as Awareness
	for c in ship.get_children():
		if not c is Person and c.get("awareness") is Awareness:
			ship.set_meta("hunter", c)
			return c.get("awareness") as Awareness
	return ship.get("awareness") as Awareness

## Screen place of a world point: {pos, on, angle}. Off-screen points slide to an ellipse near the edge.
func project(world: Vector3) -> Dictionary:
	var size := play_layer.size
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return {"pos": size * 0.5, "on": false, "angle": 0.0}
	var local := cam.global_transform.affine_inverse() * world
	if local.z < -0.05:
		var p := cam.unproject_position(world)
		if Rect2(Vector2.ZERO, size).grow(-28.0).has_point(p):
			return {"pos": p, "on": true, "angle": 0.0}
	# On a ring round the middle: up = ahead, right = right. Reads like a compass, whatever the camera pitch.
	var a := atan2(local.x, -local.z)
	var d := Vector2(sin(a), -cos(a))
	return {"pos": size * 0.5 + d * Vector2(size.x * 0.40, size.y * 0.38), "on": false, "angle": a}

## Can the captain see this person now? People out of sight are hidden by the captain module.
static func in_sight(p: Node3D) -> bool:
	var c := captain()
	if c and p is Person and c.has_method("sees"):
		return c.call("sees", p)
	return p.is_visible_in_tree()
