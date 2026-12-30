class_name BakeProps
extends RefCounted
## What the baking is done with: the tin, the board, the knives, the spoon and
## the sponge itself. All built in code. (More in kitchen_props.gd.)
##
## Scale: 1 unit = 10 cm.

const SPONGE: Shader = preload("res://art/shaders/sponge.gdshader")
const BATTER: Shader = preload("res://art/shaders/batter.gdshader")

const TIN := Color(0.8, 0.81, 0.84)

static var _steel: StandardMaterial3D


static func node(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	return Props._mesh(mesh, material, at)


static func steel() -> StandardMaterial3D:
	if _steel == null:
		_steel = StandardMaterial3D.new()
		_steel.albedo_color = Color(0.9, 0.9, 0.92)
		_steel.metallic = 0.55
		_steel.roughness = 0.28
	return _steel


## A block with softly rounded edges, centred on its middle.
static func rounded_box(size: Vector3, r: float) -> ArrayMesh:
	var out := MeshArrays.new()
	var half: Vector3 = size * 0.5
	var inner: Vector3 = (half - Vector3.ONE * r).max(Vector3.ZERO)
	for axis in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var us: PackedFloat32Array = _stops(half[u], r)
		var vs: PackedFloat32Array = _stops(half[v], r)
		for side: float in [-1.0, 1.0]:
			var first: int = out.vertex_count()
			for a in us:
				for b in vs:
					var p := Vector3.ZERO
					p[axis] = half[axis] * side
					p[u] = a
					p[v] = b
					var core: Vector3 = p.clamp(-inner, inner)
					var normal: Vector3 = (p - core).normalized()
					out.add_vertex(core + normal * r, normal, Color.WHITE, Vector2(a, b))
			for i in range(us.size() - 1):
				for j in range(vs.size() - 1):
					var k: int = first + i * vs.size() + j
					var n: int = k + vs.size()
					if side > 0.0:
						out.add_triangle(k, k + 1, n)
						out.add_triangle(k + 1, n + 1, n)
					else:
						out.add_triangle(k, n, k + 1)
						out.add_triangle(k + 1, n, n + 1)
	return out.to_mesh()


static func _stops(half: float, r: float) -> PackedFloat32Array:
	return PackedFloat32Array([-half, -half + r * 0.3, -half + r * 0.6, -half + r, half - r, half - r * 0.6, half - r * 0.3, half])


# --- The tin, the board and the knives ---------------------------------------------

## The cake rises well above the rim, so it can be watched through the window.
static func tin_height(order: OrderDefinition) -> float:
	return order.height * 0.62


static func tin(radius: float, height: float) -> Node3D:
	var root := Node3D.new()
	var r: float = radius + 0.03
	var wall := Props._lathe([Vector2(0.0, 0.0), Vector2(r - 0.05, 0.0), Vector2(r - 0.01, 0.012), Vector2(r, 0.05), Vector2(r, height * 0.5), Vector2(r, height - 0.05), Vector2(r + 0.03, height - 0.03), Vector2(r + 0.055, height), Vector2(r + 0.03, height + 0.026), Vector2(r - 0.01, height + 0.01), Vector2(r - 0.028, height - 0.05), Vector2(r - 0.028, height * 0.4), Vector2(r - 0.03, 0.05), Vector2(r - 0.06, 0.022), Vector2(0.0, 0.02)], 96)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = TIN
	metal.metallic = 0.5
	metal.roughness = 0.34
	root.add_child(node(wall, metal))
	# Baking paper round the inside, standing a little above the rim.
	var paper := MeshArrays.new()
	DecorationBuilder.add_surface(paper, 14, 120, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var y: float = 0.03 + v * (height + 0.09 + 0.018 * sin(a * 7.0) + 0.012 * sin(a * 17.0))
		# Flat against the wall, free above the rim.
		var free: float = smoothstep(height - 0.01, height + 0.08, y)
		var reach: float = r - 0.0335 + free * (0.03 + 0.014 * sin(a * 23.0) + 0.012 * sin(a * 9.0 + 1.0))
		return Vector3(cos(a) * reach, y, sin(a) * reach),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var wax: StandardMaterial3D = Materials.standard(Color(0.95, 0.89, 0.79), 0.75).duplicate()
	wax.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.add_child(node(paper.to_mesh(), wax))
	return root


static func board(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.add_child(node(rounded_box(Vector3(size.x, 0.16, size.y), 0.06), Pantry.beech(0), Vector3(0.0, 0.08, 0.0)))
	return root


## A bread knife along -z: the blade lies flat with its teeth towards +x, the
## handle comes towards the viewer.
static func bread_knife(blade: float) -> Node3D:
	var root := Node3D.new()
	var outline := PackedVector2Array([Vector2(-0.13, 0.0), Vector2(-0.13, -blade * 0.9), Vector2(-0.08, -blade * 0.98), Vector2(0.0, -blade)])
	var teeth: int = int(blade / 0.09)
	for k in range(teeth * 2 + 1):
		var t: float = float(k) / float(teeth * 2)
		outline.append(Vector2(0.09 + (0.02 if k % 2 == 0 else 0.0) - 0.05 * maxf(0.08 - t, 0.0) / 0.08, -blade * (0.97 - 0.97 * t)))
	root.add_child(node(flat(outline, 0.022), steel()))
	root.add_child(node(rounded_box(Vector3(0.2, 0.13, 0.95), 0.06), Pantry.walnut(2), Vector3(-0.02, 0.0, 0.46)))
	for z: float in [0.22, 0.66]:
		var rivet := CylinderMesh.new()
		rivet.top_radius = 0.026
		rivet.bottom_radius = 0.026
		rivet.height = 0.136
		root.add_child(node(rivet, steel(), Vector3(-0.02, 0.0, z)))
	return root


## A palette knife lying flat: the blade reaches from the middle towards -z,
## the handle rises behind it.
static func palette_knife() -> Node3D:
	var root := Node3D.new()
	var outline := PackedVector2Array()
	for k in range(13):
		var a: float = PI * float(k) / 12.0
		outline.append(Vector2(cos(a) * 0.14, -0.5 - sin(a) * 0.14))
	outline.append(Vector2(-0.12, 0.5))
	outline.append(Vector2(0.12, 0.5))
	root.add_child(node(flat(outline, 0.022), steel()))
	var neck := MeshArrays.new()
	DecorationBuilder.add_tube(neck, PackedVector3Array([Vector3(0.0, 0.0, 0.42), Vector3(0.0, 0.03, 0.54), Vector3(0.0, 0.2, 0.68), Vector3(0.0, 0.26, 0.82)]), PackedFloat32Array([0.05, 0.05, 0.04, 0.045]), Color.WHITE, 10)
	root.add_child(node(neck.to_mesh(), steel()))
	var grip := MeshArrays.new()
	DecorationBuilder.add_tube(grip, PackedVector3Array([Vector3(0.0, 0.26, 0.76), Vector3(0.0, 0.28, 0.9), Vector3(0.0, 0.33, 1.2), Vector3(0.0, 0.39, 1.55), Vector3(0.0, 0.4, 1.62)]), PackedFloat32Array([0.066, 0.076, 0.07, 0.088, 0.06]), Color.WHITE, 14)
	root.add_child(node(grip.to_mesh(), Pantry.walnut(2)))
	return root


## A shape cut from sheet metal, lying in the x-z plane around y = 0.
static func flat(outline: PackedVector2Array, thickness: float) -> ArrayMesh:
	return flat_arrays(outline, thickness).to_mesh()


static func flat_arrays(outline: PackedVector2Array, thickness: float) -> MeshArrays:
	var out := MeshArrays.new()
	DecorationBuilder.add_transformed(out, DecorationBuilder.extrude(outline, thickness, Color.WHITE, true), Transform3D(Basis.IDENTITY, Vector3(0.0, -thickness * 0.5, 0.0)))
	return out


## A wooden spoon standing on its bowl, the handle straight up. The bowl is
## hollowed, and the handle swells where a hand has held it for years.
static func spoon() -> Node3D:
	var root := Node3D.new()
	root.add_child(node(Pantry.kept("spoon", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 26, 28, func(u: float, v: float) -> Vector3:
			var a: float = u * TAU
			var y: float = v * 0.62
			var wide: float = 0.235 * pow(maxf(sin(PI * clampf(v * 0.93, 0.0, 1.0)), 0.0), 0.62) + 0.055 * smoothstep(0.7, 1.0, v)
			var deep: float = 0.08 * pow(maxf(sin(PI * clampf(v * 0.93, 0.0, 1.0)), 0.0), 0.5) + 0.052 * smoothstep(0.75, 1.0, v)
			var z: float = sin(a) * deep
			# Hollow on the side towards the viewer.
			if z > 0.0:
				z -= 0.075 * exp(-pow(cos(a) * wide / 0.14, 2.0) - pow((y - 0.27) / 0.17, 2.0))
			return Vector3(cos(a) * wide, y - 0.12, z),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
		Pantry.add_curve(out, [Vector3(0.0, 0.46, 0.0), Vector3(0.0, 0.8, 0.0), Vector3(0.0, 1.3, 0.0), Vector3(0.0, 1.9, 0.0), Vector3(0.0, 2.2, 0.0), Vector3(0.0, 2.26, 0.0)], [0.062, 0.054, 0.056, 0.074, 0.07, 0.035], 16)
		return out.to_mesh()), Pantry.beech()))
	return root


# --- The cake itself ----------------------------------------------------------------

static func sponge_material(recipe: RecipeDefinition, baked: float, notes: Dictionary = {}) -> ShaderMaterial:
	var material := Materials.set_shader(SPONGE).duplicate() as ShaderMaterial
	material.set_shader_parameter("batter", recipe.final_batter(float(notes.get("burst", 0.0))))
	material.set_shader_parameter("sponge", recipe.sponge)
	material.set_shader_parameter("baked", baked)
	material.set_shader_parameter("dense", float(notes.get("dense", 0.0)))
	put_bits(material, recipe, 1.0)
	put_berries(material, recipe, float(notes.get("burst", 0.0)))
	if recipe.marbled:
		put_marble(material, recipe, MarblePattern.from(str(notes.get("pattern", ""))).picture(), float(notes.get("radius", 1.4)))
	return material


## The sprinkles in a recipe, for the sponge's and the batter's shader.
static func put_bits(material: ShaderMaterial, recipe: RecipeDefinition, amount: float) -> void:
	material.set_shader_parameter("bits", recipe.bits * amount)
	if recipe.bits > 0.0:
		var colors := PackedColorArray()
		for k in range(6):
			colors.append(recipe.bit_colors[k % recipe.bit_colors.size()])
		material.set_shader_parameter("bit_colors", colors)


## Blueberries: whole, burst into ribbons, or some of both.
static func put_berries(material: ShaderMaterial, recipe: RecipeDefinition, burst: float) -> void:
	material.set_shader_parameter("berries", recipe.berries * (1.0 - 0.85 * burst))
	material.set_shader_parameter("ribbons", burst if recipe.berries > 0.0 else 0.0)
	material.set_shader_parameter("juice", recipe.juice)


static func put_marble(material: ShaderMaterial, recipe: RecipeDefinition, picture: Texture2D, span: float) -> void:
	material.set_shader_parameter("marbled", 1.0)
	material.set_shader_parameter("marble_map", picture)
	material.set_shader_parameter("marble_span", span)
	material.set_shader_parameter("batter_two", recipe.second_batter)
	material.set_shader_parameter("sponge_two", recipe.second_sponge)


## What is in the tin: flat batter, or a cake risen into a dome.
static func tin_cake(mesh: ArrayMesh, radius: float, level: float, dome: float) -> void:
	var points := PackedVector2Array([Vector2(0.0, 0.02), Vector2(radius, 0.02)])
	for k in range(15):
		var r: float = radius * cos(PI * 0.5 * float(k) / 14.0)
		var t: float = r / radius
		points.append(Vector2(r, level + dome * (1.0 - pow(t, 2.6)) - 0.05 * pow(t, 14.0) * minf(dome * 8.0, 1.0)))
	var profile: Dictionary = LatheMesh.smooth_profile(points)
	LatheMesh.build_arrays(profile["points"], profile["normals"], 56).commit_to(mesh)


## A slice of the finished cake, its point towards the viewer's left: the
## layers, the cream between and round them. Stands on y = 0.
static func slice(recipe: RecipeDefinition, layers: int = 3) -> Node3D:
	var root := Node3D.new()
	var tall: float = 1.15
	var seam: float = 0.075
	var each: float = (tall - seam * float(layers)) / float(layers)
	var crumb: ShaderMaterial = sponge_material(recipe, 1.0)
	var cream: StandardMaterial3D = Materials.standard(recipe.filling, 0.55)
	for i in range(layers):
		var y: float = float(i) * (each + seam)
		root.add_child(node(wedge(1.5, y, y + each, 0.0), crumb))
		root.add_child(node(wedge(1.5, y + each, y + each + seam, 0.012), cream))
	# The frosting on its back, and a swirl on top.
	root.add_child(node(_back(1.5, tall), cream))
	var swirl := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(40):
		var t: float = float(k) / 39.0
		var a: float = t * TAU * 2.6
		points.append(Vector3(cos(a) * 0.16 * (1.0 - t), tall + 0.05 + 0.27 * t, sin(a) * 0.16 * (1.0 - t)) + Vector3(1.1, 0.0, 0.0))
		radii.append(lerpf(0.085, 0.02, t * t))
	DecorationBuilder.add_tube(swirl, points, radii, Color.WHITE, 12)
	root.add_child(node(swirl.to_mesh(), cream))
	return root


const SLICE: float = 0.42

## A piece of cake or cream, SLICE to either side of +x. `out` is how far cream
## bulges from the cut.
static func wedge(r: float, low: float, high: float, out: float) -> ArrayMesh:
	var made := MeshArrays.new()
	for side: float in [-1.0, 1.0]:
		var a: float = SLICE * side
		var along := Vector3(cos(a), 0.0, sin(a))
		var away := Vector3(-sin(a), 0.0, cos(a)) * side
		DecorationBuilder.add_surface(made, 6, 12, func(u: float, v: float) -> Vector3:
			return along * r * u + Vector3(0.0, lerpf(low, high, v), 0.0) + away * out * sin(v * PI),
			func(_u: float, _v: float) -> Color: return Color(0.0, 0.0, 0.0), Callable(), side > 0.0)
	for top: bool in [true, false]:
		DecorationBuilder.add_surface(made, 4, 12, func(u: float, v: float) -> Vector3:
			var a: float = lerpf(-SLICE, SLICE, u)
			return Vector3(cos(a) * r * v, high if top else low, sin(a) * r * v),
			func(_u: float, _v: float) -> Color: return Color(0.0, 0.0, 0.0), Callable(), top)
	return made.to_mesh()


static func _back(r: float, tall: float) -> ArrayMesh:
	var made := MeshArrays.new()
	DecorationBuilder.add_surface(made, 14, 20, func(u: float, v: float) -> Vector3:
		var a: float = lerpf(-SLICE - 0.02, SLICE + 0.02, u)
		var bulge: float = 0.09 * pow(maxf(sin(v * PI), 0.0), 0.35) * pow(maxf(sin(u * PI), 0.0), 0.2)
		return Vector3(cos(a), 0.0, sin(a)) * (r + bulge - 0.01) + Vector3(0.0, v * (tall + 0.02), 0.0),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	return made.to_mesh()


## One layer of the cut cake, from `low` to `high` (heights in the whole cake).
## Outside it is crust; a cut face shows the crumb.
static func slab(radius: float, low: float, high: float, bottom: bool, top: bool) -> ArrayMesh:
	var r: float = 0.07
	var out := MeshArrays.new()
	var rows: Array = [[Vector2(0.0, low), Vector2(0.0, -1.0), 1.0 if bottom else 0.0]]
	if bottom:
		for k in range(6):
			var a: float = -PI * 0.5 + PI * 0.5 * float(k) / 5.0
			rows.append([Vector2(radius - r + cos(a) * r, low + r + sin(a) * r), Vector2(cos(a), sin(a)), 1.0])
	else:
		rows.append([Vector2(radius - 0.03, low), Vector2(0.0, -1.0), 0.0])
		rows.append([Vector2(radius, low), Vector2(0.0, -1.0), 0.7])
		rows.append([Vector2(radius, low), Vector2.RIGHT, 1.0])
	if top:
		for k in range(6):
			var a: float = PI * 0.5 * float(k) / 5.0
			rows.append([Vector2(radius - r + cos(a) * r, high - r + sin(a) * r), Vector2(cos(a), sin(a)), 1.0])
	else:
		rows.append([Vector2(radius, high), Vector2.RIGHT, 1.0])
		rows.append([Vector2(radius, high), Vector2(0.0, 1.0), 0.7])
		rows.append([Vector2(radius - 0.03, high), Vector2(0.0, 1.0), 0.0])
	rows.append([Vector2(0.0, high), Vector2(0.0, 1.0), 1.0 if top else 0.0])
	var around: int = 72
	for row: Array in rows:
		for k in range(around + 1):
			var a: float = TAU * float(k) / float(around)
			var p: Vector2 = row[0]
			var n: Vector2 = row[1]
			out.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(a) * n.x, n.y, sin(a) * n.x), Color(row[2], 0.0, 0.0), Vector2(a, p.y))
	for i in range(rows.size() - 1):
		for k in range(around):
			var a: int = i * (around + 1) + k
			var c: int = a + around + 1
			out.add_triangle(a, a + 1, c)
			out.add_triangle(a + 1, c + 1, c)
	return out.to_mesh()
