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


## A circle round one tier: on its side at height `at`, or on its top at
## distance `at` from the middle.
class Line extends RefCounted:
	var tier_id: int = 0
	var on_top: bool = false
	var at: float = 0.0
	## Distance from the cake's middle, and height above the tier's bottom.
	var radius: float = 1.0
	var height: float = 0.0

	func point(angle: float) -> Vector3:
		return Vector3(cos(angle) * radius, height, sin(angle) * radius)

	func normal(angle: float) -> Vector3:
		return Vector3.UP if on_top else Vector3(cos(angle), 0.0, sin(angle))

	func same_as(other: Line) -> bool:
		return other != null and tier_id == other.tier_id and on_top == other.on_top and is_equal_approx(at, other.at) and is_equal_approx(radius, other.radius)


static func _side(tier: TierData, y: float) -> Line:
	var line := Line.new()
	line.tier_id = tier.id
	line.at = y
	line.radius = tier.radius
	line.height = y
	return line


static func _top(tier_id: int, r: float, height: float) -> Line:
	var line := Line.new()
	line.tier_id = tier_id
	line.on_top = true
	line.at = r
	line.radius = r
	line.height = height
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
static func lines_for(tier: TierData, recipe: TipDefinition, size: float, spacing: float) -> Array[Line]:
	var half: float = half_width(recipe, size, spacing)
	var edge: float = TierShape.get_shape(tier.shape_id).edge_radius(tier)
	# Lace hangs from its line instead of sitting across it.
	var hangs: bool = recipe.stamp is ScallopStamp and recipe.behavior == TipDefinition.Behavior.STAMP
	var out: Array[Line] = []
	var base: float = minf(half * 0.95, tier.height * 0.5)
	out.append(_side(tier, base))
	var under_edge: float = tier.height - edge - (size * 0.5 if hangs else half * 0.8)
	if under_edge > base + size:
		out.append(_side(tier, under_edge))
	var top: float = tier.radius - edge * 0.7 - half * 0.85
	if top > half:
		out.append(_top(tier.id, top, tier.height))
	return out


## The border line near `hit`, or null. `held` is the line already being piped
## along: it is only let go when the pointer clearly leaves it.
static func find(hit: CakePicker.Hit, model: CakeModel, recipe: TipDefinition, size: float, spacing: float, held: Line = null) -> Line:
	var pull: float = maxf(size * PULL, MIN_PULL)
	if held != null and _distance(hit, model, held) < pull * HOLD:
		return held
	if hit.kind != &"tier" and hit.kind != &"board":
		# On top of other piping or decorations the hand is free.
		return null
	var best: Line = null
	var nearest: float = pull
	for tier in model.tiers:
		for line in lines_for(tier, recipe, size, spacing):
			var distance: float = _distance(hit, model, line)
			if distance < nearest:
				nearest = distance
				best = line
	return best


## Distance from the hit to the nearest point of a line.
static func _distance(hit: CakePicker.Hit, model: CakeModel, line: Line) -> float:
	var p: Vector3 = hit.cake_position
	return Vector2(Vector2(p.x, p.z).length() - line.radius, p.y - model.tier_base_y(line.tier_id) - line.height).length()


## The circle through `hit` itself, for rings away from the border lines.
## Null too near the middle of the top for a ring to make sense.
static func line_through(hit: CakePicker.Hit, model: CakeModel, half: float) -> Line:
	var p: Vector3 = hit.cake_position
	var r: float = Vector2(p.x, p.z).length()
	var height: float = p.y - model.tier_base_y(hit.tier_id)
	if hit.cake_normal.y > 0.6:
		return _top(hit.tier_id, r, height) if r > half * 1.6 else null
	var tier: TierData = model.tier_by_id(hit.tier_id)
	if tier == null:
		return null
	var line: Line = _side(tier, height)
	line.radius = maxf(r, tier.radius) if hit.kind != &"tier" else tier.radius
	# Keep to the straight part of the side.
	var edge: float = TierShape.get_shape(tier.shape_id).edge_radius(tier)
	line.height = clampf(height, minf(half * 0.5, tier.height * 0.5), maxf(tier.height - edge, tier.height * 0.5))
	line.at = line.height
	return line


## `hit` moved onto `line`, keeping its place round the cake.
static func moved_to(hit: CakePicker.Hit, line: Line, model: CakeModel, spin_root: Node3D) -> CakePicker.Hit:
	var angle: float = atan2(hit.cake_position.z, hit.cake_position.x)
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


## Samples for a whole ring: {points, normals, spacing}. The spacing is nudged
## so a whole number of shapes fits and the last sits right beside the first.
static func ring(line: Line, start_angle: float, way: float, recipe: TipDefinition, size: float, spacing: float) -> Dictionary:
	var segments: int = maxi(ceili(TAU * line.radius / (size * 0.25)), 48)
	# Length of the way round as the builder measures it, chord by chord.
	var around: float = float(segments) * 2.0 * line.radius * sin(PI / float(segments))
	var covered: float = 1.0
	var is_stamp: bool = recipe.behavior == TipDefinition.Behavior.STAMP
	if is_stamp or recipe.pattern != null:
		var each: float = (recipe.stamp_spacing if is_stamp else recipe.pattern.wave_length) * size
		var pair: int = recipe.stamp.repeats_every() if is_stamp else 1
		var count: int = maxi(roundi(around / (each * spacing) / float(pair)) * pair, maxi(pair, 3 if pair == 1 else 4))
		spacing = around / float(count) / each
		if is_stamp:
			# Stop just after the last one, before the first would come again.
			covered = (float(count) - 0.7) / float(count)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in range(segments + 1):
		var t: float = minf(float(i) / float(segments), covered)
		var angle: float = start_angle + way * TAU * t
		points.append(line.point(angle))
		normals.append(line.normal(angle))
		if t >= covered:
			break
	return {"points": points, "normals": normals, "spacing": spacing}
