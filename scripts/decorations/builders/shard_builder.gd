@tool
class_name ShardBuilder
extends DecorationBuilder
## A chocolate shard: a thin, jagged sheet of tempered chocolate stood up in
## the top of the cake. `shape_seed` gives each variant its own outline, so a
## few builders in a decoration's `variants` make a natural-looking mix.

## Height of the shard, in game units (0.5 = 5 cm).
@export_range(0.1, 1.2) var height: float = 0.5
@export_range(0.05, 0.8) var width: float = 0.3
@export_range(0.005, 0.06) var thickness: float = 0.022
@export var shape_seed: int = 1

## What is on it: nuts and berries, feathered white chocolate, or drizzle and
## cocoa nibs.
enum Topping { BARK, MARBLED, DRIZZLED }
@export var topping: Topping = Topping.BARK

## How far below its origin it starts (the decoration's `sink` pushes it in).
const SINK: float = 0.0


func radius() -> float:
	return width * 0.5


func build() -> MeshArrays:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	# A broken outline: a broad foot in the cake, straight snapped edges
	# stepping in at odd angles, and a sharp point off to one side.
	var w: float = width * 0.5
	var tip_x: float = rng.randf_range(-0.35, 0.35) * w
	var outline := PackedVector2Array([Vector2(-w, 0.0), Vector2(w, 0.0)])
	var right: Array = [[1.0, 0.18], [0.78, 0.36], [0.86, 0.5], [0.5, 0.7], [0.42, 0.83]]
	for corner: Array in right:
		outline.append(Vector2(float(corner[0]) * w * rng.randf_range(0.82, 1.0), float(corner[1]) * height * rng.randf_range(0.9, 1.1)))
	outline.append(Vector2(tip_x, height))
	var left: Array = [[-0.36, 0.86], [-0.55, 0.64], [-0.72, 0.58], [-0.8, 0.38], [-1.0, 0.2]]
	for corner: Array in left:
		outline.append(Vector2(float(corner[0]) * w * rng.randf_range(0.82, 1.0), float(corner[1]) * height * rng.randf_range(0.9, 1.1)))
	var slab: MeshArrays = extrude(outline, thickness, TINTABLE, true)
	# The faces are tempered and glossy, the snapped rim dull and crumbly.
	var faced: float = 1.0 if topping == Topping.MARBLED else 0.0
	for i in range(slab.vertex_count()):
		var flat: bool = absf(slab.normals[i].y) > 0.9995
		slab.uvs[i] = SweetSkin.chart(SweetSkin.Kind.CHOCOLATE if flat else SweetSkin.Kind.SNAPPED, Vector2(0.5, 0.5), faced if flat else 0.0)
	_decorate(slab, outline, rng)
	# Stand it up: the outline's top points up, its face looks toward +Z.
	var stand := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
	var out := MeshArrays.new()
	add_transformed(out, slab, Transform3D(stand, Vector3(0.0, -SINK, thickness * 0.5)))
	return out


## Drizzle, nuts, berries and nibs on both faces, kept inside the outline.
func _decorate(slab: MeshArrays, outline: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	if topping == Topping.MARBLED:
		return
	var from: int = slab.vertex_count()
	for face: float in [1.0, -1.0]:
		var level: float = thickness if face > 0.0 else 0.0
		if topping == Topping.DRIZZLED:
			_drizzle(slab, outline, rng, level, face)
	# (Level 1: dark on white chocolate, cream on dark.)
	SweetSkin.paint(slab, from, SweetSkin.Kind.CREAM, 1.0)
	for face: float in [1.0, -1.0]:
		_scatter(slab, outline, rng, thickness if face > 0.0 else 0.0, face)


## One continuous zigzag of thin drizzle, fatter where the hand turned.
func _drizzle(slab: MeshArrays, outline: PackedVector2Array, rng: RandomNumberGenerator, level: float, face: float) -> void:
	var cream := Color(0.99, 0.9, 0.74, 0.0)
	var phase: float = rng.randf() * TAU
	var run := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(260):
		var t: float = float(k) / 259.0
		var swing: float = sin(t * TAU * 6.5 + phase)
		var p := Vector2(swing * width * 0.62 + 0.012 * sin(t * 31.0), lerpf(0.06, 0.98, t) * height + swing * width * 0.2)
		if _clear_of_edge(outline, p, thickness * 0.45):
			run.append(Vector3(p.x, level, p.y))
			radii.append(thickness * (0.2 + 0.05 * sin(t * 90.0) + 0.05 * absf(swing)))
		else:
			_lay(slab, run, radii, cream)
			run.clear()
			radii.clear()
	_lay(slab, run, radii, cream)


func _lay(slab: MeshArrays, run: PackedVector3Array, radii: PackedFloat32Array, color: Color) -> void:
	if run.size() < 4:
		return
	radii[0] *= 0.6
	radii[radii.size() - 1] *= 0.6
	add_tube(slab, run, radii, color, 8)


func _scatter(slab: MeshArrays, outline: PackedVector2Array, rng: RandomNumberGenerator, level: float, face: float) -> void:
	# [colour, size, how many]: pistachio, dried raspberry, almond; or nibs.
	var kinds: Array = [[Color(0.42, 0.5, 0.17), 0.62, 10], [Color(0.34, 0.33, 0.13), 0.42, 8], [Color(0.6, 0.05, 0.13), 0.55, 8], [Color(0.74, 0.1, 0.18), 0.26, 16], [Color(0.86, 0.64, 0.38), 0.5, 6]]
	if topping == Topping.DRIZZLED:
		kinds = [[Color(0.3, 0.14, 0.07), 0.36, 14], [Color(0.42, 0.22, 0.1), 0.24, 14], [Color(0.96, 0.72, 0.28), 0.2, 6]]
	for kind: Array in kinds:
		var placed: int = 0
		for attempt in range(80):
			if placed >= int(kind[2]):
				break
			var p := Vector2(rng.randf_range(-0.5, 0.5) * width, rng.randf_range(0.28, 0.97) * height)
			var big: float = thickness * float(kind[1]) * rng.randf_range(0.7, 1.25)
			if not _clear_of_edge(outline, p, big * 0.9):
				continue
			placed += 1
			_lump(slab, Vector3(p.x, level + face * big * 0.3, p.y), big, Color(kind[0], 0.0), rng)


## A broken, uneven bit of nut or berry.
func _lump(slab: MeshArrays, at: Vector3, big: float, color: Color, rng: RandomNumberGenerator) -> void:
	var piece := MeshArrays.new()
	add_sphere(piece, Vector3.ZERO, 1.0, color.lightened(rng.randf_range(0.0, 0.12)), 5, 7)
	var push := Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	for i in range(piece.vertex_count()):
		var n: Vector3 = piece.verts[i]
		piece.verts[i] = n * (1.0 + 0.22 * sin(n.x * 3.1 + push.x) + 0.18 * sin(n.y * 4.0 + push.y) + 0.16 * sin(n.z * 3.7 + push.z))
	SweetSkin.paint(piece, 0, SweetSkin.Kind.CRUMB)
	var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
	add_transformed(slab, piece, Transform3D(turn.scaled_local(Vector3(1.0, 0.62, 1.3) * big), at))


static func _clear_of_edge(outline: PackedVector2Array, p: Vector2, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(p, outline):
		return false
	for k in range(outline.size()):
		if Geometry2D.get_closest_point_to_segment(p, outline[k], outline[(k + 1) % outline.size()]).distance_to(p) < margin:
			return false
	return true
