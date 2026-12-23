extends "res://tests/chars_night.gd"
## State changes on a live Person, and a body over the shoulder, a box, sitting, drunk.
func run(p) -> void:
	await stage(p)
	var a := actor("captain", 1, Vector3(-2.2, 0, 0), PI * 0.8)
	var b := actor("navy", 4, Vector3(-2.2, 0, 0), PI * 0.8)
	a[0].carrying = b[0]; b[0].carried_by = a[0]
	var c := actor("carpenter", 1, Vector3(-0.8, 0, 0), PI * 0.8)
	c[1].hold(Props.make("keg"), "both")
	var d := actor("pirate", 5, Vector3(0.5, 0, 0), PI * 0.8); d[0].drunk = 1.0
	var e := actor("officer", 5, Vector3(1.7, 0, 0), PI * 0.8); e[0].fear = 1.0
	var f := actor("prisoner", 0, Vector3(2.9, 0, 0), PI * 0.8); f[0].bound = true
	for q in [a, b, c, e, f]: move(q[1], q[0], Vector3.ZERO)
	move(d[1], d[0], d[0].global_basis * Vector3(0, 0, -1.0))
	p.camera(Vector3(0, 1.5, 4.6), Vector3(0, 0.9, 0), 55)
	await p.shot("chars_pair")
	# down and up again
	c[1].hold(null, "both")
	c[0].unconscious = 5.0
	move(c[1], c[0], Vector3.ZERO, 2.0)
	p.check(c[1]._clip_name.begins_with("lie"), "knocked out: lies (%s)" % c[1]._clip_name)
	p.check(c[1].head_position().y < 0.45, "head on the floor (%.2f)" % c[1].head_position().y)
	c[0].unconscious = 0.0
	move(c[1], c[0], Vector3.ZERO, 0.5)
	p.check(c[1]._clip_name == "getup", "comes round: gets up")
	move(c[1], c[0], Vector3.ZERO, 2.5)
	p.check(c[1]._clip_name.begins_with("idle") and c[1].head_position().y > 1.4, "on their feet (%s)" % c[1]._clip_name)
	var hits := []
	c[1].struck.connect(func(s): hits.append(s))
	c[1].play("attack")
	move(c[1], c[0], c[0].global_basis * Vector3(0, 0, -1.6), 0.5)
	p.check(hits == ["attack"] and c[1]._clip_name == "walk", "one-shot lands while walking")
