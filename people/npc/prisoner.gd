class_name Prisoner extends Npc
## The man in the cage. Slow on land, worse in water, and he makes noise when he is afraid.
var freed := false:
	set(v):
		if v and not freed and quiet_for(1.0):
			speak("freed")
		freed = v
var calm := false
var following := false:
	set(v):
		following = v
		travel.leader = _guide if v else null
var told_secret := false
var follow_speed := 1.9                    ## the leg
var _guide: Person
var _breath := 45.0                        ## seconds he can swim
var _easy := 0.0
var _safe := false

static func make(_r: String, s: Ship, at: Variant, called: String) -> Npc:
	var p := Prisoner.new()
	p.setup("prisoner", s, at, called)
	p.fear = 0.6
	p.travel.swim_speed = 0.85
	p.knows = {"silver_secret": true, "channel_chart": true}
	return p

func interact_prompt(who: Person) -> String:
	if dead or unconscious > 0.0 or who == self or who.faction == "navy" or carried_by:
		return ""
	if fear > 0.5 and not calm:
		return "Hush him"
	if bound:
		return ""
	return "Wait here" if following else "Follow me"

func interact_time() -> float:
	return 0.8 if fear > 0.5 and not calm else 0.0

func interact(who: Person) -> void:
	match interact_prompt(who):
		"Hush him":
			calm = true
			fear = minf(fear, 0.3)
			face(who.global_position - global_position, 1.0)
			_whisper("calmed")
		"Wait here":
			following = false
			_whisper("wait")
		"Follow me":
			_guide = who
			following = true
			_whisper("follow")

## Once hushed he keeps his voice down; frightened, he does not think of it.
func _low(key: String) -> void:
	if calm:
		_whisper(key)
	else:
		speak(key)

func _whisper(key: String) -> void:
	say(Barks.pick(key, "prisoner"), "sneak")

func _physics_process(delta: float) -> void:
	super(delta)
	if dead or unconscious > 0.0:
		return
	sneaking = calm and following and is_instance_valid(_guide) and not swimming and (_guide.sneaking or _guide.climbing or _guide.swimming)      # he goes as softly as you do
	if fear > 0.7:
		calm = false
	if quiet_for(16.0) and not calm and fear > 0.45:
		speak("whimper")
	if swimming:
		var held := _guide != null and is_instance_valid(_guide) and _guide.global_position.distance_to(global_position) < 2.2
		_breath -= delta * (0.4 if held else 1.0)
		if quiet_for(12.0) and _breath < 35.0:
			_low("swim")
		if _breath < 0.0:
			damage(2.5 * delta, null)
		return
	_breath = minf(45.0, _breath + delta * 2.0)
	if following and is_instance_valid(_guide):
		if _guide.global_position.distance_to(global_position) > 9.0 and quiet_for(14.0):
			_low("lag")
		_easy = _easy + delta if fear < 0.4 and _guide.global_position.distance_to(global_position) < 3.5 else 0.0
		if _easy > 14.0 and not told_secret and quiet_for(4.0):
			_tell_secret()
	if freed and not _safe and ship and ship == Game.player_ship:
		_safe = true
		fear = minf(fear, 0.2)
		_whisper("safe")

## Whispered, so only somebody close learns it.
func _tell_secret() -> void:
	told_secret = true
	_whisper("secret")
	for p in Senses.people():
		if p != self and p.get("knows") is Dictionary and p.global_position.distance_to(global_position) < 4.0:
			for k in ["silver_secret", "channel_chart"]:
				p.knows[k] = true
	Game.hint.emit("%s told you what he knows about the silver ship." % person_name)
