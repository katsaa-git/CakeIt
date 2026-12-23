@tool
class_name LeafBuilder
extends DecorationBuilder
## A rose leaf lying on the cake with its tip toward +Z: a finely toothed
## edge, a sunken midrib with curved side veins, and a gentle arch that lifts
## the tip or an edge. `shape_seed` gives a different leaf.

## Half the length, in game units.
@export_range(0.03, 0.4) var size: float = 0.125
@export var shape_seed: int = 1


func radius() -> float:
	return size


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 2203
	var sway: float = rng.randf_range(-0.16, 0.16)
	var arch: float = rng.randf_range(0.14, 0.26)
	var curl: float = rng.randf_range(0.05, 0.3)
	var twist: float = rng.randf_range(-0.12, 0.12)
	var wide: float = rng.randf_range(0.46, 0.54)
	const VEINS: float = 6.0
	const ROWS: int = 28
	var outline: Callable = func(v: float) -> float:
		return wide * pow(maxf(sin(PI * clampf(pow(v, 0.78) * 0.985 + 0.012, 0.0, 1.0)), 0.0), 0.8)
	var place: Callable = func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		# Teeth along the edge, pointing at the tip.
		var tooth: float = 1.0 - 0.07 * fposmod(-v * float(ROWS) * 0.5, 1.0) * smoothstep(0.75, 1.0, absf(s)) * smoothstep(0.05, 0.2, v)
		var half: float = float(outline.call(v)) * tooth
		var x: float = s * half + sway * (v - 0.5) * (v - 0.5) * 2.0
		# Side veins sweep forward as they run out from the midrib.
		var vein: float = 0.5 + 0.5 * cos(TAU * (v * VEINS - absf(s) * 1.1))
		var y: float = 0.08 + arch * sin(PI * v) * 0.6 + curl * pow(v, 3.0) + absf(s) * half * 0.5 - s * s * half * 0.42
		y -= 0.022 * pow(vein, 4.0) * (1.0 - s * s) * sin(PI * v)
		y += twist * s * v * v
		return Vector3(x, y, v * 2.0 - 1.0) * size
	var paint: Callable = func(u: float, v: float) -> Color:
		var s: float = absf(u * 2.0 - 1.0)
		var vein: float = pow(0.5 + 0.5 * cos(TAU * (v * VEINS - s * 1.1)), 5.0) * (1.0 - s * 0.8)
		var pale: float = clampf(vein * 0.4 + (1.0 - smoothstep(0.0, 0.16, s)) * 0.7, 0.0, 1.0)
		var c: Color = Color(0.86, 0.9, 0.84).lerp(Color(1.25, 1.2, 1.12), pale).lerp(Color(1.0, 0.98, 0.8), smoothstep(0.8, 1.0, s) * 0.5)
		return Color(c, 1.0)
	add_petal(out, ROWS, 10, place, paint, func(_u: float, _v: float) -> Color: return Color(1.15, 1.12, 1.05, 1.0), size * 0.02)
	var stalk := PackedVector3Array()
	for k in range(4):
		var t: float = float(k) / 3.0
		stalk.append(Vector3(sway * 0.5 + 0.02 * t, 0.1 - 0.02 * t, -0.94 - 0.26 * t) * size)
	add_tube(out, stalk, PackedFloat32Array([size * 0.03, size * 0.028, size * 0.028, size * 0.036]), Color(0.95, 0.95, 0.85, 1.0), 6)
	return out
