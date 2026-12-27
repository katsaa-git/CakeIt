class_name PetalShape
extends RefCounted
## One petal (or leaf), described by a few numbers and turned into a smooth
## sheet. Every flower is made of these: thin ones for fresh flowers, thick
## ones with a rounded edge for flowers piped from icing.
##
## The petal grows from `foot_radius` out from the flower's middle. Its length
## is a curve that starts at the elevation `rise_from` (0 = lying flat, PI/2 =
## straight up) and ends at `rise_to`; `roll` bends its lip back at the end.
## All lengths are in units of `size`.

## Turns the numbers below into game units.
var size: float = 0.1
var length: float = 1.0
## Half the width at its widest.
var half: float = 0.4
## Width at the foot, as a part of the full width.
var foot: float = 0.4
## How far up the sides run before the tip rounds off (0..1).
var belly: float = 0.5
## The tip's outline, (1 - s^tip_a)^(1 / tip_b): 2, 2 is round, 1, 1 a point.
var tip_a: float = 2.2
var tip_b: float = 2.0
## A dip (or, below 0, a little point) in the middle of the tip.
var notch: float = 0.0
var notch_width: float = 0.22
## Small teeth along the tip: how deep and how many.
var teeth: float = 0.0
var teeth_count: float = 5.0

var foot_radius: float = 0.1
var foot_height: float = 0.0
var rise_from: float = 0.4
var rise_to: float = 0.4
## Above 1 the bend comes late, below 1 early.
var bend: float = 1.0
var roll: float = 0.0
var roll_from: float = 0.6
## 1 = wrapped round the flower's middle, 0 = flat across.
var wrap: float = 0.0
## Hollow like a spoon (up at the sides), and how far the sides curl back.
var cup: float = 0.0
var curl: float = 0.0
## A soft fold (or, below 0, a rib) down the middle.
var crease: float = 0.0
var ruffle: float = 0.0
var ruffle_count: float = 3.0
var phase: float = 0.0
var twist: float = 0.0
## Little gathers across the petal, as icing makes when the hand stops and goes.
var folds: float = 0.0
## One side in, the other out, so neighbours overlap like roof tiles.
var lean: float = 0.0
## 0 = a single sheet seen from both sides, more = a solid slab of icing.
var thickness: float = 0.0
var rows: int = 7
var columns: int = 8

## What the shader draws on it (FlowerSkin.Kind) and how deep in the flower it
## sits: 0 outside, 1 in the heart.
var skin: int = 1
var depth: float = 0.0
## Colours at the foot and at the tip; alpha is how much of the piece's own
## colour they take.
var foot_color: Color = Color.WHITE
var tip_color: Color = Color.WHITE
## Where the first turns into the second.
var blend_from: float = 0.0
var blend_to: float = 0.5

const STEPS: int = 20

var _radial := PackedFloat32Array()
var _height := PackedFloat32Array()
var _rise := PackedFloat32Array()
# What one column of points shares: each depends only on how far across it is.
var _cup_here: float = 0.0
var _curl_here: float = 0.0
var _crease_here: float = 0.0
var _ruffle_here: float = 0.0


## Adds the petal, pointing `angle` round the flower, moved by `xform`.
func add(out: MeshArrays, angle: float, xform: Transform3D = Transform3D.IDENTITY) -> void:
	_walk()
	var turn: Basis = xform.basis * Basis(Vector3.UP, -angle)
	var across: int = columns + 1
	var points := PackedVector3Array()
	points.resize((rows + 1) * across)
	var places := PackedVector2Array()
	places.resize(points.size())
	for j in range(across):
		# Columns gather at the sides and rows at the tip, where the outline turns.
		var s: float = sin((float(j) / float(columns) - 0.5) * PI)
		var reach: float = _reach(s)
		_cup_here = cup * s * s
		_curl_here = curl * s * s * s * s
		_crease_here = crease * exp(-s * s * 14.0)
		_ruffle_here = ruffle * (sin(s * ruffle_count * PI * 0.5 + phase) + 0.5 * sin(s * ruffle_count * 2.7 + phase * 1.7))
		for i in range(rows + 1):
			var t: float = float(i) / float(rows)
			var v: float = lerpf(t, sin(t * PI * 0.5), 0.6) * reach
			points[i * across + j] = _point(s, v)
			places[i * across + j] = Vector2(s, v)
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(rows + 1):
		for j in range(across):
			var along: Vector3 = points[mini(i + 1, rows) * across + j] - points[maxi(i - 1, 0) * across + j]
			var side: Vector3 = points[i * across + mini(j + 1, columns)] - points[i * across + maxi(j - 1, 0)]
			normals[i * across + j] = side.cross(along).normalized()
	# What both faces of a thick petal share.
	var skins := PackedVector2Array()
	skins.resize(points.size())
	var tints := PackedColorArray()
	tints.resize(points.size())
	var level: float = float(clampi(roundi(depth * 15.0), 0, 15))
	for k in range(points.size()):
		var spot: Vector2 = places[k]
		tints[k] = foot_color.lerp(tip_color, smoothstep(blend_from, blend_to, spot.y))
		skins[k] = FlowerSkin.chart(skin, Vector2(spot.x * 0.5 + 0.5, spot.y), level)
	# How thick each column and each row is, from full to nothing at the edge.
	var thick_column := PackedFloat32Array()
	for j in range(across):
		thick_column.append(sqrt(maxf(1.0 - pow(absf(places[j].x), 5.0), 0.0)))
	var thick_row := PackedFloat32Array()
	for i in range(rows + 1):
		thick_row.append(sqrt(maxf(1.0 - pow(float(i) / float(rows), 7.0), 0.0)))
	var sides: int = 1 if thickness <= 0.0 else 2
	for face in range(sides):
		var flip: float = 1.0 if face == 0 else -1.0
		var start: int = out.vertex_count()
		for i in range(rows + 1):
			for j in range(across):
				var k: int = i * across + j
				var place: Vector2 = places[k]
				var p: Vector3 = points[k]
				var n: Vector3 = normals[k] * flip
				if thickness > 0.0:
					# Thick at the foot, thinner toward a soft, rounded edge.
					var edge: float = thick_column[j] * thick_row[i]
					p += n * thickness * size * 0.5 * edge * (1.0 - 0.45 * place.y)
					var rim: float = clampf(1.0 - edge * 1.15, 0.0, 1.0)
					if rim > 0.0:
						var inner: Vector3 = points[maxi(i - 1, 0) * across + clampi(j, 1, columns - 1)]
						var away: Vector3 = points[k] - inner
						away -= normals[k] * away.dot(normals[k])
						if away.length_squared() > 1e-14:
							n = n.lerp(away.normalized(), rim).normalized()
				out.add_vertex(xform.origin + turn * p, (turn * n).normalized(), tints[k], skins[k])
		for i in range(rows):
			for j in range(columns):
				var a: int = start + i * across + j
				var c2: int = a + across
				if face == 1:
					out.add_triangle(a, a + 1, c2)
					out.add_triangle(a + 1, c2 + 1, c2)
				else:
					out.add_triangle(a, c2, a + 1)
					out.add_triangle(a + 1, c2, c2 + 1)


## Walks the middle line once, so each point can look its place up.
func _walk() -> void:
	_radial.resize(STEPS + 1)
	_height.resize(STEPS + 1)
	_rise.resize(STEPS + 1)
	var r: float = foot_radius
	var y: float = foot_height
	for k in range(STEPS + 1):
		var v: float = float(k) / float(STEPS)
		var back: float = clampf((v - roll_from) / maxf(1.0 - roll_from, 0.01), 0.0, 1.0)
		var angle: float = lerpf(rise_from, rise_to, pow(v, bend)) - roll * back * back
		_radial[k] = r
		_height[k] = y
		_rise[k] = angle
		r += cos(angle) * length / float(STEPS)
		y += sin(angle) * length / float(STEPS)


func _reach(s: float) -> float:
	var top: float = pow(maxf(1.0 - pow(absf(s), tip_a), 0.0), 1.0 / tip_b)
	var end: float = belly + (1.0 - belly) * top
	end -= notch * exp(-s * s / (notch_width * notch_width)) * 0.5
	end -= teeth * (0.5 + 0.5 * cos(s * teeth_count * PI + phase)) * (1.0 - s * s * s * s)
	return end


func _point(s: float, v: float) -> Vector3:
	var at: float = clampf(v, 0.0, 1.0) * float(STEPS)
	var k: int = mini(int(at), STEPS - 1)
	var f: float = at - float(k)
	var r: float = lerpf(_radial[k], _radial[k + 1], f)
	var y: float = lerpf(_height[k], _height[k + 1], f)
	var angle: float = lerpf(_rise[k], _rise[k + 1], f)
	var wide: float = half * lerpf(foot, 1.0, sin(minf(v / belly, 1.0) * PI * 0.5))
	var x: float = s * wide
	# How far this point is lifted off the middle line, square to it.
	var lift: float = (_cup_here - _curl_here * v) * wide
	if crease != 0.0:
		lift -= _crease_here * sin(PI * minf(v * 1.1, 1.0))
	lift += twist * s * v * wide
	if ruffle > 0.0:
		lift += _ruffle_here * v * v * (0.35 + 0.65 * smoothstep(0.35, 1.0, v))
	if folds > 0.0:
		lift += folds * sin(v * 38.0 - absf(s) * 5.0) * sin(PI * v) * smoothstep(0.05, 0.4, absf(s))
	r += -sin(angle) * lift + lean * s
	y += cos(angle) * lift
	var z: float = x
	if wrap > 0.0:
		var bow: float = maxf(r, 0.03) / wrap
		var a: float = clampf(x / bow, -2.6, 2.6)
		z = sin(a) * bow
		r -= (1.0 - cos(a)) * bow
	return Vector3(r, y, z) * size
