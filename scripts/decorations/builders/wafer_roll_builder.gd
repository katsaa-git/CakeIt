@tool
class_name WaferRollBuilder
extends DecorationBuilder
## A rolled wafer stick (like a Pirouline), stood up in the top of the cake:
## golden wafer with chocolate spiralling round it, and the rolled layers
## showing at its open end.

## Length of the roll, in game units (0.7 = 7 cm).
@export_range(0.2, 1.5) var length: float = 0.7
@export_range(0.02, 0.15) var thickness: float = 0.05
@export var wafer: Color = Color(0.9, 0.72, 0.46)
@export var chocolate: Color = Color(0.36, 0.21, 0.13)
## Turns of the chocolate spiral along the roll.
@export_range(0.0, 12.0) var turns: float = 5.0

const RINGS: int = 36


func radius() -> float:
	return thickness * 1.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var r: float = thickness * 0.5
	var slant: float = turns * TAU
	var dark := Color(chocolate, 0.0)
	var gold := Color(wafer, 0.0)
	# Two strips wound round the stick, so the stripe's edges stay crisp. The
	# wafer is the wider one; the chocolate sits a hair lower.
	for strip: Array in [[0.0, 0.36, dark, 0.965], [0.36, 1.0, gold, 1.0]]:
		add_surface(out, RINGS, 5 if float(strip[1]) < 0.5 else 9, func(u: float, v: float) -> Vector3:
			var f: float = lerpf(float(strip[0]), float(strip[1]), u)
			var a: float = f * TAU + v * slant
			var edge: float = 1.0 - 0.05 * pow(absf(u * 2.0 - 1.0), 6.0)
			var ring: float = r * float(strip[3]) * edge
			return Vector3(cos(a) * ring, v * length, sin(a) * ring),
			func(u: float, v: float) -> Color:
				# Baked a little darker along the seams.
				var c: Color = strip[2]
				var toast: float = pow(absf(u * 2.0 - 1.0), 4.0) * 0.14 + 0.05 * sin(v * 40.0 + u * 9.0)
				return Color(c.darkened(clampf(toast, 0.0, 1.0)), 0.0))
	# The open end: a rolled sheet with a dark, hollow middle.
	add_surface(out, 1, 20, func(u: float, v: float) -> Vector3:
		var ring: float = r * lerpf(0.97, 0.62, v)
		return Vector3(cos(u * TAU) * ring, length, sin(u * TAU) * ring),
		func(_u: float, v: float) -> Color: return Color(gold.darkened(0.1 + 0.15 * v), 0.0))
	add_surface(out, 4, 20, func(u: float, v: float) -> Vector3:
		var ring: float = r * 0.62 * (1.0 - 0.5 * v * v)
		return Vector3(cos(u * TAU) * ring, length * (1.0 - 0.08 * v), sin(u * TAU) * ring),
		func(_u: float, v: float) -> Color: return Color(dark.darkened(0.3 * v), 0.0))
	# The sheet's loose end, a thin ridge curling into the middle.
	var curl := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(15):
		var t: float = float(k) / 14.0
		var a: float = t * TAU * 1.4
		curl.append(Vector3(cos(a) * r * lerpf(0.72, 0.2, t), length - r * 0.06, sin(a) * r * lerpf(0.72, 0.2, t)))
		radii.append(r * 0.08)
	add_tube(out, curl, radii, Color(gold.lightened(0.08), 0.0), 5)
	return out
