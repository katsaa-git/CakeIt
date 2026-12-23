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
	_decorate(slab, outline, rng)
	# Stand it up: the outline's top points up, its face looks toward +Z.
	var stand := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
	var out := MeshArrays.new()
	add_transformed(out, slab, Transform3D(stand, Vector3(0.0, -SINK, thickness * 0.5)))
	return out


## Threads of cream-coloured drizzle across both faces, and a sprinkle of
## crushed raspberry and pistachio, kept inside the outline.
func _decorate(slab: MeshArrays, outline: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	var cream := Color(0.99, 0.93, 0.82, 0.0)
	for line in range(4):
		var start: float = height * (0.16 + 0.2 * float(line) + rng.randf_range(-0.04, 0.04))
		var slope: float = rng.randf_range(0.35, 0.6)
		var bend: float = rng.randf_range(-0.03, 0.03)
		var run := PackedVector3Array()
		var radii := PackedFloat32Array()
		for k in range(31):
			var t: float = float(k) / 30.0
			var x: float = lerpf(-width * 0.5, width * 0.5, t)
			var p := Vector2(x, start + slope * x + bend * sin(t * 5.0))
			if _clear_of_edge(outline, p, thickness * 0.7):
				run.append(Vector3(p.x, thickness * 1.02, p.y))
				radii.append(thickness * (0.16 + 0.05 * sin(t * 17.0 + float(line))))
			elif run.size() > 0:
				break
		if run.size() > 3:
			radii[0] *= 0.5
			radii[radii.size() - 1] *= 0.5
			add_tube(slab, run, radii, cream, 6)
	var bits: Array[Color] = [Color(0.86, 0.2, 0.32), Color(0.93, 0.36, 0.44), Color(0.62, 0.72, 0.36), Color(0.48, 0.62, 0.28)]
	var placed: int = 0
	for attempt in range(60):
		var p := Vector2(rng.randf_range(-0.5, 0.5) * width, rng.randf_range(0.2, 0.95) * height)
		if placed >= 13 or not _clear_of_edge(outline, p, thickness * 0.9):
			continue
		placed += 1
		var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		add_blob(slab, Transform3D(turn, Vector3(p.x, thickness * 1.05, p.y)), thickness * rng.randf_range(0.28, 0.5), Color(bits[rng.randi() % bits.size()], 0.0), Vector3(1.0, 0.7, 1.3), 3, 5)


static func _clear_of_edge(outline: PackedVector2Array, p: Vector2, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(p, outline):
		return false
	for k in range(outline.size()):
		if Geometry2D.get_closest_point_to_segment(p, outline[k], outline[(k + 1) % outline.size()]).distance_to(p) < margin:
			return false
	return true
