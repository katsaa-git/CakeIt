@tool
class_name DripBuilder
extends DecorationBuilder
## Ganache drip: a glossy pool along a tier's top edge that rolls over the
## rim and runs down the side in drips of different lengths, each ending in
## a heavy, round drop. Neighbouring drips run into each other at the rim. Built per decoration from the tier's size and the rim
## the player dragged along (`DecorationData.path`: start and end as turns, see
## TierOutline, unwrapped), so it always fits the tier, even after resizing.

## How far in from the edge the pool on top reaches, in game units.
@export_range(0.05, 1.0) var pool_width: float = 0.24
@export_range(0.01, 0.1) var thickness: float = 0.042
## Distance between drips along the edge, in game units.
@export_range(0.05, 0.5) var drip_spacing: float = 0.19
@export_range(0.05, 1.0) var drip_min: float = 0.13
@export_range(0.05, 1.5) var drip_max: float = 0.5
@export_range(0.01, 0.15) var drip_width: float = 0.088


func is_unique() -> bool:
	return true


func radius() -> float:
	return 0.1


## The start and end angle covered by a path (end > start).
static func span(path: PackedFloat32Array) -> Vector2:
	if path.is_empty():
		return Vector2(0.0, 0.0)
	var start: float = path[0]
	var end: float = path[path.size() - 1]
	if end < start:
		var swap: float = start
		start = end
		end = swap
	return Vector2(start, minf(end, start + TAU))


func shape_key(decoration: DecorationData, tier: TierData) -> Array:
	return [decoration.color, decoration.path.duplicate(), decoration.transform.origin.y, decoration.transform.basis.get_scale().y, tier.id if tier != null else 0, tier.shape_id if tier != null else &"round"]


func build_unique(decoration: DecorationData, tier: TierData) -> MeshArrays:
	var out := MeshArrays.new()
	if tier == null:
		return out
	var color := Color(decoration.color.r, decoration.color.g, decoration.color.b, 0.0)
	var range_angles: Vector2 = span(decoration.path)
	var outline := TierOutline.of_tier(tier)
	# Length of edge per radian.
	var per_turn: float = tier.radius * outline.girth
	var full: bool = range_angles.y - range_angles.x >= TAU - 0.001
	_build_pool(out, tier, range_angles, color, full)
	var rng := RandomNumberGenerator.new()
	rng.seed = decoration.rng_seed
	var arc: float = (range_angles.y - range_angles.x) * per_turn
	var count: int = maxi(int(arc / drip_spacing), 1)
	for k in range(count):
		var t: float = (float(k) + 0.5) / float(count) if not full else float(k) / float(count)
		var angle: float = range_angles.x + (range_angles.y - range_angles.x) * t + rng.randf_range(-0.3, 0.3) * drip_spacing / per_turn
		var length: float = rng.randf_range(drip_min, drip_max)
		# Every few drips a short one, like real ganache.
		if rng.randf() < 0.3:
			length *= 0.45
		length = minf(length, tier.height * 0.8)
		_build_drip(out, tier, angle, length, drip_width * rng.randf_range(0.78, 1.25), color)
	return out


func _build_pool(out: MeshArrays, tier: TierData, angles: Vector2, color: Color, full: bool) -> void:
	var r: float = tier.radius
	var h: float = tier.height
	var th: float = thickness
	var outline := TierOutline.of_tier(tier)
	# Poured all the way round, the ganache covers the whole top; a partial
	# drip only spreads a band in from the edge.
	var reach: float = r if full else minf(pool_width, r)
	# Walking up the side, over the rim and in across the top (like a lathe
	# profile, so the outside faces out).
	# The outside is one round shoulder that thins away down the side.
	var points := PackedVector2Array([Vector2(r + 0.001, h - 0.125), Vector2(r + th * 0.32, h - 0.095), Vector2(r + th * 0.55, h - 0.055)])
	for k in range(6):
		var a: float = PI * 0.5 * float(k) / 5.0
		var round_edge: float = 0.05
		points.append(Vector2(r + th * 0.6 - round_edge + cos(a) * round_edge, h + th * 0.75 - round_edge + sin(a) * round_edge))
	points.append(Vector2(r - minf(reach * 0.35, 0.2), h + th * 0.7))
	points.append(Vector2(r - reach * 0.75, h + th * 0.62))
	points.append(Vector2(r - reach, h + th * (0.6 if full else 0.05)))
	var profile: Dictionary = LatheMesh.smooth_profile(points)
	var normals: PackedVector2Array = profile["normals"]
	var segments: int = maxi(int((angles.y - angles.x) * r * outline.girth / 0.025), 4)
	var stride: int = segments + 1
	for i in range(points.size()):
		for j in range(stride):
			var a: float = lerpf(angles.x, angles.y, float(j) / float(segments))
			var angle: float = outline.angle_of(a)
			# The hem sags unevenly between the drips.
			var y: float = points[i].y
			if y < h:
				y = h - (h - y) * _hem(a, r)
			out.add_vertex(outline.point(points[i].x, angle, y, r), outline.direction(normals[i].x, normals[i].y, angle).normalized(), color, SweetSkin.chart(SweetSkin.Kind.GLAZE, Vector2(0.5, 0.5)))
	for i in range(points.size() - 1):
		for j in range(segments):
			var a: int = i * stride + j
			out.add_triangle(a, a + 1, a + stride)
			out.add_triangle(a + 1, a + stride + 1, a + stride)


## How far the pool's hem has run down here (1 = furthest). Whole waves
## only, so it meets itself all the way round.
static func _hem(angle: float, tier_radius: float) -> float:
	var waves: float = roundf(tier_radius * 7.0)
	return 0.72 + 0.17 * sin(angle * waves + 1.0) + 0.11 * sin(angle * roundf(waves * 1.7) + 2.6)


## How far the pool stands out from the side, `down` below the tier's top.
func _skirt(down: float) -> float:
	var th: float = thickness
	if down < 0.055:
		return lerpf(th * 0.6, th * 0.55, clampf((down - 0.0185) / 0.0365, 0.0, 1.0))
	if down < 0.095:
		return lerpf(th * 0.55, th * 0.32, (down - 0.055) / 0.04)
	return lerpf(th * 0.32, 0.001, (down - 0.095) / 0.03)


## The larger of two depths, with the corner between them filled in smoothly.
static func _melt(a: float, b: float, soft: float) -> float:
	var h: float = maxf(soft - absf(a - b), 0.0) / soft
	return maxf(a, b) + h * h * soft * 0.25


## One drip: a sheet laid over the side that starts as part of the pool,
## swells into a bead as it runs down and rounds off in a heavy drop. Its
## edges dip just under the frosting, so there is never a gap or a seam.
func _build_drip(out: MeshArrays, tier: TierData, angle: float, length: float, width: float, color: Color) -> void:
	const COLUMNS: int = 12
	const RUN: int = 15
	const CAP: int = 5
	const SOFT: float = 0.022
	const START: float = 0.0185
	var outline := TierOutline.of_tier(tier)
	var half: float = width * 0.5
	var drop: float = half * 1.2
	var straight: float = START + maxf(length + 0.05 - drop, half)
	var rows: int = RUN + CAP
	var start: int = out.vertex_count()
	for i in range(rows + 1):
		var down: float
		var reach: float
		var depth: float
		if i <= RUN:
			down = lerpf(START, straight, float(i) / float(RUN))
			var from_rim: float = down - START
			var belly: float = smoothstep(half * 3.2, 0.0, straight - down)
			var body: float = half * lerpf(0.86, 1.2, belly)
			# Wide webs where it leaves the rim.
			reach = body + half * 1.5 * pow(maxf(1.0 - from_rim / 0.16, 0.0), 2.0)
			depth = lerpf(-SOFT, body * 0.86, smoothstep(0.0, 0.11, from_rim))
		else:
			var phi: float = PI * 0.5 * float(i - RUN) / float(CAP)
			down = straight + sin(phi) * drop
			reach = maxf(cos(phi) * drop, half * 0.03)
			depth = cos(phi) * drop * 0.86
		for j in range(COLUMNS + 1):
			var x: float = -cos(PI * float(j) / float(COLUMNS))
			var bead: float = depth * sqrt(maxf(1.0 - x * x, 0.0)) if depth > 0.0 else depth
			if j == 0 or j == COLUMNS:
				bead = minf(bead, -0.004)
			var a: float = angle + x * reach / (tier.radius * outline.girth)
			var stand: float = bead
			if down < 0.16:
				var skirt: float = _skirt(down / _hem(a, tier.radius))
				# Where the drip is not above the pool it dips just under it.
				stand = _melt(bead, skirt, SOFT) - 0.004 * (1.0 - smoothstep(-SOFT, 0.0, bead - skirt))
			var r: float = tier.radius + maxf(stand, -0.004)
			out.add_vertex(outline.point(r, outline.angle_of(a), tier.height - down, tier.radius), outline.outward(outline.angle_of(a)), color, SweetSkin.chart(SweetSkin.Kind.GLAZE, Vector2(0.5, 0.5)))
	var stride: int = COLUMNS + 1
	for i in range(rows):
		for j in range(COLUMNS):
			var k: int = start + i * stride + j
			out.add_triangle(k, k + stride, k + 1)
			out.add_triangle(k + 1, k + stride, k + stride + 1)
	# Normals from the neighbours on the sheet.
	for i in range(rows + 1):
		for j in range(stride):
			var across: Vector3 = out.verts[start + i * stride + mini(j + 1, COLUMNS)] - out.verts[start + i * stride + maxi(j - 1, 0)]
			var along: Vector3 = out.verts[start + maxi(i - 1, 0) * stride + j] - out.verts[start + mini(i + 1, rows) * stride + j]
			var n: Vector3 = along.cross(across)
			var facing: Vector3 = out.normals[start + i * stride + j]
			if n.length_squared() > 1e-16:
				n = n.normalized()
				out.normals[start + i * stride + j] = n if n.dot(facing) >= 0.0 else -n
