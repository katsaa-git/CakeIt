@tool
class_name ClusterMix
extends Resource
## What a cluster is made of. Laid by ClusterLayer; the pieces it leaves on
## the cake are ordinary decorations.

@export var members: Array[ClusterMember] = []
## Half the width of the band it makes, in game units.
@export_range(0.05, 0.6) var width: float = 0.2


func with_role(role: ClusterMember.Role) -> Array[ClusterMember]:
	return members.filter(func(member: ClusterMember) -> bool: return member.role == role)


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if with_role(ClusterMember.Role.FOCAL).is_empty():
		problems.append("a cluster needs a focal piece")
	for member in members:
		var found: DecorationDefinition = member.definition()
		if found == null or found.id != member.decoration:
			problems.append("unknown decoration %s in a cluster" % member.decoration)
		elif found.is_unique() or found.cluster != null:
			problems.append("%s cannot be part of a cluster" % member.decoration)
	return problems
