class_name ShipSailing extends RefCounted
## Turns helm and sail orders plus wind into speed, slip, turn and heel. State lives on the Ship.

## Sheets: 0 hauled in for a beat, 1 let right out for a run.
static func best_trim(angle: float) -> float:
	return clampf((angle - 38.0) / 130.0, 0.0, 1.0)

## 1 when trimmed right. Forgiving near the best, never below half.
static func trim_factor(angle: float, trim: float) -> float:
	var off := maxf(0.0, absf(trim - best_trim(angle)) - 0.07)
	return 1.0 - 0.5 * minf(1.0, pow(off / 0.6, 1.2))

static func wind_factor(wind := Sea.wind_speed) -> float:
	return clampf(sqrt(wind / 8.0), 0.5, 1.3)

static func step(s: Ship, delta: float) -> void:
	var sp := s.spec
	_hands(s, delta)
	var angle := s.wind_angle()
	var wind := Sea.wind_here(s.global_position)
	var wl := s.wind_local()
	var held := s.anchor_down
	var irons := angle < s.no_go()
	s.luffing = s.sail_set > 0.1 and (irons or s.sail_trim > best_trim(angle) + 0.35)
	var canvas := pow(clampf(s.sail_set * (1.0 - s.sail_damage), 0.0, 1.0), 0.65) * (1.0 if s.mast_ok else 0.3)
	var want: float = 0.0
	if not held:
		want = s.polar(angle) * canvas * trim_factor(angle, s.sail_trim) * sp.top * wind_factor(wind) * s.load_factor()
		# Bare hull and rig are pushed by the wind: helps a little on a run, drives her astern in irons.
		want -= cos(deg_to_rad(angle)) * wind * sp.windage * (1.6 if irons and canvas > 0.1 else 0.6)
	s.drive_want = want
	# Too much canvas in a squall. A big ship stands more.
	var hard := not held and s.sail_set > 0.85 and angle > s.no_go() and wind > (12.5 if s.layout.length < 25.0 else 15.0)
	s.strain = clampf(s.strain + (delta / 16.0 if hard else -delta / 10.0), 0.0, 1.0)
	if s.strain >= 1.0:
		s.strain = 0.0
		s.sail_damage = minf(1.0, s.sail_damage + 0.1)
		s.struck.emit("sails")
	# Momentum: gathers way quicker than she loses it. A hard turn scrubs speed.
	var tau: float = sp.tau_up if absf(want) > absf(s.speed) else sp.tau_down
	if held:
		tau = 3.0
	s.speed += (want - s.speed) * (1.0 - exp(-delta / tau))
	s.speed -= s.speed * minf(1.0, absf(s.yaw_rate) * 0.16 * delta)
	# Turning
	var bite := clampf(s.speed / (sp.top * 0.38), -0.5, 1.0)
	if irons:
		bite = absf(bite)                          # making sternway the helm is reversed; the crew know that
	var stalled: bool = canvas > 0.1 and angle < s.no_go() + 25.0 and s.speed < sp.top * 0.2
	if stalled:
		bite = absf(bite)
	var turn: float = -s.rudder * sp.turn * bite * s.rudder_power()
	if held:
		var lie := wrapf(atan2(Sea.wind_dir.x, Sea.wind_dir.z) - s._yaw, -PI, PI)       # rides head to wind
		turn = clampf(lie * 0.05, -0.02, 0.02) + sin(Sea.time * 0.11 + s.get_instance_id() % 7) * 0.004
	elif stalled and (irons or absf(s.rudder) > 0.25):          # keep it up until she draws, or she hangs on the edge of the wind
		# Crew back the headsail and push the bow off, the way the helm asks or the way she already leans.
		var way: float = signf(s.rudder) if absf(s.rudder) > 0.25 else (signf(wl.x) if wl.x != 0.0 else 1.0)
		turn -= way * sp.fall_off
	elif canvas < 0.05 and absf(s.speed) < 1.0:
		turn += signf(wl.x * wl.z) * -0.012 * absf(wl.z)                                  # adrift she lies across the wind
	elif s.hands_ok("helm") <= 0.0 and canvas > 0.1:
		turn += signf(wl.x) * 0.035                                                       # nobody steering: she rounds up
	s.yaw_rate = lerpf(s.yaw_rate, turn, 1.0 - exp(-delta * (1.6 if sp.mass < 100.0 else 0.9)))
	s._yaw = wrapf(s._yaw + s.yaw_rate * delta, -PI, PI)
	# Leeway and heel both come from the sideways part of the wind.
	var side := wl.x * canvas
	var right := s.right_flat()
	var slip := Vector3.ZERO
	if not held:
		slip = right * side * sp.leeway * sp.top * (1.0 + 0.5 * clampf(1.0 - s.speed / 4.0, 0.0, 1.0)) \
			+ right * wl.x * wind * sp.windage * (1.0 - 0.7 * canvas)
	s.drift = s.drift.lerp(slip, 1.0 - exp(-delta / 2.5))
	var target_heel: float = sp.heel * side * wind_factor(wind) * (1.0 - 0.35 * absf(cos(deg_to_rad(angle)))) + s.list_angle()
	s.heel = lerpf(s.heel, target_heel, 1.0 - exp(-delta * 0.9))

## Orders become state only as fast as hands allow.
static func _hands(s: Ship, delta: float) -> void:
	var helm := s.hands_ok("helm")
	if helm > 0.0:
		s._rudder = move_toward(s._rudder, s.rudder_order, delta * 2.2 * helm)
	else:
		s._rudder = move_toward(s._rudder, 0.0, delta * 0.5)
	var crew := s.crew_factor()
	var at_sails := s.hands_ok("sails")
	# With nobody at the sheets the helmsman runs forward and does it badly.
	var work := maxf(at_sails, 0.35 * minf(1.0, helm)) * clampf(crew * 1.2, 0.25, 1.0)
	var most := clampf(0.2 + 1.6 * crew, 0.0, 1.0)
	s._sail = move_toward(s._sail, minf(s.sail_order, most), delta * work / s.spec.sail_time)
	s._since_trim += delta
	if at_sails > 0.0 and s._since_trim > 4.0 and s._sail > 0.05:
		s._trim = move_toward(s._trim, best_trim(s.wind_angle()), delta * 0.09 * at_sails)
