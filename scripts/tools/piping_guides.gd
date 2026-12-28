class_name PipingGuides
extends RefCounted
## Help for a steady hand. Each tier has a few natural places for a border:
## along its base, just under the top edge, and round the top. Guided piping
## is gently pulled onto them; ring piping makes the whole circle from one
## click, with the shapes spaced so the last meets the first.

enum Mode { FREE, GUIDED, RING }
const MODE_NAMES: Array[String] = ["Free", "Guided", "Full ring"]

## How near the pointer has to be to be pulled in, in tip radii (and at least
## this many units), and how much further it can stray once piping.
const PULL: float = 1.6
const MIN_PULL: float = 0.09
const HOLD: float = 1.8

## The way a line takes round the cake: level, hanging in swags from one point
## to the next, or in soft waves. On the top of a tier swags scallop inward.
enum Course { STRAIGHT, SWAGS, WAVES }
const COURSE_NAMES: Array[String] = ["Straight", "Swags", "Waves"]
const MIN_COUNT: int = 3
const MAX_COUNT: int = 20
## Every row starts its swags here, so rows and tiers line up.
const FIRST_POINT: float = PI * 0.5


## The player's choice of course: which, how many round the cake, and how deep
## each hangs (as a share of its width).
class Route extends RefCounted:
	var course: int = Course.STRAIGHT
	var count: int = 8
	var depth: float = 0.3

	func is_curved() -> bool:
		return course != Course.STRAIGHT

	## How far a swag on a circle this big would like to hang.
	func wanted_drop(radius: float, girth: float = 1.0) -> float:
		return depth * TAU * radius * girth / float(count)


## A circle round one tier: on its side at height `at`, or on its top at
## distance `at` from the middle. On a square or a heart it follows the
## outline; every "angle" here is a turn (see TierOutline), so swags and shapes
## are equally long all the way round.
class Line extends RefCounted:
	var tier_id: int = 0
	var on_top: bool = false
	var at: float = 0.0
	## Distance from the cake's middle, and height above the tier's bottom.
	var radius: float = 1.0
	var height: float = 0.0
	var course: int = Course.STRAIGHT
	var count: int = 1
	## How far it hangs at the lowest (or, on the top, reaches inward).
	var drop: float = 0.0
	var outline: TierOutline = TierOutline.of(&"round")
	## The tier's own radius.
	var edge_radius: float = 1.0

	func is_curved() -> bool:
		return course != Course.STRAIGHT and drop > 0.0

	## Where in its swag an angle is: 0 at one point, 1 at the next.
	func along(angle: float) -> float:
		return fposmod((angle - FIRST_POINT) / TAU * float(count), 1.0)

	## How far down the curve is here: 0 at the points, 1 at the lowest.
	func swing(angle: float) -> float:
		if course == Course.STRAIGHT:
			return 0.0
		var t: float = along(angle)
		if course == Course.WAVES:
			return 0.5 - 0.5 * cos(TAU * t)
		return 4.0 * t * (1.0 - t)

	## The swag point nearest to an angle.
	func nearest_point(angle: float) -> float:
		return FIRST_POINT + roundf((angle - FIRST_POINT) / TAU * float(count)) * TAU / float(count)

	## Swags are fullest where they hang lowest, like real garlands.
	func pressure(angle: float) -> float:
		if course != Course.SWAGS or drop <= 0.0:
			return 1.0
		return lerpf(0.74, 1.14, swing(angle))

	func point(angle: float) -> Vector3:
		var down: float = drop * swing(angle)
		var r: float = radius - down if on_top else radius
		return outline.point(r, outline.angle_of(angle), height if on_top else height - down, edge_radius)

	func normal(angle: float) -> Vector3:
		return Vector3.UP if on_top else outline.outward(outline.angle_of(angle))

	## Where round the line a point is.
	func turn_at(p: Vector3) -> float:
		return outline.turn_at(p)

	## Length of the way round.
	func length() -> float:
		return TAU * radius * outline.girth

	func same_as(other: Line) -> bool:
		return other != null and tier_id == other.tier_id and on_top == other.on_top and outline == other.outline and is_equal_approx(at, other.at) and is_equal_approx(radius, other.radius) \
			and course == other.course and count == other.count and is_equal_approx(drop, other.drop)


static func _side(tier: TierData, y: float) -> Line:
	var line := Line.new()
	line.tier_id = tier.id
	line.at = y
	line.radius = tier.radius
	line.height = y
	line.outline = TierOutline.of_tier(tier)
	line.edge_radius = tier.radius
	return line


static func _top(tier: TierData, r: float, height: float) -> Line:
	var line := Line.new()
	if tier != null:
		line.tier_id = tier.id
		line.outline = TierOutline.of_tier(tier)
		line.edge_radius = tier.radius
	line.on_top = true
	line.at = r
	line.radius = r
	line.height = height
	return line


## Lets `line` hang along `route`, as deep as there is room for: down to `low`
## on a side, in to `low` on a top.
static func _bend(line: Line, route: Route, low: float) -> Line:
	if route == null or not route.is_curved():
		return line
	line.drop = clampf(route.wanted_drop(line.radius, line.outline.girth), 0.0, maxf((line.radius if line.on_top else line.height) - low, 0.0))
	if line.drop > 0.0:
		line.course = route.course
		line.count = route.count
	return line


## How far a recipe reaches to either side of the drag, in game units.
static func half_width(recipe: TipDefinition, size: float, spacing: float) -> float:
	if recipe.pattern != null:
		return (recipe.pattern.amplitude + recipe.pattern.line_size * 0.8) * size
	if recipe.behavior == TipDefinition.Behavior.STAMP:
		var context := StampContext.new()
		context.radius = size
		context.spacing = recipe.stamp_spacing * size * spacing
		context.tip = recipe
		context.shape = recipe.shape()
		return float(recipe.stamp.collision_extent(context)[2])
	if recipe.openings.size() > 1:
		return size * 1.3
	return size


## The natural border lines of `tier` for something this wide.
static func lines_for(tier: TierData, recipe: TipDefinition, size: float, spacing: float, route: Route = null) -> Array[Line]:
	var half: float = half_width(recipe, size, spacing)
	var edge: float = TierShape.get_shape(tier.shape_id).edge_radius(tier)
	# Lace hangs from its line instead of sitting across it.
	var hangs: bool = recipe.stamp is ScallopStamp and recipe.behavior == TipDefinition.Behavior.STAMP
	var out: Array[Line] = []
	var base: float = minf(half * 0.95, tier.height * 0.5)
	if route != null and route.is_curved():
		# Low swags just touch the base.
		out.append(_bend(_side(tier, minf(base + route.wanted_drop(tier.radius, TierOutline.of_tier(tier).girth), tier.height - edge - half * 0.5)), route, base))
	else:
		out.append(_side(tier, base))
	var under_edge: float = tier.height - edge - (size * 0.5 if hangs else half * 0.8)
	if under_edge > base + size:
		out.append(_bend(_side(tier, under_edge), route, base))
	var top: float = tier.radius - edge * 0.7 - half * 0.85
	if top > half:
		out.append(_bend(_top(tier, top, tier.height), route, half * 1.5))
	return out


## The border line near `hit`, or null. `held` is the line already being piped
## along: it is only let go when the pointer clearly leaves it.
static func find(hit: CakePicker.Hit, model: CakeModel, recipe: TipDefinition, size: float, spacing: float, held: Line = null, route: Route = null) -> Line:
	var pull: float = maxf(size * PULL, MIN_PULL)
	if held != null and _distance(hit, model, held) < pull * HOLD + held.drop:
		# (A hand cuts the corners of a swag, so a curve holds on for longer.)
		return held
	if hit.kind != &"tier" and hit.kind != &"board":
		# On top of other piping or decorations the hand is free.
		return null
	var best: Line = null
	var nearest: float = pull
	for tier in model.tiers:
		for line in lines_for(tier, recipe, size, spacing, route):
			var distance: float = _distance(hit, model, line)
			if distance < nearest:
				nearest = distance
				best = line
	return best


## Distance from the hit to the nearest point of a line.
static func _distance(hit: CakePicker.Hit, model: CakeModel, line: Line) -> float:
	var p: Vector3 = hit.cake_position
	var on_line: Vector3 = line.point(line.turn_at(p))
	return Vector2(line.outline.round_radius(p, line.edge_radius) - line.outline.round_radius(on_line, line.edge_radius), p.y - model.tier_base_y(line.tier_id) - on_line.y).length()


## The line through `hit` itself, for rings away from the border lines.
## Null too near the middle of the top for a ring to make sense.
static func line_through(hit: CakePicker.Hit, model: CakeModel, half: float, route: Route = null) -> Line:
	var p: Vector3 = hit.cake_position
	var on: TierData = model.tier_by_id(hit.tier_id)
	var outline := TierOutline.of_tier(on)
	var r: float = outline.round_radius(p, on.radius if on != null else 1.0)
	var height: float = p.y - model.tier_base_y(hit.tier_id)
	var curved: bool = route != null and route.is_curved()
	# How far down its swag the pointer is, so the swag passes through it.
	var swing: float = 0.0
	if curved:
		var probe := Line.new()
		probe.course = route.course
		probe.count = route.count
		swing = probe.swing(outline.turn_at(p))
	if hit.cake_normal.y > 0.6:
		if r <= half * 1.6:
			return null
		if not curved or hit.tier_id == CakeModel.BOARD_ID:
			return _top(on, r, height)
		var edge_at: float = on.radius - TierShape.get_shape(on.shape_id).edge_radius(on) * 0.7 if on != null else r
		return _bend(_top(on, clampf(r + route.wanted_drop(r, outline.girth) * swing, r, maxf(edge_at, r)), height), route, maxf(half * 1.5, _covered_radius(model, hit.tier_id) + half))
	var tier: TierData = model.tier_by_id(hit.tier_id)
	if tier == null:
		return null
	var line: Line = _side(tier, height)
	line.radius = maxf(r, tier.radius) if hit.kind != &"tier" else tier.radius
	# Keep to the straight part of the side.
	var edge: float = TierShape.get_shape(tier.shape_id).edge_radius(tier)
	var low: float = minf(half * 0.5, tier.height * 0.5)
	if curved:
		height += route.wanted_drop(line.radius, outline.girth) * swing
	line.height = clampf(height, low, maxf(tier.height - edge, tier.height * 0.5))
	line.at = line.height
	return _bend(line, route, low)


## How much of a tier's top is hidden under the tier standing on it.
static func _covered_radius(model: CakeModel, tier_id: int) -> float:
	for i in range(model.tiers.size() - 1):
		if model.tiers[i].id == tier_id:
			# (In the lower tier's round space: another outline may reach further.)
			var above: TierData = model.tiers[i + 1]
			var below := TierOutline.of_tier(model.tiers[i])
			var most: float = 0.0
			for k in range(32):
				var angle: float = TAU * float(k) / 32.0
				most = maxf(most, below.round_radius(TierOutline.of_tier(above).point(above.radius, angle, 0.0, above.radius), model.tiers[i].radius))
			return most
	return 0.0


## `hit` moved onto `line`, keeping its place round the cake. Within `snap`
## units of a swag's point it goes right onto the point (for the bows and
## rosettes that cover the joins).
static func moved_to(hit: CakePicker.Hit, line: Line, model: CakeModel, spin_root: Node3D, snap: float = 0.0) -> CakePicker.Hit:
	var angle: float = line.turn_at(hit.cake_position)
	if snap > 0.0 and line.is_curved():
		var goal: float = line.nearest_point(angle)
		if absf(angle_difference(angle, goal)) * line.radius * line.outline.girth < snap:
			angle = goal
	var out := CakePicker.Hit.new()
	out.kind = hit.kind
	out.item_id = hit.item_id
	out.ray_origin = hit.ray_origin
	out.ray_direction = hit.ray_direction
	out.tier_id = line.tier_id
	out.local_position = line.point(angle)
	out.cake_position = out.local_position + Vector3(0.0, model.tier_base_y(line.tier_id), 0.0)
	out.cake_normal = line.normal(angle)
	out.world_position = spin_root.global_transform * out.cake_position
	out.world_normal = (spin_root.global_transform.basis * out.cake_normal).normalized()
	return out


## Samples for a whole ring: {points, normals, pressures, spacing}. The spacing
## is nudged so a whole number of shapes fits and the last sits right beside
## the first; along swags every swag gets the same number.
static func ring(line: Line, start_angle: float, way: float, recipe: TipDefinition, size: float, spacing: float) -> Dictionary:
	var parts: int = line.count if line.is_curved() else 1
	var segments: int = maxi(ceili(line.length() / (size * 0.25)), 48)
	segments = ceili(float(segments) / float(parts)) * parts
	if line.is_curved():
		start_angle = line.nearest_point(start_angle)
	# Length of the way round as the builder measures it, chord by chord.
	var around: float = 0.0
	var previous: Vector3 = line.point(start_angle)
	for i in range(1, segments + 1):
		var next: Vector3 = line.point(start_angle + way * TAU * float(i) / float(segments))
		around += previous.distance_to(next)
		previous = next
	var covered: float = around
	var is_stamp: bool = recipe.behavior == TipDefinition.Behavior.STAMP
	if is_stamp or recipe.pattern != null:
		var each: float = (recipe.stamp_spacing if is_stamp else recipe.pattern.wave_length) * size
		var pair: int = recipe.stamp.repeats_every() if is_stamp else 1
		var count: int = maxi(roundi(around / (each * spacing) / float(pair)) * pair, maxi(pair, 3 if pair == 1 else 4))
		var in_part: int = roundi(around / (each * spacing) / float(parts))
		if parts > 1 and in_part >= 3:
			if in_part * parts % pair != 0:
				in_part += 1
			count = in_part * parts
		spacing = around / float(count) / each
		if is_stamp:
			# Stop just after the last one, before the first would come again.
			covered = around * (float(count) - 0.7) / float(count)
	var points := PackedVector3Array([line.point(start_angle)])
	var normals := PackedVector3Array([line.normal(start_angle)])
	var pressures := PackedFloat32Array([line.pressure(start_angle)])
	var gone: float = 0.0
	for i in range(1, segments + 1):
		var angle: float = start_angle + way * TAU * float(i) / float(segments)
		var point: Vector3 = line.point(angle)
		var step: float = points[points.size() - 1].distance_to(point)
		var last: bool = gone + step > covered
		if last:
			point = points[points.size() - 1].lerp(point, (covered - gone) / step)
		points.append(point)
		normals.append(line.normal(angle))
		pressures.append(line.pressure(angle))
		gone += step
		if last:
			break
	return {"points": points, "normals": normals, "pressures": pressures, "spacing": spacing}


## The same place on the cake, `turn` radians further round.
static func turned(points: PackedVector3Array, turn: float) -> PackedVector3Array:
	return Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * points
