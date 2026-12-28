class_name ClusterLayer
extends RefCounted
## Lays a cluster along a drag, a bunch at a time, the way a decorator builds
## one: the big flowers or fruit first, smaller ones beside them, leaves
## tucked in underneath all round, then berries and buds nestled on top where
## they really touch the pieces below. Works in one tier's own frame.

const TRIES: int = 9
## Neighbours of the same layer may overlap this much (1 = only touch).
const CLOSE: float = 0.8

var mix: ClusterMix
var size: float = 1.0
var tier_id: int = 0
var rng: RandomNumberGenerator
## Finds the cake under a point: (point, normal) -> [point, normal, rest_id],
## or an empty array if there is nothing to lie on there.
var ground: Callable
## Makes a number for a new piece.
var new_id: Callable
## Colours to use for the flowers instead of their own (a picked mix).
var palette := PackedColorArray()

## Everything laid so far, with its middle, radius and layer.
var pieces: Array[DecorationData] = []
var _spots := PackedVector3Array()
var _reaches := PackedFloat32Array()
var _layers := PackedInt32Array()
var _last := Vector3.INF
var _along := Vector3.ZERO


func step() -> float:
	return mix.width * size * 0.85


## The pointer is at `point` now. Returns the new pieces.
func advance(point: Vector3, normal: Vector3) -> Array[DecorationData]:
	var first: bool = _last == Vector3.INF
	if not first and _last.distance_to(point) < step():
		return []
	if not first:
		_along = (point - _last).normalized()
	_last = point
	var before: int = pieces.size()
	_bunch(point, normal, first)
	return pieces.slice(before)


func _bunch(center: Vector3, n: Vector3, first: bool) -> void:
	var t: Vector3 = _along - n * _along.dot(n)
	if t.length_squared() < 0.001:
		t = TubeBuilder.any_perpendicular(n).rotated(n, rng.randf() * TAU)
	t = t.normalized()
	var s: Vector3 = n.cross(t)
	var wide: float = mix.width * size
	var began: int = pieces.size()
	for i in range(3 if first else 2):
		_try(ClusterMember.Role.FOCAL, center, n, t, s, wide * 0.6, 0)
	for i in range(4):
		_try(ClusterMember.Role.FILL, center, n, t, s, wide * 0.9, 0)
	# Leaves under the outer edge of what was just laid.
	var base: int = pieces.size()
	for i in range(began, base):
		for k in range(2):
			if rng.randf() < 0.85:
				_leaf(i, center, n, t)
	# One more on top of the middle, resting on the ones below.
	if rng.randf() < 0.8:
		_try(ClusterMember.Role.FILL, center, n, t, s, wide * 0.3, 1)
	for i in range(4):
		_try(ClusterMember.Role.SMALL, center, n, t, s, wide * 0.95, 1)


func _pick(role: ClusterMember.Role) -> ClusterMember:
	var choice: Array[ClusterMember] = mix.with_role(role)
	var total: float = 0.0
	for member in choice:
		total += member.weight
	var at: float = rng.randf() * total
	for member in choice:
		at -= member.weight
		if at <= 0.0:
			return member
	return choice.back() if not choice.is_empty() else null


func _try(role: ClusterMember.Role, center: Vector3, n: Vector3, t: Vector3, s: Vector3, wide: float, layer: int) -> void:
	var member: ClusterMember = _pick(role)
	if member == null:
		return
	var reach: float = member.reach * size * rng.randf_range(0.88, 1.12)
	if layer == 1 and role == ClusterMember.Role.FILL:
		reach *= 0.85
	for attempt in range(TRIES):
		var a: float = rng.randf() * TAU
		var d: float = sqrt(rng.randf()) * wide
		var p: Vector3 = center + (t * cos(a) + s * sin(a)) * d
		if not _fits(p, n, reach, layer):
			continue
		if layer == 1 and _hides_a_face(p, n, reach):
			continue
		var landing: Array = _land(p, n, layer == 1)
		if landing.is_empty():
			continue
		if layer == 1 and role == ClusterMember.Role.FILL and int(landing[2]) == 0:
			continue
		var out: Vector3 = p - center
		out -= t * out.dot(t) * 0.6
		var lean: float = deg_to_rad(36.0) * clampf(out.length() / maxf(mix.width * size, 0.01), 0.0, 1.0) if layer == 0 else 0.0
		_put(member, landing, out, lean, rng.randf() * TAU, reach, layer, p)
		return


func _fits(p: Vector3, n: Vector3, reach: float, layer: int) -> bool:
	for i in range(_spots.size() - 1, maxi(_spots.size() - 60, 0) - 1, -1):
		if _layers[i] != layer:
			continue
		var away: Vector3 = _spots[i] - p
		away -= n * away.dot(n)
		if away.length() < (_reaches[i] + reach) * CLOSE:
			return false
	return true


## True if a piece on top at `p` would sit right on the face of a big one.
func _hides_a_face(p: Vector3, n: Vector3, reach: float) -> bool:
	for i in range(_spots.size() - 1, maxi(_spots.size() - 60, 0) - 1, -1):
		if _layers[i] != 0:
			continue
		var away: Vector3 = _spots[i] - p
		# (Fruit and sweets have no face to hide: they pile up.)
		var category: StringName = (Content.decoration(pieces[i].def_id) as DecorationDefinition).category
		var flower: bool = category == &"flowers" or category == &"icing_flowers"
		if (away - n * away.dot(n)).length() < (_reaches[i] * 0.6 + reach * 0.28 if flower else _reaches[i] * 0.4):
			return true
	return false


func _leaf(under: int, center: Vector3, n: Vector3, t: Vector3) -> void:
	var member: ClusterMember = _pick(ClusterMember.Role.LEAF)
	if member == null:
		return
	var out: Vector3 = _spots[under] - center
	out -= n * out.dot(n)
	out -= t * out.dot(t) * 0.7
	if out.length() < 0.01:
		out = n.cross(t) * (1.0 if rng.randf() < 0.5 else -1.0)
	out = out.normalized().rotated(n, rng.randf_range(-1.1, 1.1))
	var reach: float = member.reach * size * rng.randf_range(0.85, 1.15)
	var p: Vector3 = _spots[under] + out * (_reaches[under] * 0.72 + reach * 0.35)
	if not _fits(p, n, reach * 0.55, 2):
		return
	for i in range(_spots.size() - 1, maxi(_spots.size() - 60, 0) - 1, -1):
		# Never across another flower's face.
		var away: Vector3 = _spots[i] - p
		if i != under and _layers[i] == 0 and (away - n * away.dot(n)).length() < _reaches[i] + reach * 0.2:
			return
	var landing: Array = _land(p, n, false)
	if not landing.is_empty():
		_put(member, landing, -out, deg_to_rad(rng.randf_range(3.0, 13.0)), NAN, reach, 2, p)


## The cake under `p`, or (with `on_pieces`) the first piece on the way down.
func _land(p: Vector3, n: Vector3, on_pieces: bool) -> Array:
	var landing: Array = ground.call(p, n)
	if landing.is_empty() or (landing[0] as Vector3).distance_to(p) > 0.22:
		return []
	if not on_pieces:
		return landing
	var from: Vector3 = p + n * 0.6
	var best: float = ((landing[0] as Vector3) - from).dot(-n)
	for i in range(pieces.size() - 1, maxi(pieces.size() - 60, 0) - 1, -1):
		var away: Vector3 = _spots[i] - p
		if _layers[i] == 2 or (away - n * away.dot(n)).length() > _reaches[i] * 1.3:
			continue
		var piece: DecorationData = pieces[i]
		var inverse: Transform3D = piece.transform.affine_inverse()
		var definition := Content.decoration(piece.def_id) as DecorationDefinition
		var met: Dictionary = PiecePicker.shape_of(definition, piece.rng_seed).intersect_ray(inverse * from, (inverse.basis * -n).normalized())
		if met.is_empty():
			continue
		var at: Vector3 = piece.transform * (met["position"] as Vector3)
		var far: float = (at - from).dot(-n)
		if far < best:
			best = far
			# A little into the petals, so it nestles instead of balancing.
			landing = [at, PiecePicker.resting_normal(piece, at, n)[1], piece.id]
	return landing


func _put(member: ClusterMember, landing: Array, toward: Vector3, lean: float, turn: float, reach: float, layer: int, spot: Vector3) -> void:
	var definition: DecorationDefinition = member.definition()
	var n: Vector3 = landing[1]
	var piece := DecorationData.new()
	piece.id = new_id.call()
	piece.def_id = definition.id
	piece.tier_id = tier_id
	piece.rng_seed = rng.randi()
	piece.rest_id = landing[2]
	var up: Vector3 = Vector3.UP if definition.align == DecorationDefinition.Align.UPRIGHT else n
	var forward: Vector3
	if is_nan(turn):
		# A leaf: its tip points out, its tip end raised.
		forward = -(toward - up * toward.dot(up)).normalized()
	else:
		forward = TubeBuilder.any_perpendicular(up).rotated(up, turn)
	var basis := Basis(up.cross(forward).normalized(), up, forward).orthonormalized()
	if lean > 0.0 and definition.align == DecorationDefinition.Align.SURFACE and toward.length() > 0.001:
		basis = PieceMoves.tilted(basis, n, (toward - n * toward.dot(n)).normalized(), lean)
	var box: Vector3 = definition.mesh(definition.variant_for(piece.rng_seed)).get_aabb().size
	basis = basis.scaled(Vector3.ONE * clampf(reach * 2.0 / maxf(maxf(box.x, box.z), 0.001), PieceMoves.MIN_SIZE, PieceMoves.MAX_SIZE))
	var deep: float = PieceMoves.depth(definition, piece.rng_seed, basis, n)
	if layer == 1:
		deep += minf(reach * 0.16, box.y * basis.get_scale().y * 0.2)
	piece.transform = Transform3D(basis, (landing[0] as Vector3) - n * deep)
	if not palette.is_empty() and member.role != ClusterMember.Role.LEAF and definition.takes_mix():
		piece.color = palette[rng.randi() % palette.size()]
	elif not member.colors.is_empty():
		piece.color = member.colors[rng.randi() % member.colors.size()]
	else:
		piece.color = definition.pick_color(Color(1.0, 0.97, 0.93), rng)
	pieces.append(piece)
	_spots.append(spot)
	_reaches.append(reach)
	_layers.append(layer)


## A sample for the shelf's picture: one bunch on a flat plate.
static func sample(for_mix: ClusterMix) -> Array[DecorationData]:
	var layer := ClusterLayer.new()
	layer.mix = for_mix
	layer.rng = RandomNumberGenerator.new()
	layer.rng.seed = 11
	var count: Array[int] = [0]
	layer.new_id = func() -> int:
		count[0] += 1
		return count[0]
	layer.ground = func(p: Vector3, _n: Vector3) -> Array: return [Vector3(p.x, 0.0, p.z), Vector3.UP, 0]
	for i in range(3):
		layer.advance(Vector3((float(i) - 1.0) * layer.step() * 1.01, 0.0, 0.0), Vector3.UP)
	return layer.pieces
