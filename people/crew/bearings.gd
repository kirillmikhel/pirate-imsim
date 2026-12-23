class_name Bearings extends RefCounted
## Turns a direction into what a sailor would shout.
const WORDS := ["", "one point", "two points", "three points", "four points", "five points", "six points", "seven points"]

static func of(s: Ship, at: Vector3) -> String:
	var p := s.to_local(at)
	var a := rad_to_deg(atan2(p.x, -p.z))                 # 0 ahead, + starboard
	var side := "starboard" if a > 0.0 else "larboard"
	var points := int(round(absf(a) / 11.25))
	if points == 0:
		return "dead ahead"
	if points < 8:
		return "%s off the %s bow" % [WORDS[points], side]
	if points == 8:
		return "on the %s beam" % side
	if points < 12:
		return "abaft the %s beam" % side
	if points < 16:
		return "on the %s quarter" % side
	return "dead astern"

static func range_words(d: float) -> String:
	if d < 45.0: return "right on top of us"
	if d < 110.0: return "a stone's throw"
	if d < 220.0: return "a cable off"
	if d < 420.0: return "two cables"
	if d < 700.0: return "a quarter mile"
	return "a long way off"

static func kind(o: Ship) -> String:
	return {"rowboat": "a boat", "sloop": "a sloop", "frigate": "a frigate", "prison": "a big ship, two decks"}.get(o.layout_id, "a sail")

## "A frigate, two points off the larboard bow, a cable off. Navy colours. Lamps lit."
static func report(s: Ship, o: Ship, seen: Dictionary) -> String:
	var t: Dictionary = seen.get("traits", {})
	var out := "%s, %s, %s." % [kind(o) if t.has("hull") else "A sail", of(s, o.global_position), range_words(seen.get("d", 300.0))]
	out = out[0].to_upper() + out.substr(1)
	if t.has("flag") and t.flag in ["navy", "merchant", "pirate"]:
		out += {"navy": " Navy colours.", "merchant": " Merchant colours.", "pirate": " Black flag."}[t.flag]
	if not seen.get("lit", false) and o.layout.length > 10.0:
		out += " No lights."
	return out
