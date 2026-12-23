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
	var outer: float = start_radius + growth * turns
	var sheet: Callable = func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		var theta: float = TAU * turns * v + 0.5
		var r: float = start_radius + growth * turns * v
		# Narrow where the knife bit in, wide in the middle, ragged at the ends.
		var wide: float = lerpf(0.84, 1.0, smoothstep(0.0, 0.35, v)) * lerpf(1.0, 0.9, smoothstep(0.88, 1.0, v))
		wide += (0.035 * sin(v * 14.0 + wave.x + signf(s)) + 0.012 * sin(v * 37.0 + wave.y)) * absf(s)
		var z: float = (s * 0.5 * wide + drift * turns * (v - 0.5)) * length
		r *= 1.0 + 0.05 * s * sin(wave.z)
		return Vector3(cos(theta) * r, sin(theta) * r + outer, z)
	var paint: Callable = func(u: float, v: float) -> Color:
		# Fine scrape lines run round the curl.
		var line: float = 0.94 + 0.06 * sin(u * 37.0 + wave.x) * sin(u * 91.0) - 0.1 * smoothstep(0.9, 1.0, v)
		return Color(line, line, line, 1.0)
	var steps: int = int(turns * 20.0)
	add_petal(out, steps, 5, sheet, paint, func(u: float, v: float) -> Color:
		var c: Color = paint.call(u, v)
		return Color(c.r * 0.9, c.g * 0.88, c.b * 0.86, 1.0), minf(growth * 0.45, 0.0045))
	return out


func radius() -> float:
	return length * 0.5
