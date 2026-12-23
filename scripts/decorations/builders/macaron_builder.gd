@tool
class_name MacaronBuilder
extends DecorationBuilder
## A French macaron lying on its side... or rather on its back: two smooth
## domed shells in the picked colour, each with a ruffled "foot", sandwiching
## a layer of cream filling.

## Width of the macaron, in game units (0.34 = 3.4 cm).
@export_range(0.1, 0.8) var size: float = 0.34
@export var filling: Color = Color(1.0, 0.95, 0.86)


func radius() -> float:
	return size * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var r: float = size * 0.5
	var shell: float = size * 0.17
	var foot: float = size * 0.075
	var cream: float = size * 0.1
	# Bottom shell, dome down, then its foot, the filling, the top foot and
	# the top shell, dome up.
	_shell(out, r, shell, shell, -1.0)
	_foot(out, r, shell, foot, 1.0)
	var middle: float = shell + foot + cream * 0.5
	# The filling: piped in, squeezed out in a soft, slightly uneven bulge.
	add_surface(out, 8, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var t: float = v * 2.0 - 1.0
		var ring: float = r * (0.84 + 0.1 * sqrt(maxf(1.0 - t * t, 0.0)) + 0.012 * sin(a * 5.0) + 0.008 * sin(a * 9.0 + 1.0))
		return Vector3(cos(a) * ring, middle + t * cream * 0.62, sin(a) * ring),
		func(_u: float, _v: float) -> Color: return Color(filling, 0.0))
	_foot(out, r, shell + foot + cream, foot, -1.0)
	_shell(out, r, shell + foot * 2.0 + cream, shell, 1.0)
	return out


## A smooth shell from `base`, bulging up or down.
func _shell(out: MeshArrays, r: float, base: float, tall: float, way: float) -> void:
	add_surface(out, 12, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		# Straight-sided at the rim and nearly flat on top.
		var ring: float = r * pow(maxf(cos(v * PI * 0.5), 0.0), 0.72)
		return Vector3(cos(a) * ring, base + way * tall * pow(sin(v * PI * 0.5), 0.92), sin(a) * ring),
		func(_u: float, v: float) -> Color:
			var baked_edge: float = 1.0 - 0.05 * (1.0 - smoothstep(0.0, 0.25, v))
			return Color(baked_edge, baked_edge * 0.99, baked_edge * 0.97, 1.0), Callable(), way < 0.0)


## The frilly foot round a shell's rim: airy, bubbly and a little uneven.
func _foot(out: MeshArrays, r: float, y: float, tall: float, way: float) -> void:
	add_surface(out, 6, 96, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var bubbles: float = 0.5 * absf(sin(a * 19.0 + sin(a * 4.0) * 1.7)) + 0.3 * absf(sin(a * 31.0 + v * 4.0)) + 0.2 * sin(a * 7.0 + 0.6)
		var ring: float = r * (0.965 + (0.03 + 0.035 * bubbles) * sin(PI * clampf(v * 0.9 + 0.08, 0.0, 1.0)))
		return Vector3(cos(a) * ring, y + tall * v, sin(a) * ring),
		func(u: float, v: float) -> Color:
			var pit: float = 0.86 + 0.1 * absf(sin(u * TAU * 19.0 + sin(u * TAU * 4.0) * 1.7)) - 0.06 * sin(v * PI)
			return Color(pit, pit * 0.985, pit * 0.96, 1.0))
	# Close the foot in toward the filling.
	var lid: float = y + (tall if way > 0.0 else 0.0)
	add_surface(out, 1, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var ring: float = r * lerpf(0.975, 0.78, v)
		return Vector3(cos(a) * ring, lid, sin(a) * ring),
		func(_u: float, _v: float) -> Color: return Color(0.86, 0.85, 0.83, 1.0), Callable(), way < 0.0)
