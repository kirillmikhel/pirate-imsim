extends RefCounted
## Where script time goes. Calls every node's tick by hand, once per frame, and adds the time up per script.
## Numbers are native; the web build takes roughly three times as long.
var p
func run(probe) -> void:
	p = probe
	await p.wait(3.0)
	await _measure("sloop, quiet")
	var q: Ship = Game.world.ships.prison
	var c := Game.captain
	c.go_aboard(q)
	c.place(q.to_global(Vector3(-0.4, -1.7, 3.6)))
	await p.wait(2.0)
	await _measure("prison ship, intruder aboard")

func _measure(what: String) -> void:
	var tree: SceneTree = p.get_tree()
	var t0 := Time.get_ticks_usec()
	await p.wait(5.0)
	print("%s: a whole tick with everything in it, engine too: %.2f ms" % [what, (Time.get_ticks_usec() - t0) / 300000.0])
	var sums := {}
	var total := 0
	var frames := 180
	var worst := 0
	for f in frames:
		await tree.physics_frame
		var here := 0
		for n: Node in tree.root.find_children("*", "", true, false):
			var s: Script = n.get_script()
			if s == null or n == p:
				continue
			for m in ["_physics_process", "_process"]:
				if (n.is_physics_processing() if m == "_physics_process" else n.is_processing()) and n.has_method(m):
					var t := Time.get_ticks_usec()
					n.call(m, 1.0 / 60.0)
					t = Time.get_ticks_usec() - t
					var key := s.resource_path.trim_prefix("res://") + (" tick" if m == "_physics_process" else " frame")
					sums[key] = sums.get(key, 0) + t
					here += t
		total += here
		worst = maxi(worst, here)
	print("%s: scripts %.2f ms per frame, worst %.1f" % [what, total / 1000.0 / frames, worst / 1000.0])
	var keys := sums.keys()
	keys.sort_custom(func(a, b): return sums[a] > sums[b])
	for k in keys.slice(0, 18):
		print("   %6.3f ms  %s" % [sums[k] / 1000.0 / frames, k])
