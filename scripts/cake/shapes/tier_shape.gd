class_name TierShape
extends RefCounted
## How to build one kind of tier .
## Everything that depends on the tier's outline goes through here, so a new
## shape is one new subclass registered in `get_shape()`.

static var _shapes: Dictionary = {}


static func get_shape(shape_id: StringName) -> TierShape:
	if _shapes.is_empty():
		for each in TierOutline.SHAPES:
			_shapes[each] = OutlineTierShape.new(each)
	return _shapes.get(shape_id, _shapes[&"round"])


## The visible tier mesh, in tier-local space (origin at the bottom centre).
func build_mesh(_tier: TierData) -> ArrayMesh:
	return null


## Collision shape matching the visible surface.
func build_collision(_tier: TierData) -> Shape3D:
	return null


## Radius of the softened edges.
func edge_radius(tier: TierData) -> float:
	return minf(0.055, tier.height * 0.12)
