@tool
class_name KissStamp
extends StampShape
## One straight squeeze and a lift: a round dot, a pearl, or (with a star tip
## and a peak) a star. Spaced so they touch, dots make a pearl border.

## Height, in tip radii.
@export_range(0.3, 3.0) var height: float = 1.0
## 0 = a smooth round top, 1 = drawn up to a soft peak.
@export_range(0.0, 1.0) var peak: float = 0.0
## How far the bag turns while squeezing, in radians.
@export_range(0.0, 6.0) var twist: float = 0.0

const RINGS: int = 12


func shows_alone() -> bool:
	return peak > 0.5


func emit(out: MeshArrays, context: StampContext) -> void:
	var r: float = context.radius
	var colors: PackedColorArray = context.colors_for(context.shape)
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	var twists := PackedFloat32Array()
	var tall: float = (height + 0.25) * r
	for i in range(RINGS + 1):
		var v: float = float(i) / float(RINGS)
		var phi: float = v * PI * 0.5
		# A round dome: full at the foot, closing over the top.
		var dome_height: float = sin(phi)
		var dome: float = cos(phi) * (1.0 + 0.12 * sin(phi * 2.0))
		var kiss: float = pow(1.0 - v, 0.72) * (1.0 + 0.3 * sin(PI * minf(v * 1.25, 1.0)))
		centers.append(context.origin + context.normal * (lerpf(dome_height, v, peak) * tall - r * 0.25))
		ups.append(context.forward)
		scales.append(maxf(lerpf(dome, kiss, peak) * r, r * 0.02))
		twists.append(v * twist)
	TubeBuilder.sweep(out, context.shape, colors, centers, ups, scales, twists, false, true)


func collision_extent(context: StampContext) -> Array:
	return [0.0, context.radius, context.radius, context.radius * height]
