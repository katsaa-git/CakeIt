@tool
class_name BowBuilder
extends DecorationBuilder
## A bow made from a flat ribbon: two plump loops gathered at a little knot,
## and two tails trailing down. Used for fondant bows and for the bow on a
## satin ribbon. The bow's front faces +Y and its top is +Z.

## Loop tip to loop tip, in game units (0.42 = 4.2 cm).
@export_range(0.1, 1.5) var span: float = 0.42
## Ribbon width, in game units.
@export_range(0.02, 0.4) var band: float = 0.1
## Ribbon thickness, in game units.
@export_range(0.003, 0.05) var thickness: float = 0.012
@export var tails: bool = true


func build() -> MeshArrays:
	return make(span, band, thickness, TINTABLE, tails)


func radius() -> float:
	return span * 0.5


## A flat band cross-section: x across the ribbon (-1..1), y its thickness
## as a fraction of the half-width, gently domed like satin.
static func band_profile(ratio: float, count: int = 14) -> ProfileShape:
	var loop := PackedVector2Array()
	for j in range(count):
		var a: float = TAU * float(j) / float(count)
		var c: float = cos(a)
		var s: float = sin(a)
		var x: float = signf(c) * pow(absf(c), 0.25)
		var y: float = signf(s) * pow(absf(s), 0.6) * ratio * (1.0 - 0.25 * x * x)
		loop.append(Vector2(x, y))
	return ProfileShape.from_points(TipProfile.counter_clockwise(loop))


static func make(bow_span: float, bow_band: float, bow_thickness: float, color: Color, with_tails: bool = true) -> MeshArrays:
	var out := MeshArrays.new()
	var half: float = bow_span * 0.5
	var puff: float = bow_span * 0.3
	var wide: float = bow_band * 0.5
	var knot_y: float = puff * 0.34 + bow_thickness
	var paint: Callable = func(u: float, v: float) -> Color:
		# Deeper where the ribbon is gathered into the knot.
		var gathered: float = pow(absf(v * 2.0 - 1.0), 6.0)
		var edge: float = smoothstep(0.86, 0.95, absf(u * 2.0 - 1.0)) * 0.05
		var shade: float = 1.0 - 0.3 * gathered - edge
		return Color(color.r * shade, color.g * shade, color.b * shade, color.a)
	for side in [-1.0, 1.0]:
		# A loop: out along the bottom, round, and back over the top. The band
		# widens away from the knot and folds into pleats close to it.
		var loop: Callable = func(u: float, v: float) -> Vector3:
			var s: float = u * 2.0 - 1.0
			var theta: float = TAU * v
			var away: float = sin(PI * clampf(v, 0.0, 1.0))
			var open: float = pow(away, 0.65)
			var x: float = half * 0.5 * (1.0 - cos(theta))
			var y: float = knot_y - sin(theta) * puff * (0.28 if theta < PI else 0.66) * open + puff * 0.1 * away
			var across: float = s * wide * lerpf(0.42, 1.12, open)
			var pleat: float = cos(s * 8.0) * wide * 0.16 * (1.0 - open) + s * s * wide * 0.12 * open
			return Vector3(side * (x + s * s * wide * -0.12 * open), y + pleat, across + bow_span * 0.07 * away)
		if side > 0.0:
			add_petal(out, 26, 8, loop, paint, paint, bow_thickness)
		else:
			add_petal(out, 26, 8, func(u: float, v: float) -> Vector3: return loop.call(1.0 - u, v), paint, paint, bow_thickness)
	if with_tails:
		for side in [-1.0, 1.0]:
			var tail: Callable = func(u: float, v: float) -> Vector3:
				var s: float = (u * 2.0 - 1.0) * side
				# Cut to a swallowtail, with a slow ripple down its length.
				var t: float = v * (1.0 - 0.15 * (1.0 - absf(s)) * smoothstep(0.6, 1.0, v))
				var open: float = smoothstep(0.0, 0.45, t)
				var x: float = side * bow_span * (0.02 + 0.3 * t + 0.05 * sin(t * PI))
				var y: float = bow_thickness * 1.4 + knot_y * 0.8 * (1.0 - smoothstep(0.0, 0.5, t)) + bow_span * 0.022 * (1.0 - cos(t * TAU * 1.3)) + cos(s * 7.0) * wide * 0.14 * (1.0 - open)
				return Vector3(x + side * s * wide * lerpf(0.4, 1.05, open) * 0.94, y, -bow_span * 0.62 * t + s * wide * 0.34 * open)
			add_petal(out, 16, 8, tail, func(u: float, v: float) -> Color: return paint.call(u, 0.5 - v * 0.5), paint, bow_thickness)
	# The knot: a short band wrapped round the middle, creased where it pulls.
	add_surface(out, 14, 16, func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var t: float = v * 2.0 - 1.0
		var swell: float = pow(maxf(1.0 - pow(absf(t), 3.5), 0.0), 0.45)
		var crease: float = 1.0 - 0.07 * (0.5 + 0.5 * cos(t * 9.0 + sin(a) * 1.2)) * swell
		return Vector3(cos(a) * bow_band * 0.36 * swell * crease, knot_y + sin(a) * puff * 0.42 * swell * crease, t * bow_band * 0.52),
		func(_u: float, v: float) -> Color:
			var shade: float = 1.0 - 0.16 * pow(absf(v * 2.0 - 1.0), 3.0)
			return Color(color.r * shade, color.g * shade, color.b * shade, color.a), Callable(), true)
	return out
