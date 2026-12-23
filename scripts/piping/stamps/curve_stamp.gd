@tool
class_name CurveStamp
extends StampShape
## A short curved stroke repeated along the drag, drawn as data: the bag
## passes smoothly through `path`, squeezing by `thickness` at each point.
## Reverse shells, rope hooks and scrolls are all one of these.

## Points in tip radii: (along the drag, across it, away from the cake).
@export var path: PackedVector3Array = PackedVector3Array()
## Thickness at each point, as a fraction of the tip radius.
@export var thickness: PackedFloat32Array = PackedFloat32Array()
## Every second one is mirrored across the drag.
@export var alternate: bool = false
## Turn of the ridges from start to end, in radians.
@export_range(-6.0, 6.0) var twist: float = 0.0
## Rings between two points of the path.
@export_range(2, 12) var detail: int = 5


func follows_direction() -> bool:
	return true


func repeats_every() -> int:
	return 2 if alternate else 1


func emit(out: MeshArrays, context: StampContext) -> void:
	var count: int = mini(path.size(), thickness.size())
	if count < 2:
		return
	var r: float = context.radius
	var side: Vector3 = context.side()
	if alternate and context.index % 2 == 1:
		side = -side
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	var twists := PackedFloat32Array()
	var steps: int = (count - 1) * detail
	for i in range(steps + 1):
		var at: float = float(i) / float(detail)
		var k: int = mini(int(at), count - 2)
		var t: float = at - float(k)
		var before: int = maxi(k - 1, 0)
		var after: int = mini(k + 2, count - 1)
		var p: Vector3 = path[k].cubic_interpolate(path[k + 1], path[before], path[after], t)
		var size: float = maxf(cubic_interpolate(thickness[k], thickness[k + 1], thickness[before], thickness[after], t), 0.03)
		# Rounded ends, whatever the squeeze there.
		size *= sqrt(clampf(float(i) / float(detail) * 1.6 + 0.04, 0.0, 1.0))
		centers.append(context.origin + (context.forward * p.x + side * p.y + context.normal * p.z) * r)
		ups.append(context.normal)
		scales.append(size * r)
		twists.append(twist * float(i) / float(steps))
	TubeBuilder.sweep(out, context.shape, context.colors_for(context.shape), centers, ups, scales, twists, true, true)


func collision_extent(context: StampContext) -> Array:
	var low := Vector3.INF
	var high := -Vector3.INF
	for p in path:
		low = low.min(p)
		high = high.max(p)
	var r: float = context.radius
	return [(low.x + high.x) * 0.5 * r, ((high.x - low.x) * 0.5 + 0.7) * r, (maxf(absf(low.y), absf(high.y)) + 0.7) * r, (high.z + 0.6) * r]
