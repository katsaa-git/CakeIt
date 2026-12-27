@tool
class_name FreshFlowerBuilder
extends DecorationBuilder
## Fresh, edible flowers made of thin petals (PetalShape), drawn by
## flower.gdshader. `shape_seed` gives a different bloom of the same kind.

enum Kind { ROSE, PEONY, TULIP, DAISY, SUNFLOWER, FORGET_ME_NOT, PANSY, VIOLA, NASTURTIUM, BORAGE, CORNFLOWER, MARIGOLD, CHAMOMILE, ROSE_PETAL }

@export var kind: Kind = Kind.ROSE
## Radius of the open flower, in game units.
@export_range(0.02, 0.4) var size: float = 0.15
@export var shape_seed: int = 1

const LEAF_GREEN := Color(0.4, 0.58, 0.26, 0.0)
const GOLD := Color(0.99, 0.76, 0.16, 0.0)

## One ring per row, from the heart out: [petals, foot radius, length, half
## width, elevation at the foot, at the tip, how far the lip rolls back].
const ROSE: Array = [
	[2, 0.03, 0.78, 0.2, 1.52, 1.72, 0.0],
	[3, 0.06, 0.82, 0.26, 1.5, 1.66, 0.15],
	[3, 0.1, 0.84, 0.34, 1.44, 1.56, 0.5],
	[4, 0.14, 0.84, 0.4, 1.3, 1.42, 0.8],
	[5, 0.17, 0.84, 0.44, 1.02, 1.22, 1.1],
	[5, 0.18, 0.88, 0.5, 0.66, 0.94, 1.15],
	[6, 0.18, 0.94, 0.52, 0.3, 0.56, 1.0],
]
const PEONY: Array = [
	[5, 0.05, 0.6, 0.2, 1.45, 1.8, 0.0],
	[7, 0.1, 0.68, 0.23, 1.3, 1.85, 0.0],
	[9, 0.15, 0.76, 0.26, 1.05, 1.9, 0.1],
	[10, 0.18, 0.84, 0.29, 0.75, 1.75, 0.2],
	[10, 0.2, 0.9, 0.33, 0.45, 1.5, 0.35],
	[8, 0.2, 0.98, 0.45, 0.12, 0.95, 0.5],
]


func radius() -> float:
	return size


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 3571 + kind * 101
	match kind:
		Kind.ROSE:
			_ringed(out, rng, ROSE)
		Kind.PEONY:
			_ringed(out, rng, PEONY)
			_stamens(out, rng, 16, 0.16, 0.5, GOLD)
		Kind.TULIP:
			_tulip(out, rng)
		Kind.DAISY:
			_daisy(out, rng)
		Kind.CHAMOMILE:
			_chamomile(out, rng)
		Kind.SUNFLOWER:
			_sunflower(out, rng)
		Kind.FORGET_ME_NOT:
			_forget_me_not(out, rng)
		Kind.PANSY:
			_pansy(out, rng, false)
		Kind.VIOLA:
			_pansy(out, rng, true)
		Kind.NASTURTIUM:
			_nasturtium(out, rng)
		Kind.BORAGE:
			_borage(out, rng)
		Kind.CORNFLOWER:
			_cornflower(out, rng)
		Kind.MARIGOLD:
			_marigold(out, rng)
		Kind.ROSE_PETAL:
			_rose_petal(out, rng)
	return out


func _petal(rng: RandomNumberGenerator, length: float, half: float) -> PetalShape:
	var petal := PetalShape.new()
	petal.size = size
	petal.length = length * rng.randf_range(0.95, 1.05)
	petal.half = half * rng.randf_range(0.95, 1.06)
	petal.phase = rng.randf() * TAU
	petal.twist = rng.randf_range(-0.12, 0.12)
	return petal


## Rose and peony: rings of petals that wrap round the heart and overlap.
func _ringed(out: MeshArrays, rng: RandomNumberGenerator, rings: Array) -> void:
	var peony: bool = kind == Kind.PEONY
	# What the petals grow from; it closes the gaps at their feet.
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.36, 0.14), Vector2(0.2, 0.32), Vector2(0.0, 0.38)]), Color(0.93, 0.9, 0.86, 1.0), 14, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	for i in range(from, out.vertex_count()):
		out.uvs[i] = FlowerSkin.chart(FlowerSkin.Kind.PETAL, Vector2(out.uvs[i].x, 0.4), 8.0)
	var turn: float = rng.randf() * TAU
	for r in range(rings.size()):
		var ring: Array = rings[r]
		var outer: float = float(r) / float(rings.size() - 1)
		turn += PI / float(ring[0]) + rng.randf_range(-0.2, 0.2)
		for i in range(int(ring[0])):
			var petal: PetalShape = _petal(rng, ring[2], ring[3])
			petal.foot_radius = ring[1]
			petal.foot_height = 0.06 * (1.0 - outer) + 0.02
			petal.rise_from = float(ring[4]) + rng.randf_range(-0.05, 0.05)
			petal.rise_to = float(ring[5]) + rng.randf_range(-0.08, 0.08)
			petal.roll = float(ring[6]) * rng.randf_range(0.8, 1.25)
			petal.roll_from = 0.62
			petal.wrap = lerpf(1.0, 0.72, outer)
			petal.lean = 0.03 + 0.02 * outer
			petal.depth = pow(1.0 - outer, 0.8)
			petal.foot = 0.45
			petal.belly = 0.5
			petal.twist = rng.randf_range(-0.06, 0.06)
			petal.tip_color = Color(1.0, 1.0, 1.0, 0.9)
			petal.foot_color = Color(1.0, 0.98, 0.9, 1.0)
			petal.rows = 8
			petal.columns = 8 if outer < 0.5 else 11
			if peony:
				petal.ruffle = 0.05 - 0.02 * outer
				petal.ruffle_count = 4.0
				petal.notch = 0.16 * rng.randf_range(0.2, 1.2)
				petal.teeth = 0.02
				petal.teeth_count = 3.0
				petal.columns = 11
				petal.tip_color = Color(1.0, 1.0, 1.0, lerpf(0.7, 0.95, outer))
			else:
				petal.ruffle = 0.014 + 0.012 * outer
				petal.notch = -0.1 * outer
				petal.notch_width = 0.16
				petal.curl = 0.14 * outer
			petal.add(out, turn + TAU * float(i) / float(ring[0]) + rng.randf_range(-0.07, 0.07))


## Fine threads with a grain of pollen on each, filling the middle.
func _stamens(out: MeshArrays, rng: RandomNumberGenerator, count: int, reach: float, tall: float, color: Color) -> void:
	for k in range(count):
		var a: float = float(k) * 2.39996
		var d: float = sqrt((float(k) + 0.5) / float(count)) * reach
		var tip := Vector3(cos(a) * d, tall * rng.randf_range(0.88, 1.08), sin(a) * d) * size
		var from: int = out.vertex_count()
		add_tube(out, PackedVector3Array([Vector3(tip.x * 0.4, 0.02 * size, tip.z * 0.4), tip]), PackedFloat32Array([size * 0.012, size * 0.01]), Color(color.lightened(0.35), 0.0), 4)
		FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)
		_grain(out, tip, size * 0.032, color, Vector3(1.0, 1.4, 1.0))


func _grain(out: MeshArrays, at: Vector3, r: float, color: Color, squash: Vector3 = Vector3.ONE, level: float = 0.0, rings: int = 4, segments: int = 6) -> void:
	var from: int = out.vertex_count()
	add_sphere(out, at, r, Color(color, color.a), rings, segments, squash)
	FlowerSkin.paint(out, from, FlowerSkin.Kind.POLLEN, level)


## A dome of tiny florets in a sunflower spiral, `inner` in the middle and
## `outer` round the edge.
func _button(out: MeshArrays, rng: RandomNumberGenerator, r: float, base: float, dome: float, count: int, inner: Color, outer: Color) -> void:
	_grain(out, Vector3(0.0, base, 0.0) * size, r * size, inner.darkened(0.25), Vector3(1.0, dome, 1.0), 6.0, 6, 16)
	for k in range(count):
		var f: float = sqrt((float(k) + 0.5) / float(count))
		var a: float = float(k) * 2.39996
		var h: float = base + r * dome * sqrt(maxf(1.0 - f * f * 0.95, 0.0))
		var tone: Color = inner.lerp(outer, smoothstep(0.25, 0.8, f)).lightened(rng.randf_range(0.0, 0.12))
		var bead: float = r * 1.0 / sqrt(float(count)) * rng.randf_range(0.88, 1.08)
		_grain(out, Vector3(cos(a) * f * r * 0.97, h, sin(a) * f * r * 0.97) * size, bead * size, tone, Vector3(1.0, 1.25, 1.0), 0.0, 4, 6)


func _tulip(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var turn: float = rng.randf() * TAU
	for row in range(2):
		for i in range(3):
			var petal: PetalShape = _petal(rng, 1.72 if row == 0 else 1.78, 0.64)
			petal.foot_radius = 0.06 + 0.03 * float(row)
			petal.rise_from = 0.32
			petal.rise_to = 2.02 - 0.1 * float(row) + rng.randf_range(-0.05, 0.05)
			petal.bend = 0.62
			petal.wrap = 0.92
			petal.foot = 0.3
			petal.belly = 0.42
			petal.tip_a = 1.7
			petal.tip_b = 1.35
			petal.notch = -0.05
			petal.lean = 0.05
			petal.crease = 0.03
			petal.twist = 0.0
			petal.roll = 0.25 * float(row)
			petal.roll_from = 0.75
			petal.depth = 0.35 * (1.0 - float(row))
			petal.foot_color = Color(1.0, 0.94, 0.6, 0.45)
			petal.tip_color = Color(1.0, 1.0, 1.0, 0.95)
			petal.blend_to = 0.4
			petal.rows = 12
			petal.columns = 16
			petal.add(out, turn + TAU * (float(i) + 0.5 * float(row)) / 3.0)
	_stamens(out, rng, 6, 0.2, 0.7, Color(0.32, 0.22, 0.25, 0.0))


func _daisy(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var count: int = 17 + shape_seed % 3 * 2
	for row in range(2):
		for i in range(count - row * 3):
			var petal: PetalShape = _petal(rng, 0.78, 0.125)
			petal.foot_radius = 0.2
			petal.foot_height = 0.1 + 0.05 * float(row) + 0.015 * float(i % 2)
			petal.rise_from = 0.42 + 0.14 * float(row)
			petal.rise_to = rng.randf_range(-0.3, 0.02)
			petal.foot = 0.5
			petal.belly = 0.72
			petal.teeth = 0.05
			petal.teeth_count = 2.0
			petal.crease = 0.02
			petal.cup = -0.12
			petal.foot_color = Color(1.0, 0.97, 0.86, 0.9)
			petal.rows = 6
			petal.columns = 6
			petal.add(out, TAU * (float(i) + 0.5 * float(row) + rng.randf_range(-0.14, 0.14)) / float(count - row * 3))
	_button(out, rng, 0.25, 0.14, 0.5, 60, Color(0.93, 0.68, 0.12, 0.0), Color(1.0, 0.82, 0.24, 0.0))


func _chamomile(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(14):
		var petal: PetalShape = _petal(rng, 0.7, 0.155)
		petal.foot_radius = 0.24
		petal.foot_height = 0.3 + 0.015 * float(i % 2)
		petal.rise_from = 0.1
		petal.rise_to = rng.randf_range(-0.75, -0.3)
		petal.foot = 0.55
		petal.belly = 0.68
		petal.teeth = 0.04
		petal.teeth_count = 2.0
		petal.cup = -0.16
		petal.crease = 0.015
		petal.rows = 6
		petal.columns = 6
		petal.add(out, TAU * (float(i) + rng.randf_range(-0.14, 0.14)) / 14.0)
	_button(out, rng, 0.3, 0.26, 0.95, 60, Color(0.97, 0.78, 0.2, 0.0), Color(0.97, 0.7, 0.1, 0.0))
	_calyx(out, rng, 0.2, 0.28)


## A little green cup under a flower that stands off the cake.
func _calyx(out: MeshArrays, _rng: RandomNumberGenerator, r: float, tall: float) -> void:
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(r * 0.55, 0.0), Vector2(r * 0.8, tall * 0.4), Vector2(r * 1.3, tall)]) , LEAF_GREEN, 10, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)


func _sunflower(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for row in range(3):
		for i in range(15):
			var petal: PetalShape = _petal(rng, 0.6 - 0.03 * float(row), 0.13)
			petal.foot_radius = 0.38
			petal.foot_height = 0.05 + 0.05 * float(row)
			petal.rise_from = 0.25 + 0.2 * float(row)
			petal.rise_to = rng.randf_range(-0.15, 0.3) + 0.12 * float(row)
			petal.foot = 0.5
			petal.belly = 0.42
			petal.tip_a = 1.5
			petal.tip_b = 1.15
			petal.cup = 0.25
			petal.crease = 0.02
			petal.foot_color = Color(1.0, 0.72, 0.42, 1.0)
			petal.blend_to = 0.45
			petal.depth = 0.12 * float(2 - row)
			petal.rows = 6
			petal.columns = 6
			petal.add(out, TAU * (float(i) + float(row) / 3.0 + rng.randf_range(-0.15, 0.15)) / 15.0)
	_button(out, rng, 0.44, 0.1, 0.3, 130, Color(0.34, 0.27, 0.12, 0.0), Color(0.3, 0.15, 0.07, 0.0))


func _forget_me_not(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(5):
		var petal: PetalShape = _petal(rng, 0.8, 0.44)
		petal.foot_radius = 0.14
		petal.foot_height = 0.2 + 0.03 * float(i % 2)
		petal.rise_from = 0.4
		petal.rise_to = 0.0
		petal.foot = 0.4
		petal.belly = 0.42
		petal.cup = 0.14
		petal.notch = 0.08
		petal.foot_color = Color(1.0, 1.0, 0.98, 0.0)
		petal.blend_from = 0.1
		petal.blend_to = 0.32
		petal.rows = 5
		petal.columns = 6
		petal.add(out, TAU * (float(i) + rng.randf_range(-0.06, 0.06)) / 5.0)
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(0.2, 0.2), Vector2(0.21, 0.33), Vector2(0.13, 0.4), Vector2(0.06, 0.3), Vector2(0.0, 0.26)]), GOLD, 8, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)


## Pansy: two petals behind, two at the sides, a broad one in front, its face
## drawn by the shader. Violas are small and slim, purple over yellow.
func _pansy(out: MeshArrays, rng: RandomNumberGenerator, small: bool) -> void:
	# [angle, length, half width, height, face]
	var parts: Array = [
		[PI * 0.5 + 0.44, 1.06, 0.54, 0.05, false], [PI * 0.5 - 0.44, 1.03, 0.54, 0.09, false],
		[PI + 0.1, 0.84, 0.44, 0.14, true], [-0.1, 0.84, 0.44, 0.17, true],
		[-PI * 0.5, 0.92, 0.62, 0.21, true]]
	for k in range(parts.size()):
		var part: Array = parts[k]
		var petal: PetalShape = _petal(rng, part[1], float(part[2]) * (0.72 if small else 1.0))
		petal.foot_radius = 0.03
		petal.foot_height = part[3]
		petal.rise_from = 0.3
		petal.rise_to = rng.randf_range(-0.12, 0.06)
		petal.foot = 0.25
		petal.belly = 0.4 if not small else 0.5
		petal.cup = 0.05
		petal.ruffle = 0.035 if not small else 0.012
		petal.ruffle_count = 3.0
		petal.rows = 9
		petal.columns = 10
		petal.notch = 0.3 if k == 4 else 0.0
		petal.columns = 14 if k == 4 else 10
		petal.skin = FlowerSkin.Kind.PETAL
		petal.depth = 0.4 if k < 2 else 0.0
		if part[4]:
			petal.skin = FlowerSkin.Kind.VIOLA if small else FlowerSkin.Kind.PANSY
			petal.tip_color = Color(1.0, 1.0, 1.0, 0.85)
		if small and k >= 2:
			petal.foot_color = Color(1.0, 0.84, 0.24, 0.0)
			petal.tip_color = Color(1.0, 0.93, 0.62, 0.0) if k == 4 else Color(0.96, 0.9, 1.0, 0.45)
			petal.blend_to = 0.75
		petal.add(out, float(part[0]) + rng.randf_range(-0.06, 0.06))
	_grain(out, Vector3(0.0, 0.25, 0.0) * size, size * 0.055, Color(0.72, 0.78, 0.3, 0.0), Vector3(1.0, 0.7, 1.0), 0.0, 5, 8)


func _nasturtium(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(5):
		var petal: PetalShape = _petal(rng, 1.12, 0.52)
		petal.foot_radius = 0.05
		petal.foot_height = 0.02 + 0.02 * float(i % 2)
		petal.rise_from = 1.0
		petal.rise_to = rng.randf_range(-0.15, 0.1)
		petal.bend = 0.7
		petal.foot = 0.14
		petal.belly = 0.56
		petal.cup = 0.1
		petal.ruffle = 0.045
		petal.ruffle_count = 4.0
		petal.skin = FlowerSkin.Kind.NASTURTIUM
		petal.foot_color = Color(1.0, 0.86, 0.5, 1.0)
		petal.rows = 9
		petal.columns = 9
		petal.add(out, TAU * (float(i) + rng.randf_range(-0.08, 0.08)) / 5.0)
	_stamens(out, rng, 6, 0.12, 0.42, Color(0.98, 0.7, 0.2, 0.0))


## Borage: a sky-blue star with a dark cone of stamens, green in between.
func _borage(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		var sepal: PetalShape = _petal(rng, 0.8, 0.07)
		sepal.foot_radius = 0.1
		sepal.foot_height = 0.05
		sepal.rise_from = 0.25
		sepal.rise_to = 0.05
		sepal.belly = 0.3
		sepal.tip_a = 1.3
		sepal.tip_b = 1.0
		sepal.skin = FlowerSkin.Kind.LEAF
		sepal.foot_color = Color(0.4, 0.5, 0.3, 0.0)
		sepal.tip_color = Color(0.5, 0.42, 0.36, 0.0)
		sepal.rows = 5
		sepal.columns = 4
		sepal.add(out, a + PI / 5.0)
		var petal: PetalShape = _petal(rng, 0.92, 0.32)
		petal.foot_radius = 0.06
		petal.foot_height = 0.12
		petal.rise_from = 0.2
		petal.rise_to = -0.06
		petal.foot = 0.6
		petal.belly = 0.36
		petal.tip_a = 1.35
		petal.tip_b = 1.05
		petal.crease = 0.03
		petal.foot_color = Color(0.96, 0.97, 1.0, 0.1)
		petal.blend_from = 0.08
		petal.blend_to = 0.34
		petal.rows = 8
		petal.columns = 8
		petal.add(out, a + rng.randf_range(-0.05, 0.05))
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(0.15, 0.13), Vector2(0.16, 0.2), Vector2(0.1, 0.24)]), Color(0.98, 0.97, 1.0, 0.0), 10, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	add_lathe(out, PackedVector2Array([Vector2(0.095, 0.2), Vector2(0.085, 0.3), Vector2(0.03, 0.48), Vector2(0.0, 0.5)]), Color(0.17, 0.11, 0.24, 0.0), 8, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)


## Cornflower: a ring of flared, toothed trumpets round a purple tuft.
func _cornflower(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for row in range(2):
		var count: int = 9 if row == 0 else 7
		for i in range(count):
			var petal: PetalShape = _petal(rng, 0.92 if row == 0 else 0.7, 0.27)
			petal.foot_radius = 0.06
			petal.foot_height = 0.12 + 0.06 * float(row)
			petal.rise_from = 0.6 + 0.3 * float(row)
			petal.rise_to = rng.randf_range(0.1, 0.35) + 0.25 * float(row)
			petal.foot = 0.1
			petal.belly = 0.66
			petal.tip_b = 3.0
			petal.teeth = 0.24
			petal.teeth_count = 4.0
			petal.phase = PI
			petal.cup = 0.55
			petal.twist = rng.randf_range(-0.3, 0.3)
			petal.depth = 0.3 * float(row)
			petal.rows = 7
			petal.columns = 12
			petal.add(out, TAU * (float(i) + 0.5 * float(row) + rng.randf_range(-0.14, 0.14)) / float(count))
	for k in range(20):
		var a: float = float(k) * 2.39996
		var d: float = sqrt((float(k) + 0.5) / 20.0) * 0.26
		var foot := Vector3(cos(a) * 0.06, 0.12, sin(a) * 0.06) * size
		var tip := Vector3(cos(a) * d, 0.5 - d * 0.35 + rng.randf_range(-0.04, 0.05), sin(a) * d) * size
		var from: int = out.vertex_count()
		add_tube(out, PackedVector3Array([foot, tip]), PackedFloat32Array([size * 0.018, size * 0.014]), Color(0.5, 0.26, 0.6, 0.0), 4)
		FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)
		_grain(out, tip, size * 0.026, Color(0.86, 0.76, 0.92, 0.0), Vector3(1.0, 1.4, 1.0), 0.0, 3, 5)
	_calyx(out, rng, 0.14, 0.2)


func _marigold(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for row in range(4):
		var count: int = [20, 18, 15, 12][row]
		for i in range(count):
			var petal: PetalShape = _petal(rng, [0.8, 0.7, 0.56, 0.4][row], 0.115)
			petal.foot_radius = 0.2 - 0.02 * float(row)
			petal.foot_height = 0.06 + 0.05 * float(row)
			petal.rise_from = 0.3 + 0.24 * float(row)
			petal.rise_to = rng.randf_range(-0.12, 0.08) + 0.26 * float(row)
			petal.foot = 0.6
			petal.belly = 0.8
			petal.teeth = 0.07
			petal.teeth_count = 3.0
			petal.phase = 0.0
			petal.cup = -0.1
			petal.depth = 0.22 * float(row)
			petal.rows = 5
			petal.columns = 6
			petal.add(out, TAU * (float(i) + 0.5 * float(row % 2) + rng.randf_range(-0.16, 0.16)) / float(count))
	_button(out, rng, 0.2, 0.2, 0.45, 40, Color(0.78, 0.4, 0.08, 0.0), Color(0.96, 0.56, 0.08, 0.0))


## A single loose petal, lying on its back.
func _rose_petal(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var petal: PetalShape = _petal(rng, 1.9, 0.86)
	petal.foot_radius = -0.95
	petal.foot_height = 0.24
	petal.rise_from = -0.3
	petal.rise_to = rng.randf_range(0.4, 0.75)
	petal.foot = 0.3
	petal.belly = 0.55
	petal.cup = rng.randf_range(0.16, 0.34)
	petal.curl = rng.randf_range(0.0, 0.2)
	petal.notch = -0.08 if rng.randf() < 0.5 else 0.12
	petal.roll = rng.randf_range(0.0, 0.7)
	petal.ruffle = 0.03
	petal.foot_color = Color(1.0, 0.97, 0.82, 0.35)
	petal.blend_to = 0.3
	petal.rows = 7
	petal.columns = 8
	petal.add(out, 0.0)
