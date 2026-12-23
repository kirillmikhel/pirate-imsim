class_name SignalLamps extends Thing
## The hooded lamps on the quarterdeck. Whoever holds them speaks for the ship.
signal sent(what: String, by: Person, right: bool)
var broken := false
var last_well := -99.0               ## Sea.time of the last proper "all is well"
var _glow: OmniLight3D
var _view: Node3D

static func make(s: Ship, at: Vector3) -> SignalLamps:
	var l := SignalLamps.new()
	l._view = Kit.prop("signal_lamp")
	l.add_child(l._view)
	l._glow = OmniLight3D.new()
	l._glow.position.y = 1.4
	l._glow.light_color = Color(1.0, 0.85, 0.5)
	l._glow.omni_range = 9.0
	l._glow.light_energy = 0.0
	l._glow.visible = false
	l.add_child(l._glow)
	l.add_to_group("reactive")
	l.hold = 1.5
	l.on(s, at)
	return l

func prompt_for(who: Person) -> String:
	if broken:
		return ""
	return "Signal the frigate: all is well" if Kit.knows(who, "signal_tonight") else "Work the signal lamps (you do not know tonight's signal)"

func used_by(who: Person) -> void:
	var navy: bool = who.faction == "navy"
	if navy and Kit.level(who) >= Awareness.SEARCHING:
		send("alarm", who)
	else:
		send("well", who, navy or Kit.knows(who, "signal_tonight"))

func send(what: String, who: Person, right := true) -> void:
	if broken:
		return
	_blink(3 if what == "well" else 9)
	if what == "well" and right:
		last_well = Sea.time
	sent.emit(what, who, right)

func receive_stim(what: String, amount: float, _from: Vector3, _source: Node) -> void:
	if what == Stim.FORCE and amount > 8.0 and not broken:
		broken = true
		Sim.make_noise(global_position, "break", _source)

func _blink(n: int) -> void:
	_glow.visible = true
	Props.set_glow(_view, true)
	var t := create_tween()
	for i in n:
		t.tween_property(_glow, "light_energy", 3.0, 0.12)
		t.tween_interval(0.25)
		t.tween_property(_glow, "light_energy", 0.0, 0.12)
		t.tween_interval(0.2)
	t.tween_callback(func():
		_glow.visible = false
		Props.set_glow(_view, false))
