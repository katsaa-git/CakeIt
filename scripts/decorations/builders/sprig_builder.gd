@tool
class_name SprigBuilder
extends DecorationBuilder
## A little sprig lying on the cake, its tip toward +Z:
##   LAVENDER      a slim stem with whorls of tiny buds along its top half;
##   BABYS_BREATH  a branching stem with clouds of tiny round florets.
## The buds and florets take the piece's colour; stems stay green.

enum Kind { LAVENDER, BABYS_BREATH }

@export var kind: Kind = Kind.LAVENDER
## Length of the sprig, in game units (0.45 = 4.5 cm).
@export_range(0.1, 1.0) var length: float = 0.45
@export var shape_seed: int = 1

const STEM := Color(0.47, 0.6, 0.4, 0.0)


func radius() -> float:
	return length * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	if kind == Kind.LAVENDER:
		_lavender(out)
	else:
		_babys_breath(out)
	return out


func _lavender(out: MeshArrays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 577
	var bow: float = rng.randf_range(-0.07, 0.07)
	var spine: Callable = func(t: float) -> Vector3:
		return Vector3(sin(t * 2.4) * bow, 0.05 + 0.02 * t, t - 0.5) * length
	var stem := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(9):
		var t: float = float(k) / 8.0
		stem.append(spine.call(t * 0.96))
		radii.append(length * lerpf(0.014, 0.008, t))
	add_tube(out, stem, radii, STEM, 6)
	# Whorls of plump buds: one apart from the rest, then crowding to the tip.
	var places: Array[float] = [0.4, 0.52, 0.585, 0.65, 0.715, 0.775, 0.83, 0.88, 0.925, 0.965]
	for w in range(places.size()):
		var t: float = places[w]
		var full: float = sin(PI * clampf(0.3 + 0.62 * float(w) / float(places.size() - 1), 0.0, 1.0))
		var bud: float = length * (0.024 + 0.02 * full)
		var count: int = 6 if w < places.size() - 2 else 4
		var middle: Vector3 = spine.call(t)
		for k in range(count):
			var a: float = TAU * (float(k) + 0.5 * float(w % 2) + rng.randf_range(-0.15, 0.15)) / float(count)
			var outward := Vector3(cos(a), sin(a), 0.0)
			var lean: Vector3 = (outward * 0.75 + Vector3.BACK * rng.randf_range(0.6, 1.0)).normalized()
			var basis := Basis(lean.cross(Vector3.UP).normalized() if absf(lean.y) < 0.95 else Vector3.RIGHT, Vector3.ZERO, lean)
			basis.y = basis.z.cross(basis.x)
			var shade: float = rng.randf_range(0.66, 0.86)
			# The furry little cup each floret grows from.
			var from: int = out.vertex_count()
			add_blob(out, Transform3D(basis, middle + lean * bud * 0.72), 1.0, Color(shade, shade, shade, 1.0), Vector3(bud * 0.36, bud * 0.36, bud * 0.8), 5, 7)
			FlowerSkin.paint(out, from, FlowerSkin.Kind.POLLEN)
			# Most have opened into two or three pale, rounded lips.
			if rng.randf() < 0.72:
				var open := Basis(basis.x, basis.z, -basis.y)
				var turn: float = rng.randf() * TAU
				for lip in range(3):
					var petal := PetalShape.new()
					petal.size = bud * 1.25
					petal.length = 0.75 * rng.randf_range(0.85, 1.15)
					petal.half = 0.36
					petal.foot_radius = 0.1
					petal.rise_from = 1.0
					petal.rise_to = 0.1
					petal.cup = 0.2
					petal.rows = 3
					petal.columns = 4
					petal.foot_color = Color(0.86, 0.84, 0.9, 1.0)
					petal.tip_color = Color(1.0, 1.0, 1.0, 0.78)
					petal.add(out, turn + TAU * float(lip) / 3.0, Transform3D(open, middle + lean * bud * 1.3))
	# Narrow leaves near the cut end.
	for side in [-1.0, 1.0]:
		var foot: Vector3 = spine.call(0.1 + 0.05 * side)
		var reach: float = length * rng.randf_range(0.2, 0.28)
		add_petal(out, 7, 2, func(u: float, v: float) -> Vector3:
			var s: float = u * 2.0 - 1.0
			var half: float = length * 0.02 * pow(maxf(sin(PI * clampf(v * 0.96 + 0.03, 0.0, 1.0)), 0.0), 0.7)
			return foot + Vector3(side * reach * 0.42 * sin(v * 1.5), length * (0.1 * v * (1.0 - 0.6 * v) + 0.004 * absf(s)), reach * v) + Vector3(s * half, 0.0, -side * s * half * 0.4),
			func(_u: float, _v: float) -> Color: return STEM.lightened(0.06),
			func(_u: float, _v: float) -> Color: return STEM, length * 0.003)


func _babys_breath(out: MeshArrays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 5
	var y: float = length * 0.03
	var base := Vector3(0.0, y, -length * 0.5)
	var fork := Vector3(0.0, y * 1.6, -length * 0.16)
	add_tube(out, PackedVector3Array([base, (base + fork) * 0.5 + Vector3(length * 0.01, 0.0, 0.0), fork]), PackedFloat32Array([length * 0.012, length * 0.01, length * 0.009]), STEM, 6)
	for b in range(6):
		var spread: float = (float(b) - 2.5) * 0.3 + rng.randf_range(-0.08, 0.08)
		var reach: float = length * rng.randf_range(0.26, 0.5) * (1.0 - 0.2 * absf(spread))
		var rise: float = 0.2 + 0.25 * float(b % 2)
		var branch_end: Vector3 = fork + Vector3(sin(spread), rise, cos(spread)) * reach
		add_tube(out, PackedVector3Array([fork, (fork + branch_end) * 0.5 + Vector3(0.0, length * 0.015, 0.0), branch_end]), PackedFloat32Array([length * 0.007, length * 0.006, length * 0.005]), STEM, 5)
		for k in range(4):
			var a: float = TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 4.0
			var way: Vector3 = Vector3(cos(a), rng.randf_range(0.5, 1.1), sin(a) + 0.5).normalized()
			var tip: Vector3 = branch_end + way * length * rng.randf_range(0.05, 0.1)
			add_tube(out, PackedVector3Array([branch_end, tip]), PackedFloat32Array([length * 0.0045, length * 0.0035]), STEM, 4)
			_floret(out, tip, way, length * rng.randf_range(0.03, 0.042), rng)


## A tiny double flower: two rings of ruffled petals round a pale eye.
func _floret(out: MeshArrays, tip: Vector3, way: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var basis := Basis(TubeBuilder.any_perpendicular(way), way, Vector3.ZERO)
	basis.z = basis.x.cross(basis.y)
	var turn: float = rng.randf() * TAU
	for ring in range(2):
		var count: int = 6 - ring * 2
		for k in range(count):
			var petal := PetalShape.new()
			petal.size = r * 1.2
			petal.length = (0.95 - 0.35 * float(ring)) * rng.randf_range(0.88, 1.1)
			petal.half = 0.42 - 0.08 * float(ring)
			petal.foot_radius = 0.08
			petal.rise_from = 0.7 + 0.55 * float(ring)
			petal.rise_to = 0.1 + 0.8 * float(ring)
			petal.cup = 0.15
			petal.notch = 0.2
			petal.ruffle = 0.06
			petal.phase = rng.randf() * TAU
			petal.rows = 3
			petal.columns = 4
			petal.depth = 0.3 * float(ring)
			petal.add(out, turn + TAU * (float(k) + 0.5 * float(ring)) / float(count), Transform3D(basis, tip))
