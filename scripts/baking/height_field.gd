class_name HeightField
extends RefCounted
## Something soft lying in a round shape: batter running level in a tin, or
## cream being spread over a layer. A grid of heights over a disc, and a round
## mesh that follows it.

const CELLS: int = 34
const RINGS: int = 15
const SPOKES: int = 56

var radius: float
## Half the grid's width: a little wider than the disc, so that every cell of
## it has neighbours to run to.
var _span: float
var heights := PackedFloat32Array()

var _inside := PackedByteArray()
var _inside_count: int = 0
var _back: PackedFloat32Array


func _init(new_radius: float) -> void:
	radius = new_radius
	_span = radius * 1.09
	heights.resize(CELLS * CELLS)
	_inside.resize(CELLS * CELLS)
	for j in range(CELLS):
		for i in range(CELLS):
			if place(i, j).length() <= radius * 1.035:
				_inside[j * CELLS + i] = 1
				_inside_count += 1


func place(i: int, j: int) -> Vector2:
	return (Vector2(i, j) / float(CELLS - 1) * 2.0 - Vector2.ONE) * _span


func fill(height: float) -> void:
	heights.fill(height)


## A soft heap: `amount` is added at `at` and fades out over `reach`.
func add(at: Vector2, amount: float, reach: float) -> void:
	var box: Rect2i = _around(at, reach * 2.2)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var index: int = j * CELLS + i
			if _inside[index] == 1:
				heights[index] += amount * exp(-place(i, j).distance_squared_to(at) / (reach * reach))


## Spreads towards `goal` under a spatula `reach` wide, leaving a faint ridge.
func spread(at: Vector2, goal: float, reach: float, strength: float) -> void:
	var box: Rect2i = _around(at, reach * 1.25)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var index: int = j * CELLS + i
			if _inside[index] == 0:
				continue
			var d: float = place(i, j).distance_to(at)
			var under: float = 1.0 - smoothstep(reach * 0.75, reach * 1.2, d)
			var ridge: float = goal * 0.22 * exp(-pow((d - reach) / (reach * 0.2), 2.0)) if heights[index] > goal * 0.4 else 0.0
			heights[index] = lerpf(heights[index], goal + ridge, under * strength)


## The cells within `reach` of a place.
func _around(at: Vector2, reach: float) -> Rect2i:
	var step: float = _span * 2.0 / float(CELLS - 1)
	var low := Vector2i(((at - Vector2.ONE * (reach - _span)) / step).floor()).clampi(0, CELLS)
	var high := Vector2i(((at + Vector2.ONE * (reach + _span)) / step).ceil() + Vector2.ONE).clampi(0, CELLS)
	return Rect2i(low, high - low)


## Runs level by itself. `flow` 0..0.24 is how runny it is.
func settle(flow: float) -> void:
	_back = heights.duplicate()
	for j in range(1, CELLS - 1):
		for i in range(1, CELLS - 1):
			var index: int = j * CELLS + i
			if _inside[index] == 0:
				continue
			var here: float = _back[index]
			var change: float = 0.0
			for next: int in [index - 1, index + 1, index - CELLS, index + CELLS]:
				if _inside[next] == 1:
					change += _back[next] - here
			heights[index] = here + change * flow


func average() -> float:
	var sum: float = 0.0
	for i in range(heights.size()):
		if _inside[i] == 1:
			sum += heights[i]
	return sum / float(_inside_count)


## How much of the disc is at least this high, 0 to 1.
func covered(height: float) -> float:
	var count: int = 0
	for i in range(heights.size()):
		if _inside[i] == 1 and heights[i] >= height:
			count += 1
	return float(count) / float(_inside_count)


func at(p: Vector2) -> float:
	var g: Vector2 = ((p / _span + Vector2.ONE) * 0.5 * float(CELLS - 1)).clampf(0.0, float(CELLS) - 1.001)
	var i: int = int(g.x)
	var j: int = int(g.y)
	var f := Vector2(g.x - float(i), g.y - float(j))
	var k: int = j * CELLS + i
	return lerpf(lerpf(heights[k], heights[k + 1], f.x), lerpf(heights[k + CELLS], heights[k + CELLS + 1], f.x), f.y)


## The surface as a mesh. `skirt`: a rounded edge that comes down to the
## ground (cream lying on a cake; batter in a tin needs none).
func build(mesh: ArrayMesh, color: Color, skirt: bool) -> void:
	var out := MeshArrays.new()
	var last: int = RINGS + (2 if skirt else 0)
	for ring in range(last + 1):
		var r: float = radius * minf(float(ring) / float(RINGS), 1.0)
		for k in range(SPOKES + 1):
			var a: float = TAU * float(k) / float(SPOKES)
			var out_way := Vector2(cos(a), sin(a))
			var p: Vector2 = out_way * r
			var h: float = at(p * 0.985)
			var e: float = radius * 0.03
			var normal := Vector3(at(p * 0.985 - Vector2(e, 0.0)) - at(p * 0.985 + Vector2(e, 0.0)), 2.0 * e, at(p * 0.985 - Vector2(0.0, e)) - at(p * 0.985 + Vector2(0.0, e))).normalized()
			var point := Vector3(p.x, h, p.y)
			if skirt and ring >= RINGS:
				var side := Vector3(out_way.x, 0.0, out_way.y)
				var down: float = float(ring - RINGS + 1) / 3.0
				point += side * h * 0.45 * sin(down * PI * 0.5) - Vector3.UP * h * down
				normal = (side * down * 2.0 + Vector3.UP * (1.0 - down)).normalized()
			out.add_vertex(point, normal, color, Vector2(a, r))
	for ring in range(last):
		for k in range(SPOKES):
			var i: int = ring * (SPOKES + 1) + k
			var n: int = i + SPOKES + 1
			out.add_triangle(i, n, i + 1)
			out.add_triangle(i + 1, n, n + 1)
	out.commit_to(mesh)
