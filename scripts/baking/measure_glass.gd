class_name MeasureGlass
extends Node3D
## A measuring glass with a rose line to fill it to.

var ingredient: IngredientDefinition
var mark: float = 0.6
var level: float = 0.0

var _body: MeshInstance3D
var _heap: MeshInstance3D
var _line: Node3D
var _band: MeshInstance3D


static func y_of(part: float) -> float:
	return 0.05 + part * (BakeProps.GLASS_HEIGHT - 0.12)


func setup(new_ingredient: IngredientDefinition, new_mark: float, zone: float) -> void:
	ingredient = new_ingredient
	mark = new_mark
	var r: float = BakeProps.GLASS_RADIUS
	var powder: bool = ingredient.kind == IngredientDefinition.Kind.POWDER
	var stuff: StandardMaterial3D = Materials.standard(ingredient.color, 0.95 if powder else 0.22)
	var column := CylinderMesh.new()
	column.top_radius = r * 0.965
	column.bottom_radius = r * 0.92
	column.radial_segments = 48
	column.rings = 1
	_body = BakeProps.node(column, stuff)
	add_child(_body)
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 10, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var reach: float = r * 0.965 * (1.0 - v)
		var rise: float = 1.0 - pow(1.0 - v, 2.0)
		return Vector3(cos(a) * reach, rise * 0.13 + (0.03 * sin(a * 2.0 + 1.0) + 0.012 * sin(a * 5.0)) * sin(v * PI) * (1.0 - v), sin(a) * reach),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	_heap = BakeProps.node(out.to_mesh(), stuff)
	_heap.visible = powder
	add_child(_heap)
	add_child(BakeProps.node(BakeProps.glass_mesh(), Props.glass()))
	# A thick lip and foot, solid enough to stay sharp against the soft background.
	for hoop: Array in [[r * 1.03, 0.026, BakeProps.GLASS_HEIGHT], [r * 0.93, 0.03, 0.03]]:
		var lip := TorusMesh.new()
		lip.inner_radius = float(hoop[0]) - float(hoop[1])
		lip.outer_radius = float(hoop[0]) + float(hoop[1])
		lip.rings = 64
		lip.ring_segments = 10
		add_child(BakeProps.node(lip, Props.glaze(Color(0.86, 0.93, 0.94), 0.08), Vector3(0.0, hoop[2], 0.0)))
	_line = Node3D.new()
	add_child(_line)
	var ring := TorusMesh.new()
	ring.inner_radius = r * 1.03
	ring.outer_radius = r * 1.085
	ring.rings = 64
	ring.ring_segments = 8
	var rose := StandardMaterial3D.new()
	rose.albedo_color = UiTheme.ACCENT
	rose.emission_enabled = true
	rose.emission = UiTheme.ACCENT
	rose.emission_energy_multiplier = 0.35
	_line.add_child(BakeProps.node(ring, rose, Vector3(0.0, y_of(mark), 0.0)))
	# The soft band around the line: anywhere in it is right.
	var shell := CylinderMesh.new()
	shell.top_radius = r * 1.06
	shell.bottom_radius = r * 1.055
	shell.height = (y_of(zone) - y_of(0.0)) * 2.0
	shell.cap_top = false
	shell.cap_bottom = false
	shell.radial_segments = 48
	var veil := StandardMaterial3D.new()
	veil.albedo_color = Color(UiTheme.ACCENT, 0.24)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_band = BakeProps.node(shell, veil, Vector3(0.0, y_of(mark), 0.0))
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.add_child(_band)
	set_level(0.0)


func show_line(on: bool) -> void:
	_line.visible = on


func show_band(on: bool) -> void:
	_band.visible = on


func set_level(part: float) -> void:
	level = part
	var tall: float = maxf(y_of(part) - 0.04, 0.001)
	_body.visible = part > 0.005
	_heap.visible = part > 0.005 and ingredient.kind == IngredientDefinition.Kind.POWDER
	(_body.mesh as CylinderMesh).height = tall
	_body.position.y = 0.04 + tall * 0.5
	_heap.position.y = 0.04 + tall - 0.002
	_heap.scale.y = minf(part * 4.0, 1.0)


func top() -> Vector3:
	return to_global(Vector3(0.0, y_of(level), 0.0))
