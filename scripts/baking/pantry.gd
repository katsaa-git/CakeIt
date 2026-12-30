class_name Pantry
extends RefCounted
## What the ingredients are kept in, and the other things that have gathered
## on the counter over the years. No two match. All built in code; the shapes
## are kept (`_kept`), because every baking step shows some of them.
##
## Scale: 1 unit = 10 cm. Everything stands on y = 0 and faces +z.

const HOMEWARE: Shader = preload("res://art/shaders/homeware.gdshader")
const OLD_WOOD: Shader = preload("res://art/shaders/old_wood.gdshader")
const TOWEL: Shader = preload("res://art/shaders/towel.gdshader")

const NAVY := Color(0.2, 0.28, 0.37)
const CREAM := Color(0.93, 0.9, 0.82)
const SAGE := Color(0.56, 0.63, 0.5)
const CLAY := Color(0.7, 0.52, 0.38)
const KRAFT := Color(0.79, 0.67, 0.51)
const PENCIL := Color(0.27, 0.23, 0.21)
const TWINE := Color(0.72, 0.6, 0.43)
## Eggs from somebody's own hens.
const EGGS: Array[Color] = [Color(0.76, 0.52, 0.36), Color(0.91, 0.82, 0.7), Color(0.63, 0.73, 0.68), Color(0.84, 0.66, 0.5), Color(0.93, 0.89, 0.82), Color(0.68, 0.45, 0.31)]

static var _kept: Dictionary = {}


static func kept(key: String, make: Callable) -> Variant:
	if not _kept.has(key):
		_kept[key] = make.call()
	return _kept[key]


static func node(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	return Props._mesh(mesh, material, at)


# --- Materials ---------------------------------------------------------------------

static func homeware(key: String, values: Dictionary) -> ShaderMaterial:
	return kept("m:" + key, func() -> ShaderMaterial:
		var material := ShaderMaterial.new()
		material.shader = HOMEWARE
		for each: String in values:
			material.set_shader_parameter(each, values[each])
		return material)


static func wood(key: String, pale: Color, deep: Color, along: int, rings: float = 26.0) -> ShaderMaterial:
	return kept("w:%s%d" % [key, along], func() -> ShaderMaterial:
		var material := ShaderMaterial.new()
		material.shader = OLD_WOOD
		material.set_shader_parameter("light_wood", pale)
		material.set_shader_parameter("dark_wood", deep)
		material.set_shader_parameter("along", along)
		material.set_shader_parameter("rings", rings)
		return material)


## Beech, as on spoons and handles.
static func beech(along: int = 1) -> ShaderMaterial:
	return wood("beech", Color(0.8, 0.62, 0.43), Color(0.62, 0.42, 0.26), along)


static func walnut(along: int = 0) -> ShaderMaterial:
	return wood("walnut", Color(0.5, 0.34, 0.23), Color(0.33, 0.21, 0.14), along)


static func cork() -> ShaderMaterial:
	return kept("w:cork", func() -> ShaderMaterial:
		var material: ShaderMaterial = wood("cork_plain", Color(0.77, 0.58, 0.39), Color(0.55, 0.37, 0.23), 1, 0.0).duplicate()
		material.set_shader_parameter("pores", 1.0)
		material.set_shader_parameter("rough", 0.9)
		return material)


## Old tinned copper: measuring cups and spoons.
static func copper() -> StandardMaterial3D:
	return kept("copper", func() -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.78, 0.47, 0.32)
		material.metallic = 0.65
		material.roughness = 0.34
		return material)


static func string_material() -> StandardMaterial3D:
	return Materials.standard(TWINE, 0.95)


# --- Shapes ------------------------------------------------------------------------

## Something round, made by hand. `points` is its outline from the middle of
## the foot, up the outside and down the inside (inside from `split` on).
## `bend` moves a point (dents, a lip), `worn` says how easily paint wears off.
static func thrown(points: Array, split: int, bend: Callable = Callable(), worn: Callable = Callable(), around: int = 72, fine: int = 5) -> ArrayMesh:
	var last: int = points.size() - 1
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, last * fine, around, func(u: float, v: float) -> Vector3:
		var f: float = clampf(v, 0.0, 1.0) * float(last)
		var i: int = mini(int(f), last - 1)
		var p: Vector2 = (points[i] as Vector2).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, last)], f - float(i))
		var a: float = u * TAU
		var at := Vector3(cos(a) * maxf(p.x, 0.0), p.y, sin(a) * maxf(p.x, 0.0))
		return bend.call(at) if bend.is_valid() else at,
		func(u: float, v: float) -> Color:
			var f: float = v * float(last)
			return Color(1.0 if f < float(split) else 0.0, worn.call(u * TAU, f) if worn.is_valid() else 0.0, 0.0))
	return out.to_mesh()


static func _tube(points: Array, radii: Array, sides: int = 12, color := Color(1.0, 0.0, 0.0)) -> ArrayMesh:
	var out := MeshArrays.new()
	add_curve(out, points, radii, sides, color)
	return out.to_mesh()


## A tube along a smooth line through these points.
static func add_curve(out: MeshArrays, points: Array, radii: Array, sides: int = 12, color := Color(1.0, 0.0, 0.0), fine: int = 6) -> void:
	var line := PackedVector3Array()
	var thick := PackedFloat32Array()
	var last: int = points.size() - 1
	for i in range(last):
		for k in range(fine):
			var t: float = float(k) / float(fine)
			line.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, last)], t))
			thick.append(lerpf(radii[i], radii[i + 1], t))
	line.append(points[last])
	thick.append(radii[last])
	DecorationBuilder.add_tube(out, line, thick, color, sides)


## A ring lying flat (or as `bend` moves it).
static func add_ring(out: MeshArrays, r: float, y: float, thick: float, bend: Callable = Callable(), steps: int = 56, sides: int = 8, color := Color(1.0, 0.0, 0.0)) -> void:
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(steps + 1):
		var a: float = TAU * float(k) / float(steps)
		var at := Vector3(cos(a) * r, y, sin(a) * r)
		line.append(bend.call(at) if bend.is_valid() else at)
		radii.append(thick)
	DecorationBuilder.add_tube(out, line, radii, color, sides)


## A block with rounded edges whose paint wears off along them.
static func worn_box(size: Vector3, r: float) -> ArrayMesh:
	var mesh: ArrayMesh = BakeProps.rounded_box(size, r)
	var arrays: Array = mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	for n in normals:
		var flat: float = maxf(absf(n.x), maxf(absf(n.y), absf(n.z)))
		colors.append(Color(1.0, 1.15 * (1.0 - smoothstep(0.75, 0.99, flat)), 0.0))
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Loose flour, sugar or cocoa filling something round, a little higher where
## it was heaped, with a hollow where the scoop goes in.
static func heap(r: float, rise: float, seed_value: float = 0.0, hollow: float = 0.0) -> ArrayMesh:
	return kept("heap:%.2f:%.2f:%.1f:%.2f" % [r, rise, seed_value, hollow], func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 14, 48, func(u: float, v: float) -> Vector3:
			var a: float = u * TAU
			var reach: float = 1.0 - v
			var y: float = rise * (1.0 - reach * reach)
			y += rise * 0.4 * sin(a * 2.0 + seed_value) * reach * (1.0 - reach) + rise * 0.22 * sin(a * 5.0 + seed_value * 2.0 + reach * 6.0) * (1.0 - reach) * reach * 2.0
			var at := Vector3(cos(a) * reach * r, y, sin(a) * reach * r)
			if hollow > 0.0:
				at.y -= hollow * exp(-Vector2(at.x - r * 0.2, at.z - r * 0.3).length_squared() / (r * r * 0.14)) * (1.0 - pow(reach, 6.0))
			return at,
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh())


## Printed letters that follow a round thing's side.
static func round_words(text: String, tall: float, r: float, y: float, color: Color, font: Font, spread: float = 1.1) -> Node3D:
	var root := Node3D.new()
	var widths := PackedFloat32Array()
	var whole: float = 0.0
	for letter in text:
		var wide: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x / 72.0 * tall * spread
		widths.append(wide)
		whole += wide
	var along: float = -whole * 0.5
	for i in range(text.length()):
		var a: float = (along + widths[i] * 0.5) / r
		along += widths[i]
		var label: Label3D = flat_words(text[i], tall, color, font)
		label.position = Vector3(sin(a) * r, y, cos(a) * r)
		label.rotation.y = a
		root.add_child(label)
	return root


static func flat_words(text: String, tall: float, color: Color, font: Font) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 72
	label.pixel_size = tall / 72.0
	label.modulate = color
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


static func marker(root: Node3D, called: String, at: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = called
	mark.position = at
	root.add_child(mark)


## A paper tag on a string, handwritten, hanging in front.
static func tag(text: String, size: Vector2, tall: float, tilt: float) -> Node3D:
	var root := Node3D.new()
	var half: Vector2 = size * 0.5
	var outline := PackedVector2Array([Vector2(half.x, -half.y), Vector2(half.x, half.y - 0.05), Vector2(half.x - 0.05, half.y), Vector2(-half.x + 0.05, half.y), Vector2(-half.x, half.y - 0.05), Vector2(-half.x, -half.y)])
	outline.reverse()
	var card := MeshArrays.new()
	DecorationBuilder.add_transformed(card, DecorationBuilder.extrude(outline, 0.012, Color.WHITE, true), Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) * Basis.from_scale(Vector3(1.0, 1.0, 1.0)), Vector3.ZERO))
	var paper: StandardMaterial3D = kept("tagpaper", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = Materials.standard(Color(0.9, 0.83, 0.69), 0.9).duplicate()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material)
	root.add_child(node(card.to_mesh(), paper))
	var words: Label3D = flat_words(text, tall, PENCIL, PaperSlip.hand())
	words.position = Vector3(0.0, -0.02, 0.018)
	root.add_child(words)
	root.rotation.z = tilt
	return root


# --- The ingredients ------------------------------------------------------------------

## The thing an ingredient is kept in. "Mouth" is where it pours from or is
## dipped into; "Stopper" comes off first.
static func vessel(ingredient: IngredientDefinition) -> Node3D:
	match ingredient.vessel:
		"flour_tin":
			return flour_tin(ingredient)
		"cocoa_tin":
			return cocoa_tin(ingredient)
		"milk_bottle":
			return milk_bottle(ingredient)
		"vanilla_bottle":
			return vanilla_bottle(ingredient)
		"egg_bowl":
			return egg_bowl()
		"butter_dish":
			return butter_dish()
		"sprinkle_jar":
			return ShelfThings.sprinkle_jar(ingredient)
		"flour_bag":
			return MarketThings.flour_bag(ingredient)
		"black_cocoa_tin":
			return cocoa_tin(ingredient)
		"colour_bottle":
			return vanilla_bottle(ingredient)
		"carrots":
			return MarketThings.carrots()
		"lemons":
			return MarketThings.lemons()
		"punnet":
			return MarketThings.punnet()
	return sugar_jar(ingredient)


const FLOUR_R: float = 0.8
const FLOUR_TALL: float = 1.5

## A big enamel tin that has been dropped more than once, its lid leaning
## behind it and the old scoop still in the flour.
static func flour_tin(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var dents: Array = [[Vector3(-0.42, 0.62, 0.68), 0.3, 0.085], [Vector3(0.7, 1.05, 0.38), 0.22, 0.06], [Vector3(0.5, 0.25, 0.62), 0.2, 0.045]]
	var bend := func(p: Vector3) -> Vector3:
		for dent: Array in dents:
			var d: float = p.distance_to(dent[0]) / float(dent[1])
			p -= Vector3(p.x, 0.0, p.z).normalized() * float(dent[2]) * exp(-d * d)
		# The rim is not quite round any more.
		var a: float = atan2(p.z, p.x)
		var high: float = smoothstep(0.9, FLOUR_TALL, p.y)
		return p + Vector3(p.x, 0.0, p.z) * high * 0.022 * sin(a * 2.0 + 0.8)
	var worn := func(a: float, f: float) -> float:
		var rim: float = exp(-pow((f - 7.3) / 0.75, 2.0))
		var foot: float = exp(-pow((f - 2.2) / 0.9, 2.0)) * 0.95
		var knock: float = 0.75 * exp(-pow(wrapf(a - 2.12, -PI, PI) / 0.12, 2.0)) * exp(-pow((f - 4.4) / 0.35, 2.0))
		return maxf(maxf(rim, foot), knock)
	var tall: float = FLOUR_TALL
	var r: float = FLOUR_R
	root.add_child(node(kept("flour", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(r * 0.94, 0.0), Vector2(r * 0.99, 0.03), Vector2(r, 0.1), Vector2(r, tall * 0.5), Vector2(r, tall - 0.1), Vector2(r + 0.012, tall - 0.03), Vector2(r + 0.035, tall), Vector2(r + 0.012, tall + 0.028), Vector2(r - 0.025, tall), Vector2(r - 0.03, tall - 0.12), Vector2(r - 0.03, tall - 0.5), Vector2(0.0, tall - 0.5)], 8, bend, worn, 96, 6)),
		homeware("flour", {"paint": CREAM, "trim": NAVY, "inner": Color(0.93, 0.92, 0.88), "bands": PackedVector2Array([Vector2(tall + 0.02, 0.045), Vector2(0.03, 0.05), Vector2(tall - 0.13, 0.008), Vector2(0.0, 0.0)]), "wear": 1.0, "metal_under": 1.0, "rough": 0.2, "mottle": 0.03})))
	root.add_child(node(heap(r - 0.035, 0.13, 1.0, 0.16), Materials.standard(ingredient.color, 0.98), Vector3(0.0, tall - 0.27, 0.0)))
	# Lugs with a wire handle that has fallen to the side.
	var iron: StandardMaterial3D = BakeProps.steel()
	var wire := MeshArrays.new()
	for side: float in [-1.0, 1.0]:
		add_curve(wire, [Vector3(side * (r - 0.01), tall - 0.42, 0.1), Vector3(side * (r + 0.09), tall - 0.36, 0.09), Vector3(side * (r + 0.09), tall - 0.28, -0.09), Vector3(side * (r - 0.01), tall - 0.22, -0.1)], [0.028, 0.03, 0.03, 0.028])
	add_curve(wire, [Vector3(-r - 0.09, tall - 0.3, 0.0), Vector3(-r - 0.08, tall - 0.5, -0.24), Vector3(-r * 0.66, tall - 0.86, -0.72), Vector3(0.0, tall - 1.0, -0.98), Vector3(r * 0.66, tall - 0.86, -0.72), Vector3(r + 0.08, tall - 0.5, -0.24), Vector3(r + 0.09, tall - 0.3, 0.0)], [0.018, 0.018, 0.018, 0.018, 0.018, 0.018, 0.018], 8)
	root.add_child(node(wire.to_mesh(), iron))
	root.add_child(round_words("FLOUR", 0.3, r + 0.012, 0.72, NAVY, PaperSlip.serif(true), 1.22))
	# The scoop, stuck in at the back.
	var scoop: Node3D = flour_scoop()
	scoop.position = Vector3(-0.3, tall - 0.2, -0.3)
	scoop.rotation = Vector3(-0.5, 0.35, 0.5)
	root.add_child(scoop)
	marker(root, "Mouth", Vector3(0.12, tall, 0.12))
	return root


## A tin scoop with a turned handle, standing on its nose.
static func flour_scoop() -> Node3D:
	var root := Node3D.new()
	var out: ArrayMesh = kept("scoop", func() -> ArrayMesh:
		var made := MeshArrays.new()
		DecorationBuilder.add_surface(made, 12, 24, func(u: float, v: float) -> Vector3:
			var a: float = lerpf(-PI * 0.62, PI * 0.62, u) + PI * 0.5
			var nose: float = 0.34 * pow(absf(u - 0.5) * 2.0, 2.0) * (1.0 - v)
			return Vector3(cos(a) * 0.23, -0.4 + v * 0.62 + nose, -sin(a) * 0.2),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return made.to_mesh())
	var tin: StandardMaterial3D = kept("tinplate", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = BakeProps.steel().duplicate()
		material.albedo_color = Color(0.74, 0.74, 0.73)
		material.roughness = 0.42
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material)
	root.add_child(node(out, tin))
	root.add_child(node(Props._lathe([Vector2(0.0, 0.2), Vector2(0.2, 0.2), Vector2(0.22, 0.22), Vector2(0.2, 0.25), Vector2(0.07, 0.29), Vector2(0.05, 0.38), Vector2(0.0, 0.4)], 28), tin))
	root.add_child(node(kept("scoop_grip", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.34), Vector2(0.05, 0.34), Vector2(0.075, 0.42), Vector2(0.06, 0.55), Vector2(0.085, 0.74), Vector2(0.06, 0.84), Vector2(0.0, 0.86)], 24)), beech()))
	return root


## Thick old glass with a cork; the label is brown paper tied on with string.
static func sugar_jar(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var r: float = 0.5
	var tall: float = 1.2
	var clear: ShaderMaterial = KitchenProps.glass()
	root.add_child(node(kept("jar", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(r * 0.88, 0.0), Vector2(r * 0.98, 0.04), Vector2(r, 0.14), Vector2(r, tall * 0.5), Vector2(r * 0.99, tall - 0.24), Vector2(r * 0.9, tall - 0.1), Vector2(r * 0.76, tall), Vector2(r * 0.74, tall + 0.06), Vector2(r * 0.79, tall + 0.1), Vector2(r * 0.8, tall + 0.15), Vector2(r * 0.74, tall + 0.17)], 64)), clear))
	var edge: StandardMaterial3D = Props.glaze(Color(0.8, 0.88, 0.86), 0.08)
	var rim: ArrayMesh = kept("jar_rim", func() -> ArrayMesh:
		var out := MeshArrays.new()
		add_ring(out, r * 0.765, tall + 0.14, 0.024)
		add_ring(out, r * 0.9, 0.02, 0.026)
		return out.to_mesh())
	var hoops := node(rim, edge)
	hoops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hoops)
	# The sugar lies the way it settled last time, clinging to one side.
	var grains: StandardMaterial3D = kept("grains:" + ingredient.color.to_html(), func() -> StandardMaterial3D:
		var material: StandardMaterial3D = Materials.standard(ingredient.color, 0.6).duplicate()
		material.metallic_specular = 0.7
		return material)
	root.add_child(node(kept("jar_in", func() -> ArrayMesh:
		return thrown([Vector2(0.0, 0.05), Vector2(r * 0.86, 0.05), Vector2(r * 0.93, 0.14), Vector2(r * 0.94, tall * 0.4), Vector2(r * 0.94, tall * 0.64), Vector2(r * 0.86, tall * 0.7), Vector2(r * 0.4, tall * 0.73), Vector2(0.0, tall * 0.74)], 9, func(p: Vector3) -> Vector3:
			return p + Vector3(0.0, (p.x * 0.16 + 0.03 * sin(p.z * 9.0)) * smoothstep(0.5, 0.8, p.y), 0.0), Callable(), 56)), grains))
	var stopper := Node3D.new()
	stopper.name = "Stopper"
	stopper.position.y = tall + 0.08
	stopper.rotation.z = 0.05
	stopper.add_child(node(kept("cork", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.33, 0.0), Vector2(0.345, 0.03), Vector2(0.385, 0.24), Vector2(0.37, 0.28), Vector2(0.0, 0.285)], 40)), cork()))
	root.add_child(stopper)
	# Kraft paper round the front, and twine round the neck.
	var label: ArrayMesh = kept("jar_label", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 4, 24, func(u: float, v: float) -> Vector3:
			var a: float = PI * 0.5 - (u - 0.5) * 1.5
			var lift: float = r + 0.008 + 0.022 * pow(absf(u - 0.5) * 2.0, 8.0)
			return Vector3(cos(a) * lift, 0.36 + v * 0.44 + 0.012 * sin(u * 19.0) * (v - 0.5), sin(a) * lift),
			func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), true)
		return out.to_mesh())
	root.add_child(node(label, Materials.standard(KRAFT, 0.95)))
	root.add_child(round_words(ingredient.display_name, 0.24, r + 0.022, 0.58, PENCIL, PaperSlip.hand(), 1.0))
	var twine := MeshArrays.new()
	for k in range(3):
		add_ring(twine, r * 0.765, tall + 0.0 + 0.022 * float(k), 0.014, func(p: Vector3) -> Vector3: return p + Vector3(0.0, 0.008 * sin(p.x * 9.0 + float(k)), 0.0))
	add_curve(twine, [Vector3(0.05, tall + 0.01, r * 0.77), Vector3(0.16, tall - 0.05, r * 0.95), Vector3(0.22, tall - 0.2, r * 1.03), Vector3(0.19, tall - 0.33, r * 1.04)], [0.013, 0.012, 0.012, 0.01], 6)
	add_curve(twine, [Vector3(0.03, tall + 0.01, r * 0.77), Vector3(-0.05, tall - 0.06, r * 0.96), Vector3(-0.03, tall - 0.24, r * 1.03)], [0.013, 0.012, 0.01], 6)
	root.add_child(node(twine.to_mesh(), string_material()))
	marker(root, "Mouth", Vector3(r * 0.74, tall + 0.16, 0.0))
	return root


## A pint bottle with a thick lip, rings under the neck and faded print.
static func milk_bottle(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var clear: ShaderMaterial = KitchenProps.glass()
	root.add_child(node(kept("milk", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.33, 0.0), Vector2(0.385, 0.04), Vector2(0.4, 0.16), Vector2(0.4, 0.8), Vector2(0.395, 0.95), Vector2(0.33, 1.16), Vector2(0.225, 1.38), Vector2(0.2, 1.52), Vector2(0.2, 1.64), Vector2(0.235, 1.68), Vector2(0.24, 1.76), Vector2(0.2, 1.79)], 64)), clear))
	root.add_child(node(kept("milk_in", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.06), Vector2(0.31, 0.06), Vector2(0.36, 0.12), Vector2(0.368, 0.3), Vector2(0.368, 0.8), Vector2(0.362, 0.94), Vector2(0.3, 1.14), Vector2(0.21, 1.33), Vector2(0.196, 1.4), Vector2(0.0, 1.4)], 48)), Materials.standard(ingredient.color, 0.32)))
	var edge: StandardMaterial3D = Props.glaze(Color(0.8, 0.88, 0.86), 0.08)
	var rings: ArrayMesh = kept("milk_rim", func() -> ArrayMesh:
		var out := MeshArrays.new()
		add_ring(out, 0.215, 1.76, 0.03)
		add_ring(out, 0.202, 1.5, 0.014)
		add_ring(out, 0.35, 0.022, 0.024)
		return out.to_mesh())
	var hoops := node(rings, edge)
	hoops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hoops)
	var faded := Color(0.34, 0.45, 0.55)
	root.add_child(round_words("MILK", 0.24, 0.412, 0.62, faded, PaperSlip.serif(true), 1.12))
	root.add_child(round_words("one pint", 0.105, 0.412, 0.42, faded, PaperSlip.serif(false), 1.05))
	# A pressed paper cap.
	var stopper := Node3D.new()
	stopper.name = "Stopper"
	stopper.position.y = 1.78
	stopper.add_child(node(kept("milk_cap", func() -> ArrayMesh:
		return thrown([Vector2(0.27, -0.13), Vector2(0.262, -0.06), Vector2(0.25, 0.01), Vector2(0.2, 0.035), Vector2(0.15, 0.02), Vector2(0.0, 0.02)], 9, func(p: Vector3) -> Vector3:
			var pleat: float = 0.012 * sin(atan2(p.z, p.x) * 22.0) * smoothstep(0.0, -0.1, p.y)
			return p + Vector3(p.x, 0.0, p.z).normalized() * pleat, Callable(), 132)), Materials.standard(Color(0.88, 0.84, 0.75), 0.8)))
	root.add_child(stopper)
	marker(root, "Mouth", Vector3(0.21, 1.79, 0.0))
	return root


## A pressed tin with a slip lid, its paint gone at the corners.
static func cocoa_tin(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var black: bool = ingredient.vessel == "black_cocoa_tin"
	var key: String = "black_" if black else ""
	var paint: ShaderMaterial = homeware(key + "cocoa", {"paint": Color(0.17, 0.17, 0.19) if black else Color(0.4, 0.2, 0.14), "trim": Color(0.8, 0.62, 0.34), "inner": Color(0.6, 0.58, 0.55), "under": Color(0.62, 0.6, 0.57), "wear": 1.0, "metal_under": 1.0, "rough": 0.38, "glazed": 0.15, "mottle": 0.09, "bands": PackedVector2Array([Vector2(-0.39, 0.012), Vector2(0.37, 0.012), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})
	root.add_child(node(kept("cocoa", func() -> ArrayMesh: return worn_box(Vector3(0.78, 0.94, 0.52), 0.05)), paint, Vector3(0.0, 0.47, 0.0)))
	var stopper := Node3D.new()
	stopper.name = "Stopper"
	stopper.position.y = 0.94
	stopper.rotation.y = 0.03
	stopper.add_child(node(kept("cocoa_lid", func() -> ArrayMesh: return worn_box(Vector3(0.82, 0.2, 0.56), 0.05)), homeware(key + "cocoa_lid", {"paint": Color(0.14, 0.14, 0.16) if black else Color(0.36, 0.18, 0.13), "inner": Color(0.6, 0.58, 0.55), "under": Color(0.62, 0.6, 0.57), "wear": 1.0, "metal_under": 1.0, "rough": 0.38, "glazed": 0.15, "mottle": 0.09})))
	root.add_child(stopper)
	var panel := node(kept("cocoa_panel", func() -> ArrayMesh: return worn_box(Vector3(0.6, 0.44, 0.02), 0.009)), homeware("cocoa_panel", {"paint": Color(0.86, 0.76, 0.56), "wear": 0.6, "under": Color(0.45, 0.25, 0.18), "rough": 0.5, "glazed": 0.0, "mottle": 0.1}), Vector3(0.0, 0.48, 0.262))
	root.add_child(panel)
	var words: Label3D = flat_words("COCOA", 0.155, Color(0.35, 0.18, 0.13), PaperSlip.serif(true))
	if black:
		words.text = "BLACK"
	words.position = Vector3(0.0, 0.52, 0.276)
	root.add_child(words)
	var small: Label3D = flat_words("cocoa" if black else "finest dark", 0.1 if black else 0.075, Color(0.35, 0.18, 0.13), PaperSlip.serif(false))
	small.position = Vector3(0.0, 0.37, 0.276)
	root.add_child(small)
	root.set_meta("color", ingredient.color)
	marker(root, "Mouth", Vector3(0.0, 0.94, 0.0))
	return root


## A tiny brown bottle with a tag in somebody's handwriting.
static func vanilla_bottle(ingredient: IngredientDefinition) -> Node3D:
	var root := Node3D.new()
	var red: bool = ingredient.vessel == "colour_bottle"
	var brown: StandardMaterial3D = kept("redglass" if red else "brownglass", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = Props.glaze(Color(0.55, 0.03, 0.06) if red else Color(0.27, 0.13, 0.06), 0.08).duplicate()
		material.rim_enabled = true
		material.rim = 0.5
		material.rim_tint = 0.8
		return material)
	root.add_child(node(kept("vanilla", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.2, 0.025), Vector2(0.205, 0.08), Vector2(0.205, 0.36), Vector2(0.18, 0.44), Vector2(0.09, 0.51), Vector2(0.075, 0.56), Vector2(0.075, 0.62), Vector2(0.1, 0.635), Vector2(0.1, 0.67), Vector2(0.07, 0.68), Vector2(0.0, 0.68)], 40)), brown))
	var stopper := Node3D.new()
	stopper.name = "Stopper"
	stopper.position.y = 0.66
	stopper.add_child(node(kept("vanilla_cork", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, 0.0), Vector2(0.062, 0.0), Vector2(0.075, 0.11), Vector2(0.068, 0.13), Vector2(0.0, 0.132)], 20)), cork()))
	root.add_child(stopper)
	var twine := MeshArrays.new()
	for k in range(2):
		add_ring(twine, 0.083, 0.565 + 0.02 * float(k), 0.01, Callable(), 24, 6)
	add_curve(twine, [Vector3(0.03, 0.57, 0.085), Vector3(0.07, 0.5, 0.17), Vector3(0.06, 0.41, 0.235)], [0.008, 0.008, 0.008], 6)
	root.add_child(node(twine.to_mesh(), string_material()))
	var card: Node3D = tag("red" if red else ingredient.display_name.to_lower(), Vector2(0.46, 0.21), 0.125, -0.14)
	card.position = Vector3(0.05, 0.29, 0.245)
	root.add_child(card)
	marker(root, "Mouth", Vector3(0.09, 0.68, 0.0))
	return root


const EGG_BOWL: float = 0.86

## A hand-thrown bowl with a chip out of its rim, full of eggs. The eggs are
## children named "Egg0", "Egg1"…, the first ones the easiest to reach.
static func egg_bowl() -> Node3D:
	var root := Node3D.new()
	var chip: float = 1.12
	var bend := func(p: Vector3) -> Vector3:
		var a: float = wrapf(atan2(p.z, p.x) - chip, -PI, PI)
		var bite: float = exp(-pow(a / 0.085, 4.0)) * smoothstep(0.4, 0.5, p.y)
		p.y -= 0.075 * bite
		return p + Vector3(p.x, 0.0, p.z) * 0.012 * sin(atan2(p.z, p.x) * 3.0)
	var worn := func(a: float, f: float) -> float:
		return 1.4 * exp(-pow(wrapf(a - chip, -PI, PI) / 0.1, 4.0)) * exp(-pow((f - 6.6) / 1.3, 4.0))
	var r: float = EGG_BOWL
	root.add_child(node(kept("eggbowl", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.03), Vector2(0.36, 0.03), Vector2(0.4, 0.0), Vector2(0.46, 0.0), Vector2(0.49, 0.06), Vector2(r * 0.86, 0.26), Vector2(r * 0.99, 0.47), Vector2(r, 0.52), Vector2(r * 0.96, 0.525), Vector2(r * 0.9, 0.44), Vector2(r * 0.72, 0.22), Vector2(0.36, 0.1), Vector2(0.0, 0.08)], 8, bend, worn, 120)),
		homeware("eggbowl", {"paint": Color(0.52, 0.62, 0.65), "trim": Color(0.35, 0.44, 0.48), "inner": Color(0.8, 0.8, 0.74), "under": Color(0.78, 0.62, 0.48), "speckle": 0.6, "bare_below": 0.12, "wear": 1.0, "mottle": 0.1, "rough": 0.26, "bands": PackedVector2Array([Vector2(0.5, 0.03), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	var places: Array = [[Vector3(0.02, 0.52, 0.36), Vector3(0.3, 0.2, 1.35)], [Vector3(-0.4, 0.5, 0.05), Vector3(-0.2, 0.7, 1.2)], [Vector3(0.44, 0.5, 0.06), Vector3(0.3, -0.5, 1.7)], [Vector3(0.03, 0.55, -0.18), Vector3(0.1, 0.2, 0.7)], [Vector3(-0.3, 0.47, -0.42), Vector3(0.1, 1.4, 1.3)], [Vector3(0.36, 0.46, -0.43), Vector3(0.2, -1.2, 1.4)]]
	for i in range(places.size()):
		var each: MeshInstance3D = egg(i)
		each.name = "Egg%d" % i
		each.position = places[i][0]
		each.rotation = places[i][1]
		root.add_child(each)
	marker(root, "Mouth", Vector3(0.0, 0.6, 0.0))
	return root


static func egg(index: int) -> MeshInstance3D:
	return node(kept("egg", KitchenProps.egg_mesh), eggshell(index))


static func eggshell(index: int) -> ShaderMaterial:
	var color: Color = EGGS[index % EGGS.size()]
	return homeware("egg%d" % (index % EGGS.size()), {"paint": color, "speck": color.darkened(0.45), "speckle": [0.55, 0.0, 0.25, 0.4, 0.0, 0.7][index % 6], "speck_size": 44.0, "rough": 0.5, "glazed": 0.0, "mottle": 0.06})


const BUTTER_AT := Vector3(-0.08, 0.13, 0.0)

## A footed dish; the lid leans behind it and somebody has had a slice already.
## The step puts its own butter on (see ButterStation), `whole` this one.
static func butter_dish(whole: bool = true) -> Node3D:
	var root := Node3D.new()
	var glaze: ShaderMaterial = homeware("butterdish", {"paint": Color(0.93, 0.9, 0.83), "trim": Color(0.36, 0.47, 0.42), "inner": Color(0.93, 0.9, 0.83), "speckle": 0.25, "rough": 0.2, "wear": 0.5, "under": Color(0.72, 0.58, 0.45), "bands": PackedVector2Array([Vector2(0.115, 0.018), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})
	root.add_child(node(kept("butterdish", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 30, 96, func(u: float, v: float) -> Vector3:
			var line: Array = [Vector2(0.0, 0.02), Vector2(0.8, 0.02), Vector2(0.82, 0.0), Vector2(0.86, 0.0), Vector2(0.89, 0.04), Vector2(0.98, 0.09), Vector2(1.02, 0.12), Vector2(1.0, 0.145), Vector2(0.95, 0.13), Vector2(0.88, 0.1), Vector2(0.0, 0.1)]
			var f: float = v * 10.0
			var i: int = mini(int(f), 9)
			var p: Vector2 = (line[i] as Vector2).lerp(line[i + 1], smoothstep(0.0, 1.0, f - float(i)))
			var c: float = cos(u * TAU)
			var s: float = sin(u * TAU)
			return Vector3(signf(c) * pow(absf(c), 0.55) * p.x * 1.12, p.y, signf(s) * pow(absf(s), 0.55) * p.x * 0.6),
			func(_u: float, v: float) -> Color: return Color(1.0 if v < 0.75 else 0.0, 0.7 * exp(-pow((v - 0.7) / 0.07, 2.0)), 0.0))
		return out.to_mesh()), glaze))
	# The paper it came in, folded open under it.
	var paper: ArrayMesh = kept("butterpaper", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 20, 44, func(u: float, v: float) -> Vector3:
			var x: float = (u - 0.5) * 1.86
			var z: float = (v - 0.5) * 0.94
			var fold: float = smoothstep(0.31, 0.47, absf(z)) + 0.8 * smoothstep(0.8, 0.93, absf(x))
			return Vector3(x, 0.112 + fold * (0.055 + 0.022 * sin(x * 17.0 + z * 9.0) + 0.014 * sin(x * 31.0)), z),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh())
	var wax: StandardMaterial3D = kept("wax", func() -> StandardMaterial3D:
		var material: StandardMaterial3D = Materials.standard(Color(0.93, 0.89, 0.8), 0.5).duplicate()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material)
	root.add_child(node(paper, wax))
	if whole:
		var block := node(KitchenProps.butter_piece(1.0), KitchenProps.butter_material(), BUTTER_AT + Vector3(0.0, KitchenProps.BLOCK.y * 0.5, 0.0))
		block.name = "Butter"
		root.add_child(block)
	# A smear where the missing slice was.
	var smear := MeshArrays.new()
	DecorationBuilder.add_blob(smear, Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.79, 0.125, 0.05)), 0.09, Color.WHITE, Vector3(1.0, 0.2, 2.0), 8, 14)
	root.add_child(node(smear.to_mesh(), KitchenProps.butter_material()))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.12, 0.52, -0.78)
	lid.rotation = Vector3(1.22, 0.0, 0.05)
	root.add_child(lid)
	lid.add_child(node(kept("butterlid", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 30, 80, func(u: float, v: float) -> Vector3:
			var line: Array = [Vector2(0.78, -0.3), Vector2(0.84, -0.32), Vector2(0.88, -0.29), Vector2(0.86, -0.2), Vector2(0.84, 0.1), Vector2(0.78, 0.24), Vector2(0.6, 0.3), Vector2(0.0, 0.31)]
			var f: float = v * 7.0
			var i: int = mini(int(f), 6)
			var p: Vector2 = (line[i] as Vector2).cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, 7)], f - float(i))
			var c: float = cos(u * TAU)
			var s: float = sin(u * TAU)
			return Vector3(signf(c) * pow(absf(c), 0.55) * p.x * 1.08, p.y, signf(s) * pow(absf(s), 0.55) * p.x * 0.52),
			func(_u: float, _v: float) -> Color: return Color(1.0, 0.0, 0.0))
		return out.to_mesh()), homeware("butterlid", {"paint": Color(0.93, 0.9, 0.83), "trim": Color(0.36, 0.47, 0.42), "speckle": 0.25, "rough": 0.2, "bands": PackedVector2Array([Vector2(-0.27, 0.022), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	lid.add_child(node(kept("butterknob", func() -> ArrayMesh: return Props._thrown([Vector2(0.1, 0.28), Vector2(0.055, 0.33), Vector2(0.05, 0.37), Vector2(0.1, 0.42), Vector2(0.09, 0.48), Vector2(0.0, 0.5)], 28)), Props.glaze(Color(0.36, 0.47, 0.42), 0.2)))
	marker(root, "Mouth", Vector3(0.0, 0.6, 0.0))
	return root


# --- What else is lying about -------------------------------------------------------------

## The mixing bowl every kitchen has: buff stoneware, cream lines, thick rim.
static func mixing_bowl(blue: bool = false) -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("mixingbowl", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.03), Vector2(0.46, 0.03), Vector2(0.5, 0.0), Vector2(0.6, 0.0), Vector2(0.64, 0.06), Vector2(0.86, 0.22), Vector2(1.1, 0.5),
		Vector2(1.21, 0.8), Vector2(1.25, 0.86), Vector2(1.31, 0.9), Vector2(1.3, 0.975), Vector2(1.22, 0.985), Vector2(1.155, 0.9), Vector2(1.06, 0.6), Vector2(0.8, 0.3), Vector2(0.45, 0.17), Vector2(0.0, 0.14)], 11, Callable(),
		func(a: float, f: float) -> float: return 0.72 * exp(-pow((f - 9.6) / 0.8, 2.0)) * (0.6 + 0.4 * sin(a * 3.0)), 112)),
		homeware("mixingbowl_blue" if blue else "mixingbowl", {"paint": Color(0.48, 0.6, 0.68) if blue else Color(0.79, 0.62, 0.42), "trim": Color(0.93, 0.89, 0.8), "inner": Color(0.92, 0.88, 0.79), "under": Color(0.72, 0.55, 0.4), "speck": Color(0.42, 0.28, 0.18), "speckle": 0.45, "bare_below": 0.05, "wear": 1.0, "mottle": 0.06, "rough": 0.22, "bands": PackedVector2Array([Vector2(0.72, 0.022), Vector2(0.64, 0.022), Vector2(0.54, 0.05), Vector2(0.44, 0.022)])})))
	return root


## A tall crock with the spoons and the whisk.
static func tool_crock() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("crock", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(0.44, 0.0), Vector2(0.49, 0.04), Vector2(0.53, 0.3), Vector2(0.54, 0.75), Vector2(0.5, 1.0), Vector2(0.5, 1.05), Vector2(0.55, 1.12), Vector2(0.53, 1.18), Vector2(0.48, 1.16), Vector2(0.45, 1.0), Vector2(0.46, 0.5), Vector2(0.0, 0.45)], 9)),
		homeware("crock", {"paint": Color(0.86, 0.8, 0.68), "trim": Color(0.35, 0.22, 0.15), "inner": Color(0.36, 0.23, 0.16), "under": Color(0.74, 0.57, 0.42), "speckle": 0.7, "bare_below": 0.16, "mottle": 0.08, "rough": 0.28, "bands": PackedVector2Array([Vector2(1.14, 0.09), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	for each: Array in [[BakeProps.spoon(), Vector3(-0.2, 0.5, 0.05), Vector3(-0.05, 0.3, 0.2)], [spatula(), Vector3(0.18, 0.5, -0.05), Vector3(0.05, -0.3, -0.24)], [whisk(), Vector3(0.0, 0.45, -0.18), Vector3(-0.16, 0.0, 0.03)]]:
		var tool: Node3D = each[0]
		var lean := Node3D.new()
		lean.position = each[1]
		lean.rotation = each[2]
		# (They stand on their handles.)
		tool.rotation.x = PI
		tool.position.y = 1.85
		lean.add_child(tool)
		root.add_child(lean)
	return root


static func spatula() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("spatula", func() -> ArrayMesh: return BakeProps.rounded_box(Vector3(0.36, 0.52, 0.07), 0.034)), Materials.standard(Color(0.66, 0.36, 0.28), 0.5), Vector3(0.0, 0.26, 0.0)))
	root.add_child(node(kept("spatula_grip", func() -> ArrayMesh: return _tube([Vector3(0.0, 0.46, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.8, 0.0), Vector3(0.0, 1.9, 0.0)], [0.055, 0.05, 0.07, 0.04])), beech()))
	return root


## A balloon whisk standing on its loops, wire wound round the handle's end.
static func whisk() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("whisk", func() -> ArrayMesh: return KitchenProps.whisk(0.95, 0.27, 5, 0.013)), BakeProps.steel(), Vector3(0.0, 0.98, 0.0)))
	root.add_child(node(kept("whisk_grip", func() -> ArrayMesh:
		var out := MeshArrays.new()
		add_curve(out, [Vector3(0.0, 0.9, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.85, 0.0), Vector3(0.0, 1.9, 0.0)], [0.06, 0.068, 0.06, 0.07, 0.04])
		for k in range(5):
			add_ring(out, 0.066, 0.93 + 0.03 * float(k), 0.014, Callable(), 20, 6)
		return out.to_mesh()), BakeProps.steel()))
	return root


## Two more bowls, one in the other.
static func bowl_stack() -> Node3D:
	var root := Node3D.new()
	var y: float = 0.0
	for each: Array in [["stack1", 1.02, Color(0.55, 0.62, 0.5), 0.5], ["stack2", 0.84, Color(0.92, 0.88, 0.79), 0.3], ["stack3", 0.66, Color(0.72, 0.5, 0.42), 0.4]]:
		var r: float = each[1]
		root.add_child(node(kept(each[0], func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(r * 0.42, 0.0), Vector2(r * 0.46, 0.04), Vector2(r * 0.8, 0.26), Vector2(r * 0.98, 0.56), Vector2(r * 1.02, 0.62), Vector2(r * 0.98, 0.64), Vector2(r * 0.93, 0.56), Vector2(r * 0.74, 0.28), Vector2(r * 0.4, 0.08), Vector2(0.0, 0.07)], 7)),
			homeware(each[0], {"paint": each[2], "inner": Color(0.9, 0.87, 0.79), "trim": (each[2] as Color).darkened(0.35), "under": CLAY, "speckle": each[3], "bare_below": 0.05, "mottle": 0.09, "bands": PackedVector2Array([Vector2(0.62, 0.025), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])}), Vector3(0.02 * r, y, 0.0)))
		y += 0.22
	return root


## A tray with a low rim for the small things.
static func tray(size: Vector2) -> Node3D:
	var root := Node3D.new()
	var brown: ShaderMaterial = walnut(0)
	root.add_child(node(BakeProps.rounded_box(Vector3(size.x, 0.07, size.y), 0.03), brown, Vector3(0.0, 0.055, 0.0)))
	root.add_child(node(KitchenProps.laid_frame(size + Vector2(0.06, 0.06), size - Vector2(0.08, 0.08), 0.14, 0.09, 0.17), brown, Vector3(0.0, 0.1, 0.0)))
	return root


## Copper measuring spoons on a ring.
static func spoons() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("spoons", func() -> ArrayMesh:
		var out := MeshArrays.new()
		for k in range(4):
			var turn := Basis(Vector3.UP, -0.55 + 0.36 * float(k))
			var r: float = 0.15 - 0.024 * float(k)
			var long: float = 0.74 - 0.05 * float(k)
			var piece := MeshArrays.new()
			DecorationBuilder.add_surface(piece, 10, 24, func(u: float, v: float) -> Vector3:
				var a: float = u * TAU
				var s: float = v * 1.12
				var reach: float = r * (sin(minf(s, 1.0) * PI * 0.5) - 0.12 * maxf(s - 1.0, 0.0))
				return Vector3(cos(a) * reach, r * 0.62 * (1.0 - cos(minf(s, 1.0) * PI * 0.5)), sin(a) * reach + long),
				func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), false)
			DecorationBuilder.add_transformed(piece, BakeProps.flat_arrays(PackedVector2Array([Vector2(0.03, 0.0), Vector2(-0.03, 0.0), Vector2(-0.045, long - r), Vector2(0.045, long - r)]), 0.022), Transform3D(Basis.IDENTITY, Vector3(0.0, r * 0.6, 0.0)))
			DecorationBuilder.add_transformed(out, piece, Transform3D(turn, Vector3(0.0, 0.012 * float(k), 0.0)))
		add_ring(out, 0.07, 0.1, 0.012, Callable(), 24, 6)
		return out.to_mesh()), kept("copper2", func() -> StandardMaterial3D:
			var material: StandardMaterial3D = copper().duplicate()
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			return material)))
	return root


## A linen towel folded in four, not very neatly.
static func folded_towel(size: Vector2, stripe: Color) -> MeshInstance3D:
	var mesh: ArrayMesh = kept("towel%.1f%.1f" % [size.x, size.y], func() -> ArrayMesh:
		var out := MeshArrays.new()
		const LAYERS: int = 4
		const THICK: float = 0.055
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.5
		DecorationBuilder.add_surface(out, 100, 30, func(u: float, v: float) -> Vector3:
			var x: float = (u - 0.5) * size.x
			# One long sheet that goes to and fro, from the top layer down.
			var f: float = clampf(v, 0.0, 1.0) * float(LAYERS)
			var layer: int = mini(int(f), LAYERS - 1)
			var t: float = f - float(layer)
			var way: float = 1.0 if layer % 2 == 0 else -1.0
			var z: float = way * (t - 0.5) * size.y
			var y: float = (float(LAYERS - 1 - layer) + 0.5) * THICK
			var end: float = smoothstep(0.9, 1.0, t) if layer < LAYERS - 1 else 0.0
			var begin: float = smoothstep(0.1, 0.0, t) if layer > 0 else 0.0
			y -= THICK * 0.5 * end
			y += THICK * 0.5 * begin
			z -= way * 0.03 * (end * end - begin * begin) * -1.0
			var soft: float = noise.get_noise_2d(x * 1.5, z * 1.5) * 0.05 * float(LAYERS - layer) / float(LAYERS)
			var skew: float = 0.05 * float(layer) * (z / size.y)
			return Vector3(x + skew + 0.02 * float(layer % 2), y + maxf(soft, -0.02) + 0.02 * sin(x * 2.4 + 0.4), z),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh())
	return node(mesh, towel_material(stripe, Vector2(size.x, size.y * 4.0), 0.1))


static func towel_material(stripe: Color, size: Vector2, at: float) -> ShaderMaterial:
	return kept("t:%s%.1f%.1f" % [stripe.to_html(), size.x, size.y], func() -> ShaderMaterial:
		var material := ShaderMaterial.new()
		material.shader = TOWEL
		material.set_shader_parameter("stripe", stripe)
		material.set_shader_parameter("size", size)
		material.set_shader_parameter("stripes_at", at)
		return material)


## Striped linen for anything laid out in UV.
static func linen(size: Vector2, stripe: Color) -> ShaderMaterial:
	return towel_material(stripe, size, 0.14)


## A towel spread out under something, with soft folds.
static func spread_towel(size: Vector2, stripe: Color) -> MeshInstance3D:
	var mesh: ArrayMesh = kept("spread%.1f%.1f" % [size.x, size.y], func() -> ArrayMesh:
		var out := MeshArrays.new()
		var noise := FastNoiseLite.new()
		noise.frequency = 0.3
		noise.seed = 11
		DecorationBuilder.add_surface(out, 60, 60, func(u: float, v: float) -> Vector3:
			var x: float = (u - 0.5) * size.x
			var z: float = (v - 0.5) * size.y
			var rim: float = smoothstep(0.62, 1.0, maxf(absf(x) / size.x, absf(z) / size.y) * 2.0)
			var fold: float = pow(0.5 + 0.5 * sin(x * 2.3 + z * 1.2 + noise.get_noise_2d(x, z) * 5.0), 3.0)
			return Vector3(x + noise.get_noise_2d(z * 1.4, 3.0) * 0.14, 0.012 + rim * (0.09 * fold + 0.03 * absf(noise.get_noise_2d(x * 2.6, z * 2.6))), z + noise.get_noise_2d(x * 1.2, 40.0) * 0.14),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		return out.to_mesh())
	return node(mesh, towel_material(stripe, size, 0.12))


## A saucer with the honey dipper, and what dripped beside it.
static func honey_saucer() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("saucer", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.27, 0.03), Vector2(0.44, 0.07), Vector2(0.5, 0.11), Vector2(0.48, 0.125), Vector2(0.42, 0.095), Vector2(0.26, 0.055), Vector2(0.0, 0.05)], 5)),
		homeware("saucer", {"paint": Color(0.9, 0.86, 0.77), "trim": Color(0.45, 0.33, 0.24), "inner": Color(0.9, 0.86, 0.77), "speckle": 0.5, "bands": PackedVector2Array([Vector2(0.115, 0.012), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	var dipper := node(kept("dipper", func() -> ArrayMesh:
		var points: Array = [Vector2(0.0, 0.0), Vector2(0.09, 0.02)]
		for k in range(5):
			points.append(Vector2(0.135, 0.05 + 0.062 * float(k)))
			points.append(Vector2(0.075, 0.08 + 0.062 * float(k)))
		points.append_array([Vector2(0.035, 0.4), Vector2(0.032, 0.9), Vector2(0.045, 1.05), Vector2(0.0, 1.08)])
		return Props._lathe(points, 24)), beech(), Vector3(-0.12, 0.15, 0.05))
	dipper.rotation = Vector3(0.0, 0.5, -1.36)
	root.add_child(dipper)
	var honey := StandardMaterial3D.new()
	honey.albedo_color = Color(0.86, 0.5, 0.1, 0.9)
	honey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	honey.roughness = 0.06
	honey.metallic_specular = 0.7
	var drops: ArrayMesh = kept("honey", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_blob(out, Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.06, 0.05)), 0.2, Color.WHITE, Vector3(1.2, 0.16, 0.9), 8, 24)
		DecorationBuilder.add_blob(out, Transform3D(Basis.IDENTITY, Vector3(-0.44, 0.11, 0.27)), 0.055, Color.WHITE, Vector3(1.0, 0.7, 1.4), 8, 16)
		for each: Array in [[Vector3(-0.53, 0.0, 0.4), 0.085], [Vector3(-0.68, 0.0, 0.47), 0.04], [Vector3(-0.6, 0.0, 0.62), 0.055]]:
			DecorationBuilder.add_blob(out, Transform3D(Basis.IDENTITY, each[0]), each[1], Color.WHITE, Vector3(1.15, 0.3, 1.0), 8, 18)
		return out.to_mesh())
	root.add_child(node(drops, honey))
	return root


## A little enamel bowl for the shells.
static func scrap_bowl() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(kept("scraps", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.31, 0.03), Vector2(0.46, 0.2), Vector2(0.53, 0.33), Vector2(0.57, 0.35), Vector2(0.55, 0.37), Vector2(0.5, 0.34), Vector2(0.42, 0.18), Vector2(0.27, 0.05), Vector2(0.0, 0.04)], 6, Callable(), func(_a: float, f: float) -> float: return 0.95 * exp(-pow((f - 5.4) / 0.8, 2.0)))),
		homeware("scraps", {"paint": Color(0.9, 0.89, 0.84), "trim": Color(0.55, 0.24, 0.2), "inner": Color(0.93, 0.92, 0.88), "wear": 1.0, "metal_under": 1.0, "rough": 0.18, "mottle": 0.03, "bands": PackedVector2Array([Vector2(0.36, 0.025), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])})))
	return root


static func rolling_pin() -> Node3D:
	var root := Node3D.new()
	var pin := node(kept("pin", func() -> ArrayMesh: return Props._thrown([Vector2(0.0, -1.35), Vector2(0.07, -1.33), Vector2(0.1, -1.22), Vector2(0.075, -1.02), Vector2(0.06, -0.93), Vector2(0.2, -0.92), Vector2(0.225, -0.86), Vector2(0.23, 0.0), Vector2(0.225, 0.86), Vector2(0.2, 0.92), Vector2(0.06, 0.93), Vector2(0.075, 1.02), Vector2(0.1, 1.22), Vector2(0.07, 1.33), Vector2(0.0, 1.35)], 32)), beech(), Vector3(0.0, 0.23, 0.0))
	pin.rotation.z = PI * 0.5
	root.add_child(pin)
	return root


## Somebody's tea, going cold.
static func tea_mug() -> Node3D:
	var root := Node3D.new()
	var glaze: ShaderMaterial = homeware("mug", {"paint": Color(0.6, 0.42, 0.36), "inner": Color(0.88, 0.84, 0.75), "under": CLAY, "speckle": 0.7, "bare_below": 0.13, "mottle": 0.12, "rough": 0.3})
	root.add_child(node(kept("mug", func() -> ArrayMesh: return thrown([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.34, 0.04), Vector2(0.38, 0.25), Vector2(0.36, 0.55), Vector2(0.36, 0.68), Vector2(0.345, 0.7), Vector2(0.325, 0.67), Vector2(0.33, 0.4), Vector2(0.3, 0.2), Vector2(0.0, 0.18)], 6)), glaze))
	root.add_child(node(kept("mug_ear", func() -> ArrayMesh: return _tube([Vector3(0.33, 0.55, 0.0), Vector3(0.5, 0.58, 0.0), Vector3(0.6, 0.42, 0.0), Vector3(0.52, 0.24, 0.0), Vector3(0.35, 0.2, 0.0)], [0.055, 0.05, 0.045, 0.045, 0.055])), glaze))
	var tea := CylinderMesh.new()
	tea.top_radius = 0.33
	tea.bottom_radius = 0.33
	tea.height = 0.01
	root.add_child(node(tea, Props.glaze(Color(0.5, 0.29, 0.16), 0.1), Vector3(0.0, 0.56, 0.0)))
	return root


## A copper measuring cup, its handle towards the viewer's right. Its middle
## is at the origin, the rim at y = 0.
const CUP_R: float = 0.42
const CUP_DEEP: float = 0.46

static func measuring_cup() -> Node3D:
	var root := Node3D.new()
	var r: float = CUP_R
	root.add_child(node(kept("cup", func() -> ArrayMesh: return Props._lathe([Vector2(0.0, -CUP_DEEP), Vector2(r * 0.84, -CUP_DEEP), Vector2(r * 0.92, -CUP_DEEP + 0.03), Vector2(r * 0.97, -0.03), Vector2(r + 0.015, -0.015), Vector2(r + 0.015, 0.0), Vector2(r - 0.02, 0.002), Vector2(r * 0.93, -0.04), Vector2(r * 0.86, -CUP_DEEP + 0.05), Vector2(0.0, -CUP_DEEP + 0.03)], 48)), copper()))
	root.add_child(node(kept("cup_grip", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_transformed(out, BakeProps.flat_arrays(PackedVector2Array([Vector2(r - 0.02, -0.06), Vector2(r - 0.02, 0.06), Vector2(1.18, 0.075), Vector2(1.27, 0.05), Vector2(1.3, 0.0), Vector2(1.27, -0.05), Vector2(1.18, -0.075)]), 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.03, 0.0)))
		for x: float in [0.44, 0.54]:
			DecorationBuilder.add_blob(out, Transform3D(Basis.IDENTITY, Vector3(x, -0.012, 0.0)), 0.028, Color.WHITE, Vector3(1.0, 0.6, 1.0), 6, 12)
		return out.to_mesh()), copper()))
	return root


## The recipe, written out by hand and propped against a block of wood.
## "Line0", "Line1"… are the pencil lines that cross things off.
const CARD := Vector2(1.72, 2.02)

static func recipe_card(title: String, lines: PackedStringArray, foot: String) -> Node3D:
	var root := Node3D.new()
	root.add_child(node(BakeProps.rounded_box(Vector3(1.3, 0.2, 0.42), 0.04), walnut(0), Vector3(0.0, 0.1, 0.0)))
	var sheet := Node3D.new()
	sheet.name = "Sheet"
	sheet.position = Vector3(0.0, 0.16, 0.02)
	sheet.rotation.x = -0.24
	root.add_child(sheet)
	var paper: StandardMaterial3D = kept("cardpaper", func() -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.albedo_texture = PaperSlip.stained(172, 202)
		material.roughness = 0.95
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material)
	sheet.add_child(node(kept("card", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 14, 14, func(u: float, v: float) -> Vector3:
			var corner: float = smoothstep(0.7, 1.0, u) * smoothstep(0.75, 1.0, v)
			return Vector3((u - 0.5) * CARD.x, v * CARD.y, -0.02 + 0.04 * pow((u - 0.5) * 2.0, 2.0) + 0.1 * corner * corner),
			func(_u: float, _v: float) -> Color: return Color.WHITE, func(u: float, v: float) -> Vector2: return Vector2(u, 1.0 - v), true)
		return out.to_mesh()), paper))
	var top: Label3D = flat_words(title, 0.19 * minf(1.0, 12.5 / float(title.length())), PENCIL, PaperSlip.hand())
	top.position = Vector3(0.0, CARD.y - 0.2, 0.03)
	sheet.add_child(top)
	var rule := node(BakeProps.rounded_box(Vector3(1.4, 0.01, 0.004), 0.002), Materials.standard(Color(0.62, 0.36, 0.3), 0.9), Vector3(0.0, CARD.y - 0.37, 0.022))
	sheet.add_child(rule)
	var gap: float = minf(0.25, 1.3 / float(lines.size() + 1))
	for i in range(lines.size()):
		var y: float = CARD.y - 0.53 - gap * float(i)
		var each: Label3D = flat_words(lines[i], 0.2, PENCIL, PaperSlip.hand())
		each.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		each.position = Vector3(-0.66, y, 0.03)
		sheet.add_child(each)
		var wide: float = PaperSlip.hand().get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x / 72.0 * 0.2
		# (A long one is written smaller.)
		if wide > 1.42:
			each.pixel_size *= 1.42 / wide
			wide = 1.42
		var stroke := Node3D.new()
		stroke.name = "Line%d" % i
		stroke.position = Vector3(-0.7, y - 0.01, 0.045)
		stroke.add_child(node(_tube([Vector3(0.0, 0.0, 0.0), Vector3(wide * 0.3, 0.022, 0.0), Vector3(wide * 0.7, -0.01, 0.0), Vector3(wide + 0.1, 0.02, 0.0)], [0.008, 0.011, 0.01, 0.005], 6), Materials.standard(Color(0.5, 0.25, 0.2), 0.9)))
		stroke.visible = false
		sheet.add_child(stroke)
	var last: Label3D = flat_words(foot, 0.16, Color(0.5, 0.25, 0.2), PaperSlip.hand())
	last.position = Vector3(0.2, 0.17, 0.03)
	last.rotation.z = 0.05
	sheet.add_child(last)
	return root
