class_name Drive extends RefCounted
## Shared hands for captain probes: real mouse and keys, no reaching into the captain.

static func turn_to(p, dir: Vector3, pitch := INF) -> void:
	var c := Game.captain
	var last := INF
	for i in 90:
		var px: float = CaptainCamera.SENS * c.cam.fov / 66.0
		var off := angle_difference(atan2(-dir.x, -dir.z), c.cam.world_yaw())
		var up := 0.0 if pitch == INF else c.cam.pitch - pitch
		if absf(off) < 0.01 and absf(up) < 0.01:
			return
		if absf(off) < 0.01 and i > 12 and absf(absf(up) - last) < 0.0005: return
		last = absf(up)
		p.look(clampf(off * 0.35 / px, -110, 110), clampf(up * 0.35 / px, -110, 110))
		await p.wait(0.02)

## Aim the middle of the view at a world point.
static func aim_at(p, target: Callable) -> void:
	var c := Game.captain
	var end: float = Sea.time + 2.5                # straight down at his own feet the view cannot go
	for i in 60:
		if Sea.time > end: return
		var d: Vector3 = (target.call() - c.cam.global_position).normalized()
		await turn_to(p, d, asin(d.y))
		if c.cam.aim_dir().angle_to(target.call() - c.cam.global_position) < 0.012:
			return

static func walk_to(p, target: Callable, close := 0.5, timeout := 10.0) -> bool:
	var c := Game.captain
	p.hold("forward")
	var ok := false
	for i in int(timeout * 6):
		var d: Vector3 = target.call() - c.global_position
		d.y = 0
		if d.length() < close:
			ok = true
			break
		await turn_to(p, d)
		await p.wait(0.1)
	p.release("forward")
	return ok
