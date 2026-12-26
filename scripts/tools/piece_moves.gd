class_name PieceMoves
extends RefCounted
## The sums behind moving, turning and resizing a placed decoration. All of
## it works on plain data (in the tier's own frame), so it is easy to test.

## Smallest and largest a piece can be made, compared with its built size.
const MIN_SIZE: float = 0.35
const MAX_SIZE: float = 2.6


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
	if hit.kind != &"stroke":
		return hit.cake_normal.normalized()
	var tier: TierData = model.tier_by_id(hit.tier_id)
	if tier == null or hit.local_position.y > tier.height - 0.02:
		return Vector3.UP
	return Vector3(hit.local_position.x, 0.0, hit.local_position.z).normalized()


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


static func size_of(piece: DecorationData) -> float:
	return piece.transform.basis.get_scale().y


## Turns a piece on the spot (radians, anticlockwise seen from outside); a
## ribbon or drip slides round its tier.
static func turn(piece: DecorationData, definition: DecorationDefinition, angle: float) -> void:
	if goes_round(definition):
		for i in range(piece.path.size()):
			piece.path[i] -= angle
	else:
		piece.transform.basis = piece.transform.basis * Basis(Vector3.UP, angle)


## Makes a piece `factor` times bigger, still sitting on the surface.
static func resize(piece: DecorationData, definition: DecorationDefinition, factor: float, normal: Vector3, tier: TierData) -> void:
	if not can_resize(definition):
		return
	var old: float = size_of(piece)
	var size: float = clampf(old * factor, MIN_SIZE, MAX_SIZE)
	factor = size / maxf(old, 0.0001)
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
	piece.transform.origin -= normal.normalized() * (sink(definition, size) - sink(definition, old))


## Where a ribbon pressed at height `y` goes: snapped down onto the base or
## up to the top edge when close, otherwise right there.
static func band_height(definition: DecorationDefinition, tier: TierData, y: float, size: float) -> float:
	var half: float = definition.radius() * size
	if y < half * 2.4:
		return half
	if y > tier.height - half * 2.0:
		return tier.height - half
	return y
