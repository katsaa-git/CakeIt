@tool
class_name CherryBuilder
extends DecorationBuilder
## A glossy cherry: a slightly heart-shaped fruit with a soft crease down one
## side, a deep dimple on top and a long, curving stem with a knobbly end.

## Radius of the cherry, in game units.
@export_range(0.02, 0.2) var size: float = 0.066
@export var stem_color: Color = Color(0.47, 0.5, 0.2)
@export var shape_seed: int = 1


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 4793
	var crease: float = rng.randf() * TAU
	var wide: float = rng.randf_range(1.0, 1.08)
	add_surface(out, 22, 28, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var phi: float = PI * v
		var ring: float = sin(phi) * (1.0 + 0.09 * sin(phi) * -cos(phi))
		# The shoulders rise round the dimple; the crease runs into it.
		var y: float = 0.9 - 0.9 * cos(phi)
		var dip: float = smoothstep(0.78, 1.0, v)
		y -= dip * dip * 0.42
		var away: float = 1.0 - cos(a - crease)
		var groove: float = exp(-away * 26.0) * smoothstep(0.1, 0.5, v)
		ring *= 1.0 - 0.055 * groove
		return Vector3(cos(a) * ring * wide, y, sin(a) * ring) * size,
		func(_u: float, v: float) -> Color:
			var deep: float = 1.0 - 0.45 * smoothstep(0.88, 1.0, v)
			return Color(deep, deep, deep, 1.0),
		func(u: float, v: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.CHERRY, Vector2(u, v)))
	# The stem bows one way, then a little back.
	var way := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	var other: Vector3 = way.cross(Vector3.UP)
	var bow: float = rng.randf_range(0.7, 1.35)
	var tall: float = rng.randf_range(2.6, 3.2)
	var color := Color(stem_color.r, stem_color.g, stem_color.b, 0.0)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in range(13):
		var t: float = float(i) / 12.0
		points.append((way * bow * t * t + other * 0.16 * sin(t * PI * 1.4) + Vector3.UP * (1.34 + tall * t * (1.0 - 0.12 * t))) * size)
		radii.append(size * (0.058 + 0.03 * (1.0 - smoothstep(0.0, 0.12, t)) + 0.055 * smoothstep(0.88, 1.0, t)))
	var from: int = out.vertex_count()
	add_tube(out, points, radii, color, 7)
	for i in range(from, out.vertex_count()):
		var t: float = clampf((out.verts[i].y / size - 1.34) / tall, 0.0, 1.0)
		out.colors[i] = Color(color.lerp(Color(0.46, 0.3, 0.16), smoothstep(0.7, 1.0, t) * 0.8), 0.0)
		out.uvs[i] = Vector2.ZERO
	return out


func radius() -> float:
	return size
