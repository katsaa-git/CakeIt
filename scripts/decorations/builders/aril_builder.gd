@tool
class_name ArilBuilder
extends DecorationBuilder
## A pomegranate seed: a plump, slightly angular teardrop, clear red juice
## round a pale kernel (drawn by fruit.gdshader), lying on its side.

## Length, in game units (0.06 = 6 mm).
@export_range(0.02, 0.2) var length: float = 0.066
@export var shape_seed: int = 1


func radius() -> float:
	return length * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 911
	var turn: float = rng.randf() * TAU
	var sides: float = 5.0 if rng.randf() < 0.5 else 4.0
	var bend: float = rng.randf_range(-0.14, 0.14)
	add_surface(out, 14, 18, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = 0.34 * pow(maxf(sin(PI * pow(clampf(v, 0.0, 1.0), 0.8)), 0.0), 0.72)
		# Pressed flat by its neighbours in the fruit: faint facets.
		r *= 1.0 + 0.05 * cos(a * sides + turn)
		return Vector3(cos(a) * r + bend * v * v, 0.31 + sin(a) * r * 0.92, 0.5 - v) * length,
		func(_u: float, v: float) -> Color:
			return Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.0, 0.86, 0.78, 0.75), smoothstep(0.82, 1.0, v)),
		func(u: float, v: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.ARIL, Vector2(u, v)))
	return out
