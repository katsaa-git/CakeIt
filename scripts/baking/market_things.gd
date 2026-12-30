class_name MarketThings
extends RefCounted
## Fruit and vegetables for the baking counter, the bags and bottles that only
## some cakes need, and the tools for them. First versions in the game's own
## style (docs/STORY_NOTES.md lists what still wants final artwork).

const RIND: Shader = preload("res://art/shaders/rind.gdshader")
const CARROT_LONG: float = 2.1
const CARROT_THICK: float = 0.24
const STRIPS: int = 5
const LEMON_R: float = 0.33


static func _rind(skin: Color, flesh: Color, root: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = RIND
	material.set_shader_parameter("skin", skin)
	material.set_shader_parameter("flesh", flesh)
	material.set_shader_parameter("root", root)
	material.set_shader_parameter("span", CARROT_LONG)
	material.set_shader_parameter("strips", STRIPS)
	var none := PackedVector2Array()
	none.resize(6)
	material.set_shader_parameter("peeled", none)
	return material


# --- Carrots ----------------------------------------------------------------------------

## How thick a carrot is, from its tip (0) to its shoulders (1).
static func carrot_r(t: float) -> float:
	return CARROT_THICK * (0.12 + 0.88 * pow(t, 0.62)) * sqrt(clampf(t / 0.03, 0.0, 1.0)) * sqrt(clampf((1.0 - t) / 0.05, 0.0, 1.0)) * (1.0 + 0.025 * sin(t * 31.0) + 0.02 * sin(t * 53.0))


## Along x, its middle at 0, the tip on the left. "Skin" is its mesh.
static func carrot(greens: bool) -> Node3D:
	var root := Node3D.new()
	var body := Pantry.node(Pantry.kept("carrot", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 60, 32, func(u: float, v: float) -> Vector3:
			var r: float = maxf(carrot_r(v), 0.002)
			return Vector3((v - 0.5) * CARROT_LONG, cos(u * TAU) * r, sin(u * TAU) * r),
			func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), true)
		return out.to_mesh()), _rind(Color(0.76, 0.4, 0.17), Color(0.96, 0.5, 0.13), 1.0))
	body.name = "Skin"
	root.add_child(body)
	var stub := MeshArrays.new()
	var stalks: int = 9 if greens else 5
	for k in range(stalks):
		var a: float = float(k) * 2.4
		var out: float = 0.05 + 0.02 * float(k % 3)
		var from := Vector3(CARROT_LONG * 0.5 - 0.05, cos(a) * out, sin(a) * out)
		if greens:
			var far := from + Vector3(0.75 + 0.12 * float(k % 4), cos(a) * 0.3 + 0.05, sin(a) * 0.36)
			Pantry.add_curve(stub, [from, from + Vector3(0.3, cos(a) * 0.08, sin(a) * 0.1), far], [0.03, 0.02, 0.01], 6)
			for j in range(7):
				var t: float = 0.45 + 0.09 * float(j)
				var leaf: Vector3 = from.lerp(far, t) + Vector3(0.0, cos(float(j) * 2.1) * 0.07, sin(float(j) * 2.1) * 0.09)
				DecorationBuilder.add_blob(stub, Transform3D(Basis(Vector3(0.3, 1.0, 0.2).normalized(), float(j) * 1.3), leaf), 0.07, Color.WHITE, Vector3(1.3, 0.35, 0.7), 5, 7)
		else:
			Pantry.add_curve(stub, [from, from + Vector3(0.1 + 0.03 * float(k % 3), cos(a) * 0.02, sin(a) * 0.02)], [0.032, 0.026], 6)
	root.add_child(Pantry.node(stub.to_mesh(), Materials.standard(Color(0.42, 0.55, 0.26), 0.8)))
	return root


## A little bunch, lying down. "Carrot0" is the one to take.
static func carrots() -> Node3D:
	var root := Node3D.new()
	for each: Array in [[true, Vector3(0.0, 0.22, -0.24), Vector3(0.6, 0.12, 0.0)], [true, Vector3(-0.08, 0.22, 0.2), Vector3(2.0, -0.05, 0.0)], [false, Vector3(-0.05, 0.56, 0.0), Vector3(0.3, 0.05, 0.03)]]:
		var one: Node3D = carrot(each[0])
		one.position = each[1]
		one.rotation = each[2]
		if not bool(each[0]):
			one.name = "Carrot0"
		root.add_child(one)
	return root


## A strip of peel as long as `along`, curling up behind the blade. It starts
## at 0 and comes off towards `way` (-1 or 1 along x).
static func peel(along: float, way: float) -> ArrayMesh:
	var out := MeshArrays.new()
	const COUNT: int = 40
	var line := PackedVector2Array()
	var at := Vector2.ZERO
	var angle: float = 1.15
	var step: float = maxf(along, 0.02) / float(COUNT)
	for k in range(COUNT + 1):
		line.append(at)
		# The free end is curled the tightest.
		var free: float = float(k) / float(COUNT) * along
		angle += step * (0.7 + 2.6 * free)
		at += Vector2(cos(angle), sin(angle)) * step
	DecorationBuilder.add_surface(out, COUNT, 4, func(u: float, v: float) -> Vector3:
		var p: Vector2 = line[int(roundf(v * float(COUNT)))]
		var wide: float = 0.085 * (1.0 - 0.55 * smoothstep(0.85, 1.0, v)) * (1.0 + 0.12 * sin(v * 23.0))
		# (Not quite straight, so that it looks cut by hand.)
		return Vector3(p.x * way, p.y, (u - 0.5) * 2.0 * wide + 0.05 * sin(v * 5.0) * along * 0.4),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out.to_mesh()


static func peel_material() -> StandardMaterial3D:
	return Pantry.kept("peel", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = Materials.standard(Color(0.94, 0.5, 0.17), 0.5).duplicate()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# (Thin as it is, light comes through; its shady side stays warm.)
		material.emission_enabled = true
		material.emission = Color(0.85, 0.36, 0.08)
		material.emission_energy_multiplier = 0.3
		return material)


## A straight peeler: its blade at 0 along z, the wooden handle towards the viewer.
static func peeler() -> Node3D:
	var root := Node3D.new()
	var steel := MeshArrays.new()
	for side: float in [-1.0, 1.0]:
		Pantry.add_curve(steel, [Vector3(side * 0.035, 0.03, 0.34), Vector3(side * 0.07, 0.04, 0.2), Vector3(side * 0.07, 0.03, -0.24), Vector3(side * 0.02, 0.03, -0.36)], [0.022, 0.022, 0.018, 0.018], 8)
	Pantry.add_curve(steel, [Vector3(0.0, 0.04, 0.32), Vector3(0.0, 0.05, 0.62)], [0.04, 0.045], 10)
	root.add_child(Pantry.node(steel.to_mesh(), BakeProps.steel()))
	var grip := Pantry.node(Pantry.kept("peeler_grip", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.085, 0.06), Vector2(0.075, 0.3), Vector2(0.105, 0.62), Vector2(0.1, 0.8), Vector2(0.05, 0.86), Vector2(0.0, 0.865)], 24)), Pantry.walnut(1), Vector3(0.0, 0.05, 0.5))
	grip.rotation.x = PI * 0.5 - 0.12
	root.add_child(grip)
	return root


const GRATER := Vector3(0.95, 1.5, 0.66)

## A box grater with a wire arch and a painted grip. It faces +z.
static func box_grater() -> Node3D:
	var root := Node3D.new()
	var tin: StandardMaterial3D = Pantry.kept("grater_tin", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = BakeProps.steel().duplicate()
		material.albedo_color = Color(0.8, 0.81, 0.81)
		material.roughness = 0.36
		return material)
	root.add_child(Pantry.node(Pantry.kept("grater", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 10, 64, func(u: float, v: float) -> Vector3:
			return _box_side(u * TAU, v) + Vector3(0.0, v * GRATER.y, 0.0),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh()), tin))
	var trim := MeshArrays.new()
	for y: float in [0.03, 0.985]:
		Pantry.add_ring(trim, 1.0, 0.0, 0.024, func(p: Vector3) -> Vector3: return _box_side(atan2(p.z, p.x), y) + Vector3(0.0, y * GRATER.y, 0.0), 72, 8)
	Pantry.add_curve(trim, [Vector3(-0.3, GRATER.y, 0.0), Vector3(-0.26, GRATER.y + 0.24, 0.0), Vector3(0.0, GRATER.y + 0.32, 0.0), Vector3(0.26, GRATER.y + 0.24, 0.0), Vector3(0.3, GRATER.y, 0.0)], [0.03, 0.03, 0.03, 0.03, 0.03], 10)
	root.add_child(Pantry.node(trim.to_mesh(), BakeProps.steel()))
	var grip := Pantry.node(Props._thrown([Vector2(0.0, -0.19), Vector2(0.06, -0.19), Vector2(0.08, -0.1), Vector2(0.085, 0.0), Vector2(0.08, 0.1), Vector2(0.06, 0.19), Vector2(0.0, 0.19)], 20), Materials.standard(Color(0.66, 0.27, 0.22), 0.42), Vector3(0.0, GRATER.y + 0.32, 0.0))
	grip.rotation.z = PI * 0.5
	root.add_child(grip)
	# Its teeth: a dark slot under a raised lip, in staggered rows.
	var holes := MeshArrays.new()
	var lips := MeshArrays.new()
	for row in range(9):
		for k in range(6 if row % 2 == 0 else 5):
			var v: float = 0.14 + 0.085 * float(row)
			var x: float = (float(k) - (2.5 if row % 2 == 0 else 2.0)) * 0.125 * (1.0 - 0.14 * v)
			var at := Vector3(x, v * GRATER.y, _box_side(PI * 0.5, v).z + 0.004)
			var lean := Basis(Vector3.RIGHT, -0.06)
			DecorationBuilder.add_blob(holes, Transform3D(lean, at), 0.034, Color.WHITE, Vector3(1.0, 0.75, 0.12), 5, 10)
			DecorationBuilder.add_blob(lips, Transform3D(lean, at + Vector3(0.0, 0.03, 0.008)), 0.04, Color.WHITE, Vector3(1.0, 0.45, 0.7), 5, 10)
	root.add_child(Pantry.node(holes.to_mesh(), Materials.standard(Color(0.2, 0.2, 0.2), 0.8)))
	root.add_child(Pantry.node(lips.to_mesh(), tin))
	return root


## Round the box at angle `a`, `v` up: a rounded oblong that narrows upwards.
static func _box_side(a: float, v: float) -> Vector3:
	var narrow: float = 1.0 - 0.2 * v
	var c: float = cos(a)
	var s: float = sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.28) * GRATER.x * 0.5, 0.0, signf(s) * pow(absf(s), 0.28) * GRATER.z * 0.5) * narrow


## `count` shreds of carrot, each lying along y.
static func shred_field(count: int) -> MultiMeshInstance3D:
	var out := MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = Pantry.kept("shred", func() -> ArrayMesh:
		return Pantry._tube([Vector3(0.0, -0.13, 0.0), Vector3(0.012, -0.05, 0.01), Vector3(-0.012, 0.05, -0.008), Vector3(0.01, 0.13, 0.0)], [0.009, 0.019, 0.019, 0.009], 6, Color.WHITE))
	many.instance_count = count
	for i in range(count):
		many.set_instance_color(i, Color(0.95, 0.5, 0.15).lerp(Color(0.86, 0.36, 0.08), fmod(float(i) * 0.618, 1.0)))
	many.visible_instance_count = 0
	out.multimesh = many
	out.material_override = ShelfThings.rod_material()
	out.custom_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 5.0, 8.0))
	return out


# --- Lemons -----------------------------------------------------------------------------------

static func lemon(tint: float = 0.0) -> MeshInstance3D:
	return Pantry.node(Pantry.kept("lemon", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 40, 40, func(u: float, v: float) -> Vector3:
			var t: float = v * 2.0 - 1.0
			var r: float = LEMON_R * pow(maxf(1.0 - pow(absf(t) * 0.97, 2.3), 0.0), 0.58)
			# A nub at one end, a small one at the other.
			var x: float = t * LEMON_R * 1.16
			var nub: float = smoothstep(0.86, 1.0, absf(t))
			r *= sqrt(clampf((1.0 - absf(t)) / 0.035, 0.0, 1.0))
			x += signf(t) * nub * (0.075 if t > 0.0 else 0.04)
			return Vector3(x, cos(u * TAU) * r, sin(u * TAU) * r),
			func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), true)
		return out.to_mesh()), _rind(Color(0.97, 0.79, 0.2).lerp(Color(0.86, 0.8, 0.3), tint), Color(0.97, 0.93, 0.76), 0.0))


## Three in a shallow glazed dish. "Lemon0" is the one to take.
static func lemons() -> Node3D:
	var root := Node3D.new()
	root.add_child(Pantry.node(Pantry.kept("lemon_dish", func() -> ArrayMesh: return Pantry.thrown([Vector2(0.0, 0.03), Vector2(0.34, 0.03), Vector2(0.37, 0.0), Vector2(0.42, 0.0), Vector2(0.45, 0.05), Vector2(0.64, 0.16), Vector2(0.74, 0.29), Vector2(0.76, 0.33), Vector2(0.73, 0.345), Vector2(0.69, 0.3), Vector2(0.58, 0.18), Vector2(0.36, 0.09), Vector2(0.0, 0.08)], 7)),
		Pantry.homeware("lemon_dish", {"paint": Color(0.55, 0.66, 0.7), "trim": Color(0.93, 0.9, 0.82), "inner": Color(0.9, 0.88, 0.81), "under": Color(0.72, 0.56, 0.42), "speckle": 0.4, "bare_below": 0.03, "wear": 0.7, "mottle": 0.1, "rough": 0.2, "bands": PackedVector2Array([Vector2(0.33, 0.03), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	for k in range(3):
		var one: MeshInstance3D = lemon(0.35 * float(k))
		one.name = "Lemon%d" % k
		one.position = [Vector3(0.05, 0.53, 0.16), Vector3(-0.3, 0.41, -0.1), Vector3(0.28, 0.42, -0.24)][k]
		one.rotation = [Vector3(0.3, 0.5, 0.2), Vector3(1.2, -0.9, 0.1), Vector3(2.0, 1.6, -0.1)][k]
		root.add_child(one)
	return root


const RASP: float = 2.5

## A long fine grater along x, its handle on the right. Its face is up, at 0.
static func rasp() -> Node3D:
	var root := Node3D.new()
	var plate := MeshArrays.new()
	DecorationBuilder.add_surface(plate, 6, 8, func(u: float, v: float) -> Vector3:
		return Vector3((0.5 - u) * RASP, -0.06 * pow(v * 2.0 - 1.0, 2.0), (v - 0.5) * 0.46),
		func(_u: float, _v: float) -> Color: return Color.WHITE, func(u: float, v: float) -> Vector2: return Vector2(u, v))
	var face: StandardMaterial3D = Pantry.kept("rasp_face", func() -> StandardMaterial3D:
		var image := Image.create_empty(24, 24, false, Image.FORMAT_RGB8)
		for y in range(24):
			for x in range(24):
				var p := Vector2(float(x % 12) - 6.0, float((y + (6 if x >= 12 else 0)) % 24) - 12.0)
				var d: float = Vector2(p.x, p.y * 0.7).length()
				image.set_pixel(x, y, Color(0.25, 0.25, 0.25) if d < 2.3 else Color(1.0, 1.0, 1.0) if d < 4.0 and p.y < 0.0 else Color(0.78, 0.79, 0.8))
		image.generate_mipmaps()
		var material: StandardMaterial3D = BakeProps.steel().duplicate()
		material.albedo_color = Color.WHITE
		material.albedo_texture = ImageTexture.create_from_image(image)
		material.uv1_scale = Vector3(22.0, 5.0, 1.0)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material)
	root.add_child(Pantry.node(plate.to_mesh(), face))
	var frame := MeshArrays.new()
	for side: float in [-1.0, 1.0]:
		Pantry.add_curve(frame, [Vector3(-RASP * 0.5, -0.06, side * 0.22), Vector3(RASP * 0.5, -0.06, side * 0.23), Vector3(RASP * 0.5 + 0.2, -0.05, side * 0.06)], [0.026, 0.026, 0.026], 8)
	Pantry.add_curve(frame, [Vector3(-RASP * 0.5, -0.06, -0.22), Vector3(-RASP * 0.5 - 0.06, -0.06, 0.0), Vector3(-RASP * 0.5, -0.06, 0.22)], [0.026, 0.026, 0.026], 8)
	root.add_child(Pantry.node(frame.to_mesh(), BakeProps.steel()))
	var grip := Pantry.node(Pantry.kept("rasp_grip", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.08, 0.0), Vector2(0.1, 0.06), Vector2(0.085, 0.35), Vector2(0.115, 0.7), Vector2(0.09, 0.92), Vector2(0.0, 0.95)], 24)), Pantry.walnut(1), Vector3(RASP * 0.5 + 0.14, -0.05, 0.0))
	grip.rotation.z = -PI * 0.5
	root.add_child(grip)
	return root


# --- Blueberries ---------------------------------------------------------------------------------

const BERRY: float = 0.105

static func berry_mesh() -> ArrayMesh:
	return Pantry.kept("bake_berry", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 16, 20, func(u: float, v: float) -> Vector3:
			var t: float = v * PI
			var a: float = u * TAU
			var r: float = sin(t) * BERRY
			var y: float = -cos(t) * BERRY * 0.9
			# The little crown on top.
			var crown: float = smoothstep(0.78, 0.84, v) * (1.0 - smoothstep(0.86, 0.95, v))
			y += 0.022 * crown * (0.7 + 0.5 * cos(a * 5.0)) - 0.03 * smoothstep(0.86, 0.97, v)
			return Vector3(cos(a) * r, y, sin(a) * r),
			func(_u: float, v: float) -> Color: return Color(0.92, 0.94, 1.0).lerp(Color(0.4, 0.4, 0.5), smoothstep(0.76, 0.92, v)))
		return out.to_mesh())


static func berry_field(count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = berry_mesh()
	many.instance_count = count
	for i in range(count):
		many.set_instance_color(i, Color(0.4, 0.43, 0.6).lerp(Color(0.2, 0.21, 0.36), fmod(float(i) * 0.618, 1.0)))
	return many


static func berry_material() -> StandardMaterial3D:
	return Pantry.kept("berry_skin", func() -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.55
		material.rim_enabled = true
		material.rim = 0.35
		return material)


## A chip-wood punnet heaped with them ("Berries").
static func punnet() -> Node3D:
	var root := Node3D.new()
	var wood: ShaderMaterial = Pantry.wood("punnet", Color(0.86, 0.72, 0.52), Color(0.7, 0.53, 0.35), 0)
	for side in range(4):
		var turn := Node3D.new()
		turn.rotation.y = PI * 0.5 * float(side)
		var wall := Pantry.node(BakeProps.rounded_box(Vector3(0.98, 0.4, 0.03), 0.012), wood, Vector3(0.0, 0.22, 0.46))
		wall.rotation.x = 0.1
		turn.add_child(wall)
		turn.add_child(Pantry.node(BakeProps.rounded_box(Vector3(1.04, 0.09, 0.05), 0.015), wood, Vector3(0.0, 0.4, 0.492)))
		root.add_child(turn)
	root.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.9, 0.04, 0.9), 0.015), wood, Vector3(0.0, 0.03, 0.0)))
	var berries := MultiMeshInstance3D.new()
	berries.name = "Berries"
	berries.multimesh = berry_field(75)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in range(75):
		# (The last ones lie on top and go first.)
		var layer: int = 0 if i < 49 else 1 if i < 69 else 2
		var wide: int = [7, 5, 3][layer]
		var k: int = i - [0, 49, 69][layer]
		var step: float = 0.88 / 7.0
		var at := Vector3((float(k % wide) - float(wide - 1) * 0.5) * step, 0.35 + 0.1 * float(layer), (float(k / wide) - float(wide - 1) * 0.5) * step)
		at += Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.03, 0.03), rng.randf_range(-0.02, 0.02))
		berries.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9))), at))
	berries.material_override = berry_material()
	root.add_child(berries)
	Pantry.marker(root, "Mouth", Vector3(0.5, 0.45, 0.0))
	return root


# --- Bags and bottles -----------------------------------------------------------------------------

## A paper bag of flour, its top rolled open.
static func flour_bag(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	const TALL: float = 1.3
	var side := func(a: float, y: float, out: float) -> Vector3:
		var c: float = cos(a)
		var s: float = sin(a)
		var puff: float = 1.0 + 0.05 * sin(y * 2.4) + 0.012 * sin(a * 9.0 + y * 11.0) + 0.01 * sin(a * 5.0 - y * 17.0)
		return Vector3(signf(c) * pow(absf(c), 0.42) * (0.55 + out) * puff, y, signf(s) * pow(absf(s), 0.42) * (0.4 + out) * puff)
	var paper: StandardMaterial3D = Materials.standard(Color(0.87, 0.79, 0.66), 0.95).duplicate()
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.add_child(Pantry.node(Pantry.kept("flour_bag", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 44, 96, func(u: float, v: float) -> Vector3:
			var a: float = u * TAU
			if v < 0.82:
				return side.call(a, v / 0.82 * TALL, 0.0)
			# The rolled top.
			var b: float = (v - 0.82) / 0.18 * PI * 1.5
			return side.call(a, TALL - 0.055 + 0.055 * cos(b), 0.055 * sin(b) * 0.5 + 0.03 * (1.0 - cos(b))),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh()), paper))
	var flour := Pantry.node(Pantry.heap(0.46, 0.1, 2.0, 0.08), Materials.standard(ingredient.color, 0.98), Vector3(0.0, TALL - 0.2, 0.0))
	flour.scale = Vector3(1.12, 1.0, 0.82)
	root.add_child(flour)
	var label := Pantry.node(BakeProps.rounded_box(Vector3(0.82, 0.56, 0.02), 0.009), Materials.standard(Color(0.95, 0.92, 0.84), 0.9), Vector3(0.0, 0.66, 0.428))
	root.add_child(label)
	root.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.82, 0.07, 0.022), 0.009), Materials.standard(Color(0.5, 0.6, 0.45), 0.9), Vector3(0.0, 0.43, 0.43)))
	for each: Array in [["gluten-free", 0.155, 0.76], ["FLOUR", 0.17, 0.57]]:
		var words: Label3D = Pantry.flat_words(each[0], each[1], Color(0.33, 0.4, 0.29), PaperSlip.serif(true) if each[0] == "FLOUR" else PaperSlip.hand())
		words.position = Vector3(0.0, each[2], 0.443)
		root.add_child(words)
	Pantry.marker(root, "Mouth", Vector3(0.0, TALL, 0.0))
	return root


## A long thin skewer, its point at 0, leaning away.
static func skewer() -> Node3D:
	var root := Node3D.new()
	root.add_child(Pantry.node(Pantry.kept("skewer", func() -> ArrayMesh: return Pantry._tube([Vector3.ZERO, Vector3(0.0, 0.12, 0.0), Vector3(0.0, 1.2, 0.0), Vector3(0.0, 2.6, 0.0)], [0.006, 0.03, 0.033, 0.033], 10)), Pantry.beech()))
	return root
