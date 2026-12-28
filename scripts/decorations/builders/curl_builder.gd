@tool
class_name CurlBuilder
extends DecorationBuilder
## A chocolate curl: a thin sheet of chocolate rolled up into a loose
## spiral, lying on its side. Its ends are ragged and the roll drifts sideways a
## little, the way a shaving comes off the block.

## Length of the roll, in game units.
@export_range(0.03, 0.5) var length: float = 0.14
@export_range(0.5, 3.0) var turns: float = 1.6
@export_range(0.002, 0.03) var start_radius: float = 0.007
## How fast the spiral opens up per turn, in game units.
@export_range(0.002, 0.05) var growth: float = 0.014


@export var shape_seed: int = 1
## How far the roll slides along itself per turn, as a fraction of its length.
@export_range(0.0, 1.0) var drift: float = 0.1


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 397
	var wave := Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	var skew: float = rng.randf_range(-0.16, 0.16)
	var outer: float = start_radius + growth * turns
	var sheet: Callable = func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		var theta: float = TAU * turns * v + 0.5
		# The roll loosens as it goes; its last flap lifts away.
		var r: float = start_radius + growth * turns * v + growth * 0.9 * pow(maxf(v - 0.86, 0.0) / 0.14, 2.0)
		# Narrow where the blade bit in, wide in the middle, feathered ends.
		var wide: float = lerpf(0.62, 1.0, smoothstep(0.0, 0.45, v)) * lerpf(1.0, 0.72, smoothstep(0.9, 1.0, v))
		wide += (0.03 * sin(v * 17.0 + wave.x + signf(s) * 1.7) + 0.018 * sin(v * 43.0 + wave.y * signf(s)) + 0.01 * sin(v * 97.0 + wave.z)) * s * s
		var z: float = (s * 0.5 * wide + drift * turns * (v - 0.5) + skew * (v - 0.5)) * length
		# Looser at one end than the other, and never perfectly round.
		r *= 1.0 + 0.12 * s * sin(wave.z) + 0.03 * sin(theta * 2.0 + wave.y)
		return Vector3(cos(theta) * r, sin(theta) * r + outer * 0.96, z)
	var paint: Callable = func(_u: float, v: float) -> Color:
		# In shadow deep inside the roll.
		var deep: float = lerpf(0.66, 1.0, smoothstep(0.0, 0.55, v))
		return Color(deep, deep, deep, 1.0)
	add_petal(out, int(turns * 26.0), 8, sheet, paint, func(u: float, v: float) -> Color:
		var c: Color = paint.call(u, v)
		return Color(c.r * 0.86, c.g * 0.84, c.b * 0.82, 1.0), minf(growth * 0.5, 0.0055), SweetSkin.charted(SweetSkin.Kind.CURL))
	return out


func radius() -> float:
	return length * 0.5
