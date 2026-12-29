class_name MeasureGlass
extends Node3D
## One measured ingredient in what it was measured into: a glass measuring
## jug with a rose line for anything poured, a dish for butter, a little bowl
## for eggs. The measuring step fills it, the mixing step tips it out.

const R: float = 0.5
const TALL: float = 1.12

var ingredient: IngredientDefinition
var mark: float = 0.6
var level: float = 0.0
var eggs: int = 2

var _body: MeshInstance3D
var _heap: MeshInstance3D
var _line: Node3D
var _band: MeshInstance3D
## Butter and eggs: the pieces lying in the dish.
var pieces: Array[Node3D] = []


static func y_of(part: float) -> float:
	return 0.05 + part * (TALL - 0.12)


func is_glass() -> bool:
	return ingredient.kind == IngredientDefinition.Kind.POWDER or ingredient.kind == IngredientDefinition.Kind.LIQUID


func is_powder() -> bool:
	return ingredient.kind == IngredientDefinition.Kind.POWDER


func setup(new_ingredient: IngredientDefinition, new_mark: float, zone: float, new_eggs: int = 2) -> void:
	ingredient = new_ingredient
	mark = new_mark
	eggs = new_eggs
	match ingredient.kind:
		IngredientDefinition.Kind.BUTTER:
			add_child(KitchenProps.dish(KitchenProps.BLUE, 0.66))
		IngredientDefinition.Kind.EGG:
			add_child(KitchenProps.dish(KitchenProps.MINT, 0.72))
		_:
			_build_glass(zone)
	set_level(0.0)


func _build_glass(zone: float) -> void:
	var stuff: StandardMaterial3D = Materials.standard(ingredient.color, 0.95 if is_powder() else 0.22)
	var column := CylinderMesh.new()
	column.top_radius = R * 0.955
	column.bottom_radius = R * 0.93
	column.radial_segments = 48
	column.rings = 1
	_body = KitchenProps.node(column, stuff)
	add_child(_body)
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 12, 44, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var reach: float = R * 0.955 * (1.0 - v)
		var rise: float = 1.0 - pow(1.0 - v, 2.0)
		return Vector3(cos(a) * reach, rise * 0.13 + (0.03 * sin(a * 2.0 + 1.0) + 0.012 * sin(a * 5.0)) * sin(v * PI) * (1.0 - v), sin(a) * reach),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	_heap = KitchenProps.node(out.to_mesh(), stuff)
	add_child(_heap)
	# The jug: a rounded foot, a thick lip pulled out into a spout, a handle.
	var profile: Dictionary = LatheMesh.smooth_profile(PackedVector2Array([Vector2(0.0, 0.0), Vector2(R * 0.88, 0.0), Vector2(R * 0.97, 0.03), Vector2(R, 0.1), Vector2(R, TALL * 0.5), Vector2(R * 1.01, TALL - 0.14), Vector2(R * 1.02, TALL - 0.05), Vector2(R * 1.04, TALL)]))
	var wall: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 72)
	for i in range(wall.verts.size()):
		wall.verts[i] = _spouted(wall.verts[i])
	add_child(KitchenProps.node(wall.to_mesh(), KitchenProps.glass()))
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
		# At the back right, so it shows beside the jug.
		var away: float = R * 0.98 + cos(a) * 0.27
		bend.append(Vector3(cos(-0.5) * away, 0.58 + sin(a) * 0.33, sin(-0.5) * away))
		thick.append(0.042)
	DecorationBuilder.add_tube(lip, bend, thick, Color.WHITE, 12)
	var hoop := KitchenProps.node(lip.to_mesh(), edge)
	# (Its shadow, without the glass's own, would lie there like a stray ring.)
	hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hoop)
	var foot := TorusMesh.new()
	foot.inner_radius = R * 0.86
	foot.outer_radius = R * 0.97
	foot.rings = 56
	foot.ring_segments = 8
	add_child(KitchenProps.node(foot, edge, Vector3(0.0, 0.022, 0.0)))
	_line = Node3D.new()
	add_child(_line)
	# Printed measures, like on a real jug.
	var print_ink := MeshArrays.new()
	for k in range(1, 8):
		var part: float = float(k) / 8.0
		var wide: float = 0.3 if k % 2 == 0 else 0.17
		var arc := PackedVector3Array()
		var fine := PackedFloat32Array()
		for j in range(7):
			var a: float = PI * 0.5 + 0.34 - wide * float(j) / 6.0
			arc.append(Vector3(cos(a) * R * 1.005, y_of(part), sin(a) * R * 1.005))
			fine.append(0.007)
		DecorationBuilder.add_tube(print_ink, arc, fine, Color.WHITE, 6)
	_line.add_child(KitchenProps.node(print_ink.to_mesh(), Materials.standard(Color(0.74, 0.42, 0.45), 0.5)))
	var rose := StandardMaterial3D.new()
	rose.albedo_color = UiTheme.ACCENT
	rose.emission_enabled = true
	rose.emission = UiTheme.ACCENT
	rose.emission_energy_multiplier = 0.3
	var ring := TorusMesh.new()
	ring.inner_radius = R * 1.0
	ring.outer_radius = R * 1.045
	ring.rings = 64
	ring.ring_segments = 8
	_line.add_child(KitchenProps.node(ring, rose, Vector3(0.0, y_of(mark), 0.0)))
	var little := KitchenProps.heart(0.085, UiTheme.ACCENT, 0.045)
	little.position = Vector3(0.0, y_of(mark), R * 1.03)
	_line.add_child(little)
	# The soft band around the line: anywhere in it is right.
	var shell := CylinderMesh.new()
	shell.top_radius = R * 1.025
	shell.bottom_radius = R * 1.025
	shell.height = (y_of(zone) - y_of(0.0)) * 2.0
	shell.cap_top = false
	shell.cap_bottom = false
	shell.radial_segments = 48
	var veil := StandardMaterial3D.new()
	veil.albedo_color = Color(UiTheme.ACCENT, 0.26)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_band = KitchenProps.node(shell, veil, Vector3(0.0, y_of(mark), 0.0))
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.add_child(_band)


## The lip is drawn out into a small spout at the front left.
static func _spouted(p: Vector3) -> Vector3:
	var turn: float = absf(wrapf(atan2(p.z, p.x) - PI, -PI, PI))
	var pull: float = 1.0 + 0.2 * exp(-pow(turn / 0.24, 2.0)) * smoothstep(TALL * 0.78, TALL, p.y)
	return Vector3(p.x * pull, p.y, p.z * pull)


func show_line(on: bool) -> void:
	if _line != null:
		_line.visible = on


func show_band(on: bool) -> void:
	if _band != null:
		_band.visible = on


## For a glass: how high it stands. For a dish: all of it (above 0) or nothing.
func set_level(part: float) -> void:
	level = part
	if not is_glass():
		for piece in pieces:
			piece.visible = part > 0.0
		return
	var tall: float = maxf(y_of(part) - 0.04, 0.001)
	_body.visible = part > 0.005
	_heap.visible = part > 0.005 and is_powder()
	(_body.mesh as CylinderMesh).height = tall
	_body.position.y = 0.04 + tall * 0.5
	_heap.position.y = 0.04 + tall - 0.002
	_heap.scale.y = minf(part * 4.0, 1.0)


## Already measured: full to the line, the butter cut, the eggs cracked.
func fill_up() -> void:
	match ingredient.kind:
		IngredientDefinition.Kind.BUTTER:
			var slice := KitchenProps.node(KitchenProps.butter_piece(mark), KitchenProps.butter_material(), Vector3(0.0, 0.1 + KitchenProps.BLOCK.y * 0.5, 0.0))
			slice.rotation.y = 0.35
			lay(slice)
		IngredientDefinition.Kind.EGG:
			for i in range(eggs):
				var each: Node3D = KitchenProps.yolk()
				each.position = yolk_place(i)
				lay(each)
	set_level(mark)


func lay(piece: Node3D) -> void:
	add_child(piece)
	pieces.append(piece)


func yolk_place(index: int) -> Vector3:
	var a: float = TAU * float(index) / float(maxi(eggs, 1)) + 0.4
	return Vector3(cos(a), 0.0, sin(a)) * (0.0 if eggs == 1 else 0.19) + Vector3(0.0, 0.1, 0.0)


func top() -> Vector3:
	return to_global(Vector3(0.0, y_of(level) if is_glass() else 0.4, 0.0))


## How high its rim is.
func rim() -> float:
	return TALL if is_glass() else 0.26
