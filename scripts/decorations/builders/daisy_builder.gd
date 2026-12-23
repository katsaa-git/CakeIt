@tool
class_name DaisyBuilder
extends DecorationBuilder
## Open, flat-faced flowers: a ring (or two) of thin petals in the picked
## colour round a middle that keeps its own colour. A daisy has slim, grooved
## petals with nibbled tips and a sunny button of tiny florets; a sunflower
## two rows of pointed petals round a big brown seed head; a forget-me-not
## five round petals with a white star round a tiny golden eye.

@export_range(4, 32) var petals: int = 14
## Petal length, in game units.
@export_range(0.01, 0.3) var petal_length: float = 0.085
## Petal width, as a fraction of its length.
@export_range(0.05, 1.2) var petal_width: float = 0.28
## Rows of petals (2 = a second row tucked between the first).
@export_range(1, 2) var rows: int = 1
## Pointed petal tips (sunflowers) instead of rounded ones.
@export var pointed: bool = false
@export var center_color: Color = Color(0.98, 0.8, 0.3)
## Size of the middle, as a fraction of the petal length.
@export_range(0.1, 1.5) var center_size: float = 0.27
## How many tiny florets cover the middle (0 = a smooth button).
@export_range(0, 120) var florets: int = 0
## A ring of white at the petals' feet (forget-me-nots).
@export var white_eye: bool = false
@export var shape_seed: int = 1


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 1613
	for row in range(rows):
		for i in range(petals):
			var a: float = TAU * (float(i) + 0.5 * float(row) + rng.randf_range(-0.16, 0.16)) / float(petals)
			_petal(out, rng, a, row, i)
	_middle(out, rng)
	return out


func _petal(out: MeshArrays, rng: RandomNumberGenerator, angle: float, row: int, index: int) -> void:
	var length: float = petal_length * rng.randf_range(0.9, 1.06)
	var half: float = length * petal_width * 0.5 * rng.randf_range(0.92, 1.1)
	var small: bool = white_eye
	# Each petal lifts from the middle, arches over and droops at its tip.
	var lift: float = rng.randf_range(0.3, 0.42) + (0.16 if row == 1 else 0.0)
	var droop: float = rng.randf_range(0.1, 0.24)
	var twist: float = rng.randf_range(-0.22, 0.22)
	var nibble: float = rng.randf() * TAU
	var layer: float = float(index % 2) * 0.03 + (0.02 if row == 1 else 0.06) + (0.12 if small else 0.0)
	var turn := Basis(Vector3.UP, angle)
	var place: Callable = func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		var wide: float
		var along: float = v
		if pointed:
			wide = pow(maxf(sin(PI * clampf(pow(v, 0.72) * 0.96 + 0.035, 0.0, 1.0)), 0.0), 0.85)
		else:
			wide = lerpf(0.32 if small else 0.45, 1.0, sin(minf(v * 1.5, 1.0) * PI * 0.5))
			along = v * (1.0 - (0.36 if small else 0.16) * pow(absf(s), 2.6) * smoothstep(0.3, 1.0, v))
			if not small:
				along -= 0.03 * smoothstep(0.7, 1.0, v) * cos(s * 7.0 + nibble)
		var x: float = s * half * wide
		var y: float = lift * along * length - droop * along * along * length + layer * petal_length
		# Two soft grooves down the length, and edges turned down a little.
		y += half * (0.16 * cos(s * 5.5) * sin(PI * minf(v * 1.1, 1.0)) * (0.0 if small else 1.0) - 0.22 * s * s + twist * s * v)
		if small:
			y += half * 0.42 * s * s * v
		return turn * Vector3(x, y, petal_length * center_size * 0.45 + along * length)
	var shade: float = rng.randf_range(0.95, 1.0) - 0.1 * float(row)
	var paint: Callable = func(u: float, v: float) -> Color:
		if white_eye and v < 0.2:
			return Color(1.0, 1.0, 0.95, 0.35)
		var groove: float = 0.0 if small else 0.05 * (0.5 - 0.5 * cos((u * 2.0 - 1.0) * 5.5))
		var foot: float = 1.0 - smoothstep(0.0, 0.55, v)
		var c := Color(1.0, 0.92, 0.8).lerp(Color.WHITE, 1.0 - foot * 0.7) if not small else Color.WHITE
		return Color(c.r * (shade - groove), c.g * (shade - groove), c.b * (shade - groove), 1.0)
	var under: Callable = func(_u: float, _v: float) -> Color: return Color(0.93, 0.93, 0.93, 1.0)
	add_petal(out, 4 if small else 6, 4 if small or pointed else 6, place, paint, under, petal_length * 0.02)


func _middle(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var middle := Color(center_color, 0.0)
	var r: float = petal_length * center_size
	var base: float = petal_length * (0.24 if white_eye else 0.1)
	var dome: float = 0.42 if florets > 60 else 0.6
	if white_eye:
		# A tiny golden ring with a hollow in it.
		add_lathe(out, PackedVector2Array([Vector2(r, base * 0.3), Vector2(r * 1.02, base + r * 0.25), Vector2(r * 0.7, base + r * 0.5), Vector2(r * 0.35, base + r * 0.2), Vector2(0.0, base + r * 0.1)]), middle, 8)
		return
	add_sphere(out, Vector3(0.0, base, 0.0), r, middle.darkened(0.12) if florets > 0 else middle, 7, 14, Vector3(1.0, dome, 1.0))
	# Florets in a sunflower spiral, darker and tighter toward the middle.
	for k in range(florets):
		var f: float = sqrt((float(k) + 0.5) / float(florets))
		var a: float = float(k) * 2.39996
		var d: float = f * r * 0.96
		var h: float = base + r * dome * sqrt(maxf(1.0 - f * f * 0.92, 0.0))
		var tone: Color = middle.darkened(0.26 * (1.0 - f)).lerp(middle.lightened(0.2), smoothstep(0.6, 1.0, f) * rng.randf_range(0.3, 1.0))
		var grain: float = r * 1.05 / sqrt(float(florets)) * rng.randf_range(0.85, 1.1)
		add_sphere(out, Vector3(cos(a) * d, h, sin(a) * d), grain, Color(tone, 0.0), 3, 5)


func radius() -> float:
	return petal_length * (1.0 + center_size * 0.6)
