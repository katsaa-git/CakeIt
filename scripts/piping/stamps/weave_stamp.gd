@tool
class_name WeaveStamp
extends StampShape
## A band of basketweave from one drag: an upright bar at every step, with
## short bars laid across it, over one and under the next.

## How many bars high the band is.
@export_range(2, 10) var rows: int = 5
## Distance between two rows, in tip radii.
@export_range(1.0, 4.0) var row_height: float = 2.05

const RINGS: int = 12


func varies() -> bool:
	return false


func follows_direction() -> bool:
	return true


func repeats_every() -> int:
	return 2


func emit(out: MeshArrays, context: StampContext) -> void:
	var r: float = context.radius
	var side: Vector3 = context.side()
	var half: float = float(rows) * row_height * 0.5
	_bar(out, context, context.origin - side * half * r, context.origin + side * half * r, 0.1, 0.0)
	# Bars going across: each spans from the last upright to the next.
	var reach: float = context.spacing * 0.93
	for row in range(rows):
		if (row + context.index) % 2 != 0:
			continue
		var at: Vector3 = context.origin + side * (float(row) + 0.5 - float(rows) * 0.5) * row_height * r
		_bar(out, context, at - context.forward * reach, at + context.forward * reach, 0.06, 0.42)


## A flat bar with square, softly rounded ends, humped by `hump` in the middle.
func _bar(out: MeshArrays, context: StampContext, from: Vector3, to: Vector3, lift: float, hump: float) -> void:
	var r: float = context.radius
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	for i in range(RINGS + 1):
		var t: float = float(i) / float(RINGS)
		var ends: float = minf(t, 1.0 - t) / 0.12
		centers.append(from.lerp(to, t) + context.normal * r * (lift + hump * pow(sin(PI * t), 0.8)))
		ups.append(context.normal)
		scales.append(r * maxf(pow(sin(minf(ends, 1.0) * PI * 0.5), 0.35), 0.1))
	TubeBuilder.sweep(out, context.shape, context.colors_for(context.shape), centers, ups, scales, PackedFloat32Array(), true, true)


func collision_extent(context: StampContext) -> Array:
	return [0.0, context.spacing * 0.6, float(rows) * row_height * 0.5 * context.radius, context.radius * 0.7]
