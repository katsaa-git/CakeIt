class_name MeasuringJug
extends Node3D
## The glass measuring jug: its measures are printed on the front, its spout
## looks at the bowl. Sugar and milk are poured into it up to a red pencil
## line, and it then tips them into the bowl.

const R: float = 0.5
const TALL: float = 1.12

var level: float = 0.0
var mark: float = 0.5
var is_powder: bool = true

var _body: MeshInstance3D
var _heap: MeshInstance3D
var _goal: Node3D


static func y_of(part: float) -> float:
	return 0.05 + part * (TALL - 0.12)


func setup() -> void:
	var column := CylinderMesh.new()
	column.top_radius = R * 0.955
	column.bottom_radius = R * 0.93
	column.radial_segments = 48
	column.rings = 1
	_body = Pantry.node(column, null)
	add_child(_body)
	_heap = Pantry.node(Pantry.heap(R * 0.955, 0.12, 2.0), null)
	add_child(_heap)
	# The jug: a rounded foot, a thick lip pulled out into a spout, a handle.
	var profile: Dictionary = LatheMesh.smooth_profile(PackedVector2Array([Vector2(0.0, 0.0), Vector2(R * 0.88, 0.0), Vector2(R * 0.97, 0.03), Vector2(R, 0.1), Vector2(R, TALL * 0.5), Vector2(R * 1.01, TALL - 0.14), Vector2(R * 1.02, TALL - 0.05), Vector2(R * 1.04, TALL)]))
	var wall: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 72)
	for i in range(wall.verts.size()):
		wall.verts[i] = _spouted(wall.verts[i])
	add_child(Pantry.node(wall.to_mesh(), KitchenProps.glass()))
	var edge: StandardMaterial3D = Props.glaze(Color(0.84, 0.94, 0.95), 0.06)
	var lip := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(65):
		var a: float = TAU * float(k) / 64.0
		points.append(_spouted(Vector3(cos(a) * R * 1.04, TALL, sin(a) * R * 1.04)))
		radii.append(0.022)
	DecorationBuilder.add_tube(lip, points, radii, Color.WHITE, 10)
	var bend := PackedVector3Array()
	var thick := PackedFloat32Array()
	for k in range(17):
		var a: float = lerpf(-1.35, 1.35, float(k) / 16.0)
		# At the back left, so it shows beside the jug.
		var away: float = R * 0.98 + cos(a) * 0.27
		bend.append(Vector3(cos(PI + 0.55) * away, 0.58 + sin(a) * 0.33, sin(PI + 0.55) * away))
		thick.append(0.042)
	DecorationBuilder.add_tube(lip, bend, thick, Color.WHITE, 12)
	var hoop := Pantry.node(lip.to_mesh(), edge)
	# (Its shadow, without the glass's own, would lie there like a stray ring.)
	hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hoop)
	var foot := TorusMesh.new()
	foot.inner_radius = R * 0.86
	foot.outer_radius = R * 0.97
	foot.rings = 56
	foot.ring_segments = 8
	add_child(Pantry.node(foot, edge, Vector3(0.0, 0.022, 0.0)))
	# Printed measures, worn a little from washing up.
	var print_ink := MeshArrays.new()
	for k in range(1, 8):
		var part: float = float(k) / 8.0
		var wide: float = 0.36 if k % 2 == 0 else 0.2
		var arc := PackedVector3Array()
		var fine := PackedFloat32Array()
		for j in range(7):
			var a: float = PI * 0.5 + 0.5 - wide * float(j) / 6.0
			arc.append(Vector3(cos(a) * R * 1.005, y_of(part), sin(a) * R * 1.005))
			fine.append(0.007)
		DecorationBuilder.add_tube(print_ink, arc, fine, Color.WHITE, 6)
	add_child(Pantry.node(print_ink.to_mesh(), Materials.standard(Color(0.5, 0.26, 0.22), 0.6)))
	# Where to stop: a red wax-pencil line, drawn a bit wobbly and quite thick,
	# because close is good enough.
	_goal = Node3D.new()
	add_child(_goal)
	var wax := MeshArrays.new()
	for row in range(3):
		var arc := PackedVector3Array()
		var fine := PackedFloat32Array()
		for j in range(19):
			var t: float = float(j) / 18.0
			var a: float = PI * 0.5 + 0.95 - 1.9 * t
			arc.append(Vector3(cos(a) * R * 1.012, 0.018 * (float(row) - 1.0) + 0.006 * sin(t * 17.0 + float(row) * 2.0), sin(a) * R * 1.012))
			fine.append(0.011 * minf(minf(t, 1.0 - t) * 14.0 + 0.3, 1.0))
		DecorationBuilder.add_tube(wax, arc, fine, Color.WHITE, 6)
	var red := Pantry.node(wax.to_mesh(), Materials.standard(Color(0.68, 0.2, 0.16), 0.8))
	red.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_goal.add_child(red)
	_goal.visible = false
	set_level(0.0)


## The lip is drawn out into a small spout on the right.
static func _spouted(p: Vector3) -> Vector3:
	var turn: float = absf(atan2(p.z, p.x))
	var pull: float = 1.0 + 0.2 * exp(-pow(turn / 0.24, 2.0)) * smoothstep(TALL * 0.78, TALL, p.y)
	return Vector3(p.x * pull, p.y, p.z * pull)


## Ready for this ingredient, up to `new_mark` of its height.
func expect(ingredient: IngredientDefinition, new_mark: float) -> void:
	mark = new_mark
	is_powder = ingredient.kind != IngredientDefinition.Kind.LIQUID
	var stuff: StandardMaterial3D = Materials.standard(ingredient.color, 0.95 if is_powder else 0.22)
	_body.material_override = stuff
	_heap.material_override = stuff
	_goal.position.y = y_of(mark)
	_goal.visible = true
	set_level(0.0)


func done() -> void:
	_goal.visible = false


func set_level(part: float) -> void:
	level = part
	var tall: float = maxf(y_of(part) - 0.04, 0.001)
	_body.visible = part > 0.005
	_heap.visible = part > 0.005 and is_powder
	(_body.mesh as CylinderMesh).height = tall
	_body.position.y = 0.04 + tall * 0.5
	_heap.position.y = 0.04 + tall - 0.002
	_heap.scale.y = minf(part * 4.0, 1.0)


func surface() -> Vector3:
	return to_global(Vector3(0.0, y_of(level), 0.0))


func spout() -> Vector3:
	return to_global(Vector3(R * 1.2, TALL, 0.0))
