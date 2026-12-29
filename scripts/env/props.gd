class_name Props
extends RefCounted
## Simple bakery props built from code. They sit around the cake, mostly out
## of focus, so they only need nice silhouettes and materials.

static var _materials: Dictionary = {}

const SPRINKLES: Array[Color] = [Color(0.96, 0.55, 0.65), Color(0.55, 0.78, 0.95), Color(0.99, 0.84, 0.4),
	Color(0.6, 0.85, 0.65), Color(0.78, 0.66, 0.94), Color(1.0, 0.98, 0.94), Color(0.97, 0.68, 0.48)]


static func _mesh(mesh: Mesh, material: Material, position := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	return instance


static func _lathe(points: Array, segments: int = 48) -> ArrayMesh:
	var profile: Dictionary = LatheMesh.smooth_profile(PackedVector2Array(points))
	return LatheMesh.build(profile["points"], profile["normals"], segments)


## A thrown pot: a smooth curve through the given (radius, height) points.
static func _thrown(points: Array, segments: int = 72, color: Callable = Callable()) -> ArrayMesh:
	var curve := PackedVector2Array()
	for i in range(points.size() - 1):
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, points.size() - 1)]
		for k in range(6):
			var p: Vector2 = p1.cubic_interpolate(p2, p0, p3, float(k) / 6.0)
			curve.append(Vector2(maxf(p.x, 0.0), p.y))
	curve.append(points[points.size() - 1])
	var profile: Dictionary = LatheMesh.smooth_profile(curve)
	var out: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], segments)
	if color.is_valid():
		for i in range(out.verts.size()):
			out.colors[i] = color.call(out.verts[i])
	return out.to_mesh()


## Glazed ceramic whose glaze colour comes from the vertices (painted bands).
static func painted_glaze() -> StandardMaterial3D:
	if not _materials.has("painted"):
		var material: StandardMaterial3D = glaze(Color.WHITE, 0.2).duplicate()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		_materials["painted"] = material
	return _materials["painted"]


## Matte colours from the vertices (sprinkles, sugar flowers, batter).
static func painted_matte() -> StandardMaterial3D:
	if not _materials.has("matte"):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.WHITE
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.55
		_materials["matte"] = material
	return _materials["matte"]


## A jar's clear body with a rolled lip and rounded shoulders.
static func _jar_glass(r: float, tall: float, neck: float) -> ArrayMesh:
	return _lathe([Vector2(0.0, 0.0), Vector2(r * 0.86, 0.0), Vector2(r * 0.95, 0.015), Vector2(r, 0.07), Vector2(r, tall * 0.5), Vector2(r, tall - 0.16),
		Vector2(r * 0.985, tall - 0.09), Vector2(lerpf(neck, r, 0.6), tall - 0.03), Vector2(neck * 1.02, tall), Vector2(neck, tall + 0.03), Vector2(neck, tall + 0.09)], 64)


## A turned wooden stopper with a round knob, `r` wide, standing at `y`.
static func _stopper(r: float, y: float, knob: float) -> ArrayMesh:
	return _thrown([Vector2(0.0, y), Vector2(r * 0.96, y), Vector2(r, y + 0.02), Vector2(r * 1.02, y + 0.06), Vector2(r, y + 0.13), Vector2(r * 0.94, y + 0.165), Vector2(r * 0.7, y + 0.19),
		Vector2(knob * 0.55, y + 0.21), Vector2(knob * 0.5, y + 0.25), Vector2(knob * 0.85, y + 0.29), Vector2(knob, y + 0.36), Vector2(knob * 0.86, y + 0.43), Vector2(knob * 0.45, y + 0.475), Vector2(0.0, y + 0.485)], 48)


## Glazed ceramic. Materials are shared by colour, so identical props can be
## merged into one draw call (see StaticBatcher).
static func glaze(color: Color, roughness: float = 0.18) -> StandardMaterial3D:
	var key: String = "glaze:%s:%.2f" % [color.to_html(), roughness]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = 0.6
	material.clearcoat_enabled = true
	material.clearcoat = 0.5
	material.clearcoat_roughness = 0.1
	_materials[key] = material
	return material


static func glass() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.97, 0.97, 0.22)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.04
	material.metallic_specular = 0.9
	material.rim_enabled = true
	material.rim = 0.6
	material.cull_mode = BaseMaterial3D.CULL_BACK
	return material


static func wood(color: Color = Color(0.72, 0.53, 0.36)) -> StandardMaterial3D:
	var key: String = "wood:%s" % color.to_html()
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	_materials[key] = material
	return material


## A texture packed with tiny sprinkles in happy colours, each with a lit side
## and a shaded side, drawn at startup.
static func sprinkle_texture(seed_value: int = 3) -> ImageTexture:
	var size: int = 512
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.72, 0.6, 0.56))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(1500):
		var center := Vector2(rng.randf() * size, rng.randf() * size)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var side := Vector2(-dir.y, dir.x)
		if side.y > 0.0:
			side = -side
		var color: Color = SPRINKLES[rng.randi() % SPRINKLES.size()]
		for t in range(-13, 14):
			for w in range(-5, 6):
				var along: float = maxf(absf(float(t)) - 9.0, 0.0)
				var away: float = Vector2(along, float(w)).length()
				if away > 4.6:
					continue
				var p: Vector2 = center + dir * float(t) * 0.9 + side * float(w) * 0.9
				var light: float = float(w) / 5.0
				var c: Color = color.darkened(0.22 * maxf(-light, 0.0) + 0.16 * smoothstep(3.6, 4.6, away)).lightened(0.3 * maxf(light, 0.0))
				image.set_pixel(posmod(int(p.x), size), posmod(int(p.y), size), c)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## The most-seen prop: a glass jar of sprinkles, real ones heaped on top.
static func sprinkle_jar() -> Node3D:
	var root := Node3D.new()
	root.name = "SprinkleJar"
	var fill_material := StandardMaterial3D.new()
	fill_material.albedo_texture = sprinkle_texture()
	fill_material.uv1_scale = Vector3(3.0, 1.6, 1.0)
	fill_material.roughness = 0.45
	root.add_child(_mesh(_lathe([Vector2(0, 0.03), Vector2(0.52, 0.03), Vector2(0.565, 0.09), Vector2(0.575, 0.5), Vector2(0.575, 1.08), Vector2(0.5, 1.12), Vector2(0.0, 1.18)], 64), fill_material))
	# Loose ones on top, tumbled every way.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var heap := MeshArrays.new()
	for k in range(170):
		var d: float = sqrt((float(k) + 0.5) / 170.0) * 0.545
		var a: float = float(k) * 2.39996
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0.0))
		DecorationBuilder.add_blob(heap, Transform3D(turn, Vector3(cos(a) * d, 1.19 - 0.1 * d * d / 0.3 + rng.randf_range(-0.015, 0.03), sin(a) * d)), 1.0,
			SPRINKLES[rng.randi() % SPRINKLES.size()], Vector3(0.017, 0.017, 0.062), 5, 7)
	root.add_child(_mesh(heap.to_mesh(), painted_matte()))
	root.add_child(_mesh(_jar_glass(0.62, 1.58, 0.52), glass()))
	root.add_child(_mesh(_stopper(0.56, 1.64, 0.15), wood()))
	# A paper tag on a string, tied round the neck.
	var string := MeshArrays.new()
	var loop := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(33):
		var a: float = TAU * float(k) / 32.0
		loop.append(Vector3(cos(a) * 0.55, 1.6 + 0.012 * sin(a * 2.0), sin(a) * 0.55))
		radii.append(0.013)
	DecorationBuilder.add_tube(string, loop, radii, Color(0.86, 0.5, 0.52), 6)
	var heart := CutoutBuilder.new()
	heart.size = 0.17
	heart.thickness = 0.03
	DecorationBuilder.add_transformed(string, heart.build(), Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP).rotated(Vector3.UP, 0.75) * Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3(0.45, 1.36, 0.42) * Vector3(1.0, 1.0, 1.0)))
	for i in range(string.verts.size()):
		if string.colors[i].r > 0.95:
			string.colors[i] = Color(0.98, 0.92, 0.84)
	root.add_child(_mesh(string.to_mesh(), painted_matte()))
	return root


static func flower_jug() -> Node3D:
	var root := Node3D.new()
	root.name = "FlowerJug"
	var sage := Color(0.72, 0.82, 0.74)
	var cream := Color(0.97, 0.94, 0.88)
	var jug := _thrown([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.58, 0.05), Vector2(0.7, 0.32), Vector2(0.74, 0.62), Vector2(0.64, 1.02),
		Vector2(0.47, 1.36), Vector2(0.42, 1.6), Vector2(0.47, 1.8), Vector2(0.5, 1.86), Vector2(0.46, 1.87), Vector2(0.39, 1.6), Vector2(0.0, 1.4)], 72,
		func(v: Vector3) -> Color: return cream if v.y > 1.74 or (v.y > 1.02 and v.y < 1.1) else sage)
	root.add_child(_mesh(jug, painted_glaze()))
	# An ear-shaped handle.
	var handle := MeshArrays.new()
	var run := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(17):
		var t: float = float(k) / 16.0
		var a: float = lerpf(1.45, -1.35, t)
		run.append(Vector3(-0.47 - 0.45 * cos(a) - 0.12 * t, 1.18 + 0.42 * sin(a), 0.0))
		radii.append(0.062 + 0.03 * pow(absf(t * 2.0 - 1.0), 4.0))
	DecorationBuilder.add_tube(handle, run, radii, sage, 14)
	root.add_child(_mesh(handle.to_mesh(), painted_glaze()))
	# A loose bunch of tulips, each bending under its own weight.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var petals: Array[Color] = [Color(0.98, 0.72, 0.78), Color(1.0, 0.94, 0.88), Color(0.99, 0.8, 0.64), Color(0.93, 0.56, 0.68)]
	var bunch := MeshArrays.new()
	var heads: Array[MeshArrays] = []
	for k in range(2):
		var builder := RoseBuilder.new()
		builder.style = RoseBuilder.Style.TULIP
		builder.size = 0.31
		builder.shape_seed = k + 4
		heads.append(builder.build())
	for i in range(9):
		var a: float = TAU * float(i) / 9.0 + rng.randf_range(-0.25, 0.25)
		var out_way := Vector3(cos(a), 0.0, sin(a)) * (0.12 if i == 0 else rng.randf_range(0.35, 0.75))
		var tall: float = rng.randf_range(1.35, 2.05) if i > 0 else 2.2
		var stem := PackedVector3Array()
		var thick := PackedFloat32Array()
		for k in range(10):
			var t: float = float(k) / 9.0
			stem.append(Vector3(0.0, 1.3, 0.0) + out_way * (0.25 * t + 0.85 * t * t) + Vector3.UP * tall * (t - 0.12 * t * t * out_way.length()))
			thick.append(lerpf(0.036, 0.03, t))
		var green := Color(0.47, 0.63, 0.37).lerp(Color(0.56, 0.7, 0.42), rng.randf())
		DecorationBuilder.add_tube(bunch, stem, thick, green, 8)
		var up: Vector3 = (stem[9] - stem[7]).normalized()
		var seat := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
		bunch.append(DecorationBuilder.baked(heads[i % 2], Transform3D(seat.scaled(Vector3.ONE * rng.randf_range(0.9, 1.15)), stem[9] - up * 0.03), petals[i % petals.size()]))
		if i % 3 != 2:
			# A long, folded leaf that arches out and over.
			var b: float = a + rng.randf_range(0.3, 0.8)
			var way := Vector3(cos(b), 0.0, sin(b))
			var across := Vector3(-sin(b), 0.0, cos(b))
			var long: float = rng.randf_range(1.0, 1.5)
			var over: float = rng.randf_range(0.4, 0.8)
			DecorationBuilder.add_petal(bunch, 12, 4, func(u: float, v: float) -> Vector3:
				var s: float = u * 2.0 - 1.0
				var half: float = 0.13 * pow(maxf(sin(PI * clampf(pow(v, 0.8) * 0.94 + 0.05, 0.0, 1.0)), 0.0), 0.8)
				return Vector3(0.0, 1.3, 0.0) + way * (0.15 + over * v * v - absf(s) * half * -0.5) + Vector3.UP * long * (v - 0.3 * v * v * v * over) - across * s * half,
				func(u: float, _v: float) -> Color: return green.lightened(0.12 * (1.0 - absf(u * 2.0 - 1.0))),
				func(_u: float, _v: float) -> Color: return green.darkened(0.06), 0.012)
	root.add_child(_mesh(bunch.to_mesh(), painted_matte()))
	return root


## The blue bowl by itself: 1.29 wide at the rim (radius) and 0.98 tall.
static func bowl_mesh() -> ArrayMesh:
	var blue := Color(0.66, 0.78, 0.88)
	var cream := Color(0.97, 0.95, 0.9)
	return _thrown([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.56, 0.05), Vector2(0.84, 0.24), Vector2(1.12, 0.58),
		Vector2(1.24, 0.86), Vector2(1.29, 0.92), Vector2(1.27, 0.98), Vector2(1.2, 0.95), Vector2(1.08, 0.66), Vector2(0.75, 0.3), Vector2(0.0, 0.18)], 72,
		func(v: Vector3) -> Color:
			var inside: bool = Vector2(v.x, v.z).length() < 1.2 and v.y > 0.17 and Vector2(v.x, v.z).length() < 0.56 + v.y * 0.78 - 0.02
			return cream if inside or (v.y > 0.7 and v.y < 0.76) or (v.y > 0.6 and v.y < 0.64) else blue)


static func mixing_bowl() -> Node3D:
	var root := Node3D.new()
	root.name = "MixingBowl"
	root.add_child(_mesh(bowl_mesh(), painted_glaze()))
	# Batter, folded into a spiral, with a wooden spoon resting in it.
	var batter := MeshArrays.new()
	DecorationBuilder.add_surface(batter, 26, 72, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = 1.075 * (1.0 - v)
		var swirl: float = sin(a + r * 11.0)
		var y: float = 0.64 + 0.05 * swirl * smoothstep(0.0, 0.2, r) * smoothstep(1.07, 0.8, r) + 0.06 * exp(-r * r * 9.0) + 0.012 * sin(a * 3.0 + 1.0)
		return Vector3(cos(a) * r, y, sin(a) * r),
		func(u: float, v: float) -> Color: return Color(0.99, 0.91, 0.74).lerp(Color(1.0, 0.95, 0.84), 0.5 + 0.5 * sin(u * TAU + (1.0 - v) * 1.075 * 11.0)))
	root.add_child(_mesh(batter.to_mesh(), painted_matte()))
	var spoon := MeshArrays.new()
	DecorationBuilder.add_tube(spoon, PackedVector3Array([Vector3(0.25, 0.62, 0.1), Vector3(0.75, 0.9, -0.1), Vector3(1.25, 1.16, -0.3), Vector3(1.75, 1.42, -0.5), Vector3(2.0, 1.55, -0.6)]),
		PackedFloat32Array([0.075, 0.055, 0.052, 0.064, 0.05]), Color.WHITE, 12)
	root.add_child(_mesh(spoon.to_mesh(), wood(Color(0.78, 0.6, 0.42))))
	return root


static func plate_stack(count: int = 3) -> Node3D:
	var root := Node3D.new()
	root.name = "Plates"
	var cream := Color(0.98, 0.96, 0.93)
	var blush := Color(0.93, 0.7, 0.7)
	# A foot ring, a well, a broad raised rim and a painted line round it.
	var plate := _thrown([Vector2(0, 0.02), Vector2(0.58, 0.02), Vector2(0.6, 0.0), Vector2(0.66, 0.0), Vector2(0.7, 0.03), Vector2(0.86, 0.075), Vector2(1.14, 0.135),
		Vector2(1.18, 0.15), Vector2(1.17, 0.165), Vector2(1.12, 0.163), Vector2(0.86, 0.11), Vector2(0.76, 0.07), Vector2(0.68, 0.055), Vector2(0, 0.055)], 72,
		func(v: Vector3) -> Color:
			var r: float = Vector2(v.x, v.z).length()
			return blush if r > 1.125 or (r > 0.955 and r < 0.985 and v.y > 0.1) else cream)
	for i in range(count):
		var node := _mesh(plate, painted_glaze(), Vector3(0.015 * sin(float(i) * 2.0), float(i) * 0.075, 0.015 * cos(float(i) * 3.0)))
		node.rotation.y = float(i) * 0.7
		root.add_child(node)
	return root


static func storage_jar(contents: Color, height: float = 1.2) -> Node3D:
	var root := Node3D.new()
	root.name = "Jar"
	# Flour, sugar or cocoa, settled unevenly, with a scooped hollow on top.
	var fill := MeshArrays.new()
	var level: float = height * 0.66
	DecorationBuilder.add_surface(fill, 14, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var wave: float = 0.03 * sin(a + 0.8) + 0.018 * sin(a * 3.0)
		if v < 0.5:
			var t: float = v / 0.5
			return Vector3(cos(a) * 0.405, lerpf(0.03, level + wave, t), sin(a) * 0.405)
		var r: float = 0.405 * (1.0 - (v - 0.5) / 0.5)
		return Vector3(cos(a) * r, level + wave * r / 0.405 - 0.07 * exp(-pow((r - 0.12) / 0.13, 2.0)), sin(a) * r),
		func(u: float, v: float) -> Color: return contents.darkened(0.03 + 0.04 * sin(v * 60.0 + sin(u * TAU * 2.0) * 2.0)))
	root.add_child(_mesh(fill.to_mesh(), painted_matte()))
	root.add_child(_mesh(_jar_glass(0.45, height, 0.38), glass()))
	root.add_child(_mesh(_stopper(0.41, height + 0.07, 0.11), wood(Color(0.62, 0.45, 0.3))))
	# A cream label with a painted edge, curved to the glass.
	var label := MeshArrays.new()
	DecorationBuilder.add_surface(label, 8, 14, func(u: float, v: float) -> Vector3:
		var a: float = PI * 0.5 + (0.5 - u) * 1.05
		return Vector3(cos(a) * 0.456, height * 0.22 + v * 0.34, sin(a) * 0.456),
		func(u: float, v: float) -> Color:
			var edge: float = minf(minf(u, 1.0 - u) * 1.3, minf(v, 1.0 - v))
			return Color(0.86, 0.6, 0.58) if edge < 0.09 else Color(0.99, 0.96, 0.89), Callable(), true)
	root.add_child(_mesh(label.to_mesh(), painted_matte()))
	return root


## A little pot of basil: a terracotta pot with dark soil and soft, cupped
## leaves in opposite pairs up each stem, each pair turned a quarter from the
## one below, like the real plant. Low-poly; it sits out of focus on the sill.
static func herb_pot() -> Node3D:
	var root := Node3D.new()
	root.name = "HerbPot"
	var terracotta := Materials.standard(Color(0.8, 0.5, 0.36), 0.85)
	root.add_child(_mesh(_lathe([Vector2(0, 0), Vector2(0.3, 0), Vector2(0.33, 0.04), Vector2(0.4, 0.5), Vector2(0.47, 0.52),
		Vector2(0.48, 0.66), Vector2(0.44, 0.67), Vector2(0.4, 0.6), Vector2(0.0, 0.58)], 28), terracotta))
	root.add_child(_mesh(_lathe([Vector2(0, 0.6), Vector2(0.4, 0.6), Vector2(0.0, 0.62)], 20), Materials.standard(Color(0.3, 0.22, 0.17), 0.95)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stem_material := Materials.standard(Color(0.42, 0.56, 0.3), 0.7)
	var leaf_mesh: ArrayMesh = _leaf_mesh()
	var greens: Array[StandardMaterial3D] = [_two_sided(Color(0.42, 0.64, 0.33), 0.55), _two_sided(Color(0.5, 0.7, 0.38), 0.55)]
	for i in range(8):
		var a: float = TAU * float(i) / 7.0 + rng.randf_range(-0.3, 0.3)
		var base := Vector3(cos(a) * 0.2, 0.6, sin(a) * 0.2) if i > 0 else Vector3(0.0, 0.6, 0.0)
		var lean := Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4).normalized() if i > 0 else Vector3.UP
		var height: float = rng.randf_range(0.5, 0.75) if i > 0 else 0.85
		var stem := CylinderMesh.new()
		stem.top_radius = 0.012
		stem.bottom_radius = 0.018
		stem.height = height
		stem.radial_segments = 5
		stem.rings = 1
		var stem_node := _mesh(stem, stem_material, base + lean * height * 0.5)
		stem_node.basis = Basis(Quaternion(Vector3.UP, lean))
		root.add_child(stem_node)
		var turn: float = rng.randf() * TAU
		var pairs: int = 4
		for k in range(pairs):
			var t: float = 0.35 + 0.65 * float(k) / float(pairs - 1)
			var size: float = lerpf(1.0, 0.5, float(k) / float(pairs - 1)) * rng.randf_range(0.85, 1.1)
			for side in [0.0, PI]:
				var yaw: float = turn + side + float(k) * PI * 0.5
				var leaf := _mesh(leaf_mesh, greens[(i + k) % 2], base + lean * height * t)
				# Leaves reach out and up a little, then droop at the tip (the mesh does that).
				leaf.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.35).scaled(Vector3.ONE * size)
				root.add_child(leaf)
		# A small cluster of young leaves at the top.
		for side in [0.4, 2.5, 4.6]:
			var tip := _mesh(leaf_mesh, greens[1], base + lean * height)
			tip.basis = Basis(Vector3.UP, turn + side) * Basis(Vector3.RIGHT, -0.9).scaled(Vector3.ONE * 0.4)
			root.add_child(tip)
	return root


## One basil leaf along +Z: an oval folded along its midrib, cupped, with the
## tip drooping. About 40 triangles.
static func _leaf_mesh() -> ArrayMesh:
	var out := MeshArrays.new()
	var length: float = 0.42
	var width: float = 0.24
	var steps: int = 6
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var w: float = sin(PI * pow(t, 0.75)) * width * 0.5
		for s in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var x: float = s * w
			var y: float = absf(s) * w * 0.45 - t * t * length * 0.35
			out.add_vertex(Vector3(x, y, t * length), Vector3.UP, Color.WHITE, Vector2((s + 1.0) * 0.5, t))
	for i in range(steps):
		for j in range(4):
			var a: int = i * 5 + j
			var b: int = a + 1
			var c: int = a + 5
			var d: int = c + 1
			out.add_triangle(a, c, b)
			out.add_triangle(b, c, d)
	# Smooth normals from the faces.
	var sums := PackedVector3Array()
	sums.resize(out.verts.size())
	for i in range(0, out.indices.size(), 3):
		var ia: int = out.indices[i]
		var ib: int = out.indices[i + 1]
		var ic: int = out.indices[i + 2]
		var face: Vector3 = (out.verts[ic] - out.verts[ia]).cross(out.verts[ib] - out.verts[ia])
		sums[ia] += face
		sums[ib] += face
		sums[ic] += face
	for i in range(sums.size()):
		out.normals[i] = sums[i].normalized() if sums[i].length_squared() > 0.0 else Vector3.UP
	return out.to_mesh()


static func _two_sided(color: Color, roughness: float) -> StandardMaterial3D:
	var key: String = "two_sided:%s:%.2f" % [color.to_html(), roughness]
	if not _materials.has(key):
		var material: StandardMaterial3D = Materials.standard(color, roughness).duplicate()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = material
	return _materials[key]
