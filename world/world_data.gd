class_name WorldData extends Resource
## Everything the world bake produces, in one file so that it loads fast. Built by tools/bake_world.sh.
@export var height_image: Image            ## half-float metres, one texel per `cell`
@export var origin := Vector2.ZERO         ## x, z of texel (0,0)
@export var cell := 2.0
@export var noise: Image                   ## R clouds, G fine, B foam cells, A streaks
@export var ripple: Image                  ## RG slope, B height
@export var islands: Array = []            ## {name, mesh, rock: Color, size: int, corner: Vector2i}
@export var towns: Array = []              ## {name, mesh, shape}
@export var plants: Array = []             ## {mesh, multimesh, kind, center}
@export var lamps: Array = []              ## {pos, reach, kind}  real, dousable lamps
@export var glows: PackedVector3Array = [] ## far-visible warm points (tavern door, fort torches)
@export var solids: Array = []             ## {pos, radius, height}  boulders, teeth and trunks
@export var teeth: PackedVector3Array = [] ## tops of the reef rocks
