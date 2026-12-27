@tool
class_name SliceBuilder
extends DecorationBuilder
## A round slice of fruit lying flat: citrus (orange, lemon) with uneven,
## juicy segments full of little sacs, white pith and a pored rind, or kiwi with its pale core, ring of
## black seeds and fuzzy brown edge. The cut face is drawn per pixel by
## fruit.gdshader; all its colours are its own.

enum Style { CITRUS, KIWI }

@export var style: Style = Style.CITRUS
## Radius of the slice, in game units (0.26 = a 5 cm wide slice).
@export_range(0.05, 0.5) var size: float = 0.26
@export_range(0.01, 0.1) var thickness: float = 0.042
@export var flesh: Color = Color(1.0, 0.55, 0.1)
@export var rind: Color = Color(0.98, 0.5, 0.08)
## Lemons: fewer, paler segments, thicker pith and a pip or two.
@export var pips: bool = false
@export var shape_seed: int = 1


func radius() -> float:
	return size


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 2741
	var phase := Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	var kiwi: bool = style == Style.KIWI
	# A slice is never quite round or quite flat.
	var reach: Callable = func(a: float) -> float:
		return size * (1.0 + 0.022 * cos(a * 2.0 + phase.x) + 0.012 * cos(a * 3.0 + phase.y) + 0.005 * cos(a * 7.0 + phase.z))
	var warp: Callable = func(a: float, r: float) -> float:
		return thickness * 0.24 * r * r * (1.0 + cos(a * 2.0 + phase.z))
	var edge: Color = Color(0.42, 0.3, 0.16, 0.0) if kiwi else Color(rind, 0.0)
	# The rind: a soft-cornered band from the underside up to the cut.
	add_surface(out, 6, 48, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var bow: float = pow(absf(v * 2.0 - 1.0), 5.0)
		var r: float = float(reach.call(a)) - thickness * 0.22 * bow
		return Vector3(cos(a) * r, thickness * v + float(warp.call(a, 1.0)), sin(a) * r),
		func(_u: float, _v: float) -> Color: return edge,
		func(u: float, v: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.KIWI_SKIN if kiwi else FruitSkin.Kind.PEEL, Vector2(u, v)))
	# The cut face, from the rim to the middle.
	var skin: int = FruitSkin.Kind.KIWI_CUT if kiwi else (FruitSkin.Kind.LEMON_CUT if pips else FruitSkin.Kind.CITRUS_CUT)
	add_surface(out, 6, 48, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var f: float = 1.0 - v
		var r: float = (float(reach.call(a)) - thickness * 0.22) * f
		return Vector3(cos(a) * r, thickness * (1.0 + (0.08 * (1.0 - f * f) if kiwi else -0.05 * (1.0 - f * f))) + float(warp.call(a, f)), sin(a) * r),
		func(_u: float, _v: float) -> Color: return Color(flesh, 0.0),
		func(u: float, v: float) -> Vector2: return FruitSkin.chart(skin, Vector2(cos(u * TAU), sin(u * TAU)) * (1.0 - v)))
	return out
