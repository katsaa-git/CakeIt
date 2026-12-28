class_name TierOutline
extends RefCounted
## The outline of a tier seen from above. Every shape is a round cake whose
## edge is drawn in or out: `spread` says how far, for every direction from
## the middle. All the tools think in the round cake ("round space") and come
## here to go to the real one and back, so a new shape is only a new curve.
##
## Two ways to say where something is round the cake:
##   angle  the real direction from the middle, atan2(z, x)
##   turn   how far along the edge it is, as if the edge were a circle: equal
##          turns are equal lengths of edge. On a round cake they are the same.
## They agree at the front (PI / 2), where swags start.
##
## Near the edge round space keeps true distances: 1 cm in from the edge is
## 1 cm in from the edge, all the way round.

const STEPS: int = 1024
const FRONT: float = PI * 0.5

static var _outlines: Dictionary = {}

var is_round: bool = true
## The furthest the edge gets from the middle, for a radius of 1.
var reach: float = 1.0
## Length of the edge compared with a circle's.
var girth: float = 1.0

## Per step of the angle (from -PI): distance to the edge, its slope, the turn.
var _spread := PackedFloat32Array()
var _slope := PackedFloat32Array()
var _turns := PackedFloat32Array()
## Per step of the turn (from -PI): the angle.
var _angles := PackedFloat32Array()
var _texture: ImageTexture


## Names for the tier shelf, in order.
const SHAPES: Array[StringName] = [&"round", &"square", &"heart"]


static func of(shape_id: StringName) -> TierOutline:
	if not _outlines.has(shape_id):
		_outlines[shape_id] = TierOutline.new(_curve(shape_id))
	return _outlines[shape_id]


static func of_tier(tier: TierData) -> TierOutline:
	return of(tier.shape_id if tier != null else &"round")


static func shut_down() -> void:
	_outlines.clear()


## The edge as a closed line of points (x, z), or empty for round.
static func _curve(shape_id: StringName) -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape_id:
		&"square":
			const HALF: float = 0.9
			const CORNER: float = 0.2
			for k in range(4):
				var middle := Vector2(HALF - CORNER, HALF - CORNER).rotated(PI * 0.5 * float(k))
				for i in range(33):
					points.append(middle + Vector2.from_angle(PI * 0.5 * (float(k) + float(i) / 32.0)) * CORNER)
			return _softened(points, 0.02)
		&"heart":
			# A square standing on its corner with a half circle on each upper
			# side. The point is at the front, toward the viewer.
			const SIDE: float = 1.2
			var out: float = SIDE * 0.5 / sqrt(2.0)
			points.append(Vector2(0.0, SIDE / sqrt(2.0)))
			for i in range(65):
				points.append(Vector2(-out, -out) + Vector2.from_angle(PI * 0.75 + PI * float(i) / 64.0) * SIDE * 0.5)
			for i in range(1, 65):
				points.append(Vector2(out, -out) + Vector2.from_angle(-PI * 0.75 + PI * float(i) / 64.0) * SIDE * 0.5)
			return _softened(points, 0.085)
	return points


## Rounds a line's corners: evenly spaced points, each blended with those
## within `soft` of it.
static func _softened(line: PackedVector2Array, soft: float) -> PackedVector2Array:
	var even: PackedVector2Array = DecorationBuilder.even_loop(line, 2048)
	var count: int = even.size()
	var step: float = even[0].distance_to(even[1])
	var reach_steps: int = maxi(int(soft * 2.5 / step), 1)
	var out := PackedVector2Array()
	out.resize(count)
	for i in range(count):
		var sum := Vector2.ZERO
		var weight: float = 0.0
		for k in range(-reach_steps, reach_steps + 1):
			var w: float = exp(-0.5 * pow(float(k) * step / soft, 2.0))
			sum += even[posmod(i + k, count)] * w
			weight += w
		out[i] = sum / weight
	return out


func _init(line: PackedVector2Array = PackedVector2Array()) -> void:
	if line.is_empty():
		return
	is_round = false
	var count: int = line.size()
	var way: float = 1.0 if line[0].cross(line[1]) > 0.0 else -1.0
	# Where the ray at -PI crosses the line.
	var first: int = 0
	for i in range(count):
		var a: float = line[i].angle()
		var b: float = line[posmod(i + int(way), count)].angle()
		if a > PI * 0.5 and b < -PI * 0.5:
			first = i
			break
	_spread.resize(STEPS)
	var at: int = first
	for i in range(STEPS):
		var angle: float = -PI + TAU * (float(i) + 0.5) / float(STEPS)
		var ray := Vector2.from_angle(angle)
		for tries in range(count):
			var p: Vector2 = line[posmod(at, count)]
			var q: Vector2 = line[posmod(at + int(way), count)]
			var side_p: float = ray.cross(p)
			var side_q: float = ray.cross(q)
			if side_p <= 0.0 and side_q > 0.0 and p.dot(ray) > 0.0:
				_spread[i] = p.lerp(q, side_p / (side_p - side_q)).length()
				break
			at += int(way)
		reach = maxf(reach, _spread[i]) if i > 0 else _spread[0]
	_slope.resize(STEPS)
	var length: float = 0.0
	var gone := PackedFloat32Array()
	for i in range(STEPS):
		_slope[i] = (_spread[(i + 1) % STEPS] - _spread[posmod(i - 1, STEPS)]) / (2.0 * TAU / float(STEPS))
		var each: float = Vector2(_spread[i], _slope[i]).length() * TAU / float(STEPS)
		gone.append(length + each * 0.5)
		length += each
	girth = length / TAU
	# Turns: along the edge, meeting the angle at the front.
	_turns.resize(STEPS)
	for i in range(STEPS):
		_turns[i] = gone[i] / length * TAU
	var front: float = _read(_turns, FRONT, false)
	for i in range(STEPS):
		_turns[i] += FRONT - front
	_angles.resize(STEPS)
	at = 0
	for i in range(STEPS):
		var turn: float = -PI + TAU * (float(i) + 0.5) / float(STEPS)
		# (The table of turns, continued a round to either side.)
		at = -STEPS
		var low: int = -STEPS
		var high: int = STEPS * 2
		while high - low > 1:
			var middle: int = (low + high) / 2
			if _turn_at_step(middle) <= turn:
				low = middle
			else:
				high = middle
		var share: float = (turn - _turn_at_step(low)) / maxf(_turn_at_step(low + 1) - _turn_at_step(low), 1e-6)
		_angles[i] = -PI + TAU * (float(low) + 0.5 + share) / float(STEPS)


func _turn_at_step(i: int) -> float:
	return _turns[posmod(i, STEPS)] + TAU * floorf(float(i) / float(STEPS))


## A table read at an angle; `growing` tables gain a full turn each round.
func _read(table: PackedFloat32Array, angle: float, growing: bool) -> float:
	var x: float = (angle + PI) / TAU * float(STEPS) - 0.5
	var i: int = floori(x)
	var share: float = x - float(i)
	var a: float = table[posmod(i, STEPS)]
	var b: float = table[posmod(i + 1, STEPS)]
	if growing:
		a += TAU * floorf(float(i) / float(STEPS))
		b += TAU * floorf(float(i + 1) / float(STEPS))
	return lerpf(a, b, share)


# --- Along the edge ---------------------------------------------------------------

## Distance from the middle to the edge at an angle, for a radius of 1.
func spread(angle: float) -> float:
	return 1.0 if is_round else _read(_spread, angle, false)


## How much further apart the ray and the edge's own direction are: 1 / cos.
func _slant(angle: float) -> Vector2:
	var f: float = _read(_spread, angle, false)
	return Vector2(f, Vector2(f, _read(_slope, angle, false)).length() / f)


## Straight out of the side at an angle.
func outward(angle: float) -> Vector3:
	var c: float = cos(angle)
	var s: float = sin(angle)
	if is_round:
		return Vector3(c, 0.0, s)
	var f: float = _read(_spread, angle, false)
	var g: float = _read(_slope, angle, false)
	return Vector3(f * c + g * s, 0.0, f * s - g * c).normalized()


func turn_of(angle: float) -> float:
	return angle if is_round else _read(_turns, angle, true)


func angle_of(turn: float) -> float:
	return turn if is_round else _read(_angles, turn, true)


## The turn a point is at.
func turn_at(p: Vector3) -> float:
	return turn_of(atan2(p.z, p.x))


## How strongly the edge bends at an angle, looked at over `width` units
## (1 / radius; 0 where it is straight, below 0 where it bends inward).
func bend(angle: float, radius: float, width: float) -> float:
	if is_round:
		return 1.0 / radius
	var half: float = width * 0.5 / (radius * girth)
	var turn: float = turn_of(angle)
	var a: Vector3 = outward(angle_of(turn - half))
	var b: Vector3 = outward(angle_of(turn + half))
	return wrapf(atan2(b.z, b.x) - atan2(a.z, a.x), -PI, PI) / width


# --- Round space and back -----------------------------------------------------------

## Distance from the middle in round space.
func round_radius(p: Vector3, radius: float) -> float:
	var r: float = Vector2(p.x, p.z).length()
	if is_round or r < 1e-6:
		return r
	var e: Vector2 = _slant(atan2(p.z, p.x))
	var inside: float = e.x - r / radius
	var x: float = inside / e.y
	if inside > 0.0:
		x = 2.0 * inside / (e.y + sqrt(maxf(e.y * e.y + 4.0 * (e.x - e.y) * inside, 0.0)))
	return radius * (1.0 - minf(x, 1.0))


## The real distance from the middle, from the one in round space.
func real_radius(r: float, angle: float, radius: float) -> float:
	if is_round:
		return r
	var e: Vector2 = _slant(angle)
	var x: float = 1.0 - r / radius
	return radius * maxf(e.x - e.y * x - ((e.x - e.y) * x * x if x > 0.0 else 0.0), 0.0)


func to_round(p: Vector3, radius: float) -> Vector3:
	var r: float = Vector2(p.x, p.z).length()
	if is_round or r < 1e-6:
		return p
	var share: float = round_radius(p, radius) / r
	return Vector3(p.x * share, p.y, p.z * share)


## The real point at an angle, `r` from the middle in round space.
func point(r: float, angle: float, y: float, radius: float) -> Vector3:
	var real: float = real_radius(r, angle, radius)
	return Vector3(cos(angle) * real, y, sin(angle) * real)


## A direction in the round cake (at `angle`) as it is on the real one.
func direction(out_part: float, up_part: float, angle: float) -> Vector3:
	return outward(angle) * out_part + Vector3(0.0, up_part, 0.0)


## Turns a round mesh into this shape. Its columns are spread evenly along
## the edge.
func reshape(arrays: MeshArrays, radius: float) -> void:
	if is_round:
		return
	for i in range(arrays.verts.size()):
		var v: Vector3 = arrays.verts[i]
		var n: Vector3 = arrays.normals[i]
		var r: float = Vector2(v.x, v.z).length()
		if r < 1e-6:
			continue
		var angle: float = angle_of(atan2(v.z, v.x))
		arrays.verts[i] = point(r, angle, v.y, radius)
		arrays.normals[i] = direction((n.x * v.x + n.z * v.z) / r, n.y, angle).normalized()


# --- Round the cake ------------------------------------------------------------------

## How far a point's surroundings turn when it is carried from one angle to
## another at `r` (round space): with the edge near it, less near the middle.
func swing(from_angle: float, to_angle: float, r: float, radius: float) -> float:
	var a: Vector3 = outward(from_angle)
	var b: Vector3 = outward(to_angle)
	var edge: float = wrapf(atan2(a.z, a.x) - atan2(b.z, b.x), -PI, PI)
	if is_round:
		return edge
	var plain: float = wrapf(from_angle - to_angle, -PI, PI)
	return plain + wrapf(edge - plain, -PI, PI) * smoothstep(0.35, 0.85, r / radius)


## Carries a place on the tier `around` radians round it (the way
## Basis(UP, around) does on a round one), keeping its distance to the edge.
func carried(at: Transform3D, around: float, radius: float) -> Transform3D:
	if is_round:
		return Transform3D(Basis(Vector3.UP, around), Vector3.ZERO) * at
	var p: Vector3 = at.origin
	var r: float = round_radius(p, radius)
	var from_angle: float = atan2(p.z, p.x)
	var to_angle: float = angle_of(turn_of(from_angle) - around)
	return Transform3D(Basis(Vector3.UP, swing(from_angle, to_angle, r, radius)) * at.basis, point(r, to_angle, p.y, radius))


# --- For the shaders ------------------------------------------------------------------

## Per angle: distance to the edge, its slope, the way round along the edge
## (all for a radius of 1), and the reach (0 for round).
func image() -> Image:
	var numbers := PackedFloat32Array()
	for i in range(STEPS):
		numbers.append_array([1.0, 0.0, -PI + TAU * (float(i) + 0.5) / float(STEPS), 0.0] if is_round else [_spread[i], _slope[i], _turns[i] * girth, reach])
	return Image.create_from_data(STEPS, 1, false, Image.FORMAT_RGBAF, numbers.to_byte_array())


func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(image())
	return _texture
