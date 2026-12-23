class_name CaptainFight extends Node
## Short and dangerous. A good parry decides a duel; a second blade comes from the side.

const SWING := 0.62                            ## seconds for a whole stroke
const LANDS := 0.2                             ## when the blade arrives
const PARRY := 0.28                            ## first moments of a block turn a blow completely
const DAMAGE := 28.0
var c: Captain
var blocking := false
var _block_for := 0.0
var _rest := 9.0                               ## since the last block ended; stops parry by hammering the button
var _swing := 0.0
var _landed := true
var _left := false
var _queued := false
var _since_hit := 9.0

func setup(captain: Captain) -> void:
	c = captain

func busy() -> bool:
	return _swing > 0.0

func stop() -> void:
	blocking = false
	_swing = 0.0
	_queued = false

func tick(delta: float, control: bool) -> void:
	_since_hit += delta
	if _since_hit > 1.0:
		c.poise = minf(1.0, c.poise + delta * 0.25)
	if not control or c.staggered > 0.0 or c.climbing or c.swimming or c.carrying:
		stop()
		return
	var blade := c.tool == "cutlass"
	var want_block := blade and Input.is_action_pressed("aim") and _swing <= 0.0
	if want_block and not blocking:
		blocking = true
		_block_for = 0.0 if _rest > 0.45 else 9.0
		c.model.set_pose("guard")
	elif blocking and not want_block:
		blocking = false
		_rest = 0.0
		c.model.set_pose("")
	_block_for += delta
	if not blocking:
		_rest += delta
	var click := Input.is_action_just_pressed("attack") and c.cam.just_captured <= 0.0
	if blocking and Input.is_action_just_pressed("jump"):
		push()
	elif click and c.tool == "none":
		push()
	elif click and blade:
		if _swing > 0.0:
			_queued = _swing < SWING * 0.6
		else:
			_start()
	if _swing > 0.0:
		_swing -= delta
		if not _landed and _swing <= SWING - LANDS:
			_landed = true
			_land()
		if _swing <= 0.0 and _queued:
			_start()

func _start() -> void:
	_queued = false
	_swing = SWING
	_landed = false
	_left = not _left
	c.model.play("attack" if _left else "attack2")
	c._vel += c.cam.flat_forward() * 1.1         # a short step into the stroke

## Everyone and everything in front of the blade, friend or not.
func _in_front(reach: float, spread: float) -> Array:
	var out := []
	for p in get_tree().get_nodes_in_group("person"):
		if p == c or p.hidden_in or not p.is_inside_tree():
			continue
		var to: Vector3 = p.global_position - c.global_position
		var h := absf(to.y)
		to.y = 0.0
		if h < 1.4 and to.length() < reach and (to.length() < 0.4 or c.facing().dot(to.normalized()) > spread) and c.clear_line(c.chest(), p.chest()):
			out.append(p)
	out.sort_custom(func(a, b): return a.global_position.distance_to(c.global_position) < b.global_position.distance_to(c.global_position))
	return out

func _land() -> void:
	var hit := _in_front(1.95, 0.55)
	for p: Person in hit.slice(0, 1):
		if p.dead:
			continue
		var aware = p.get("awareness")
		var unready: bool = p.asleep or p.staggered > 0.0 or (aware != null and aware.level < Awareness.HOSTILE)
		var r := p.strike(DAMAGE * (1.8 if unready else 1.0), c)
		if r == "hit":
			Game.fx.emit("blood", p.chest(), 0.6)
			Sim.make_noise(p.global_position, "thud", c, 0.8)
			if unready:
				p.staggered = maxf(p.staggered, 0.5)       # a ready opponent keeps coming
		else:
			Sim.make_noise(p.global_position, "clang", c)
			Game.fx.emit("sparks", p.chest(), 0.5)
			if r == "parried":
				c.staggered = maxf(c.staggered, 0.9)
		c.cam.shake(0.25)
	# the blade also meets ropes, bottles, lamps and planks
	var tip := c.chest() + c.facing() * 1.0
	for n in get_tree().get_nodes_in_group("reactive"):
		if n is Person or not n.is_inside_tree() or n.global_position.distance_to(tip) > 0.95:
			continue
		if n.has_method("cut"):
			n.cut(c)
		n.receive_stim(Stim.FORCE, 12.0, c.chest(), c)

func push() -> void:
	c.model.play("throw")
	for p: Person in _in_front(1.5, 0.5).slice(0, 1):
		if p.dead or p.unconscious > 0.0:
			continue
		p.shove(p.global_position - c.global_position, 2.4, c)
		p.staggered = maxf(p.staggered, 0.9)
		Sim.make_noise(p.global_position, "thud", c, 0.8)
		if p.faction != "crew" and p.get("awareness"):
			p.awareness.force(Awareness.HOSTILE, c.global_position)

## A blow aimed at the captain.
func take(amount: float, by: Person) -> String:
	_since_hit = 0.0
	if blocking and c.staggered <= 0.0 and is_instance_valid(by):
		var to := by.global_position - c.global_position
		to.y = 0.0
		if c.facing().dot(to.normalized()) > 0.35:
			Sim.make_noise(c.global_position, "clang", c)
			Game.fx.emit("sparks", c.chest() + c.facing() * 0.6, 0.6)
			c.model.play("block")
			if _block_for < PARRY:
				by.staggered = maxf(by.staggered, 1.1)
				return "parried"
			c.poise -= 0.34
			c.damage(amount * 0.12, by)
			if c.poise <= 0.0:
				c.poise = 0.0
				c.staggered = 1.0
			return "blocked"
	c.damage(amount, by)
	c.staggered = maxf(c.staggered, 0.2)
	return "hit"
