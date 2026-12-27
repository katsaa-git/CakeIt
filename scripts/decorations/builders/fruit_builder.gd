@tool
class_name FruitBuilder
extends DecorationBuilder
## Fresh fruit for the top of a cake:
##   STRAWBERRY       (the whole berry has its own StrawberryBuilder);
##   STRAWBERRY_HALF  a halved berry leaning back to show its cut face
##                    (drawn with strawberry.gdshader);
##   FIG_HALF         a halved fig, purple skin round a pink, seedy middle;
##   GRAPES           a small bunch lying on its side, with its stems.
## The skin (or each grape) takes the piece's colour; cut faces, hulls and
## stems keep their own. Cut faces are drawn by the shaders, per pixel.

enum Kind { STRAWBERRY, STRAWBERRY_HALF, FIG_HALF, GRAPES }

@export var kind: Kind = Kind.STRAWBERRY
## Length of the fruit (or of the bunch), in game units (0.3 = 3 cm).
@export_range(0.05, 0.8) var size: float = 0.3
@export var shape_seed: int = 1

const STEM := Color(0.5, 0.5, 0.27, 0.0)
## How far a halved fruit leans back so its cut face looks at the player.
const LEAN: float = 0.42


func build() -> MeshArrays:
	var out := MeshArrays.new()
	match kind:
		Kind.STRAWBERRY:
			var berry := StrawberryBuilder.new()
			berry.size = size
			berry.shape_seed = shape_seed
			out = berry.build()
		Kind.STRAWBERRY_HALF:
			_strawberry_half(out)
		Kind.FIG_HALF:
			_fig_half(out)
		Kind.GRAPES:
			_grapes(out)
	return out


func radius() -> float:
	return size * 0.45


## A fruit cut lengthways, lying on its round back with the cut face up and
## its length along Z. `outline` gives the half width at t (0..1), as a
## fraction of the length; `skin` and `face` turn (across, along) into
## texture coordinates.
func _half(out: MeshArrays, outline: Callable, tint: Color, skin: Callable, face: Callable, bend: float) -> void:
	var middle: Callable = func(t: float) -> float: return bend * sin(t * PI) * 0.5 + bend * (t - 0.5)
	add_surface(out, 24, 18, func(u: float, v: float) -> Vector3:
		var t: float = 0.5 - 0.5 * cos(PI * v)
		var r: float = outline.call(t)
		var a: float = PI + PI * u
		return Vector3(cos(a) * r + float(middle.call(t)), sin(a) * r * 0.9, t - 0.5) * size,
		func(_u: float, _v: float) -> Color: return tint,
		func(u: float, v: float) -> Vector2: return skin.call(u, 0.5 - 0.5 * cos(PI * v)), true)
	# The cut: flat, a little domed in the middle, softly rounded at the rim.
	add_surface(out, 24, 12, func(u: float, v: float) -> Vector3:
		var t: float = 0.5 - 0.5 * cos(PI * v)
		var s: float = sin((u - 0.5) * PI)
		var r: float = outline.call(t)
		return Vector3(s * r + float(middle.call(t)), 0.05 * r * (1.0 - s * s), t - 0.5) * size,
		func(_u: float, _v: float) -> Color: return Color(1.0, 1.0, 1.0, 0.0),
		func(u: float, v: float) -> Vector2: return face.call(sin((u - 0.5) * PI), 0.5 - 0.5 * cos(PI * v)))


## Leans the piece back and sets it down so its lowest point touches the cake.
func _lean_back(out: MeshArrays) -> void:
	var turn := Basis(Vector3.RIGHT, -LEAN)
	var low: float = INF
	for i in range(out.verts.size()):
		out.verts[i] = turn * out.verts[i]
		out.normals[i] = turn * out.normals[i]
		low = minf(low, out.verts[i].y)
	for i in range(out.verts.size()):
		out.verts[i].y -= low


func _strawberry_half(out: MeshArrays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 7919
	var wide: float = rng.randf_range(0.4, 0.44)
	var bend: float = rng.randf_range(-0.05, 0.05)
	_half(out, func(t: float) -> float: return StrawberryBuilder.outline(t) * wide, TINTABLE,
		func(u: float, t: float) -> Vector2: return Vector2(0.5 + u * 0.5, t),
		func(s: float, t: float) -> Vector2: return Vector2(s, t + 4.0), bend)
	# Half a frill of leaves at the shoulders, lying back over the skin.
	for k in range(6):
		var a: float = PI + PI * (float(k) + 0.5 + rng.randf_range(-0.2, 0.2)) / 6.0
		var side := Vector3(cos(a), sin(a), 0.0)
		var length: float = rng.randf_range(0.27, 0.35)
		var green := Color(0.24, 0.42, 0.13).lerp(Color(0.38, 0.55, 0.19), rng.randf())
		var curl: float = rng.randf_range(0.08, 0.2)
		var across: Vector3 = Vector3.BACK.cross(side)
		var leaf: Callable = func(u: float, v: float) -> Vector3:
			var s: float = u * 2.0 - 1.0
			var half: float = 0.085 * pow(maxf(sin(PI * pow(clampf(v, 0.0, 1.0) * 0.94 + 0.05, 0.68)), 0.0), 0.9)
			var spine: Vector3 = side * (0.04 + length * v) + Vector3.BACK * (-0.5 - 0.02 - curl * sin(v * 2.4) * 0.5 + 0.1 * v * v)
			return (spine + across * s * half - Vector3.BACK * absf(s) * half * 0.4) * size
		add_petal(out, 6, 4, leaf, func(_u: float, v: float) -> Color: return Color(green.lerp(Color(0.66, 0.76, 0.42), 0.4 * (1.0 - v) * (1.0 - v)), 0.0),
			func(_u: float, _v: float) -> Color: return Color(green.lerp(Color(0.62, 0.74, 0.46), 0.4), 0.0), size * 0.008,
			func(u: float, v: float) -> Vector2: return Vector2(v, -2.5 + u))
	_lean_back(out)


## Fig half width at t: round at the flower end, drawn up into a neck.
static func fig_outline(t: float) -> float:
	var body: float = pow(maxf(sin(PI * pow(clampf(t, 0.0, 1.0), 0.72)), 0.0), 0.62) * 0.42
	return body * lerpf(1.0, 0.62, smoothstep(0.45, 0.95, t)) + 0.05 * smoothstep(0.7, 0.9, t) * (1.0 - smoothstep(0.985, 1.0, t))


func _fig_half(out: MeshArrays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 104729
	_half(out, fig_outline, TINTABLE,
		func(u: float, t: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.FIG_SKIN, Vector2(u, t)),
		func(s: float, t: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.FIG_CUT, Vector2(s, t)), rng.randf_range(0.03, 0.08))
	var tip := Vector3(0.03, -0.01, 0.485) * size
	add_tube(out, PackedVector3Array([tip, tip + Vector3(0.01, 0.0, 0.05) * size, tip + Vector3(0.03, 0.01, 0.1) * size]), PackedFloat32Array([size * 0.042, size * 0.03, size * 0.034]), Color(0.5, 0.42, 0.3, 0.0), 8)
	_lean_back(out)


## A small bunch lying on the cake: plump oval grapes heaped round a stalk,
## each on its own little stem.
func _grapes(out: MeshArrays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 31 + 11
	var grape: float = size * 0.145
	var placed: Array[Vector3] = []
	# Rows from the shoulders (-Z) to the tip (+Z): how many lie side by side.
	var rows: Array = [[3, 2], [4, 3, 1], [4, 3, 1], [3, 2], [2, 1], [1]]
	for row in range(rows.size()):
		var layers: Array = rows[row]
		for layer in range(layers.size()):
			var count: int = layers[layer]
			for k in range(count):
				var x: float = (float(k) - float(count - 1) * 0.5) * 1.72 + rng.randf_range(-0.24, 0.24)
				var z: float = (float(row) - 2.3) * 1.42 + float(layer) * 0.25 + rng.randf_range(-0.22, 0.22)
				var y: float = 0.92 + float(layer) * 1.22 + rng.randf_range(0.0, 0.18)
				placed.append(Vector3(x, y, z) * grape)
	for middle in placed:
		var shade: float = rng.randf_range(0.82, 1.0)
		var r: float = grape * rng.randf_range(0.92, 1.1)
		# Oval, its long way pointing roughly out from the stalk.
		var out_way: Vector3 = (middle - Vector3(0.0, grape * 0.8, middle.z - grape * 0.9)).normalized()
		var basis := Basis(TubeBuilder.any_perpendicular(out_way), out_way, Vector3.ZERO)
		basis.z = basis.x.cross(basis.y)
		var from: int = out.vertex_count()
		add_blob(out, Transform3D(basis, middle), r, Color(shade, shade, shade, 1.0), Vector3(1.0, 1.14, 1.0), 9, 14)
		for i in range(from, out.vertex_count()):
			out.uvs[i] = FruitSkin.chart(FruitSkin.Kind.BLOOM, out.uvs[i])
			# Shadow where it presses against the others.
			var light: float = 1.0
			for other in placed:
				if other != middle and other.distance_squared_to(middle) < grape * grape * 7.5:
					light *= lerpf(0.42, 1.0, smoothstep(0.85, 1.75, other.distance_to(out.verts[i]) / grape))
			light = maxf(light, 0.22)
			out.colors[i] = Color(shade * light, shade * light, shade * light, 1.0)
	# The stalk: down the middle of the heap and out past the shoulders.
	var stalk := PackedVector3Array([Vector3(0.0, 1.7, 1.5) * grape, Vector3(0.1, 2.3, -1.4) * grape, Vector3(0.0, 2.7, -3.6) * grape, Vector3(-0.25, 3.0, -4.9) * grape, Vector3(-0.8, 3.2, -5.9) * grape])
	add_tube(out, stalk, PackedFloat32Array([grape * 0.09, grape * 0.13, grape * 0.16, grape * 0.17, grape * 0.21]), STEM, 7)
	for side in [-1.0, 1.0]:
		add_tube(out, PackedVector3Array([Vector3(0.05, 2.62, -3.3) * grape, Vector3(side * 0.7, 2.6, -3.5) * grape, Vector3(side * 1.4, 2.0, -3.1) * grape]), PackedFloat32Array([grape * 0.1, grape * 0.085, grape * 0.08]), STEM, 6)
