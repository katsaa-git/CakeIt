class_name KitchenProps
extends RefCounted
## The things that make the baking corner a kitchen: where the ingredients come
## from (sack, canister, bottle, butter, eggs), what they are measured into,
## the bowl, the cloth and the kitchen scale. All built in code.
##
## Scale: 1 unit = 10 cm. Everything that pours does so over its +x side.

const CROCKERY: Shader = preload("res://art/shaders/crockery.gdshader")
const GLASS: Shader = preload("res://art/shaders/kitchen_glass.gdshader")
const GINGHAM: Shader = preload("res://art/shaders/gingham.gdshader")

const PINK := Color(0.91, 0.56, 0.62)
const MINT := Color(0.6, 0.8, 0.74)
const BLUE := Color(0.55, 0.71, 0.85)
const BUTTER := Color(0.97, 0.8, 0.4)
const CREAM := Color(0.98, 0.95, 0.89)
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


## Glazed pottery with a band of hearts at `band_y`.
static func crockery(color: Color, band_y: float, heart_size: float, hearts: float, gap: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CROCKERY
	material.set_shader_parameter("paint", color)
	material.set_shader_parameter("band_y", band_y)
	material.set_shader_parameter("heart_size", heart_size)
	material.set_shader_parameter("hearts", hearts)
	material.set_shader_parameter("line_gap", gap)
	return material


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


# --- Little shapes ------------------------------------------------------------------

static func heart_outline(size: float, points: int = 40) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(points):
		var a: float = TAU * float(k) / float(points)
		out.append(Vector2(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 17.0 * size)
	return out


## A plump little heart standing up, facing +z.
static func heart(size: float, color: Color, thick: float = 0.05) -> MeshInstance3D:
	var flat: MeshArrays = DecorationBuilder.extrude(heart_outline(size), thick, Color.WHITE, true)
	var out := MeshArrays.new()
	# (Laid out in x and z with the front on top: stood up to face the viewer.)
	DecorationBuilder.add_transformed(out, flat, Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), Vector3.ZERO))
	return node(out.to_mesh(), Props.glaze(color, 0.3))


## Painted words on a thing, facing +z.
static func words(text: String, height: float, color: Color = INK) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = UiTheme.font(true)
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


## Something turned on a wheel, painted outside (`split`: from this point of
## the list on it is the cream inside).
static func pot(points: Array, split: int, material: ShaderMaterial, segments: int = 80) -> MeshInstance3D:
	var curve := PackedVector2Array()
	var painted := PackedFloat32Array()
	for i in range(points.size() - 1):
		for k in range(6):
			var t: float = float(k) / 6.0
			var p: Vector2 = (points[i] as Vector2).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], t)
			curve.append(Vector2(maxf(p.x, 0.0), p.y))
			painted.append(1.0 if float(i) + t < float(split) else 0.0)
	curve.append(points.back())
	painted.append(0.0)
	var profile: Dictionary = LatheMesh.smooth_profile(curve)
	var out: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], segments)
	var row: int = segments + 1
	for i in range(out.verts.size()):
		out.colors[i] = Color(painted[i / row], 0.0, 0.0)
	return node(out.to_mesh(), material)


# --- The bowl and the cloth -----------------------------------------------------------

## The mixing bowl: 1.29 wide at the rim (radius) and 0.98 tall, pink with a
## row of hearts and a fat rolled rim.
static func bowl() -> Node3D:
	var root := Node3D.new()
	root.add_child(pot([Vector2(0.0, 0.03), Vector2(0.46, 0.03), Vector2(0.5, 0.0), Vector2(0.6, 0.0), Vector2(0.64, 0.06), Vector2(0.86, 0.22), Vector2(1.1, 0.5),
		Vector2(1.21, 0.8), Vector2(1.25, 0.86), Vector2(1.31, 0.91), Vector2(1.29, 0.985), Vector2(1.2, 0.975), Vector2(1.155, 0.88), Vector2(1.06, 0.6), Vector2(0.8, 0.3), Vector2(0.45, 0.17), Vector2(0.0, 0.14)], 11,
		crockery(PINK, 0.58, 0.1, 18.0, 0.17), 96))
	return root


## A checked cloth with soft folds, lying flat where things stand on it.
static func cloth(size: Vector2, color: Color = PINK) -> MeshInstance3D:
	var out := MeshArrays.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.3
	noise.seed = 11
	DecorationBuilder.add_surface(out, 40, 70, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * size.x
		var z: float = (v - 0.5) * size.y
		var rim: float = maxf(absf(x) / size.x, absf(z) / size.y) * 2.0
		var lift: float = smoothstep(0.86, 1.0, rim)
		return Vector3(x + noise.get_noise_2d(z * 1.4, 3.0) * 0.12, 0.012 + lift * (0.03 + 0.05 * absf(noise.get_noise_2d(x * 2.6, z * 2.6)) + 0.03 * sin(x * 3.1 + z * 2.0)), z + noise.get_noise_2d(x * 1.2, 40.0) * 0.12),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var material := ShaderMaterial.new()
	material.shader = GINGHAM
	material.set_shader_parameter("stripe", color)
	return node(out.to_mesh(), material)


# --- Where the ingredients live ----------------------------------------------------------

## The source an ingredient is poured from, with a "Mouth" marker at its lip.
static func source(ingredient: IngredientDefinition) -> Node3D:
	var root: Node3D
	match ingredient.vessel:
		"sack":
			root = sack(ingredient)
		"canister":
			root = canister(ingredient)
		"small_bottle":
			root = bottle(ingredient, 0.72)
		_:
			root = bottle(ingredient, 1.0)
	return root


static func _mouth(root: Node3D, at: Vector3) -> void:
	var mouth := Marker3D.new()
	mouth.name = "Mouth"
	mouth.position = at
	root.add_child(mouth)


## A paper sack with its top rolled down.
static func sack(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var tall: float = 1.5
	var ring := func(a: float, y: float, grow: float) -> Vector3:
		var c: float = cos(a)
		var s: float = sin(a)
		var belly: float = 1.0 + 0.1 * sin(clampf(y / tall, 0.0, 1.0) * PI) - 0.1 * pow(clampf(y / tall, 0.0, 1.0), 3.0)
		var crumple: float = 0.009 * sin(a * 7.0 + y * 9.0) + 0.008 * sin(a * 11.0 - y * 14.0) * smoothstep(0.1, 0.5, y)
		return Vector3(signf(c) * pow(absf(c), 0.62) * (0.52 * belly + crumple + grow), y, signf(s) * pow(absf(s), 0.62) * (0.38 * belly + crumple + grow))
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.88, 0.76, 0.62)
	paper.roughness = 0.9
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := MeshArrays.new()
	DecorationBuilder.add_surface(body, 28, 72, func(u: float, v: float) -> Vector3:
		return ring.call(u * TAU, v * tall, -0.05 * (1.0 - smoothstep(0.0, 0.05, v))),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(body.to_mesh(), paper))
	# The rolled edge, a fat soft tube round the top.
	var roll := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(49):
		var a: float = TAU * float(k) / 48.0
		points.append(ring.call(a, tall, 0.03) + Vector3(0.0, 0.012 * sin(a * 5.0), 0.0))
		radii.append(0.075 + 0.008 * sin(a * 9.0))
	DecorationBuilder.add_tube(roll, points, radii, Color.WHITE, 10)
	root.add_child(node(roll.to_mesh(), Materials.standard(Color(0.95, 0.85, 0.71), 0.9)))
	var filling := MeshArrays.new()
	DecorationBuilder.add_surface(filling, 8, 40, func(u: float, v: float) -> Vector3:
		var p: Vector3 = ring.call(u * TAU, tall, -0.02)
		return Vector3(p.x * (1.0 - v), tall - 0.12 + 0.12 * (1.0 - pow(1.0 - v, 2.0)), p.z * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(filling.to_mesh(), Materials.standard(ingredient.color, 0.95)))
	# A cream label with a wheat-coloured heart.
	var plate := node(BakeProps.rounded_box(Vector3(0.66, 0.62, 0.05), 0.024), Materials.standard(CREAM, 0.8), Vector3(0.0, 0.76, 0.41))
	root.add_child(plate)
	var name_words := words(ingredient.display_name, 0.17)
	name_words.position = Vector3(0.0, 0.62, 0.442)
	root.add_child(name_words)
	var mark := heart(0.13, PINK, 0.035)
	mark.position = Vector3(0.0, 0.88, 0.43)
	root.add_child(mark)
	_mouth(root, Vector3(0.52, tall + 0.05, 0.0))
	return root


## A round pottery canister with hearts, its lid put aside.
static func canister(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var tall: float = 1.2
	root.add_child(pot([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.46, 0.03), Vector2(0.485, 0.12), Vector2(0.49, tall * 0.5), Vector2(0.485, tall - 0.12), Vector2(0.46, tall - 0.04),
		Vector2(0.475, tall), Vector2(0.44, tall + 0.03), Vector2(0.41, tall), Vector2(0.42, tall - 0.2), Vector2(0.42, tall - 0.3), Vector2(0.0, tall - 0.3)], 8,
		crockery(MINT, 0.22, 0.07, 12.0, 0.1)))
	var stuff := MeshArrays.new()
	DecorationBuilder.add_surface(stuff, 8, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		return Vector3(cos(a) * 0.42 * (1.0 - v), tall - 0.15 + 0.1 * (1.0 - pow(1.0 - v, 2.0)), sin(a) * 0.42 * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(stuff.to_mesh(), Materials.standard(ingredient.color, 0.8)))
	var plate := node(BakeProps.rounded_box(Vector3(0.6, 0.3, 0.05), 0.024), Props.glaze(CREAM, 0.3), Vector3(0.0, 0.72, 0.475))
	root.add_child(plate)
	var name_words := words(ingredient.display_name, 0.17)
	name_words.position = Vector3(0.0, 0.72, 0.505)
	root.add_child(name_words)
	_mouth(root, Vector3(0.45, tall + 0.03, 0.0))
	return root


## A dairy bottle: thick clear glass, the milk inside, a paper label.
static func bottle(ingredient: IngredientDefinition, size: float) -> Node3D:
	var root := Node3D.new()
	var shape: Array = [Vector2(0.0, 0.0), Vector2(0.32, 0.0), Vector2(0.37, 0.05), Vector2(0.38, 0.2), Vector2(0.38, 0.85), Vector2(0.34, 1.05), Vector2(0.21, 1.3), Vector2(0.175, 1.45), Vector2(0.18, 1.58), Vector2(0.215, 1.6), Vector2(0.22, 1.68), Vector2(0.19, 1.7), Vector2(0.165, 1.66)]
	var body := node(Props._thrown(shape, 64), glass())
	root.add_child(body)
	var inside := node(Props._thrown([Vector2(0.0, 0.05), Vector2(0.3, 0.05), Vector2(0.345, 0.1), Vector2(0.35, 0.3), Vector2(0.35, 0.84), Vector2(0.31, 1.03), Vector2(0.19, 1.27), Vector2(0.155, 1.42), Vector2(0.16, 1.58), Vector2(0.0, 1.58)], 48), Materials.standard(ingredient.color, 0.3))
	root.add_child(inside)
	var lip := TorusMesh.new()
	lip.inner_radius = 0.17
	lip.outer_radius = 0.225
	lip.rings = 40
	lip.ring_segments = 10
	root.add_child(node(lip, Props.glaze(Color(0.88, 0.95, 0.95), 0.08), Vector3(0.0, 1.66, 0.0)))
	# The label hugs the bottle.
	var label := MeshArrays.new()
	DecorationBuilder.add_surface(label, 2, 20, func(u: float, v: float) -> Vector3:
		var a: float = PI * 0.5 + (u - 0.5) * 1.9
		return Vector3(cos(a) * 0.386, 0.3 + v * 0.44, sin(a) * 0.386),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(label.to_mesh(), Materials.standard(BLUE.lightened(0.45), 0.7)))
	var name_words := words(ingredient.display_name, 0.115)
	name_words.position = Vector3(0.0, 0.43, 0.392)
	root.add_child(name_words)
	var mark := heart(0.085, PINK, 0.02)
	mark.position = Vector3(0.0, 0.62, 0.385)
	root.add_child(mark)
	root.scale = Vector3.ONE * size
	_mouth(root, Vector3(0.2, 1.7, 0.0))
	return root


# --- Butter ------------------------------------------------------------------------------

## A piece of the butter block, `part` (0 to 1) of its length.
static func butter_piece(part: float) -> ArrayMesh:
	return BakeProps.rounded_box(Vector3(maxf(BLOCK.x * part, 0.06), BLOCK.y, BLOCK.z), 0.03)


## The board the butter lies on, with its opened wrapper and the marks along
## the front. The block itself is added by the step.
static func butter_board() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(BakeProps.rounded_box(Vector3(BLOCK.x + 0.34, 0.12, 1.15), 0.05), Props.wood(Color(0.76, 0.56, 0.38)), Vector3(0.0, 0.06, 0.05)))
	# Waxed paper, crinkled where it was folded back.
	var paper := MeshArrays.new()
	DecorationBuilder.add_surface(paper, 24, 40, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * (BLOCK.x + 0.16)
		var z: float = (v - 0.5) * 0.98
		var fold: float = smoothstep(0.31, 0.49, absf(z))
		return Vector3(x, 0.128 + fold * (0.045 + 0.02 * sin(x * 17.0 + z * 9.0) + 0.012 * sin(x * 31.0)), z),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var wax: StandardMaterial3D = Materials.standard(Color(0.97, 0.93, 0.86), 0.5).duplicate()
	wax.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.add_child(node(paper.to_mesh(), wax))
	return root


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
	root.add_child(node(grip.to_mesh(), Props.glaze(PINK, 0.3)))
	return root


## A small footed dish.
static func dish(color: Color = BLUE, wide: float = 0.62) -> Node3D:
	var root := Node3D.new()
	var k: float = wide / 0.62
	root.add_child(pot([Vector2(0.0, 0.0), Vector2(0.24 * k, 0.0), Vector2(0.27 * k, 0.03), Vector2(0.42 * k, 0.08), Vector2(0.58 * k, 0.18), Vector2(0.63 * k, 0.24), Vector2(0.62 * k, 0.27), Vector2(0.58 * k, 0.25), Vector2(0.44 * k, 0.13), Vector2(0.24 * k, 0.09), Vector2(0.0, 0.085)], 7,
		crockery(color, 0.14, 0.001, 8.0, 0.3), 56))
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


## Half an eggshell with a jagged edge, open towards the other half.
static func shell_half(upper: bool) -> ArrayMesh:
	var out := MeshArrays.new()
	var jag := func(u: float) -> float: return 0.5 + 0.045 * (absf(fposmod(u * 9.0, 1.0) - 0.5) * 4.0 - 1.0)
	DecorationBuilder.add_surface(out, 12, 54, func(u: float, v: float) -> Vector3:
		var edge: float = jag.call(u)
		return _egg_at(u, lerpf(edge, 1.0, v) if upper else lerpf(0.0, edge, v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out.to_mesh()


static func shell_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = Materials.standard(color, 0.55).duplicate()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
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


## A pressed-paper egg tray with room for `places` eggs in a row.
static func egg_tray(places: int) -> Node3D:
	var root := Node3D.new()
	var step: float = 0.6
	var size := Vector2(step * float(places) + 0.16, 0.76)
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 30, 30 * places, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * size.x
		var z: float = (v - 0.5) * size.y
		var cup: float = fposmod(x / step + 0.5 * float(places), 1.0) - 0.5
		var d: float = Vector2(cup * step, z).length()
		var rim: float = maxf(absf(x) / size.x, absf(z) / size.y) * 2.0
		return Vector3(x, (0.05 + 0.23 * smoothstep(0.13, 0.29, d)) * (1.0 - smoothstep(0.9, 1.0, rim)), z),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(out.to_mesh(), Materials.standard(Color(0.66, 0.74, 0.76), 0.95)))
	return root


static func egg_place(index: int, places: int) -> Vector3:
	return Vector3((float(index) - float(places - 1) * 0.5) * 0.6, 0.06 + EGG * 1.2, 0.0)


# --- The scale ---------------------------------------------------------------------------------

## A kitchen scale with a round face; "Needle" turns about z, and things lie on
## "Pan".
static func kitchen_scale() -> Node3D:
	var root := Node3D.new()
	var enamel: StandardMaterial3D = Props.glaze(MINT, 0.25)
	var out := MeshArrays.new()
	# A soft trapezoid body: wide foot, narrow shoulders.
	DecorationBuilder.add_surface(out, 20, 56, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var c: float = cos(a)
		var s: float = sin(a)
		var wide: float = lerpf(0.62, 0.36, smoothstep(0.05, 0.95, v)) * (1.0 - 0.25 * pow(absf(v * 2.0 - 1.0), 14.0))
		return Vector3(signf(c) * pow(absf(c), 0.55) * wide, v * 0.98, signf(s) * pow(absf(s), 0.55) * wide * 0.62),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	root.add_child(node(out.to_mesh(), enamel))
	var top := CylinderMesh.new()
	top.top_radius = 0.2
	top.bottom_radius = 0.24
	top.height = 0.12
	root.add_child(node(top, enamel, Vector3(0.0, 0.98, 0.0)))
	var face := Node3D.new()
	face.position = Vector3(0.0, 0.5, 0.29)
	face.rotation.x = -0.12
	root.add_child(face)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.29
	rim.outer_radius = 0.35
	rim.rings = 48
	rim.ring_segments = 12
	var hoop := node(rim, brass())
	hoop.rotation.x = PI * 0.5
	face.add_child(hoop)
	var plate := CylinderMesh.new()
	plate.top_radius = 0.31
	plate.bottom_radius = 0.31
	plate.height = 0.05
	var dial := node(plate, Materials.standard(CREAM, 0.5))
	dial.rotation.x = PI * 0.5
	face.add_child(dial)
	for k in range(12):
		var a: float = TAU * float(k) / 12.0
		var tick := node(BakeProps.rounded_box(Vector3(0.014, 0.05 if k % 3 == 0 else 0.03, 0.01), 0.004), Materials.standard(INK, 0.6), Vector3(sin(a) * 0.25, cos(a) * 0.25, 0.028))
		tick.rotation.z = -a
		face.add_child(tick)
	var goal := heart(0.05, PINK.darkened(0.08), 0.02)
	goal.position = Vector3(0.17, -0.0, 0.028)
	face.add_child(goal)
	var needle := Node3D.new()
	needle.name = "Needle"
	needle.position.z = 0.046
	face.add_child(needle)
	needle.add_child(node(BakeProps.rounded_box(Vector3(0.022, 0.24, 0.014), 0.006), Props.glaze(Color(0.8, 0.3, 0.36), 0.3), Vector3(0.0, 0.08, 0.0)))
	var pan := Node3D.new()
	pan.name = "Pan"
	pan.position.y = 1.04
	root.add_child(pan)
	pan.add_child(node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.52, 0.05), Vector2(0.62, 0.12), Vector2(0.635, 0.14), Vector2(0.61, 0.145), Vector2(0.5, 0.075), Vector2(0.3, 0.03), Vector2(0.0, 0.028)], 56), brass()))
	return root
