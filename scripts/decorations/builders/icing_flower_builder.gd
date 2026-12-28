@tool
class_name IcingFlowerBuilder
extends DecorationBuilder
## Flowers piped from buttercream on a flower nail and set on the cake: thick
## petals with soft, rounded edges (PetalShape with a thickness), drawn by
## icing.gdshader. `shape_seed` gives another one piped by the same hand.

enum Kind { ROSE, ROSEBUD, PEONY, RANUNCULUS, CARNATION, CHRYSANTHEMUM, HYDRANGEA, BLOSSOM, DAISY, LEAF, DAHLIA, PIPED_ROSE }

@export var kind: Kind = Kind.ROSE
## Radius of the flower (half the length of the leaf), in game units.
@export_range(0.02, 0.4) var size: float = 0.15
@export var shape_seed: int = 1

const GREEN := Color(0.52, 0.66, 0.36, 0.0)
const YELLOW := Color(0.99, 0.82, 0.32, 0.0)

## One ring per row, from the heart out: [petals, foot radius, length, half
## width, elevation at the foot, at the tip, foot height].
const ROSE: Array = [
	[3, 0.1, 0.5, 0.27, 1.5, 1.66, 0.42],
	[4, 0.17, 0.54, 0.31, 1.42, 1.56, 0.33],
	[5, 0.25, 0.58, 0.36, 1.26, 1.36, 0.23],
	[6, 0.33, 0.6, 0.41, 0.98, 1.06, 0.14],
	[7, 0.4, 0.6, 0.44, 0.6, 0.66, 0.07],
	[8, 0.43, 0.6, 0.44, 0.26, 0.32, 0.03],
]
## Fewer, fatter petals: piped straight onto the cake (RoseStamp).
const PIPED_ROSE: Array = [
	[3, 0.13, 0.56, 0.32, 1.48, 1.64, 0.36],
	[5, 0.24, 0.62, 0.38, 1.24, 1.36, 0.22],
	[6, 0.35, 0.64, 0.46, 0.84, 0.92, 0.1],
	[7, 0.42, 0.62, 0.5, 0.36, 0.42, 0.04],
]
const ROSEBUD: Array = [
	[3, 0.14, 0.9, 0.4, 1.46, 1.72, 0.3],
	[4, 0.3, 1.0, 0.5, 1.26, 1.66, 0.1],
]
const PEONY: Array = [
	[4, 0.08, 0.54, 0.26, 1.4, 2.0, 0.3],
	[6, 0.18, 0.62, 0.3, 1.2, 2.05, 0.2],
	[7, 0.28, 0.7, 0.35, 0.9, 1.95, 0.12],
	[8, 0.36, 0.78, 0.38, 0.5, 1.7, 0.06],
	[8, 0.42, 0.7, 0.4, 0.12, 1.1, 0.02],
]
const RANUNCULUS: Array = [
	[3, 0.05, 0.34, 0.16, 1.5, 1.9, 0.5],
	[5, 0.13, 0.4, 0.2, 1.45, 1.85, 0.43],
	[6, 0.23, 0.44, 0.25, 1.4, 1.8, 0.35],
	[7, 0.34, 0.48, 0.29, 1.3, 1.75, 0.26],
	[8, 0.46, 0.52, 0.33, 1.15, 1.68, 0.17],
	[9, 0.57, 0.56, 0.36, 0.95, 1.55, 0.09],
	[9, 0.64, 0.5, 0.4, 0.5, 1.15, 0.03],
]
const CARNATION: Array = [
	[3, 0.04, 0.5, 0.26, 1.5, 1.55, 0.3],
	[5, 0.12, 0.56, 0.32, 1.25, 1.2, 0.24],
	[7, 0.2, 0.62, 0.34, 0.95, 0.9, 0.16],
	[8, 0.28, 0.7, 0.37, 0.66, 0.6, 0.12],
	[9, 0.34, 0.68, 0.4, 0.38, 0.3, 0.07],
]


func radius() -> float:
	return size


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 4211 + kind * 131
	match kind:
		Kind.ROSE:
			_heart(out, rng, 0.12, 0.86)
			_mound(out, 0.5, 0.5)
			_rings(out, rng, ROSE)
		Kind.PIPED_ROSE:
			_heart(out, rng, 0.14, 0.86)
			_mound(out, 0.5, 0.45)
			_rings(out, rng, PIPED_ROSE)
		Kind.ROSEBUD:
			_heart(out, rng, 0.17, 1.1)
			_mound(out, 0.42, 0.6)
			_rings(out, rng, ROSEBUD)
			_sepals(out, rng)
		Kind.PEONY:
			_mound(out, 0.55, 0.45)
			_rings(out, rng, PEONY)
		Kind.RANUNCULUS:
			_bead(out, Vector3(0.0, 0.6, 0.0), 0.12, Color(0.72, 0.8, 0.46, 0.0))
			_mound(out, 0.78, 0.62)
			_rings(out, rng, RANUNCULUS)
		Kind.CARNATION:
			_mound(out, 0.5, 0.5)
			_rings(out, rng, CARNATION)
		Kind.CHRYSANTHEMUM:
			_mound(out, 0.5, 0.52)
			_spikes(out, rng, [[6, 0.05, 0.36, 1.5, 1.8, 0.4], [10, 0.12, 0.42, 1.2, 1.8, 0.37], [14, 0.19, 0.5, 0.95, 1.65, 0.33], [17, 0.26, 0.58, 0.7, 1.35, 0.27], [19, 0.31, 0.66, 0.42, 1.0, 0.19], [20, 0.34, 0.72, 0.2, 0.62, 0.09]], 0.085, 0.55)
		Kind.DAHLIA:
			_mound(out, 0.5, 0.54)
			_spikes(out, rng, [[6, 0.03, 0.24, 1.45, 1.65, 0.42], [9, 0.09, 0.3, 1.1, 1.4, 0.4], [12, 0.15, 0.4, 0.82, 1.02, 0.36], [14, 0.22, 0.5, 0.58, 0.66, 0.29], [16, 0.28, 0.62, 0.34, 0.34, 0.2], [17, 0.32, 0.7, 0.16, 0.1, 0.09]], 0.13, 0.75)
		Kind.HYDRANGEA:
			_hydrangea(out, rng)
		Kind.BLOSSOM:
			_blossom(out, rng)
		Kind.DAISY:
			_daisy(out, rng)
		Kind.LEAF:
			_leaf(out, rng)
	return out


## The mound of icing the petals are piped on: it fills the gaps at their feet.
func _mound(out: MeshArrays, r: float, tall: float) -> void:
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(r, 0.0), Vector2(r * 0.86, tall * 0.35), Vector2(r * 0.5, tall * 0.8), Vector2(0.0, tall)]), Color(0.97, 0.95, 0.94, 1.0), 14, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	for i in range(from, out.vertex_count()):
		out.uvs[i] = FlowerSkin.chart(FlowerSkin.Kind.PETAL, Vector2(out.uvs[i].x, 0.45), 6.0)


func _petal(rng: RandomNumberGenerator, length: float, half: float) -> PetalShape:
	var petal := PetalShape.new()
	petal.size = size
	petal.length = length * rng.randf_range(0.95, 1.06)
	petal.half = half * rng.randf_range(0.95, 1.06)
	petal.phase = rng.randf() * TAU
	petal.thickness = 0.075
	petal.rows = 5
	petal.columns = 9
	petal.tip_color = Color(1.0, 1.0, 1.0, 0.86)
	return petal


## The cone everything is piped round, with one ribbon wound about its top.
func _heart(out: MeshArrays, rng: RandomNumberGenerator, r: float, tall: float) -> void:
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(r * 1.8, 0.0), Vector2(r * 1.5, tall * 0.4), Vector2(r * 0.8, tall * 0.85), Vector2(0.0, tall * 0.94)]), Color.WHITE, 12, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PETAL, 12.0)
	var turn: float = rng.randf() * TAU
	for k in range(2):
		var petal: PetalShape = _petal(rng, tall * 0.5, r * 2.0)
		petal.foot_radius = r * (0.55 + 0.35 * float(k))
		petal.foot_height = tall * 0.5
		petal.rise_from = 1.56
		petal.rise_to = 1.66
		petal.wrap = 1.0
		petal.foot = 0.9
		petal.belly = 0.6
		petal.lean = r * 0.4
		petal.depth = 0.95
		petal.twist = 0.0
		petal.columns = 10
		petal.add(out, turn + PI * float(k))


func _rings(out: MeshArrays, rng: RandomNumberGenerator, rings: Array) -> void:
	var turn: float = rng.randf() * TAU
	for r in range(rings.size()):
		var ring: Array = rings[r]
		var outer: float = float(r) / float(maxi(rings.size() - 1, 1))
		turn += PI / float(ring[0]) + rng.randf_range(-0.15, 0.15)
		for i in range(int(ring[0])):
			var petal: PetalShape = _petal(rng, ring[2], ring[3])
			petal.foot_radius = ring[1]
			petal.foot_height = ring[6]
			petal.rise_from = ring[4]
			petal.rise_to = float(ring[5]) + rng.randf_range(-0.06, 0.06)
			petal.wrap = lerpf(1.0, 0.85, outer)
			petal.foot = 0.72
			petal.belly = 0.4
			petal.lean = 0.045
			petal.depth = pow(1.0 - outer, 0.9) * 0.9
			# An arch, piped up and over in one go; a little unsteady.
			petal.ruffle = 0.016
			petal.ruffle_count = 4.0
			match kind:
				Kind.ROSE, Kind.ROSEBUD, Kind.PIPED_ROSE:
					petal.roll = 0.35 * outer
				Kind.PEONY:
					petal.ruffle = 0.026
					petal.notch = 0.12
				Kind.RANUNCULUS:
					petal.thickness = 0.055
					petal.belly = 0.62
					petal.tip_b = 2.6
					# Green in the heart, turning into the picked colour.
					if r < 3:
						petal.tip_color = Color(0.86, 0.9, 0.6, 0.0).lerp(Color(1.0, 1.0, 1.0, 0.86), float(r) / 3.0)
						petal.foot_color = petal.tip_color
				Kind.CARNATION:
					petal.ruffle = 0.055
					petal.ruffle_count = 3.6
					petal.columns = 18
					petal.belly = 0.6
					petal.thickness = 0.05
					petal.teeth = 0.012
					petal.teeth_count = 5.0
			petal.add(out, turn + TAU * float(i) / float(ring[0]) + rng.randf_range(-0.05, 0.05))


## Chrysanthemum and dahlia: many slim, hollow petals squeezed out one by one.
## Rows: [petals, foot radius, length, elevation at the foot, at the tip, foot
## height].
func _spikes(out: MeshArrays, rng: RandomNumberGenerator, rows: Array, half: float, cup: float) -> void:
	for r in range(rows.size()):
		var row: Array = rows[r]
		var outer: float = float(r) / float(rows.size() - 1)
		for i in range(int(row[0])):
			var petal: PetalShape = _petal(rng, float(row[2]) * rng.randf_range(0.94, 1.05), half * lerpf(0.8, 1.05, outer))
			petal.foot_radius = row[1]
			petal.foot_height = row[5]
			petal.rise_from = row[3]
			petal.rise_to = float(row[4]) + rng.randf_range(-0.1, 0.1)
			petal.cup = cup
			petal.foot = 0.75
			petal.belly = 0.55
			petal.thickness = 0.055
			petal.depth = 0.85 * (1.0 - outer)
			petal.columns = 6
			if kind == Kind.DAHLIA:
				petal.tip_a = 1.6
				petal.tip_b = 1.3
				petal.belly = 0.42
				petal.foot = 0.55
			petal.add(out, TAU * (float(i) + 0.5 * float(r % 2) + rng.randf_range(-0.1, 0.1)) / float(row[0]))


## A bud's green cup and three little points hugging it.
func _sepals(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var from: int = out.vertex_count()
	add_lathe(out, PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.52, 0.12), Vector2(0.48, 0.3), Vector2(0.3, 0.36)]), GREEN, 14, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3.ZERO))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)
	for i in range(4):
		var petal: PetalShape = _petal(rng, 0.95, 0.2)
		petal.foot_radius = 0.46
		petal.foot_height = 0.12
		petal.rise_from = 1.1
		petal.rise_to = 1.7
		petal.wrap = 0.9
		petal.tip_a = 1.3
		petal.tip_b = 1.0
		petal.belly = 0.25
		petal.foot = 0.8
		petal.foot_color = GREEN
		petal.tip_color = GREEN.lightened(0.12)
		petal.add(out, TAU * (float(i) + rng.randf_range(-0.1, 0.1)) / 4.0)


func _bead(out: MeshArrays, at: Vector3, r: float, color: Color, squash: Vector3 = Vector3(1.0, 0.85, 1.0), rings: int = 5, segments: int = 8) -> void:
	var from: int = out.vertex_count()
	add_sphere(out, at * size, r * size, color, rings, segments, squash)
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)


## A dome of little four-petalled drop flowers, no two quite the same shade.
func _hydrangea(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var from: int = out.vertex_count()
	add_sphere(out, Vector3(0.0, 0.1, 0.0) * size, 0.72 * size, Color(0.8, 0.84, 0.7, 0.7), 7, 14, Vector3(1.0, 0.7, 1.0))
	FlowerSkin.paint(out, from, FlowerSkin.Kind.PLAIN)
	const COUNT: int = 36
	for k in range(COUNT):
		var f: float = (float(k) + 0.5) / float(COUNT)
		var down: float = acos(1.0 - f * 1.02)
		var a: float = float(k) * 2.39996
		var way := Vector3(cos(a) * sin(down), cos(down), sin(a) * sin(down))
		var seat := Vector3(way.x * 0.76, 0.1 + maxf(way.y, -0.05) * 0.6, way.z * 0.76) * size
		var up: Vector3 = (way + Vector3.UP * 0.25).normalized()
		var basis := Basis(TubeBuilder.any_perpendicular(up), up, Vector3.ZERO)
		basis.z = basis.x.cross(basis.y)
		var place := Transform3D(basis, seat)
		var turn: float = rng.randf() * TAU
		var pale: float = rng.randf_range(0.62, 1.0)
		for i in range(4):
			var petal: PetalShape = _petal(rng, 0.25, 0.145)
			petal.foot_radius = 0.02
			petal.foot_height = 0.02
			petal.rise_from = 0.5
			petal.rise_to = 0.05
			petal.foot = 0.45
			petal.belly = 0.42
			petal.cup = 0.12
			petal.thickness = 0.04
			petal.rows = 3
			petal.columns = 4
			petal.depth = 0.2
			petal.tip_color = Color(1.0, 1.0, 1.0, pale)
			petal.foot_color = Color(1.0, 1.0, 1.0, minf(pale + 0.1, 1.0))
			petal.add(out, turn + TAU * float(i) / 4.0, place)
		var start: int = out.vertex_count()
		add_sphere(out, seat + up * size * 0.05, size * 0.035, Color(1.0, 0.97, 0.84, 0.0), 3, 6)
		FlowerSkin.paint(out, start, FlowerSkin.Kind.PLAIN)


## Apple blossom: five broad petals, pale in the middle, and a cluster of dots.
func _blossom(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(5):
		var petal: PetalShape = _petal(rng, 0.94, 0.52)
		petal.foot_radius = 0.06
		petal.foot_height = 0.04 + 0.03 * float(i % 2)
		petal.rise_from = 0.18
		petal.rise_to = 0.34
		petal.foot = 0.3
		petal.belly = 0.4
		petal.cup = 0.22
		petal.lean = 0.02
		petal.ruffle = 0.03
		petal.ruffle_count = 3.0
		petal.thickness = 0.1
		petal.rows = 7
		petal.columns = 10
		petal.foot_color = Color(1.0, 0.99, 0.94, 0.25)
		petal.tip_color = Color.WHITE
		petal.blend_to = 0.85
		petal.add(out, TAU * float(i) / 5.0 + rng.randf_range(-0.05, 0.05))
	for k in range(7):
		var a: float = float(k) * 2.39996
		var d: float = 0.0 if k == 0 else 0.13
		_bead(out, Vector3(cos(a * 1.09) * d, 0.17 + (0.05 if k == 0 else 0.0), sin(a * 1.09) * d), 0.07, YELLOW)


func _daisy(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	for i in range(11):
		var petal: PetalShape = _petal(rng, 0.8, 0.2)
		petal.foot_radius = 0.16
		petal.foot_height = 0.05 + 0.02 * float(i % 2)
		petal.rise_from = 0.16
		petal.rise_to = rng.randf_range(0.0, 0.22)
		petal.foot = 0.4
		petal.belly = 0.62
		petal.cup = 0.24
		petal.thickness = 0.12
		petal.tip_color = Color.WHITE
		petal.add(out, TAU * (float(i) + rng.randf_range(-0.08, 0.08)) / 11.0)
	_bead(out, Vector3(0.0, 0.1, 0.0), 0.24, YELLOW.darkened(0.06), Vector3(1.0, 0.7, 1.0), 6, 14)
	for k in range(22):
		var f: float = sqrt((float(k) + 0.5) / 22.0)
		var a: float = float(k) * 2.39996
		_bead(out, Vector3(cos(a) * f * 0.23, 0.12 + 0.16 * sqrt(1.0 - f * f * 0.9), sin(a) * f * 0.23), 0.055, YELLOW.lightened(rng.randf_range(0.0, 0.15)), Vector3(1.0, 1.1, 1.0), 4, 6)


## A leaf squeezed from a V-shaped tip: thick, with a groove down the middle,
## gathered in little folds, its point pulled up. It points along +Z.
func _leaf(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var petal: PetalShape = _petal(rng, 2.0, 0.5)
	petal.foot_radius = -1.0
	petal.foot_height = 0.1
	petal.rise_from = 0.2
	petal.rise_to = rng.randf_range(0.1, 0.4)
	petal.foot = 0.1
	petal.belly = 0.4
	petal.tip_a = 1.45
	petal.tip_b = 1.12
	petal.cup = 0.22
	petal.crease = 0.1
	petal.ruffle = 0.03
	petal.ruffle_count = 3.0
	petal.thickness = 0.13
	petal.rows = 26
	petal.columns = 12
	petal.foot_color = Color(0.9, 0.93, 0.86, 1.0)
	petal.tip_color = Color.WHITE
	petal.folds = 0.017
	petal.skin = FlowerSkin.Kind.LEAF
	petal.add(out, PI * 0.5)
