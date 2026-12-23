class_name GuideRing
extends MeshInstance3D
## A soft dashed circle showing the border line the bag is being pulled to.

const DASHES: int = 60
const WIDTH: float = 0.014

var _line: PipingGuides.Line
var _look := StandardMaterial3D.new()


func _ready() -> void:
	name = "GuideRing"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	_look.albedo_color = Color(UiTheme.ACCENT, 0.7)
	material_override = _look
	visible = false


func show_line(line: PipingGuides.Line, base: float, spin_root: Node3D) -> void:
	visible = line != null
	if line == null:
		return
	global_transform = spin_root.global_transform.translated_local(Vector3(0.0, base, 0.0))
	if line.same_as(_line):
		return
	_line = line
	var out := MeshArrays.new()
	for i in range(DASHES):
		for k in range(4):
			var angle: float = TAU * (float(i) + float(k) / 3.0 * 0.55) / float(DASHES)
			var normal: Vector3 = line.normal(angle)
			var across: Vector3 = (Vector3(cos(angle), 0.0, sin(angle)) if line.on_top else Vector3.UP) * WIDTH * 0.5
			var p: Vector3 = line.point(angle) + normal * 0.012
			out.add_vertex(p - across, normal, Color.WHITE, Vector2.ZERO)
			out.add_vertex(p + across, normal, Color.WHITE, Vector2.ZERO)
			if k > 0:
				var a: int = out.vertex_count() - 4
				out.add_triangle(a, a + 1, a + 2)
				out.add_triangle(a + 2, a + 1, a + 3)
	mesh = out.to_mesh()
