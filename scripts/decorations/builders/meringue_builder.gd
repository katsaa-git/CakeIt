@tool
class_name MeringueBuilder
extends DecorationBuilder
## A meringue kiss: crisp ridged meringue piped into a swirled cone with a
## curled peak, its ridges a shade lighter than its grooves, and a faint
## toasted blush at the base.

## Width at the base, in game units (0.26 = 2.6 cm).
@export_range(0.05, 0.6) var size: float = 0.26
@export_range(0.5, 2.0) var height: float = 1.15
@export_range(4, 12) var ridges: int = 8

const RINGS: int = 44


func radius() -> float:
	return size * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var star := StarProfile.new()
	star.points = ridges
	star.depth = 0.28
	star.ridge_fullness = 1.4
	star.squash = 1.0
	star.sides = ridges * 9
	var shape: ProfileShape = star.build()
	var colors: PackedColorArray = TubeBuilder.shaded_colors(shape, TINTABLE, 0.3)
	var r: float = size * 0.5
	var top: float = size * height
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	var twists := PackedFloat32Array()
	for k in range(RINGS + 1):
		var t: float = float(k) / float(RINGS)
		# Full at the bottom, drawn up into a peak that flops over a little.
		var s: float = r * (pow(maxf(1.0 - pow(t, 1.45), 0.0), 0.95) * (0.92 + 0.1 * sin(t * TAU * 1.6 + 0.6) * (1.0 - t)) + 0.03)
		# The tip was pulled away and curls over.
		var flop: float = smoothstep(0.72, 1.0, t)
		centers.append(Vector3(flop * flop * r * 0.36, top * (t - 0.09 * pow(smoothstep(0.84, 1.0, t), 2.0)), 0.0))
		ups.append(Vector3.BACK)
		scales.append(maxf(s, r * 0.03))
		twists.append(t * 1.9)
	var start: int = out.vertex_count()
	TubeBuilder.sweep(out, shape, colors, centers, ups, scales, twists, true, true)
	# A faint golden blush where it sat in the oven, near the base.
	for i in range(start, out.vertex_count()):
		var lift: float = out.verts[i].y / top
		var c: Color = out.colors[i]
		# Toasted at the foot, at the peak and along the ridges.
		var warm: float = (1.0 - smoothstep(0.0, 0.2, lift)) * 0.14 + smoothstep(0.8, 1.0, lift) * 0.22 + smoothstep(0.93, 1.0, c.g) * 0.05
		out.colors[i] = Color(c.r, c.g * (1.0 - warm * 0.45), c.b * (1.0 - warm), c.a)
	SweetSkin.paint(out, start, SweetSkin.Kind.MERINGUE)
	return out
