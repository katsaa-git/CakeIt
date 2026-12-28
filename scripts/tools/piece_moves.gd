class_name PieceMoves
extends RefCounted
## The sums behind moving, turning and resizing a placed decoration. All of
## it works on plain data (in the tier's own frame), so it is easy to test.

## Smallest and largest a piece can be made, compared with its built size.
const MIN_SIZE: float = 0.35
const MAX_SIZE: float = 2.6
## A little past lying on its side.
const MAX_TILT: float = deg_to_rad(95.0)


## Ribbons and drips go round a tier instead of sitting at one spot.
static func goes_round(definition: DecorationDefinition) -> bool:
	return definition.placement == DecorationDefinition.Placement.RIM or definition.placement == DecorationDefinition.Placement.BAND


static func can_resize(definition: DecorationDefinition) -> bool:
	return definition.placement != DecorationDefinition.Placement.RIM


static func can_recolor(definition: DecorationDefinition) -> bool:
	return definition.takes_mix()


## The surface direction to sit on at a hit. Piping is bumpy; a piece set
## down on it follows the cake underneath instead of every ridge.
static func calm_normal(hit: CakePicker.Hit, model: CakeModel) -> Vector3:
	match hit.kind:
		&"stroke":
			return tier_normal(hit.local_position, model.tier_by_id(hit.tier_id))
		&"decoration":
			return hit.rest_normal
	return hit.cake_normal.normalized()


## Out of the tier at a point on or near it: up on top, sideways on its side.
static func tier_normal(local: Vector3, tier: TierData) -> Vector3:
	if tier == null or local.y > tier.height - 0.02:
		return Vector3.UP
	return TierOutline.of_tier(tier).outward(atan2(local.z, local.x))


## `basis` carried from a spot facing `from` to one facing `to`, without any
## turning of its own: round the side, what was upright stays upright.
static func carried(basis: Basis, from: Vector3, to: Vector3) -> Basis:
	var a: Vector3 = from.normalized()
	var b: Vector3 = to.normalized()
	if a.dot(b) > 0.99999:
		return basis
	if a.dot(b) < -0.9999:
		return Basis(TubeBuilder.any_perpendicular(a), PI) * basis
	return Basis(Quaternion(a, b)) * basis


## How far a piece's foot sits under the surface.
static func sink(definition: DecorationDefinition, size: float) -> float:
	return definition.sink * definition.radius() * size


## How far under the surface a piece's own origin goes: its sink, less what a
## tilted piece is raised so its low side rests on the surface, not in it.
static func depth(definition: DecorationDefinition, seed_value: int, basis: Basis, normal: Vector3) -> float:
	var size: float = basis.get_scale().y
	var under: float = sink(definition, size)
	var up: Vector3 = normal.normalized()
	if goes_round(definition) or basis.y.normalized().dot(up) > 0.9998:
		return under
	var low: float = INF
	var level: float = INF
	for point in _outermost(definition, definition.variant_for(seed_value)):
		low = minf(low, (basis * point).dot(up))
		level = minf(level, point.y * size)
	return under if low == INF else under - maxf(level - low, 0.0) * 0.88


static var _outer: Dictionary = {}


## A shape's outermost points in 26 directions: enough to rest it on a table.
static func _outermost(definition: DecorationDefinition, variant: int) -> PackedVector3Array:
	var key: String = "%s/%d" % [definition.id, variant]
	if _outer.has(key):
		return _outer[key]
	var out := PackedVector3Array()
	var verts: PackedVector3Array = definition.arrays(variant).verts
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var way := Vector3(x, y, z)
				if way == Vector3.ZERO or verts.is_empty():
					continue
				var best: Vector3 = verts[0]
				for point in verts:
					if point.dot(way) > best.dot(way):
						best = point
				out.append(best)
	_outer[key] = out
	return out


## `basis` leaned by `angle` toward the direction `toward` along the surface.
static func tilted(basis: Basis, normal: Vector3, toward: Vector3, angle: float) -> Basis:
	var axis: Vector3 = normal.cross(toward)
	if axis.length_squared() < 1e-8:
		return basis
	var turned: Basis = Basis(axis.normalized(), angle) * basis
	var before: float = basis.y.angle_to(normal)
	var after: float = turned.y.angle_to(normal)
	return turned if after <= MAX_TILT or after < before else basis


static func size_of(piece: DecorationData) -> float:
	return piece.transform.basis.get_scale().y


## Turns a piece on the spot (radians, anticlockwise seen from outside); a
## ribbon or drip slides round its tier.
## A leaning piece turns about `normal`, so it leans the other way.
static func turn(piece: DecorationData, definition: DecorationDefinition, angle: float, normal: Vector3 = Vector3.ZERO) -> void:
	if goes_round(definition):
		for i in range(piece.path.size()):
			piece.path[i] -= angle
	elif normal == Vector3.ZERO:
		piece.transform.basis = piece.transform.basis * Basis(Vector3.UP, angle)
	else:
		piece.transform.basis = Basis(normal.normalized(), angle) * piece.transform.basis


## Makes a piece `factor` times bigger, still sitting on the surface.
static func resize(piece: DecorationData, definition: DecorationDefinition, factor: float, normal: Vector3, tier: TierData) -> void:
	if not can_resize(definition):
		return
	var old: float = size_of(piece)
	var size: float = clampf(old * factor, MIN_SIZE, MAX_SIZE)
	factor = size / maxf(old, 0.0001)
	var deep: float = depth(definition, piece.rng_seed, piece.transform.basis, normal)
	piece.transform.basis = piece.transform.basis.scaled(Vector3.ONE * factor)
	if goes_round(definition):
		# A ribbon along the base or the top edge keeps touching it.
		var half: float = definition.radius()
		var y: float = piece.transform.origin.y
		if tier != null:
			if absf(y - half * old) < 0.01:
				y = half * size
			elif absf(y - (tier.height - half * old)) < 0.01:
				y = tier.height - half * size
			y = clampf(y, minf(half * size, tier.height * 0.5), maxf(tier.height - half * size, tier.height * 0.5))
		piece.transform.origin.y = y
		return
	piece.transform.origin -= normal.normalized() * (depth(definition, piece.rng_seed, piece.transform.basis, normal) - deep)


## Where a ribbon pressed at height `y` goes: snapped down onto the base or
## up to the top edge when close, otherwise right there.
static func band_height(definition: DecorationDefinition, tier: TierData, y: float, size: float) -> float:
	var half: float = definition.radius() * size
	if y < half * 2.4:
		return half
	if y > tier.height - half * 2.0:
		return tier.height - half
	return y
