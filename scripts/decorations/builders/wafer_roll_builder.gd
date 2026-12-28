@tool
class_name WaferRollBuilder
extends DecorationBuilder
## A rolled wafer stick (like a Pirouline), stood up in the top of the cake:
## golden wafer with chocolate spiralling round it, and the rolled layers
## showing at its open end.

## Length of the roll, in game units (0.7 = 7 cm).
@export_range(0.2, 1.5) var length: float = 0.7
@export_range(0.02, 0.15) var thickness: float = 0.05
@export var wafer: Color = Color(0.89, 0.64, 0.32)
@export var chocolate: Color = Color(0.26, 0.13, 0.07)
@export var shape_seed: int = 1


func radius() -> float:
	return thickness * 1.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 577
	var wave: float = rng.randf() * TAU
	var r: float = thickness * 0.5
	var gold := Color(wafer, 0.0)
	# How far out the rolled sheet lies: its loose edge winds round the stick
	# as a low step, and the baked sheet is never perfectly even.
	var wall: Callable = func(a: float, v: float) -> float:
		var seam: float = fposmod(a / TAU + v * 1.6, 1.0)
		var step: float = 0.075 * seam * (1.0 - smoothstep(0.94, 1.0, seam))
		return r * (0.95 + step + 0.012 * sin(a * 3.0 + v * 23.0 + wave) + 0.01 * sin(v * 61.0 + a))
	# The rim is a little broken.
	var rim: Callable = func(a: float) -> float: return length * (1.0 + 0.004 * sin(a * 5.0 + wave) + 0.003 * sin(a * 11.0))
	add_surface(out, 40, 30, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var ring: float = wall.call(a, v)
		return Vector3(cos(a) * ring, v * rim.call(a), sin(a) * ring),
		func(_u: float, _v: float) -> Color: return gold, SweetSkin.charted(SweetSkin.Kind.WAFER))
	# The open end: a lip, then the hollow inside, dark with chocolate cream.
	add_surface(out, 2, 30, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		return Vector3(cos(a), 0.0, sin(a)) * wall.call(a, 1.0) * lerpf(1.0, 0.84, v) + Vector3(0.0, rim.call(a) + r * 0.03 * sin(v * PI), 0.0),
		func(_u: float, v: float) -> Color: return Color(gold.lightened(0.18 * sin(v * PI)), 0.0), SweetSkin.charted(SweetSkin.Kind.WAFER_END))
	add_surface(out, 4, 26, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		return Vector3(cos(a), 0.0, sin(a)) * wall.call(a, 1.0) * lerpf(0.84, 0.74, v) + Vector3(0.0, rim.call(a) - length * 0.09 * v, 0.0),
		func(_u: float, v: float) -> Color: return Color(gold.darkened(0.25 + 0.4 * v), 0.0), SweetSkin.charted(SweetSkin.Kind.WAFER_END))
	# Chocolate cream filling the middle, with a swirl on top.
	add_surface(out, 6, 24, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var d: float = 1.0 - v
		return Vector3(cos(a) * r * 0.8 * d, length * 0.955 + r * (0.1 * sin(a + d * 7.0) * d * (1.0 - d) * 4.0 + 0.16 * v), sin(a) * r * 0.8 * d),
		func(_u: float, _v: float) -> Color: return Color(chocolate, 0.0), SweetSkin.charted(SweetSkin.Kind.CREAM))
	# The sheet's inner end curls into it.
	var from: int = out.vertex_count()
	var curl := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(25):
		var t: float = float(k) / 24.0
		var a: float = wave + t * TAU * 1.2
		curl.append(Vector3(cos(a) * r * lerpf(0.72, 0.28, t), length * 0.985 - r * 0.1 * t, sin(a) * r * lerpf(0.72, 0.28, t)))
		radii.append(r * 0.06)
	add_tube(out, curl, radii, Color(gold.lightened(0.1), 0.0), 6)
	SweetSkin.paint(out, from, SweetSkin.Kind.WAFER_END)
	return out
