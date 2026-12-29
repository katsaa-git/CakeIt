class_name BakeProps
extends RefCounted
## What the baking is done with: measuring glasses, jugs and scoops, the tin,
## the oven, the board, the knives, and the sponge itself. All built in code.
##
## Scale: 1 unit = 10 cm.

const SPONGE: Shader = preload("res://art/shaders/sponge.gdshader")
const BATTER: Shader = preload("res://art/shaders/batter.gdshader")

const GLASS_RADIUS: float = 0.47
const GLASS_HEIGHT: float = 1.3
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


# --- Measuring -------------------------------------------------------------------

static func glass_mesh() -> ArrayMesh:
	var r: float = GLASS_RADIUS
	var h: float = GLASS_HEIGHT
	return Props._lathe([Vector2(0.0, 0.0), Vector2(r * 0.86, 0.0), Vector2(r * 0.95, 0.02), Vector2(r, 0.08), Vector2(r * 1.02, h * 0.5), Vector2(r * 1.05, h - 0.04), Vector2(r * 1.07, h), Vector2(r * 1.04, h + 0.02), Vector2(r * 1.0, h)], 64)


## A cream jug with a spout towards +x and a handle at the back.
static func jug() -> Node3D:
	var root := Node3D.new()
	var r: float = 0.36
	var curve := PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.8, 0.0), Vector2(r * 0.95, 0.03), Vector2(r * 1.12, 0.22), Vector2(r * 1.14, 0.38), Vector2(r * 0.98, 0.6), Vector2(r * 0.86, 0.72), Vector2(r * 0.9, 0.84), Vector2(r * 0.98, 0.92), Vector2(r * 0.94, 0.925), Vector2(r * 0.84, 0.85), Vector2(r * 0.8, 0.7), Vector2(r * 0.9, 0.55)])
	var profile: Dictionary = LatheMesh.smooth_profile(curve)
	# The spout is drawn out of the rim, more and more towards the top.
	var body: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 72)
	for i in range(body.verts.size()):
		var p: Vector3 = body.verts[i]
		var pull: float = 1.0 + 0.42 * exp(-pow(atan2(p.z, p.x) / 0.32, 2.0)) * smoothstep(0.56, 0.9, p.y)
		body.verts[i] = Vector3(p.x * pull, p.y, p.z * pull)
	root.add_child(node(body.to_mesh(), Props.glaze(Color(0.98, 0.95, 0.9), 0.2)))
	var band := MeshArrays.new()
	for ring: float in [0.27, 0.33]:
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for k in range(41):
			var a: float = TAU * float(k) / 40.0
			points.append(Vector3(cos(a) * r * 1.135, ring, sin(a) * r * 1.135))
			radii.append(0.012)
		DecorationBuilder.add_tube(band, points, radii, Color.WHITE, 6)
	root.add_child(node(band.to_mesh(), Props.glaze(Color(0.93, 0.62, 0.66), 0.25)))
	var handle := MeshArrays.new()
	var bend := PackedVector3Array()
	var thick := PackedFloat32Array()
	for k in range(15):
		var a: float = lerpf(-1.25, 1.35, float(k) / 14.0)
		# (The neck is narrower than the belly: the upper end reaches further in.)
		bend.append(Vector3(-r * 0.92 - cos(a) * 0.27 + 0.1 * smoothstep(0.6, 1.0, float(k) / 14.0), 0.47 + sin(a) * 0.31, 0.0))
		thick.append(0.048)
	DecorationBuilder.add_tube(handle, bend, thick, Color.WHITE, 12)
	root.add_child(node(handle.to_mesh(), Props.glaze(Color(0.98, 0.95, 0.9), 0.2)))
	return root


## A wooden scoop pointing towards +x, heaped with flour or sugar.
static func scoop(contents: Color) -> Node3D:
	var root := Node3D.new()
	var lying := Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)
	var cup := MeshArrays.new()
	var profile: Dictionary = LatheMesh.smooth_profile(PackedVector2Array([Vector2(0.0, -0.32), Vector2(0.16, -0.31), Vector2(0.27, -0.24), Vector2(0.31, -0.1), Vector2(0.32, 0.2), Vector2(0.325, 0.42), Vector2(0.305, 0.44), Vector2(0.28, 0.42), Vector2(0.27, 0.0), Vector2(0.2, -0.2), Vector2(0.0, -0.24)]))
	var source: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 48)
	# The upper half is cut back, like a real scoop.
	for i in range(source.verts.size()):
		var p: Vector3 = source.verts[i]
		if p.x < -0.02 and p.y > -0.1:
			source.verts[i].y = lerpf(p.y, -0.1, clampf(-p.x / 0.3, 0.0, 1.0) * 0.75)
	DecorationBuilder.add_transformed(cup, source, lying)
	var wooden: StandardMaterial3D = Props.wood(Color(0.79, 0.61, 0.43))
	root.add_child(node(cup.to_mesh(), wooden))
	var handle := MeshArrays.new()
	DecorationBuilder.add_tube(handle, PackedVector3Array([Vector3(-0.28, 0.0, 0.0), Vector3(-0.42, 0.01, 0.0), Vector3(-0.62, 0.03, 0.0), Vector3(-0.86, 0.05, 0.0), Vector3(-0.96, 0.055, 0.0)]), PackedFloat32Array([0.075, 0.052, 0.06, 0.078, 0.05]), Color.WHITE, 14)
	root.add_child(node(handle.to_mesh(), wooden))
	var heap := MeshArrays.new()
	DecorationBuilder.add_blob(heap, Transform3D(Basis.IDENTITY, Vector3(0.06, 0.02, 0.0)), 0.3, Color.WHITE, Vector3(1.1, 0.72, 0.86), 12, 24)
	var pile := node(heap.to_mesh(), Materials.standard(contents, 0.95))
	pile.name = "Heap"
	root.add_child(pile)
	return root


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
	return root


static func board(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.add_child(node(rounded_box(Vector3(size.x, 0.16, size.y), 0.06), Props.wood(Color(0.83, 0.66, 0.48)), Vector3(0.0, 0.08, 0.0)))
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
	root.add_child(node(rounded_box(Vector3(0.2, 0.13, 0.95), 0.06), Props.wood(Color(0.55, 0.36, 0.25)), Vector3(-0.02, 0.0, 0.46)))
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
	root.add_child(node(grip.to_mesh(), Props.wood(Color(0.8, 0.5, 0.48))))
	return root


## A shape cut from sheet metal, lying in the x-z plane around y = 0.
static func flat(outline: PackedVector2Array, thickness: float) -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_transformed(out, DecorationBuilder.extrude(outline, thickness, Color.WHITE, true), Transform3D(Basis.IDENTITY, Vector3(0.0, -thickness * 0.5, 0.0)))
	return out.to_mesh()


## A wooden spoon standing on its bowl, the handle straight up.
static func spoon() -> Node3D:
	var root := Node3D.new()
	var out := MeshArrays.new()
	DecorationBuilder.add_blob(out, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), 0.24, Color.WHITE, Vector3(0.95, 1.25, 0.42), 12, 20)
	DecorationBuilder.add_tube(out, PackedVector3Array([Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.6, 0.0), Vector3(0.0, 1.3, 0.0), Vector3(0.0, 2.1, 0.0), Vector3(0.0, 2.2, 0.0)]), PackedFloat32Array([0.075, 0.056, 0.058, 0.078, 0.05]), Color.WHITE, 14)
	root.add_child(node(out.to_mesh(), Props.wood(Color(0.79, 0.6, 0.41))))
	return root


# --- The cake itself ----------------------------------------------------------------

static func sponge_material(recipe: RecipeDefinition, baked: float) -> ShaderMaterial:
	var material := Materials.set_shader(SPONGE).duplicate() as ShaderMaterial
	material.set_shader_parameter("batter", recipe.batter)
	material.set_shader_parameter("sponge", recipe.sponge)
	material.set_shader_parameter("baked", baked)
	return material


## What is in the tin: flat batter, or a cake risen into a dome.
static func tin_cake(mesh: ArrayMesh, radius: float, level: float, dome: float) -> void:
	var points := PackedVector2Array([Vector2(0.0, 0.02), Vector2(radius, 0.02)])
	for k in range(15):
		var r: float = radius * cos(PI * 0.5 * float(k) / 14.0)
		var t: float = r / radius
		points.append(Vector2(r, level + dome * (1.0 - pow(t, 2.6)) - 0.05 * pow(t, 14.0) * minf(dome * 8.0, 1.0)))
	var profile: Dictionary = LatheMesh.smooth_profile(points)
	LatheMesh.build_arrays(profile["points"], profile["normals"], 56).commit_to(mesh)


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
