@tool
class_name ClusterMember
extends Resource
## One ingredient of a cluster: which decoration, what part it plays, how big.

enum Role {
	## The big ones everything else gathers round.
	FOCAL,
	## Middle-sized ones beside them.
	FILL,
	## Small ones tucked into the gaps, on top of the others.
	SMALL,
	## Leaves, peeping out from underneath all round.
	LEAF,
}

@export var decoration: StringName = &""
@export var role: Role = Role.FILL
## Radius on the cake, in game units (whatever size the piece was built).
@export_range(0.01, 0.4) var reach: float = 0.1
## How often it is chosen among those with the same role.
@export_range(0.05, 5.0) var weight: float = 1.0
## Its colours in this cluster (empty: the decoration's own).
@export var colors: PackedColorArray = PackedColorArray()


func definition() -> DecorationDefinition:
	return Content.decoration(decoration) as DecorationDefinition
