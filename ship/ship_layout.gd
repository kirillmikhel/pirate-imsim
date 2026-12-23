class_name ShipLayout extends RefCounted
## Pure data for one vessel, in ship-local metres. Origin: midships, waterline at LIGHT load.
## Forward (bow) is -Z, starboard +X, up +Y. Collision, rooms, sound and navigation are generated from this.
var id := ""
var length := 18.0
var half_beam_max := 2.7
var bow_taper := 6.0              ## metres from bow over which the beam narrows
var stern_taper := 4.0
var stern_beam := 0.75            ## fraction of max beam at the transom
var keel_y := -2.0
var wall_top := 2.1               ## top of bulwark
var hull_openings: Array = []     ## [side(-1 port, 1 starboard, 0 stern, 2 bow), centre_z_or_x, y0, y1, width, name]
var floors: Array = []            ## {y, z0, z1, holes:[Rect2(x,z,w,d)]}
var walls: Array = []             ## {z, y0, y1, doors:[[x, width, height, name]]}   bulkheads across the hull
var rooms: Dictionary = {}        ## name -> {aabb: AABB, indoors: bool, floor: y}
var stairs: Array = []            ## {name, bottom: Vector3, top: Vector3, width}  ramps
var portals: Array = []           ## [room_a, room_b, position, name]   doors and hatches, for sound and navigation
var marks: Dictionary = {}        ## name -> Vector3 (positions of posts, props, stations)
var solids: Array = []            ## extra AABB blockers (stove, bitts, mast foot)

func half_beam(z: float) -> float:
	var h := length * 0.5
	var b := half_beam_max
	if z < -h + bow_taper:
		var t := clampf((z + h) / bow_taper, 0.0, 1.0)
		b *= sqrt(1.0 - (1.0 - t) * (1.0 - t)) * 0.94 + 0.06
	elif z > h - stern_taper:
		b *= lerpf(1.0, stern_beam, clampf((z - (h - stern_taper)) / stern_taper, 0.0, 1.0))
	return b
