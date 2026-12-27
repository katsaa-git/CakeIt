@tool
class_name MotifStamp
extends StampShape
## A little ornament piped in a few strokes: bows, hearts, fleurs-de-lis. On
## the side of a cake it always stands upright, whichever way the bag moves;
## on the top its head points away from the middle of the drag.

## The strokes, one after the other. Their paths are (right, up, away from
## the cake), in tip radii.
@export var strokes: Array[CurveStamp] = []


func follows_direction() -> bool:
	return true


func shows_alone() -> bool:
	return true


## The motif's own frame: forward is its right-hand side, side() is up.
func _upright(context: StampContext) -> StampContext:
	var out := StampContext.new()
	out.origin = context.origin
	out.normal = context.normal
	out.radius = context.radius
	out.spacing = context.spacing
	out.color = context.color
	out.stripe = context.stripe
	out.stripe2 = context.stripe2
	out.shape = context.shape
	out.tip = context.tip
	out.rng = context.rng
	var up: Vector3 = Vector3.UP - context.normal * context.normal.y
	if context.normal.y > 0.6 or up.length_squared() < 0.01:
		up = context.side()
	out.forward = up.normalized().cross(context.normal).normalized()
	return out


func emit(out: MeshArrays, context: StampContext) -> void:
	var frame: StampContext = _upright(context)
	for stroke in strokes:
		stroke.emit(out, frame)


func collision_extent(context: StampContext) -> Array:
	var reach: float = 0.0
	var high: float = 0.0
	for stroke in strokes:
		var extent: Array = stroke.collision_extent(context)
		reach = maxf(reach, maxf(absf(float(extent[0])) + float(extent[1]), float(extent[2])))
		high = maxf(high, float(extent[3]))
	return [0.0, reach, reach, high]
