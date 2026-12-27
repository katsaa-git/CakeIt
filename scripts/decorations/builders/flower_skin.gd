class_name FlowerSkin
extends RefCounted
## What flower.gdshader and icing.gdshader draw on a surface, sent in the
## texture coordinates: x = kind * 8 + across (0..1), y = level * 2 + along
## (0..1). `level` (0..15) says how deep in the flower a petal sits.

enum Kind { PLAIN, PETAL, PANSY, NASTURTIUM, LEAF, POLLEN, VIOLA }


static func chart(skin: int, at: Vector2, level: float = 0.0) -> Vector2:
	return Vector2(float(skin) * 8.0 + at.x, clampf(at.y, 0.0, 1.0) + level * 2.0)


## Puts one kind on everything added since vertex `from`.
static func paint(out: MeshArrays, from: int, skin: int, level: float = 0.0) -> void:
	for i in range(from, out.vertex_count()):
		out.uvs[i] = chart(skin, out.uvs[i].clamp(Vector2.ZERO, Vector2.ONE), level)
