@tool
class_name RibbonProfile
extends TipProfile
## Basketweave / ribbon tip: a flat band, smooth underneath with fine ridges
## on top. Short bars side by side make a woven basket; long lines make
## ribbons and bows.

## Band thickness, as a fraction of its half-width.
@export_range(0.1, 0.6) var thickness: float = 0.26
## Number of ridges across the top.
@export_range(0, 8) var ridges: int = 4
## Ridge depth, as a fraction of the half-width.
@export_range(0.0, 0.2) var ridge_depth: float = 0.05
## Size of the band's round corners, as a fraction of its thickness.
@export_range(0.05, 0.5) var corner: float = 0.4


func make_loop(count: int) -> PackedVector2Array:
	var bottom: float = -thickness * 0.35
	var top: float = thickness * 0.65
	var r: float = thickness * corner
	var loop := PackedVector2Array()
	const TURN: int = 4
	# Underside, left to right, with its corners.
	for k in range(TURN):
		var a: float = PI + PI * 0.5 * float(k) / float(TURN - 1)
		loop.append(Vector2(-1.0 + r, bottom + r) + Vector2(cos(a), sin(a)) * r)
	for k in range(TURN):
		var a: float = -PI * 0.5 + PI * 0.5 * float(k) / float(TURN - 1)
		loop.append(Vector2(1.0 - r, bottom + r) + Vector2(cos(a), sin(a)) * r)
	# Over the top, right to left: broad round ridges with soft valleys. The
	# points are spread evenly, so every ridge is drawn as round as the next.
	var across: int = maxi(count - TURN * 2, 8)
	for k in range(across + 1):
		var x: float = 1.0 - 2.0 * float(k) / float(across)
		var y: float = top
		if ridges > 0:
			# Both edges are crests, so the grooves stay clear of the corners.
			var ridge: float = absf(cos((x + 1.0) * 0.5 * PI * float(ridges)))
			y -= ridge_depth * (1.0 - pow(ridge, 0.6))
		var edge: float = clampf((absf(x) - (1.0 - r)) / r, 0.0, 1.0)
		y -= r * (1.0 - sqrt(maxf(1.0 - edge * edge, 0.0)))
		loop.append(Vector2(x, y))
	return counter_clockwise(loop)
