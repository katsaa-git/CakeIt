@tool
class_name PetalProfile
extends TipProfile
## A petal tip: a teardrop-shaped opening held at a slant, thick and round at
## the end touching the cake, thin at the end that stands out. A ruffle is the
## same opening with `frill` above 0: its thin edge waves back and forth as
## the line goes along (the tip's wave_amplitude and wave_length). The petal
## curves over as it rises, so it stands up instead of lying like tape.

## How steeply the petal stands up from the cake, in degrees.
@export_range(0.0, 85.0) var tilt_degrees: float = 55.0
## From the thick end to the thin end, in tip radii.
@export_range(0.8, 3.0) var length: float = 1.9
## Radius of the round thick end, in tip radii.
@export_range(0.1, 0.6) var thick_end: float = 0.3
## Radius of the thin end, in tip radii.
@export_range(0.01, 0.2) var thin_end: float = 0.035
## How far the petal curls over toward its thin edge, in degrees.
@export_range(0.0, 120.0) var curl_degrees: float = 0.0
## How much deeper in colour the fold by the thick end is.
@export_range(0.0, 1.0) var fold_shade: float = 0.0
## How much of the thin edge waves for ruffles (0 = a plain petal).
@export_range(0.0, 1.0) var frill: float = 0.0


## The petal's middle line at `s` (0 thick end, 1 thin end): [point, direction].
func _spine(s: float) -> Array:
	var start: float = deg_to_rad(tilt_degrees + curl_degrees * 0.5)
	var bend: float = -deg_to_rad(curl_degrees)
	var foot: Vector2 = -Vector2(cos(deg_to_rad(tilt_degrees)), sin(deg_to_rad(tilt_degrees))) * length * 0.32
	var a: float = start + bend * s
	var along: Vector2
	if absf(bend) < 0.001:
		along = Vector2(cos(start), sin(start)) * s
	else:
		along = Vector2(sin(a) - sin(start), cos(start) - cos(a)) / bend
	return [foot + along * length, Vector2(cos(a), sin(a))]


func _width(s: float) -> float:
	return lerpf(thick_end, thin_end, pow(s, 0.85))


## The outline, with how far up the petal each point sits (x, y, s).
func _outline(count: int) -> PackedVector3Array:
	var side_count: int = maxi(int(count * 0.34), 3)
	var thin_cap: int = maxi(int(count * 0.1), 3)
	var thick_cap: int = maxi(count - side_count * 2 - thin_cap, 4)
	var loop := PackedVector3Array()
	for k in range(side_count):
		_add_side(loop, float(k) / float(side_count), 1.0)
	var tip: Array = _spine(1.0)
	for k in range(thin_cap):
		var angle: float = PI * 0.5 - PI * float(k) / float(thin_cap)
		_add_cap(loop, tip, angle, thin_end, 1.0)
	for k in range(side_count):
		_add_side(loop, 1.0 - float(k) / float(side_count), -1.0)
	var foot: Array = _spine(0.0)
	for k in range(thick_cap):
		var angle: float = -PI * 0.5 - PI * float(k) / float(thick_cap)
		_add_cap(loop, foot, angle, thick_end, 0.0)
	return loop


func _add_side(loop: PackedVector3Array, s: float, side: float) -> void:
	var spine: Array = _spine(s)
	var d: Vector2 = spine[1]
	var p: Vector2 = spine[0] + Vector2(-d.y, d.x) * _width(s) * side
	loop.append(Vector3(p.x, p.y, s))


func _add_cap(loop: PackedVector3Array, spine: Array, angle: float, size: float, s: float) -> void:
	var d: Vector2 = spine[1]
	var p: Vector2 = spine[0] + (d * cos(angle) + Vector2(-d.y, d.x) * sin(angle)) * size
	loop.append(Vector3(p.x, p.y, s))


func make_loop(count: int) -> PackedVector2Array:
	var loop := PackedVector2Array()
	for p in _outline(count):
		loop.append(Vector2(p.x, p.y))
	# The outline runs clockwise; ProfileShape wants the opposite.
	return counter_clockwise(loop)


func build() -> ProfileShape:
	var outline: PackedVector3Array = _outline(sides)
	var loop: PackedVector2Array = make_loop(sides)
	var turned: bool = loop[0] != Vector2(outline[0].x, outline[0].y)
	var count: int = outline.size()
	var wave := PackedVector2Array()
	var heights := PackedFloat32Array()
	for j in range(count):
		var s: float = outline[count - 1 - j if turned else j].z
		heights.append(s)
		if frill > 0.0:
			# The thick end stays put on the cake; the thin edge swings from
			# side to side and dips a little: soft fabric folds.
			var d: Vector2 = _spine(s)[1]
			wave.append((Vector2(-d.y, d.x) * 0.95 + d * 0.3) * smoothstep(0.1, 1.0, s) * frill)
	var shape: ProfileShape = ProfileShape.from_points(loop, wave)
	for j in range(count):
		shape.shade[j] = clampf(shape.shade[j] + fold_shade * pow(1.0 - heights[j], 1.5), 0.0, 1.0)
	return shape
