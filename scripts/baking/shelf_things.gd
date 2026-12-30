class_name ShelfThings
extends RefCounted
## What stands on the pantry's shelves, and the tools of the signature steps.
## First versions in the game's own style: the list of what still wants final
## artwork is in docs/STORY_NOTES.md. Made like the things in pantry.gd.


## A squat glass jar full of sprinkles, corked, with a paper tag.
static func sprinkle_jar(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var r: float = 0.36
	root.add_child(Pantry.node(Pantry.kept("sprinkle_in", func() -> ArrayMesh:
		return Pantry.thrown([Vector2(0.0, 0.04), Vector2(r * 0.86, 0.04), Vector2(r * 0.93, 0.1), Vector2(r * 0.93, 0.42), Vector2(r * 0.7, 0.47), Vector2(0.0, 0.5)], 6, Callable(), Callable(), 40)), Materials.standard(Color(0.94, 0.83, 0.72), 0.8)))
	var colors := PackedColorArray([ingredient.color])
	for each: RecipeDefinition in StoryContent.all(&"recipes"):
		if each.specials.has(ingredient.id) and not each.bit_colors.is_empty():
			colors = each.bit_colors
	var rods := MultiMeshInstance3D.new()
	rods.multimesh = Pantry.kept("sprinkle_rods", func() -> MultiMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var many: MultiMesh = rod_field(430)
		for i in range(many.instance_count):
			var a: float = rng.randf() * TAU
			var on_top: bool = i % 4 == 0
			var reach: float = r * (0.9 * sqrt(rng.randf()) if on_top else 0.935)
			var y: float = 0.5 - 0.05 * pow(reach / r, 2.0) if on_top else rng.randf_range(0.07, 0.44)
			var turn := Basis(Vector3(cos(a), 0.0, sin(a)), rng.randf() * PI) if not on_top else Basis(Vector3.UP, rng.randf() * PI) * Basis(Vector3.RIGHT, PI * 0.5)
			many.set_instance_transform(i, Transform3D(turn, Vector3(cos(a) * reach, y, sin(a) * reach)))
			many.set_instance_color(i, colors[rng.randi() % colors.size()])
		return many)
	rods.material_override = rod_material()
	root.add_child(rods)
	var clear := Pantry.node(Pantry.kept("sprinkle_glass", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(r * 0.9, 0.0), Vector2(r, 0.05), Vector2(r, 0.48), Vector2(r * 0.94, 0.58), Vector2(r * 0.72, 0.66), Vector2(r * 0.72, 0.7), Vector2(r * 0.8, 0.73), Vector2(r * 0.78, 0.77)], 48)), KitchenProps.glass())
	root.add_child(clear)
	var hoop := Pantry.node(Pantry.kept("sprinkle_rim", func() -> ArrayMesh:
		var out := MeshArrays.new()
		Pantry.add_ring(out, r * 0.77, 0.745, 0.02, Callable(), 40, 8)
		Pantry.add_ring(out, r * 0.9, 0.018, 0.02, Callable(), 40, 8)
		return out.to_mesh()), Props.glaze(Color(0.8, 0.88, 0.86), 0.08))
	hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hoop)
	var stopper := Node3D.new()
	stopper.name = "Stopper"
	stopper.position.y = 0.67
	stopper.rotation.z = -0.04
	stopper.add_child(Pantry.node(Pantry.kept("sprinkle_cork", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.235, 0.0), Vector2(0.245, 0.03), Vector2(0.275, 0.17), Vector2(0.26, 0.2), Vector2(0.0, 0.205)], 32)), Pantry.cork()))
	root.add_child(stopper)
	var twine := MeshArrays.new()
	for k in range(2):
		Pantry.add_ring(twine, r * 0.735, 0.665 + 0.02 * float(k), 0.011, Callable(), 32, 6)
	Pantry.add_curve(twine, [Vector3(0.03, 0.67, r * 0.74), Vector3(0.09, 0.6, r * 0.95), Vector3(0.05, 0.46, r * 1.05)], [0.009, 0.009, 0.009], 6)
	root.add_child(Pantry.node(twine.to_mesh(), Pantry.string_material()))
	var card: Node3D = Pantry.tag("sprinkles", Vector2(0.56, 0.22), 0.13, 0.09)
	card.position = Vector3(0.02, 0.33, r + 0.035)
	root.add_child(card)
	Pantry.marker(root, "Mouth", Vector3(r * 0.7, 0.77, 0.0))
	return root


## `count` sprinkles, each with its own place and colour; along y.
static func rod_field(count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var rod := CapsuleMesh.new()
	rod.radius = 0.02
	rod.height = 0.105
	rod.radial_segments = 8
	rod.rings = 2
	many.mesh = rod
	many.instance_count = count
	return many


static func rod_material() -> StandardMaterial3D:
	return Pantry.kept("rods", func() -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.4
		return material)


const SIEVE_R: float = 0.66

## A drum sieve: a bentwood hoop, wire cloth sagging in it, a turned handle to
## the right. Its hoop stands on y = 0.
static func sieve() -> Node3D:
	var root := Node3D.new()
	var r: float = SIEVE_R
	root.add_child(Pantry.node(Pantry.kept("sieve_hoop", func() -> ArrayMesh: return Props._lathe([Vector2(r - 0.045, 0.01), Vector2(r, 0.0), Vector2(r + 0.012, 0.02), Vector2(r + 0.012, 0.25), Vector2(r, 0.28), Vector2(r - 0.03, 0.28), Vector2(r - 0.045, 0.26), Vector2(r - 0.045, 0.01)], 72)), Pantry.beech(1)))
	var rivets := MeshArrays.new()
	for y: float in [0.08, 0.2]:
		DecorationBuilder.add_blob(rivets, Transform3D(Basis.IDENTITY, Vector3(-0.32, y, sqrt(r * r - 0.1) + 0.012)), 0.022, Color.WHITE, Vector3.ONE, 6, 10)
	root.add_child(Pantry.node(rivets.to_mesh(), Pantry.copper()))
	var wire: StandardMaterial3D = Pantry.kept("sieve_wire", func() -> StandardMaterial3D:
		var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var on: bool = x % 8 < 3 or y % 8 < 3
				image.set_pixel(x, y, Color(0.72, 0.72, 0.7, 1.0) if on else Color(0.72, 0.72, 0.7, 0.0))
		image.generate_mipmaps()
		var material := StandardMaterial3D.new()
		material.albedo_texture = ImageTexture.create_from_image(image)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.metallic = 0.4
		material.roughness = 0.4
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.uv1_scale = Vector3(7.0, 7.0, 1.0)
		return material)
	var cloth := Pantry.node(Pantry.kept("sieve_cloth", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 8, 48, func(u: float, v: float) -> Vector3:
			var reach: float = (1.0 - v) * (r - 0.03)
			return Vector3(cos(u * TAU) * reach, 0.09 - 0.07 * (1.0 - pow(reach / r, 2.0)), sin(u * TAU) * reach),
			func(_u: float, _v: float) -> Color: return Color.WHITE,
			func(u: float, v: float) -> Vector2: return Vector2(cos(u * TAU), sin(u * TAU)) * (1.0 - v) * 0.5 + Vector2(0.5, 0.5))
		return out.to_mesh()), wire)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cloth)
	var grip := Pantry.node(Pantry.kept("sieve_grip", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.085, 0.05), Vector2(0.05, 0.12), Vector2(0.065, 0.45), Vector2(0.095, 0.72), Vector2(0.07, 0.86), Vector2(0.0, 0.89)], 24)), Pantry.beech(1), Vector3(r, 0.15, 0.0))
	grip.rotation.z = -PI * 0.5
	root.add_child(grip)
	return root


## Jam under a cloth cap tied with string.
static func jam_jar(jam: Color, cloth: Color, words: String) -> Node3D:
	var root := Node3D.new()
	var r: float = 0.37
	root.add_child(Pantry.node(Pantry.kept("jam_in", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.04), Vector2(r * 0.88, 0.04), Vector2(r * 0.93, 0.1), Vector2(r * 0.93, 0.74), Vector2(0.0, 0.76)], 40)), Props.glaze(jam, 0.18)))
	root.add_child(Pantry.node(Pantry.kept("jam_glass", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(r * 0.9, 0.0), Vector2(r, 0.05), Vector2(r, 0.72), Vector2(r * 0.9, 0.84), Vector2(r * 0.82, 0.88)], 48)), KitchenProps.glass()))
	root.add_child(Pantry.node(Pantry.kept("jam_cap", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 18, 96, func(u: float, v: float) -> Vector3:
			var a: float = u * TAU
			var s: float = 1.0 - v
			# Flat on top, gathered under the string, flaring in folds below it.
			var reach: float = r * 0.88 * minf(s / 0.55, 1.0) + 0.16 * smoothstep(0.7, 1.0, s) * (1.0 + 0.35 * sin(a * 11.0) + 0.2 * sin(a * 5.0 + 1.0))
			var y: float = 0.985 - 0.02 * pow(minf(s / 0.55, 1.0), 4.0) - 0.13 * smoothstep(0.52, 0.72, s) - 0.12 * smoothstep(0.7, 1.0, s) * (1.0 + 0.2 * sin(a * 7.0))
			return Vector3(cos(a) * reach, y, sin(a) * reach),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh()), Materials.standard(cloth, 0.95)))
	var twine := MeshArrays.new()
	Pantry.add_ring(twine, r * 0.9, 0.845, 0.014, Callable(), 40, 6)
	Pantry.add_ring(twine, r * 0.9, 0.87, 0.014, Callable(), 40, 6)
	root.add_child(Pantry.node(twine.to_mesh(), Pantry.string_material()))
	root.add_child(Pantry.node(Pantry.kept("jam_label", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 3, 20, func(u: float, v: float) -> Vector3:
			var a: float = PI * 0.5 - (u - 0.5) * 1.85
			return Vector3(cos(a) * (r + 0.008), 0.27 + v * 0.28, sin(a) * (r + 0.008)),
			func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), true)
		return out.to_mesh()), Materials.standard(PaperSlip.PAPER, 0.95)))
	root.add_child(Pantry.round_words(words, 0.135, r + 0.018, 0.41, Pantry.PENCIL, PaperSlip.hand(), 1.0))
	return root


## Cookbooks that lean on each other.
static func books() -> Node3D:
	var root := Node3D.new()
	var x: float = 0.0
	for each: Array in [[0.24, 1.42, Color(0.44, 0.5, 0.42), 0.0], [0.17, 1.25, Color(0.72, 0.42, 0.34), 0.0], [0.28, 1.5, Color(0.86, 0.78, 0.62), 0.0], [0.19, 1.32, Color(0.33, 0.42, 0.5), 0.17]]:
		var wide: float = each[0]
		var tall: float = each[1]
		var book := Node3D.new()
		book.position = Vector3(x, 0.0, 0.0)
		book.rotation.z = each[3]
		var cover: StandardMaterial3D = Materials.standard(each[2], 0.85)
		book.add_child(Pantry.node(BakeProps.rounded_box(Vector3(wide, tall, 1.0), 0.035), cover, Vector3(wide * 0.5, tall * 0.5, 0.0)))
		for y: float in [0.16, 0.84]:
			book.add_child(Pantry.node(BakeProps.rounded_box(Vector3(wide + 0.012, 0.03, 1.01), 0.006), Materials.standard((each[2] as Color).lightened(0.35), 0.7), Vector3(wide * 0.5, tall * y, 0.0)))
		root.add_child(book)
		x += wide + (0.015 if float(each[3]) == 0.0 else 0.3)
	return root


## Cake tins, one in the other.
static func tins() -> Node3D:
	var root := Node3D.new()
	var y: float = 0.0
	for r: float in [1.0, 0.86, 0.72]:
		var one: Node3D = BakeProps.tin(r, 0.52)
		one.position = Vector3(0.03 * r, y, 0.0)
		one.rotation.y = r * 7.0
		root.add_child(one)
		y += 0.15
	return root
