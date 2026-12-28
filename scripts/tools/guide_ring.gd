class_name GuideRing
extends MeshInstance3D
## A soft dashed circle showing the border line the bag is being pulled to.

const DASHES: int = 60
## Swags need finer dashes to look round.
const DASHES_CURVED: int = 144
const WIDTH: float = 0.014

var _line: PipingGuides.Line
var _look := StandardMaterial3D.new()
## Little rings where the copies of a repeated stroke will land.
var _spots: Array[MeshInstance3D] = []
var _spot_mesh := TorusMesh.new()
var _spot_root := Node3D.new()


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
	_spot_mesh.inner_radius = 0.026
	_spot_mesh.outer_radius = 0.04
	_spot_mesh.rings = 20
	_spot_mesh.ring_segments = 6
	_spot_root.name = "RepeatSpots"
	_spot_root.top_level = true
	# Not a child of the ring itself, which hides when there is no line.
	get_parent().add_child.call_deferred(_spot_root)


## Marks `count - 1` more places round the cake, for a stroke that repeats.
func show_spots(count: int, hit: CakePicker.Hit, spin_root: Node3D, tier: TierData = null) -> void:
	_spot_root.visible = count > 1 and hit != null and _spot_root.is_inside_tree()
	if not _spot_root.visible:
		return
	while _spots.size() < count - 1:
		var spot := MeshInstance3D.new()
		spot.mesh = _spot_mesh
		spot.material_override = _look
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spot_root.add_child(spot)
		_spots.append(spot)
	_spot_root.global_transform = spin_root.global_transform
	var up: Vector3 = hit.cake_normal.normalized()
	var x: Vector3 = TubeBuilder.any_perpendicular(up)
	var at := Transform3D(Basis(x, up, x.cross(up)), hit.cake_position + up * 0.012)
	for i in range(_spots.size()):
		_spots[i].visible = i < count - 1
		_spots[i].transform = TierOutline.of_tier(tier).carried(at, TAU * float(i + 1) / float(count), tier.radius if tier != null else 1.0)


func hide_spots() -> void:
	_spot_root.visible = false


func show_line(line: PipingGuides.Line, base: float, spin_root: Node3D) -> void:
	visible = line != null
	if line == null:
		return
	global_transform = spin_root.global_transform.translated_local(Vector3(0.0, base, 0.0))
	if line.same_as(_line):
		return
	_line = line
	var out := MeshArrays.new()
	var dashes: int = DASHES_CURVED if line.is_curved() else DASHES
	for i in range(dashes):
		for k in range(4):
			var angle: float = TAU * (float(i) + float(k) / 3.0 * 0.55) / float(dashes)
			var normal: Vector3 = line.normal(angle)
			var along: Vector3 = line.point(angle + 0.004) - line.point(angle - 0.004)
			var across: Vector3 = along.cross(normal).normalized() * WIDTH * 0.5
			var p: Vector3 = line.point(angle) + normal * 0.012
			out.add_vertex(p - across, normal, Color.WHITE, Vector2.ZERO)
			out.add_vertex(p + across, normal, Color.WHITE, Vector2.ZERO)
			if k > 0:
				var a: int = out.vertex_count() - 4
				out.add_triangle(a, a + 1, a + 2)
				out.add_triangle(a + 2, a + 1, a + 3)
	mesh = out.to_mesh()
