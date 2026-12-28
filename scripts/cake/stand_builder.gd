class_name StandBuilder
extends RefCounted
## Makes the meshes of a cake stand from its definition. Vertex colours carry
## the colour, and in their alpha how much of a metal it is.

const SHADER: Shader = preload("res://art/shaders/stand.gdshader")


static func material(surface: StandDefinition.Surface) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = SHADER
	out.set_shader_parameter("surface", int(surface))
	return out


static func pedestal(stand: StandDefinition) -> ArrayMesh:
	var points: PackedVector2Array = stand.pedestal.duplicate()
	if points[0].x > 0.0:
		points.insert(0, Vector2(0.0, points[0].y))
	points.append(Vector2(0.0, Turntable.STAND_HEIGHT))
	var profile: Dictionary = LatheMesh.smooth_profile(points)
	var wave: Callable = func(a: float) -> float: return 1.0 - stand.foot_depth * (1.0 - absf(cos(a * float(stand.foot_waves) * 0.5)))
	var out: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 144, wave if stand.foot_waves > 0 else Callable(), 0, _paint(stand.foot_color, stand.foot_metal))
	var trim: Color = _paint(stand.trim_color, stand.trim_metal)
	for i in range(out.verts.size()):
		for band in stand.trim_bands:
			if out.verts[i].y >= band.x and out.verts[i].y <= band.y and Vector2(out.verts[i].x, out.verts[i].z).length() > 0.2:
				out.colors[i] = trim
	if stand.foot_beads > 0.0:
		var r: float = 0.0
		for i in range(1, points.size()):
			if points[i - 1].y <= stand.foot_beads and points[i].y >= stand.foot_beads:
				r = maxf(r, remap(stand.foot_beads, points[i - 1].y, maxf(points[i].y, points[i - 1].y + 0.0001), points[i - 1].x, points[i].x))
		_beads(out, roundi(TAU * r / 0.075), r, stand.foot_beads, 0.034, trim)
	return out.to_mesh()


static func plate(stand: StandDefinition) -> ArrayMesh:
	var t: float = Turntable.PLATE_THICKNESS
	var r: float = Turntable.PLATE_RADIUS
	var points: PackedVector2Array
	if stand.lip:
		points = PackedVector2Array([
			Vector2(0.0, -t), Vector2(r - 0.25, -t), Vector2(r - 0.08, -t + 0.01), Vector2(r - 0.01, -t + 0.04),
			Vector2(r, -t * 0.5), Vector2(r - 0.005, -0.02), Vector2(r - 0.03, 0.012), Vector2(r - 0.08, 0.018),
			Vector2(r - 0.14, 0.004), Vector2(r - 0.22, 0.0), Vector2(0.0, 0.0)])
	else:
		points = PackedVector2Array([
			Vector2(0.0, -t), Vector2(r - 0.12, -t), Vector2(r - 0.035, -t + 0.006), Vector2(r - 0.008, -t + 0.028),
			Vector2(r, -t + 0.05), Vector2(r, -0.04), Vector2(r - 0.008, -0.018), Vector2(r - 0.03, -0.003),
			Vector2(r - 0.07, 0.0), Vector2(r - 0.22, 0.0), Vector2(0.0, 0.0)])
	var profile: Dictionary = LatheMesh.smooth_profile(points)
	var normals: PackedVector2Array = profile["normals"]
	# Keep the top and bottom perfectly flat.
	normals[normals.size() - 1] = Vector2(0.0, 1.0)
	normals[normals.size() - 2] = Vector2(0.0, 1.0)
	normals[0] = Vector2(0.0, -1.0)
	normals[1] = Vector2(0.0, -1.0)
	var scallops: Callable = func(a: float) -> float: return 1.0 - stand.rim_depth * (1.0 - absf(cos(a * float(stand.rim_waves) * 0.5)))
	var out: MeshArrays = LatheMesh.build_arrays(profile["points"], normals, 288, scallops if stand.rim_waves > 0 else Callable(), 2, _paint(stand.plate_color, stand.plate_metal))
	var trim: Color = _paint(stand.trim_color, stand.trim_metal)
	if stand.trim_rim:
		for ring in range(2, 8):
			for k in range(289):
				out.colors[ring * 289 + k] = trim
	if stand.beads > 0:
		_beads(out, stand.beads, r - 0.012, -t * 0.5, 0.05, trim)
	return out.to_mesh()


static func _paint(color: Color, metal: float) -> Color:
	return Color(color.r, color.g, color.b, metal)


static func _beads(out: MeshArrays, count: int, ring: float, y: float, size: float, color: Color) -> void:
	const ROWS: int = 6
	const AROUND: int = 9
	for b in range(count):
		var angle: float = TAU * float(b) / float(count)
		var middle := Vector3(cos(angle) * ring, y, sin(angle) * ring)
		var start: int = out.vertex_count()
		for i in range(ROWS + 1):
			var up: float = PI * float(i) / float(ROWS)
			for j in range(AROUND + 1):
				var a: float = TAU * float(j) / float(AROUND)
				var n := Vector3(sin(up) * cos(a), -cos(up), sin(up) * sin(a))
				out.add_vertex(middle + n * size, n, color, Vector2.ZERO)
		for i in range(ROWS):
			for j in range(AROUND):
				var k: int = start + i * (AROUND + 1) + j
				out.add_triangle(k, k + 1, k + AROUND + 1)
				out.add_triangle(k + 1, k + AROUND + 2, k + AROUND + 1)
