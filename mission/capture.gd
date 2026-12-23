class_name Capture extends Node
## Failure moves the night on. Beaten or surrendered, the captain wakes up somewhere that follows from where they fell:
## in the cage aboard the prison ship, on a beach, or in their own cabin.
signal woke(where: String)
var night: Night
var busy := false
var times := 0
var _veil: ColorRect
var _words: Label

func _ready() -> void:
	var c: Captain = night.captain
	if c.has_signal("beaten"):
		c.connect("beaten", func(_by): fallen())
	else:
		c.downed.connect(func(_dead, _by): fallen())
	if c.has_signal("surrendered"):
		c.connect("surrendered", func(_to): fallen())
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_veil = ColorRect.new()
	_veil.color = Color(0.01, 0.012, 0.02, 0.0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_veil)
	_words = Label.new()
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_size_override("font_size", 24)
	_words.modulate.a = 0.0
	layer.add_child(_words)

func fallen() -> void:
	if busy or night.ledger.over:
		return
	busy = true
	times += 1
	var where := fate()
	await _dark(1.0, 1.6, {"cell": "Hands under your arms. A hatch. Cold iron.", "shore": "Salt water. Then sand.", "home": "Somebody is swearing at you to stay awake."}[where])
	match where:
		"cell": _to_cell()
		"shore": _to_shore()
		"home": _to_cabin()
	woke.emit(where)
	await get_tree().create_timer(1.2, true, true).timeout
	await _dark(0.0, 1.8, "")
	busy = false

func fate() -> String:
	var c: Captain = night.captain
	var prison: Ship = night.ships.prison
	var navy_near := false
	for n in get_tree().get_nodes_in_group("person"):
		if n is Person and n.faction == "navy" and Kit.able(n) and n.global_position.distance_to(c.global_position) < 45.0:
			navy_near = true
	if navy_near and _afloat(prison) and not night.schedule.sailing or navy_near and c.ship == prison and _afloat(prison):
		return "cell"
	if c.ship == night.ships.sloop and not navy_near and _afloat(c.ship):
		return "home"
	return "shore"

func _afloat(s: Ship) -> bool:
	return is_instance_valid(s) and s.is_inside_tree() and not s.get("sinking") and not s.get("gone")

func _dark(to: float, seconds: float, text: String) -> void:
	if text != "":
		_words.text = text
	var t := create_tween().set_parallel()
	t.tween_property(_veil, "color:a", to, seconds)
	t.tween_property(_words, "modulate:a", to * 0.8, seconds)
	await get_tree().create_timer(seconds, true, true).timeout

func _pass_time(hours: float, latest: float) -> void:
	var t := Sim.night_hours()
	if t < latest:
		Sim.hour = fposmod(18.0 + minf(t + hours, latest), 24.0)

func _revive(health: float) -> void:
	var c: Captain = night.captain
	for q in [c.carrying]:
		if q and c.has_method("put_down"):
			c.call("put_down")
	if c.has_method("leave_station") and c.at_station != "":
		c.call("leave_station")
	if c.has_method("revive"):
		c.call("revive", health)
	c.dead = false
	c.unconscious = 0.0
	c.health = health
	c.climbing = false
	c.bound = false

# --- the cage -------------------------------------------------------------------
func _to_cell() -> void:
	var c: Captain = night.captain
	var prison: Ship = night.ships.prison
	var kit: PrisonShip = night.prison_kit
	var sloop: Ship = night.ships.sloop
	var taken := c.ship == sloop or _afloat(sloop) and _navy_aboard(sloop)
	_confiscate(c)
	_revive(55.0)
	_pass_time(1.1, 9.8)
	kit.cage.door.repair()
	c.go_aboard(prison)
	c._change_parent(prison)           # at once: the ship they were on is about to be moved from under them
	c.place(prison.to_global(kit.cage.inner.position + Vector3(1.0, 0.05, 0.9)), prison.global_basis.x)
	# the prisoner goes back where he was if they could lay hands on him
	var pr := night.prisoner
	if not pr.dead and (pr.ship in [prison, night.ships.shore_boat] or taken and pr.ship == sloop or pr.global_position.distance_to(c.global_position) < 60.0):
		if "freed" in pr:
			pr.set("freed", false)
		pr.set("following", false)
		pr.bound = true
		pr.go_aboard(prison)
		pr._change_parent(prison)
		pr.place(prison.mark("prisoner") + Vector3.UP * 0.05)
	_settle(prison)
	_settle(night.ships.frigate)
	var back: Ship = night.ships.frigate
	if _afloat(back) and back.global_position.distance_to(World.PLACES.frigate_anchor) > 60.0:
		_move_ship(back, World.PLACES.frigate_anchor, Vector3(-1, 0, 0))
	if _afloat(back) and night.frigate_captain:
		night.frigate_captain.rest()
	if taken:
		_take_sloop(sloop, prison)
	var boat: Ship = night.ships.rowboat
	if _afloat(boat):                      # they brought your boat in, and tied it under the stern
		if boat.has_method("cast_off_line"):
			boat.call("cast_off_line")
		_move_ship(boat, prison.to_global(Vector3(-1.0, 0, 21.5)), prison.forward())
		if boat.has_method("moor"):
			boat.call("moor", prison)

func _confiscate(c: Captain) -> void:
	var locker: Locker = night.things.tool_locker
	var bag := Kit.bag(c)
	for k in bag.keys():
		if int(bag[k]) > 0:
			locker.contents[k] = int(locker.contents.get(k, 0)) + int(bag[k])
		bag[k] = 0
	if c.has_signal("item_changed"):
		for k in bag:
			c.emit_signal("item_changed", k, 0)
	locker.title = "the tool locker (your things are in it)"
	if "tool" in c:
		c.tool = "none"
	if c.has_method("put_on") and c.clothes != "pirate":
		c.call("put_on", "pirate")
	c.weapon_out = false

func _navy_aboard(s: Ship) -> bool:
	for p in Kit.people(s):
		if p.faction == "navy" and Kit.able(p):
			return true
	return false

## An hour later the hue and cry is over. The stunned are on their feet, and everybody is more wary than before.
func _settle(s: Ship) -> void:
	if not _afloat(s):
		return
	for p in Kit.people(s):
		if p.faction != "navy" or p.dead:
			continue
		p.unconscious = 0.0
		p.health = maxf(p.health, 60.0)
		var a = p.get("awareness")
		if a is Awareness:
			a.floor_level = Awareness.CALM
			a.calm()
			a.meter = 0.0
			a.level = Awareness.CALM
		if "alarm_known" in p:
			p.set("alarm_known", false)
		if p.has_method("calm_down"):
			p.call("calm_down")
		if p.has_method("dismiss"):
			p.call("dismiss")
		if "wanted" in p:
			p.get("wanted").clear()
	if s == night.ships.frigate and night.frigate_captain:
		night.frigate_captain.awareness.floor_level = 0
		night.frigate_captain.awareness.calm()

func _take_sloop(sloop: Ship, prison: Ship) -> void:
	_move_ship(sloop, prison.global_position + Vector3(-15, 0, -62), Vector3(-1, 0, 0))
	sloop.sail_set = 0.0
	sloop.rudder = 0.0
	sloop.anchor_down = true
	night._flag(sloop, "navy")
	if night.frigate_captain:
		night.frigate_captain.cleared[sloop] = Sea.time + 400.0
	var i := 0
	for id in night.crew:
		var p: Person = night.crew[id]
		if p.dead or p.ship != sloop:
			continue
		p.place(sloop.to_global(Vector3(-1.4 + i * 0.9, -1.05, -4.6)))
		Bonds.tie(p)
		i += 1
	for p in Kit.people(sloop):
		if p.faction == "navy":
			p.queue_free()                 # the boarding party goes home; two stay
	for k in 2:
		Night.person("marine", sloop, ["helm", "lookout"][k], ["Marine Oakes", "Marine Finnel"][k])
	night.ledger.note("The navy took the %s and anchored her by the prison ship." % sloop.ship_name)

func _move_ship(s: Ship, at: Vector3, heading: Vector3) -> void:
	s.global_position = Vector3(at.x, s.global_position.y, at.z)
	s.speed = 0.0
	s.drift = Vector3.ZERO
	s.yaw_rate = 0.0
	s.set_heading(Vector3(heading.x, 0, heading.z).normalized())
	s.reset_physics_interpolation()
	for p in Kit.people(s):
		p.reset_physics_interpolation()

# --- the beach ------------------------------------------------------------------
func _to_shore() -> void:
	var c: Captain = night.captain
	var from := c.global_position
	Kit.bag(c)["powder"] = 0
	if "powder_charges" in c:
		c.set("powder_charges", 0)
	_revive(45.0)
	_pass_time(0.9, 10.6)
	var beach := find_shore(from)
	c.go_aboard(null)
	c._change_parent(Game.world)
	c.place(beach + Vector3.UP * 0.3)
	var water := find_water(beach, 0.9, 2.5)
	var boat := night._ship("fishing_boat_%d" % times, "rowboat", "a fishing boat", "free", water, Vector3(-1, 0, 0))
	boat.anchor_down = true
	var sloop: Ship = night.ships.sloop
	if _afloat(sloop) and not _navy_aboard(sloop):
		var off := find_water(beach, 5.0, 60.0)
		_move_ship(sloop, off, Vector3(-1, 0, 0))
		sloop.anchor_down = true
		sloop.sail_set = 0.0
		night.ledger.note("The crew searched the shore until they found you.")
	_settle(night.ships.frigate)

static func find_shore(from: Vector3) -> Vector3:
	for r in range(5, 900, 6):
		for k in 24:
			var a := TAU * k / 24.0
			var p := from + Vector3(cos(a), 0, sin(a)) * r
			var h := Sea.terrain_height(p.x, p.z)
			if h > 0.7 and h < 2.2:
				return Vector3(p.x, h, p.z)
	return Vector3(from.x, 0.2, from.z)

static func find_water(from: Vector3, d0: float, d1: float) -> Vector3:
	for r in range(4, 300, 4):
		for k in 24:
			var a := TAU * k / 24.0
			var p := from + Vector3(cos(a), 0, sin(a)) * r
			var d := Sea.depth(p.x, p.z)
			if d > d0 and d < d1:
				return Vector3(p.x, 0, p.z)
	return from + Vector3(8, 0, 0)

# --- your own bunk ----------------------------------------------------------------
func _to_cabin() -> void:
	var c: Captain = night.captain
	_revive(50.0)
	_pass_time(0.4, 10.6)
	c.place(night.ships.sloop.mark("prisoner") + Vector3.UP * 0.05)
