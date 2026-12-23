class_name Loose extends Thing
## Something small that can be picked up. Its absence can be noticed by whoever checks on it.
signal taken(by: Person)
var item_id := ""
var amount := 1
var label := ""
var missed_as := ""                ## what a watcher would say when it is gone ("" = nobody cares)
var gone := false
var _view: Node3D

func _init() -> void:
	super()
	reach = 2.1

static func make(s: Ship, at: Vector3, item: String, text: String, prop_name := "", n := 1, fallback := Vector3(0.25, 0.08, 0.2)) -> Loose:
	var l := Loose.new()
	l.item_id = item
	l.label = text
	l.amount = n
	l.add_to_group("loose")
	l._view = Kit.prop(prop_name if prop_name else item, fallback, Color(0.5, 0.42, 0.25))
	l.add_child(l._view)
	l.on(s, at)
	return l

## Things lie on tables: an arm reaches across, and what counts is the space just above them.
func interact_at(_who: Person) -> Vector3:
	return global_position + Vector3.UP * 0.1

func prompt_for(_who: Person) -> String:
	return "" if gone else "Take " + label

func used_by(who: Person) -> void:
	take(who)

func take(who: Person) -> void:
	if gone:
		return
	gone = true
	Kit.give(who, item_id, amount)
	_view.visible = false
	remove_from_group("loose")
	if missed_as != "":
		add_to_group("visible_thing")
	taken.emit(who)

func oddity() -> Dictionary:
	return {"what": missed_as, "weight": 0.35} if gone and missed_as != "" else {}
