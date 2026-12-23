@tool
class_name SwirlStamp
extends StampShape
## A soft-serve swirl: the bag circles round from the outside in, climbing as
## it goes, and lifts off in a peak. The top of every good cupcake.

@export_range(1.0, 5.0) var turns: float = 2.6
## Radius of the bottom ring's centre line, in tip radii.
@export_range(0.5, 4.0) var reach: float = 1.35
## How high the last turn sits, in tip radii.
@export_range(0.5, 5.0) var climb: float = 2.3
## Turn of the ridges from start to end, in radians.
@export_range(0.0, 6.0) var twist: float = 1.8

const RINGS_PER_TURN: int = 28


func shows_alone() -> bool:
	return true


func emit(out: MeshArrays, context: StampContext) -> void:
	var r: float = context.radius
	var colors: PackedColorArray = context.colors_for(context.shape)
	var side: Vector3 = context.side()
	var start: float = context.rng.randf() * TAU
	var steps: int = int(turns * float(RINGS_PER_TURN))
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	var twists := PackedFloat32Array()
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var theta: float = start + t * turns * TAU
		var rho: float = r * reach * (1.0 - smoothstep(0.12, 1.0, t))
		var thickness: float = lerpf(0.5, 1.0, smoothstep(0.0, 0.08, t)) * lerpf(1.0, 0.72, t)
		var height: float = 0.5 + climb * pow(t, 1.15)
		if t > 0.86:
			# Lift off: thin to a peak, straight up.
			var u: float = (t - 0.86) / 0.14
			thickness *= pow(1.0 - u, 0.8)
			height += 0.75 * u * u
		var radial: Vector3 = context.forward * cos(theta) + side * sin(theta)
		centers.append(context.origin + radial * rho + context.normal * r * height)
		# Near the middle the path turns upward; keep the ridges facing out.
		ups.append((context.normal * (1.0 - smoothstep(0.8, 1.0, t)) + radial * (0.25 + smoothstep(0.8, 1.0, t))).normalized())
		scales.append(maxf(r * thickness, r * 0.02))
		twists.append(t * twist)
	TubeBuilder.sweep(out, context.shape, colors, centers, ups, scales, twists, true, true)


func collision_extent(context: StampContext) -> Array:
	var size: float = context.radius * (reach + 0.9)
	return [0.0, size, size, context.radius * (climb + 1.2)]
