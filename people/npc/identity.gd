class_name Identity extends RefCounted
## Observers recognise traits, never "the player". Each trait has a distance at which it can be read.
## Rule for judging: one thing wrong makes an observer curious, two make them search, three make them hostile.

const OWN := {                                  ## clothes that belong among a faction, and how wrong the others are
	"navy": {"navy": 0, "officer": 0, "plain": 2, "pirate": 3, "prisoner": 3},
	"crew": {"pirate": 0, "plain": 0, "prisoner": 0, "navy": 3, "officer": 3},
}
const PRIVATE_ROOMS := ["captains_cabin", "powder_store", "cell"]   ## ordinary sailors have no business here
const FACE_SAILOR := 3.0
const FACE_OFFICER := 4.6

## What `n` can read off `t` from here: only entries that are readable appear.
static func read(n: Npc, t: Person, light: float) -> Dictionary:
	var d := n.eye().distance_to(t.chest())
	var tr := t.traits()
	var out := {}
	if (light > 0.09 and d < 45.0) or d < 4.5:
		out.clothes = tr.clothes
	if d < 18.0 and (light > 0.09 or d < 6.0):
		for k in ["weapon", "sneaking", "carrying_body"]:
			if tr.get(k, false):
				out[k] = true
	if d < 9.0 and (light > 0.15 or d < 2.5):
		for k in ["wet", "bloody"]:
			if tr.get(k, false):
				out[k] = true
	if light > 0.18 and d < (FACE_OFFICER if n.is_officer() else FACE_SAILOR):
		out.face = tr.face
	return out

## Is this somebody `n` knows by sight and gait?
static func knows(n: Npc, t: Person) -> bool:
	if n.acquaintances.has(t) or n.faction == "crew" and t.faction in ["crew", "prisoner"]:
		return true
	return t is Npc and t.faction == n.faction and not t.surrendered

## Where does a person in these clothes have no business?
static func out_of_place(n: Npc, t: Person, clothes: String) -> bool:
	if n.faction != "navy" or clothes == "officer" or t.ship == null or t.ship != n.home:
		return false
	return t.ship.room_at(t.global_position) in PRIVATE_ROOMS

## {wrong: 0..3 how far this can raise suspicion, why: what is odd, fits: the clothes pass}
static func judge(n: Npc, t: Person, seen: Dictionary) -> Dictionary:
	var why := ""
	var wrong := 0
	var fits := false
	if not seen.has("clothes"):
		wrong = 2                                # a figure in the dark, no more
		why = "dark"
	else:
		var table: Dictionary = OWN.get(n.faction, {})
		var c: int = table.get(seen.clothes, 0)
		fits = c == 0
		wrong = c
		if c > 0:
			why = "clothes"
		if c == 0 and not table.is_empty():
			for pair in [["bloody", 1, "blood"], ["wet", 1, "wet"], ["sneaking", 1, "sneak"], ["weapon", 0 if n.alarm_known else 1, "weapon"], ["carrying_body", 2, "body"]]:
				if seen.has(pair[0]) and pair[1] > 0:
					wrong += pair[1]
					why = pair[2]
			if out_of_place(n, t, seen.clothes):
				wrong += 1
				if why == "":
					why = "place"
	if seen.get("clothes", "") == "prisoner" and in_cell(t):
		return {"wrong": 0, "why": "", "fits": true}
	# somebody has described this person to me, or I met them before
	var hits := matches(n.wanted, seen)
	if hits >= 2 or (hits == 1 and seen.has("face") and n.wanted.get("face", "") == seen.face):
		wrong = 3
		why = "wanted"
	elif hits == 1 and wrong < 1 and n.alarm_known and not seen.has("face"):
		wrong = 1
		why = "wanted"
	# away from my ship, people in odd clothes are other people's business unless they come close
	if t.ship != n.home and n.home != null and wrong > 0 and not n.alarm_known:
		wrong = mini(wrong, 2 if t.swimming or t.climbing or t.ship == null else 1)
	return {"wrong": mini(wrong, 3), "why": why, "fits": fits}

static func in_cell(t: Person) -> bool:
	if t.ship == null or not t.ship.layout.marks.has("cell_cage_min"):
		return false
	var a: Vector3 = t.ship.layout.marks.cell_cage_min
	return AABB(a, t.ship.layout.marks.cell_cage_max - a).grow(0.1).has_point(t.ship.to_local(t.chest()))

## How many readable traits agree with a description.
static func matches(wanted: Dictionary, seen: Dictionary) -> int:
	var n := 0
	for k in wanted:
		if k in ["clothes", "face", "weapon", "bloody", "wet"] and seen.has(k) and seen[k] == wanted[k]:
			n += 1
	return n
