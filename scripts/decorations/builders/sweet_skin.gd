class_name SweetSkin
extends RefCounted
## What sweets.gdshader draws on a surface, sent in the texture coordinates:
## x = kind * 8 + across (0..1), y = level * 2 + along (0..1).
## `level` picks a version of the kind (marbled chocolate is level 1).

enum Kind { PLAIN, CURL, CHOCOLATE, SHELL, FOOT, CREAM, DOUGH, GLAZE, WAFER, WAFER_END, MERINGUE, CRUMB, SNAPPED }


static func chart(skin: int, at: Vector2, level: float = 0.0) -> Vector2:
	return Vector2(float(skin) * 8.0 + at.x, clampf(at.y, 0.0, 1.0) + level * 2.0)


## Puts one kind on everything added since vertex `from`.
static func paint(out: MeshArrays, from: int, skin: int, level: float = 0.0) -> void:
	for i in range(from, out.vertex_count()):
		out.uvs[i] = chart(skin, out.uvs[i].clamp(Vector2.ZERO, Vector2.ONE), level)


## The chart for `DecorationBuilder.add_surface`.
static func charted(skin: int, level: float = 0.0) -> Callable:
	return func(u: float, v: float) -> Vector2: return chart(skin, Vector2(u, v), level)
