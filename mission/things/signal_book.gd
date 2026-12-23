class_name SignalBook extends Loose
## Read it and put it back, or take it. Reading leaves no trace, taking does.
func _init() -> void:
	super()
	item_id = "signal_book"
	label = "the signal book"
	missed_as = "the signal book is gone"

func setup(s: Ship, at: Vector3) -> SignalBook:
	add_to_group("loose")
	_view = Kit.prop("signal_book", Vector3(0.22, 0.05, 0.3), Color(0.12, 0.17, 0.32))
	add_child(_view)
	on(s, at)
	return self

func prompt_for(who: Person) -> String:
	if gone:
		return ""
	hold = 0.0 if Kit.knows(who, "signal_tonight") else 1.5
	return "Take the signal book" if Kit.knows(who, "signal_tonight") else "Read tonight's signal"

func used_by(who: Person) -> void:
	if Kit.knows(who, "signal_tonight"):
		take(who)
	else:
		Kit.learn(who, "signal_tonight")
		Game.hint.emit("Tonight's signal: %s. The frigate and the officers will believe whoever gives it." % Night.SIGNAL)
