class_name StrokeMoves
extends RefCounted
## The sums behind moving piping that is already on the cake. A tier is
## unrolled into a flat chart, the stroke is slid, turned or resized there,
## and rolled up again: so it always lies on the frosting, bends round the
## side, folds over the edge, and keeps its height above the surface (piping
## on piping). Works on plain data, so it is easy to test.

const MIN_RADIUS: float = 0.012
const MAX_RADIUS: float = 0.3


## One tier unrolled: from the middle of its top (`side` false), or from a
## spot on its side (`side` true: x runs to the right, y is the height).
class Chart:
	var radius: float = 1e6
	var height: float = 0.0
	var flat: float = 1e6
	var edge: float = 0.0
	var wall: float = 0.0
	var arc: float = 0.0
	var side: bool = false
	var angle: float = 0.0

	## `tier` null: the stand's plate.
	func _init(tier: TierData, on_side: bool, at_angle: float = 0.0) -> void:
		if tier == null:
			return
		radius = tier.radius
		height = tier.height
		edge = maxf(TierShape.get_shape(tier.shape_id).edge_radius(tier), 0.001)
		flat = radius - edge
		wall = height - edge
		arc = edge * PI * 0.5
		side = on_side
		angle = at_angle

	func length() -> float:
		return flat + arc + wall

	## Point near the surface -> chart x, y and height above the surface.
	func to(p: Vector3) -> Vector3:
		var r: float = Vector2(p.x, p.z).length()
		var s: float
		var above: float
		if r > flat and p.y > wall:
			var out := Vector2(r - flat, p.y - wall)
			s = flat + atan2(out.x, out.y) * edge
			above = out.length() - edge
		elif p.y >= wall or height - p.y < radius - r:
			s = r
			above = p.y - height
		else:
			s = flat + arc + wall - p.y
			above = r - radius
		var around: float = atan2(p.z, p.x)
		if side:
			return Vector3(-wrapf(around - angle, -PI, PI) * radius, length() - s, above)
		return Vector3(cos(around) * s, -sin(around) * s, above)

	## And back.
	func from(at: Vector3) -> Vector3:
		var way: Vector2 = _polar(at)
		var n: Vector3 = _normal(way)
		var p: Vector3
		var out := Vector3(cos(way.y), 0.0, sin(way.y))
		if way.x <= flat:
			p = out * way.x + Vector3(0.0, height, 0.0)
		elif way.x <= flat + arc:
			p = out * flat + Vector3(0.0, wall, 0.0) + n * edge
		else:
			p = out * radius + Vector3(0.0, maxf(length() - way.x, 0.0), 0.0)
		return p + n * at.z

	## The chart's x, y and "out" directions at a chart point, on the tier.
	func frame(at: Vector3) -> Basis:
		var way: Vector2 = _polar(at)
		var n: Vector3 = _normal(way)
		var x: Vector3
		if side:
			x = Vector3(sin(way.y), 0.0, -cos(way.y))
		else:
			x = PieceMoves.carried(Basis.IDENTITY, Vector3.UP, n) * Vector3.RIGHT
		return Basis(x, n.cross(x), n)

	## (distance from the middle of the top along the surface, angle round)
	func _polar(at: Vector3) -> Vector2:
		if side:
			return Vector2(maxf(length() - at.y, 0.0), angle - at.x / radius)
		return Vector2(Vector2(at.x, at.y).length(), atan2(-at.y, at.x))

	func _normal(way: Vector2) -> Vector3:
		var lean: float = clampf((way.x - flat) / maxf(edge, 0.001), 0.0, PI * 0.5) if way.x > flat else 0.0
		return Vector3(cos(way.y) * sin(lean), cos(lean), sin(way.y) * sin(lean))


## One change, from how things were to how they will be.
class Move:
	var from: Chart
	var to: Chart
	## Matching spots in the two charts.
	var from_at := Vector2.ZERO
	var to_at := Vector2.ZERO
	var turn: float = 0.0
	var size: float = 1.0
	var tier_id: int = 0
	## Never pushed below the base of the side.
	var lift: float = 0.0
	## Taken off its height above the surface (it used to sit on something).
	var drop: float = 0.0

	func chart_point(p: Vector3) -> Vector3:
		var c: Vector3 = from.to(p)
		var d: Vector2 = (Vector2(c.x, c.y) - from_at).rotated(turn) * size + to_at
		return Vector3(d.x, d.y + lift, c.z - drop)

	func point(p: Vector3) -> Vector3:
		return to.from(chart_point(p))

	## How directions at `p` turn on the way.
	func basis_at(p: Vector3) -> Basis:
		return to.frame(chart_point(p)) * Basis(Vector3.BACK, turn) * from.frame(from.to(p)).inverse()

	## Keeps `stroke` (and whatever is moved after it) above the base.
	func settle(stroke: StrokeData) -> void:
		lift = 0.0
		if to.side:
			var low: float = INF
			var was: float = INF
			for p in stroke.points:
				low = minf(low, chart_point(p).y)
				was = minf(was, from.to(p).y if from.side else INF)
			lift = maxf(minf(maxf(was, 0.0), stroke.radius * 0.5) - low, 0.0)

	func apply(stroke: StrokeData) -> StrokeData:
		var copy: StrokeData = stroke.duplicate_data()
		copy.tier_id = tier_id
		for i in range(stroke.points.size()):
			var way: Basis = basis_at(stroke.points[i])
			copy.points[i] = point(stroke.points[i])
			copy.normals[i] = (way * stroke.normals[i]).normalized()
		if stroke.forward != Vector3.ZERO and not stroke.points.is_empty():
			copy.forward = basis_at(stroke.points[0]) * stroke.forward
		copy.radius = clampf(stroke.radius * size, MIN_RADIUS, MAX_RADIUS)
		return copy

	func apply_piece(piece: DecorationData) -> DecorationData:
		var copy: DecorationData = piece.duplicate_data()
		copy.tier_id = tier_id
		var at: Vector3 = piece.transform.origin
		copy.transform = Transform3D(basis_at(at) * piece.transform.basis.scaled(Vector3.ONE * size), point(at))
		return copy


## True if a stroke lies on top of its tier (or on the plate), not its side.
static func is_on_top(stroke: StrokeData) -> bool:
	var up: float = 0.0
	for normal in stroke.normals:
		up += normal.y
	return up > 0.6 * float(stroke.normals.size())


## True for rings, long borders and lines right across the cake: they slide
## round it, up and down, or in and out, but never leave their place.
static func is_wide(stroke: StrokeData) -> bool:
	var angle: float = 0.0
	var low: float = 0.0
	var high: float = 0.0
	var reach: float = 0.0
	for i in range(stroke.points.size()):
		var p: Vector3 = stroke.points[i]
		reach += Vector2(p.x, p.z).length() / float(stroke.points.size())
		if i > 0:
			var q: Vector3 = stroke.points[i - 1]
			angle += wrapf(atan2(p.z, p.x) - atan2(q.z, q.x), -PI, PI)
			low = minf(low, angle)
			high = maxf(high, angle)
	if is_on_top(stroke):
		return high - low > PI * 1.2 and reach > 0.35
	return high - low > PI * 0.8


## Slides a stroke round its tier by `around` (radians), and up its side or,
## on top, in and out by `across`. `like` (what it sits on) says how.
static func slid(stroke: StrokeData, tier: TierData, around: float, across: float, like: StrokeData = null) -> StrokeData:
	if like == null:
		like = stroke
	var copy: StrokeData = stroke.duplicate_data()
	var on_top: bool = is_on_top(like)
	var chart := Chart.new(tier, not on_top)
	var wide: bool = is_wide(like)
	var middle := Vector2.ZERO
	var reach: float = 0.0
	for p in like.points:
		var c: Vector3 = chart.to(p)
		middle += Vector2(c.x, c.y) / float(like.points.size())
		reach += Vector2(c.x, c.y).length() / float(like.points.size())
	var spin := Basis(Vector3.UP, around)
	for i in range(stroke.points.size()):
		var c: Vector3 = chart.to(stroke.points[i])
		var moved: Vector3 = c
		if not on_top:
			moved.y += across
		elif wide:
			var grow: float = maxf(reach + across, 0.1) / maxf(reach, 0.001)
			moved = Vector3(c.x * grow, c.y * grow, c.z)
		elif middle.length() > 0.02:
			var out: Vector2 = middle.normalized() * across
			moved = Vector3(c.x + out.x, c.y + out.y, c.z)
		copy.points[i] = spin * chart.from(moved)
		copy.normals[i] = (spin * chart.frame(moved) * chart.frame(c).inverse() * stroke.normals[i]).normalized()
	copy.forward = spin * stroke.forward
	return copy


## Lowest and highest point of a stroke on its side (chart heights).
static func span(stroke: StrokeData, tier: TierData) -> Vector2:
	var chart := Chart.new(tier, not is_on_top(stroke))
	var out := Vector2(INF, -INF)
	for p in stroke.points:
		var c: Vector3 = chart.to(p)
		var y: float = c.y if chart.side else Vector2(c.x, c.y).length()
		out = Vector2(minf(out.x, y), maxf(out.y, y))
	return out


## Everything standing on the things in `roots` (ids), or on something that
## does: item id -> the root it stands on. Pieces and piping alike.
static func riding(model: CakeModel, roots: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var more: bool = true
	while more:
		more = false
		for list: Array in [model.decorations, model.strokes]:
			for item: RefCounted in list:
				var on: int = item.get("rest_id")
				var id: int = item.get("id")
				if on == 0 or on == id or out.has(id) or roots.has(id):
					continue
				if roots.has(on):
					out[id] = on
					more = true
				elif out.has(on):
					out[id] = out[on]
					more = true
	return out


static func middle_of(stroke: StrokeData) -> Vector3:
	var sum := Vector3.ZERO
	for p in stroke.points:
		sum += p
	return sum / float(maxi(stroke.points.size(), 1))
