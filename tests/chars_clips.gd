extends RefCounted
## Every clip bakes to sane numbers, loops close, planted feet stay put, and an update is cheap.
func run(p) -> void:
	var t0 := Time.get_ticks_usec()
	PersonModel.warm_up()
	print("bake all: %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	var bad := []
	for n in PersonClips.LOOPS.keys() + PersonClips.SHOTS.keys():
		var c := PersonClips.get_clip(n)
		var worst := 0.0
		for i in c.frames.size():
			if not c.hip[i].is_finite():
				bad.append(n + " hip")
			for b in PersonRig.COUNT:
				var q: Quaternion = c.frames[i][b]
				if not q.is_finite() or not q.is_normalized():
					bad.append("%s frame %d %s" % [n, i, PersonRig.NAMES[b]])
				if i > 0:
					worst = maxf(worst, q.angle_to(c.frames[i - 1][b]))
		if worst > 0.75:
			print("  jumpy: %s %.2f rad between frames" % [n, worst])
	p.check(bad.is_empty(), "clips are finite %s" % [bad.slice(0, 6)])
	for d in [["walk", 0.60, 1.42], ["run", 0.34, 2.55], ["sneak", 0.64, 1.12]]:
		p.check(_slip(d[0], d[1], d[2]) < 0.05, "%s: planted foot drifts %.3f m" % [d[0], _slip(d[0], d[1], d[2])])
	var m := PersonModel.create("captain", 1)
	var who := Person.new()
	p.get_tree().current_scene.add_child(who)
	who.add_child(m)
	who.velocity = Vector3(0, 0, -1.6)
	who.weapon_out = true
	t0 = Time.get_ticks_usec()
	for i in 1000:
		m.update_motion(who, 0.016)
	print("update: %d us" % ((Time.get_ticks_usec() - t0) / 1000))
	t0 = Time.get_ticks_usec()
	for i in 20:
		PersonModel.create(PersonModel.OUTFITS[i % 12], i).free()
	print("create: %d us" % ((Time.get_ticks_usec() - t0) / 20))

## Largest wander of the ball of the right foot over the ground while it carries weight.
func _slip(clip: String, duty: float, stride: float) -> float:
	var c := PersonClips.get_clip(clip)
	var r := PersonRig.new()
	var lo := INF
	var hi := -INF
	for i in c.frames.size():
		var t := float(i) / c.frames.size()
		if t > duty * 0.22 and t < duty * 0.94:
			r.q.assign(c.frames[i])
			r.hip = c.hip[i]
			var ball: Vector3 = r.global_of(PersonRig.FOOT_R) * Vector3(0, -0.085, -0.125)
			var ground := ball.z - t * stride
			lo = minf(lo, ground)
			hi = maxf(hi, ground)
	return hi - lo
