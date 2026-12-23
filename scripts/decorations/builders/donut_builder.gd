@tool
class_name DonutBuilder
extends DecorationBuilder
## A mini donut: a golden ring of dough with a glossy glaze over its top in
## the picked colour, dripping a little at the edge, and a scatter of tiny
## rainbow sprinkles.

## Outer width, in game units (0.36 = 3.6 cm).
@export_range(0.1, 0.8) var size: float = 0.36
@export var dough: Color = Color(0.84, 0.58, 0.32)
@export var sprinkles: bool = true

const AROUND: int = 40
const TUBE: int = 16


func radius() -> float:
	return size * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var ring: float = size * 0.31
	var tube: float = size * 0.185
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# The dough: golden brown, with the pale band fried doughnuts have.
	add_surface(out, 20, AROUND, func(u: float, v: float) -> Vector3: return _on_ring(u, v * TAU, ring, tube, 0.0),
		func(u: float, v: float) -> Color:
			var side: float = absf(sin(v * TAU))
			var pale: float = 1.0 - smoothstep(0.08, 0.34, side + 0.05 * sin(u * TAU * 5.0))
			return Color(dough.darkened(0.08).lerp(Color(0.97, 0.84, 0.6), pale * 0.75), 0.0))
	# The glaze: from its wavy outer rim over the top to its inner rim, thick
	# and rounded where it stops.
	var outer_edge: Callable = func(u: float) -> float:
		var a: float = u * TAU
		return -0.12 - 0.26 * pow(0.5 + 0.5 * sin(a * 6.0 + sin(a * 2.0) * 1.2), 2.0) * (0.55 + 0.45 * sin(a * 3.0 + 1.0)) - 0.06 * sin(a * 2.0)
	var glaze_at: Callable = func(u: float, v: float) -> Vector3:
		var from: float = outer_edge.call(u)
		var to: float = PI + 0.12 + 0.1 * sin(u * TAU * 5.0 + 2.0)
		var angle: float = lerpf(from, to, v)
		var depth: float = size * 0.02 * pow(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 14.0), 0.0), 0.5)
		# It gathers into a fat lip along the lower edge.
		depth *= 1.0 + 0.55 * exp(-pow((v - 0.05) / 0.05, 2.0))
		return _on_ring(u, angle, ring, tube, depth)
	add_surface(out, TUBE + 10, 64, func(u: float, v: float) -> Vector3: return glaze_at.call(u, 0.5 - 0.5 * cos(PI * v)),
		func(_u: float, _v: float) -> Color: return TINTABLE)
	if sprinkles:
		var colours: Array[Color] = [Color(0.96, 0.42, 0.56), Color(0.42, 0.7, 0.95), Color(1.0, 0.82, 0.3), Color(0.5, 0.8, 0.54), Color(1.0, 1.0, 1.0), Color(0.72, 0.56, 0.92)]
		for k in range(30):
			var u: float = (float(k) + rng.randf_range(-0.4, 0.4)) / 30.0
			var v: float = rng.randf_range(0.2, 0.8)
			var p: Vector3 = glaze_at.call(u, v)
			var side_u: Vector3 = (glaze_at.call(u + 0.004, v) - p).normalized()
			var side_v: Vector3 = (glaze_at.call(u, v + 0.01) - p).normalized()
			var n: Vector3 = side_v.cross(side_u).normalized()
			var turn: float = rng.randf() * PI
			var along: Vector3 = side_u * cos(turn) + side_v * sin(turn)
			var rod := Basis(n.cross(along), n, along)
			add_blob(out, Transform3D(rod, p + n * size * 0.007), 1.0, Color(colours[rng.randi() % colours.size()], 0.0), Vector3(size * 0.0125, size * 0.0125, size * 0.036), 5, 7)
	return out


## A point on the ring lying on the cake: `u` round the ring, `angle` round
## the dough (0 outside, PI/2 on top), pushed out by `lift`.
func _on_ring(u: float, angle: float, ring: float, tube: float, lift: float) -> Vector3:
	var a: float = u * TAU
	var radial := Vector3(cos(a), 0.0, sin(a))
	var r: float = tube * (1.0 + 0.025 * sin(a * 3.0)) + lift
	return radial * (ring + cos(angle) * r) + Vector3.UP * (tube * 0.86 + sin(angle) * r * 0.86)
