class_name KitchenProps
extends RefCounted
## Shared shapes and materials of the kitchen: glass, brass, butter and its
## knife, eggs, and the soft bodies and frames that the mixers and the oven are
## made of. What the ingredients are kept in is in pantry.gd.
##
## Scale: 1 unit = 10 cm.

const GLASS: Shader = preload("res://art/shaders/kitchen_glass.gdshader")
const ROSE := Color(0.67, 0.38, 0.33)
const SAGE := Color(0.57, 0.65, 0.53)
const BLUE := Color(0.42, 0.53, 0.62)
const BUTTER := Color(0.93, 0.79, 0.5)
const CREAM := Color(0.94, 0.91, 0.83)
const INK := Color(0.42, 0.29, 0.25)

## The butter: how long, tall and deep the whole block is.
const BLOCK := Vector3(1.5, 0.5, 0.56)

static var _made: Dictionary = {}


static func node(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	return Props._mesh(mesh, material, at)


# --- Materials --------------------------------------------------------------------

static func glass() -> ShaderMaterial:
	if not _made.has("glass"):
		var material := ShaderMaterial.new()
		material.shader = GLASS
		_made["glass"] = material
	return _made["glass"]


static func brass() -> StandardMaterial3D:
	if not _made.has("brass"):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.88, 0.68, 0.4)
		material.metallic = 0.6
		material.roughness = 0.28
		_made["brass"] = material
	return _made["brass"]


static func butter_material() -> StandardMaterial3D:
	if not _made.has("butter"):
		var material: StandardMaterial3D = Materials.standard(BUTTER, 0.42).duplicate()
		material.subsurf_scatter_enabled = true
		material.subsurf_scatter_strength = 0.25
		_made["butter"] = material
	return _made["butter"]


## Painted words on a thing, facing +z.
static func words(text: String, height: float, color: Color = INK) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = PaperSlip.serif(true)
	label.font_size = 72
	label.pixel_size = height / 72.0
	label.modulate = color
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


# --- Butter ------------------------------------------------------------------------------

## A piece of the butter block, `part` (0 to 1) of its length.
static func butter_piece(part: float) -> ArrayMesh:
	return BakeProps.rounded_box(Vector3(maxf(BLOCK.x * part, 0.06), BLOCK.y, BLOCK.z), 0.03)


## A butter knife held upright by its handle, edge down, cutting along z. Its
## lowest edge is at y = 0.
static func butter_knife() -> Node3D:
	var root := Node3D.new()
	var outline := PackedVector2Array([Vector2(0.5, 0.0), Vector2(-0.4, 0.0), Vector2(-0.54, 0.03), Vector2(-0.62, 0.11), Vector2(-0.6, 0.2), Vector2(-0.5, 0.24), Vector2(0.5, 0.21), Vector2(0.58, 0.16), Vector2(0.58, 0.06)])
	var blade := MeshArrays.new()
	# (x, z) of the outline become z and y: the blade stands on its edge.
	DecorationBuilder.add_transformed(blade, DecorationBuilder.extrude(outline, 0.03, Color.WHITE, true), Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), Vector3(-0.015, 0.0, 0.0)))
	root.add_child(node(blade.to_mesh(), BakeProps.steel()))
	var grip := MeshArrays.new()
	DecorationBuilder.add_tube(grip, PackedVector3Array([Vector3(0.0, 0.11, 0.54), Vector3(0.0, 0.12, 0.62), Vector3(0.0, 0.14, 0.9), Vector3(0.0, 0.19, 1.25), Vector3(0.0, 0.2, 1.32)]), PackedFloat32Array([0.05, 0.075, 0.07, 0.09, 0.05]), Color.WHITE, 16)
	root.add_child(node(grip.to_mesh(), Pantry.beech(2)))
	return root


# --- Shared shapes ------------------------------------------------------------------------

## A soft body along +y through `rows` of [middle (Vector3), half width, half
## depth]; `square` below 1 makes the outline boxier. Start and end with a row
## of no width to close it.
static func loft(rows: Array, square: float = 0.7, around: int = 56) -> MeshArrays:
	var last: int = rows.size() - 1
	var at := func(v: float) -> Array:
		var f: float = clampf(v, 0.0, 1.0) * float(last)
		var i: int = mini(int(f), last - 1)
		var t: float = f - float(i)
		var a: Array = rows[maxi(i - 1, 0)]
		var b: Array = rows[i]
		var c: Array = rows[i + 1]
		var d: Array = rows[mini(i + 2, last)]
		return [(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t), maxf(cubic_interpolate(b[1], c[1], a[1], d[1], t), 0.0), maxf(cubic_interpolate(b[2], c[2], a[2], d[2], t), 0.0)]
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, last * 6, around, func(u: float, v: float) -> Vector3:
		var row: Array = at.call(v)
		var c: float = cos(u * TAU)
		var s: float = sin(u * TAU)
		return (row[0] as Vector3) + Vector3(signf(c) * pow(absf(c), square) * float(row[1]), 0.0, signf(s) * pow(absf(s), square) * float(row[2])),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out


## Turned so that what was up points along `along`, with the old z kept towards
## the viewer as far as it can be.
static func laid(source: MeshArrays, basis: Basis, at := Vector3.ZERO) -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_transformed(out, source, Transform3D(basis, at))
	return out.to_mesh()


## A frame with round corners standing up and facing +z, `depth` thick.
static func frame(outer: Vector2, inner: Vector2, corner: float, inner_corner: float, depth: float, soft: float = 0.05) -> ArrayMesh:
	var out := MeshArrays.new()
	var wide: float = (outer.x - inner.x) * 0.5
	var front: float = depth * 0.5
	var section: Array[Vector2] = [Vector2(0.0, -front), Vector2(0.0, front - soft), Vector2(soft * 0.3, front - soft * 0.3), Vector2(soft, front), Vector2(wide - soft, front), Vector2(wide - soft * 0.3, front - soft * 0.3), Vector2(wide, front - soft), Vector2(wide, -front), Vector2(0.0, -front)]
	var places: Array[Vector2] = []
	var insides: Array[Vector2] = []
	for quarter in range(4):
		var sign := Vector2(1.0 if quarter in [0, 3] else -1.0, 1.0 if quarter < 2 else -1.0)
		for k in range(11):
			var way := Vector2.from_angle(PI * 0.5 * (float(quarter) + float(k) / 10.0))
			places.append((outer * 0.5 - Vector2.ONE * corner) * sign + way * corner)
			insides.append((inner * 0.5 - Vector2.ONE * inner_corner) * sign + way * inner_corner)
	places.append(places[0])
	insides.append(insides[0])
	for i in range(places.size()):
		for each in section:
			var p: Vector2 = insides[i].lerp(places[i], each.x / wide)
			out.add_vertex(Vector3(p.x, p.y, each.y), Vector3.BACK, Color.WHITE, p)
	var row: int = section.size()
	for i in range(places.size() - 1):
		for j in range(row - 1):
			var a: int = i * row + j
			out.add_triangle(a, a + row, a + 1)
			out.add_triangle(a + 1, a + row, a + row + 1)
	DecorationBuilder.smooth_normals(out)
	return out.to_mesh()


## The same frame lying flat.
static func laid_frame(outer: Vector2, inner: Vector2, corner: float, inner_corner: float, tall: float) -> ArrayMesh:
	var standing: Array = frame(outer, inner, corner, inner_corner, tall, 0.025).surface_get_arrays(0)
	var out := ArrayMesh.new()
	var down := Basis(Vector3.RIGHT, -PI * 0.5)
	for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var all: PackedVector3Array = standing[part]
		for i in range(all.size()):
			all[i] = down * all[i]
		standing[part] = all
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, standing)
	return out


## Wire loops: a balloon whisk (or a mixer's beater) hanging from y = 0.
static func whisk(tall: float, wide: float, loops: int, wire: float) -> ArrayMesh:
	var out := MeshArrays.new()
	for k in range(loops):
		var turn: float = PI * float(k) / float(loops)
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for j in range(25):
			var a: float = lerpf(-PI, PI, float(j) / 24.0)
			var down: float = 0.5 + 0.5 * cos(a)
			var x: float = sin(a) * wide * (0.35 + 0.65 * smoothstep(0.0, 0.8, down))
			points.append(Vector3(cos(turn) * x, -tall * down, sin(turn) * x))
			radii.append(wire)
		DecorationBuilder.add_tube(out, points, radii, Color.WHITE, 8)
	return out.to_mesh()


# --- Eggs -----------------------------------------------------------------------------------

const EGG: float = 0.25

static func _egg_at(u: float, v: float) -> Vector3:
	var b: float = (v - 0.5) * PI
	var y: float = sin(b)
	var wide: float = cos(b) * (1.0 - 0.13 * y)
	return Vector3(cos(u * TAU) * wide * EGG, y * EGG * 1.28, sin(u * TAU) * wide * EGG)


static func egg_mesh() -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 18, 28, _egg_at, func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out.to_mesh()


## Where an egg breaks: uneven all the way round.
static func jag(u: float) -> float:
	return 0.5 + 0.03 * (absf(fposmod(u * 11.0, 1.0) - 0.5) * 4.0 - 1.0) * (0.6 + 0.4 * sin(u * TAU * 3.0)) + 0.012 * sin(u * TAU * 2.0 + 1.0)


## Half an eggshell with a jagged edge, open towards the other half.
static func shell_half(upper: bool) -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 12, 54, func(u: float, v: float) -> Vector3:
		var edge: float = jag(u)
		return _egg_at(u, lerpf(edge, 1.0, v) if upper else lerpf(0.0, edge, v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out.to_mesh()


static func shell_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = Materials.standard(color, 0.55).duplicate()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Eggs are white inside, whatever colour they are outside. (The same mesh
## again, a hair smaller, seen from within.)
static func shell_inside() -> StandardMaterial3D:
	var material: StandardMaterial3D = Materials.standard(Color(0.97, 0.95, 0.9), 0.35).duplicate()
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	material.grow = true
	material.grow_amount = -0.006
	return material


## A yolk in a puddle of white.
static func yolk() -> Node3D:
	var root := Node3D.new()
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(1.0, 0.98, 0.92, 0.5)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.roughness = 0.08
	var puddle := MeshArrays.new()
	DecorationBuilder.add_surface(puddle, 8, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = (0.27 + 0.03 * sin(a * 3.0 + 0.5) + 0.02 * sin(a * 5.0)) * (1.0 - v)
		return Vector3(cos(a) * r, 0.05 * (1.0 - pow(1.0 - v, 3.0)), sin(a) * r),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var wet := node(puddle.to_mesh(), white)
	wet.name = "White"
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wet)
	var ball := MeshArrays.new()
	DecorationBuilder.add_blob(ball, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.07, 0.0)), 0.145, Color.WHITE, Vector3(1.0, 0.66, 1.0), 12, 24)
	var gold := node(ball.to_mesh(), Props.glaze(Color(0.98, 0.66, 0.18), 0.12))
	gold.name = "Yolk"
	root.add_child(gold)
	return root
