@tool
class_name StrawberryBuilder
extends DecorationBuilder
## A whole strawberry standing on its leafy end: broad shoulders drawn in to a
## blunt, slightly crooked tip, a few soft lobes, and a frill of broad, curled
## leaves peeking out from underneath. `shape_seed` gives a different berry; a decoration lists several
## as variants so no two neighbours look alike. Seeds and the swelling skin between them are drawn by
## strawberry.gdshader from the texture coordinates.

## Length of the berry in game units (0.3 = 3 cm).
@export_range(0.05, 0.8) var size: float = 0.3
@export var shape_seed: int = 1
## Below 1 a stubby berry, above 1 a long one.
@export_range(0.8, 1.25) var stretch: float = 1.0
## How many leaves in the frill.
@export_range(5, 12) var leaves: int = 9

const RINGS: int = 28
const AROUND: int = 36
## Widest radius as a fraction of the length.
const WIDTH: float = 0.42


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 7919
	_berry(out, rng)
	_frill(out, rng)
	return out


func radius() -> float:
	return size * 0.45


## Radius along the berry (0 the leafy end, 1 the tip), 0..1. The shader's
## `outline` is the same curve.
static func outline(t: float) -> float:
	return pow(maxf(sin(PI * pow(clampf(t, 0.0, 1.0), 0.54)), 0.0), 0.62)


func _berry(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var lobes := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	var crook: Vector2 = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.02, 0.085)
	var squash: float = rng.randf_range(0.8, 0.95)
	var place: Callable = func(t: float, a: float) -> Vector3:
		var fade: float = 1.0 - t * 0.6
		var lumps: float = 1.0 + (0.05 * cos(a * 2.0 + lobes.x) + 0.045 * cos(a * 3.0 + lobes.y + t * 1.2) + 0.022 * cos(a * 5.0 + lobes.z)) * fade + 0.025 * sin(t * 9.0 + lobes.y) * cos(a + lobes.x)
		var r: float = outline(t) * WIDTH * lumps / sqrt(stretch)
		var bend: float = t * t
		return Vector3(cos(a) * r + crook.x * bend, 0.035 + t * stretch * 0.98, sin(a) * r * squash + crook.y * bend) * size
	var start: int = out.vertex_count()
	for i in range(RINGS + 1):
		# Rings gather toward both ends, where the outline turns quickest.
		var t: float = 0.5 - 0.5 * cos(PI * float(i) / float(RINGS))
		for j in range(AROUND + 1):
			var a: float = TAU * float(j) / float(AROUND)
			var tt: float = clampf(t, 0.0015, 0.9985)
			var along: Vector3 = place.call(tt + 0.001, a) - place.call(tt - 0.001, a)
			var around: Vector3 = place.call(tt, a + 0.01) - place.call(tt, a - 0.01)
			var normal: Vector3 = along.cross(around).normalized()
			out.add_vertex(place.call(t, a), normal, TINTABLE, Vector2(float(j) / float(AROUND), t))
	for i in range(RINGS):
		for j in range(AROUND):
			var a: int = start + i * (AROUND + 1) + j
			var c: int = a + AROUND + 1
			out.add_triangle(a, a + 1, c)
			out.add_triangle(a + 1, c + 1, c)


## Pointed leaves spreading out from under the berry, each cupped along its
## middle, with the tip curling up (or now and then down).
func _frill(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for k in range(leaves):
		var a: float = TAU * (float(k) + rng.randf_range(-0.22, 0.22)) / float(leaves)
		var length: float = size * (rng.randf_range(0.5, 0.6) if k % 2 == 0 else rng.randf_range(0.4, 0.5))
		var width: float = size * rng.randf_range(0.115, 0.15)
		var curl: float = rng.randf_range(0.14, 0.5) if rng.randf() < 0.8 else 0.03
		var sway: float = rng.randf_range(-0.25, 0.25)
		var green := Color(0.24, 0.42, 0.13).lerp(Color(0.38, 0.55, 0.19), rng.randf())
		_leaf(out, a, length, width, curl, sway, green, size * 0.012 * float(k % 2))


func _leaf(out: MeshArrays, angle: float, length: float, width: float, curl: float, sway: float, green: Color, lift: float) -> void:
	const STEPS: int = 7
	const ACROSS: int = 4
	var outward := Vector3(cos(angle), 0.0, sin(angle))
	var across := Vector3(-sin(angle), 0.0, cos(angle))
	var top := MeshArrays.new()
	for i in range(STEPS + 1):
		var t: float = float(i) / float(STEPS)
		var half: float = width * pow(sin(PI * pow(t * 0.94 + 0.05, 0.68)), 0.9)
		var middle: Vector3 = outward * (0.08 * size + t * length * (1.0 - 0.18 * curl * t)) + across * sway * length * t * t
		middle.y = size * 0.022 + lift + curl * length * pow(t, 2.6)
		for j in range(ACROSS + 1):
			var s: float = float(j) / float(ACROSS) * 2.0 - 1.0
			var p: Vector3 = middle + across * s * half + Vector3(0.0, absf(s) * half * 0.42 + sin(t * 8.0 + angle * 5.0) * s * half * 0.22, 0.0)
			# Paler at the foot.
			var shade: Color = green.lerp(Color(0.66, 0.76, 0.42), 0.4 * (1.0 - t) * (1.0 - t))
			top.add_vertex(p, Vector3.UP, Color(shade, 0.0), Vector2(t, -2.0 + s * 0.5))
	for i in range(STEPS):
		for j in range(ACROSS):
			var a: int = i * (ACROSS + 1) + j
			var c: int = a + ACROSS + 1
			_add_face(top, a, a + 1, c, Vector3.UP)
			_add_face(top, a + 1, c + 1, c, Vector3.UP)
	smooth_normals(top)
	# The underside, seen where the tips curl up.
	var under: MeshArrays = top.duplicate_arrays()
	for i in range(under.verts.size()):
		under.normals[i] = -under.normals[i]
		under.verts[i] += under.normals[i] * size * 0.006
		under.colors[i] = Color(under.colors[i].lerp(Color(0.62, 0.74, 0.46), 0.4), 0.0)
	for i in range(0, under.indices.size(), 3):
		var swap: int = under.indices[i + 1]
		under.indices[i + 1] = under.indices[i + 2]
		under.indices[i + 2] = swap
	out.append(top)
	out.append(under)
