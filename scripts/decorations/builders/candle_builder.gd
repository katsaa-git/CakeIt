@tool
class_name CandleBuilder
extends DecorationBuilder
## A birthday candle: a slim wax stick with spiral stripes in the picked
## colour, a melted rim with a few wax runs, a wick, and a flame (drawn by
## the decoration layer).

@export_range(0.01, 0.1) var candle_radius: float = 0.032
@export_range(0.1, 1.0) var height: float = 0.5
## Number of spiral stripes.
@export_range(0, 6) var stripes: int = 2
## How many turns the stripes make from bottom to top.
@export_range(0.0, 4.0) var turns: float = 1.6

const SEGMENTS: int = 32
const RINGS: int = 24


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var wax := Color(1.0, 0.98, 0.94, 0.0)
	for i in range(RINGS + 1):
		var y: float = height * float(i) / float(RINGS)
		for j in range(SEGMENTS + 1):
			var a: float = TAU * float(j) / float(SEGMENTS)
			var n := Vector3(cos(a), 0.0, sin(a))
			var stripe: float = fposmod(a / TAU * float(stripes) + y / height * turns, 1.0)
			var color: Color = TINTABLE if stripes > 0 and stripe < 0.42 else wax
			out.add_vertex(n * candle_radius + Vector3(0.0, y, 0.0), n, color, Vector2(float(j) / float(SEGMENTS), y / height))
	for i in range(RINGS):
		for j in range(SEGMENTS):
			var a: int = i * (SEGMENTS + 1) + j
			out.add_triangle(a, a + 1, a + SEGMENTS + 1)
			out.add_triangle(a + 1, a + SEGMENTS + 2, a + SEGMENTS + 1)
	# A soft, melted top: a round lip with a shallow pool of wax in it.
	add_lathe(out, PackedVector2Array([
		Vector2(candle_radius * 0.99, height - 0.012), Vector2(candle_radius * 1.12, height - 0.004), Vector2(candle_radius * 1.13, height + 0.006),
		Vector2(candle_radius * 0.98, height + 0.014), Vector2(candle_radius * 0.78, height + 0.012), Vector2(candle_radius * 0.5, height + 0.004), Vector2(0.0, height + 0.002)]), wax, SEGMENTS)
	# Wax runs of different lengths, each ending in a bead.
	for run: Vector3 in [Vector3(0.6, 0.085, 0.0095), Vector3(2.5, 0.05, 0.0085), Vector3(4.4, 0.12, 0.01)]:
		var out_dir := Vector3(cos(run.x), 0.0, sin(run.x))
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in range(10):
			var t: float = float(i) / 9.0
			points.append(out_dir * candle_radius * 1.0 + Vector3(0.0, height + 0.004 - run.y * t, 0.0))
			radii.append(run.z * (lerpf(1.15, 0.8, t / 0.7) if t < 0.7 else lerpf(0.8, 1.15, sin((t - 0.7) / 0.2 * PI * 0.5)) if t < 0.9 else 0.72))
		add_tube(out, points, radii, wax, 8)
	var wick: Dictionary = LatheMesh.rounded_cylinder_profile(0.004, 0.045, 0.002, 2)
	var wick_arrays: MeshArrays = LatheMesh.build_arrays(wick["points"], wick["normals"], 8, Callable(), 0, Color(0.22, 0.17, 0.13, 0.0))
	add_transformed(out, wick_arrays, Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0)))
	return out


func radius() -> float:
	return candle_radius * 1.5


func flame_offset() -> Vector3:
	return Vector3(0.0, height + 0.085, 0.0)
