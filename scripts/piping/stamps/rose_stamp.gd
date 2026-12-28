@tool
class_name RoseStamp
extends StampShape
## A rose piped petal by petal round a cone, the way it is done on a flower
## nail: thick, soft-edged petals that wrap one another and open outward. The
## petals are those of the icing flowers (IcingFlowerBuilder), so a rose piped
## on the cake and one set on it match.

## Radius of the whole rose, in tip radii.
@export_range(0.5, 4.0) var reach: float = 2.1
## The heart a little deeper in colour than the open petals.
@export_range(0.0, 0.4) var inner_shade: float = 0.14

## Different roses, picked by the stroke's own random numbers.
const SHAPES: int = 4

static var _roses: Array[MeshArrays] = []


func shows_alone() -> bool:
	return true


static func _rose(index: int) -> MeshArrays:
	if _roses.is_empty():
		for i in range(SHAPES):
			var builder := IcingFlowerBuilder.new()
			builder.kind = IcingFlowerBuilder.Kind.PIPED_ROSE
			builder.size = 1.0
			builder.shape_seed = i + 1
			_roses.append(builder.build())
	return _roses[index]


func emit(out: MeshArrays, context: StampContext) -> void:
	var rose: MeshArrays = _rose(context.rng.randi() % SHAPES)
	var turn: float = context.rng.randf() * TAU
	var size: float = context.radius * reach
	var frame := Basis(context.side(), context.normal, context.forward).rotated(context.normal, turn)
	var shift: int = out.vertex_count()
	var verts: PackedVector3Array = Transform3D(frame.scaled(Vector3.ONE * size), context.origin - context.normal * size * 0.05) * rose.verts
	var normals: PackedVector3Array = Transform3D(frame, Vector3.ZERO) * rose.normals
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	colors.resize(verts.size())
	uvs.resize(verts.size())
	var finish: float = context.color.a
	for i in range(verts.size()):
		var at: Vector3 = rose.verts[i]
		var out_there: float = clampf(Vector2(at.x, at.z).length() * 1.15, 0.0, 1.0)
		var tone: Color = context.color.darkened(inner_shade * (1.0 - out_there))
		var uv: Vector2 = rose.uvs[i]
		# FlowerSkin's chart: across the petal, and from its foot to its edge.
		var along := Vector2(fposmod(uv.x + 4.0, 8.0) - 4.0, fposmod(uv.y + 0.5, 2.0) - 0.5)
		if context.stripe.a > 0.0:
			# A two-tone bag: each petal blushes toward its edge.
			tone = tone.lerp(context.stripe, smoothstep(0.35, 0.95, along.y))
		tone.a = finish
		colors[i] = tone
		uvs[i] = Vector2(along.y * 0.35, along.x * 0.35) * size * 6.0
	out.verts.append_array(verts)
	out.normals.append_array(normals)
	out.colors.append_array(colors)
	out.uvs.append_array(uvs)
	var indices: PackedInt32Array = rose.indices.duplicate()
	for i in range(indices.size()):
		indices[i] += shift
	out.indices.append_array(indices)


func collision_extent(context: StampContext) -> Array:
	var size: float = context.radius * reach
	return [0.0, size * 0.9, size * 0.9, size * 0.8]
