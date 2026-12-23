@tool
class_name RoseBuilder
extends DecorationBuilder
## Layered sugar flowers. Every petal wraps round the flower's middle and
## overlaps the next one, so rings nest inside each other like the real thing:
##   ROSE   a tight spiral bud opening into broad petals with rolled-back lips;
##   PEONY  a full, ruffled ball in a saucer of wide petals, gold in its heart;
##   TULIP  a tall egg-shaped cup of six pointed petals.
## `shape_seed` moves every petal a little.

enum Style { ROSE, PEONY, TULIP }

@export var style: Style = Style.ROSE
## Overall radius of the open flower, in game units.
@export_range(0.03, 0.4) var size: float = 0.15
@export var shape_seed: int = 1
@export var stamen_color: Color = Color(0.98, 0.78, 0.32)

## One ring per row, from the middle out, in units of `size`:
## [petals, foot radius, lip radius, height, half span in radians, how far the
## lip rolls out, bulge halfway up].
const ROSE: Array = [
	[2, 0.02, 0.06, 0.84, 2.3, 0.0, 0.05],
	[3, 0.05, 0.13, 0.88, 1.5, 0.03, 0.08],
	[3, 0.08, 0.21, 0.87, 1.4, 0.07, 0.1],
	[4, 0.1, 0.31, 0.82, 1.12, 0.12, 0.12],
	[5, 0.12, 0.45, 0.72, 0.88, 0.18, 0.13],
	[6, 0.13, 0.62, 0.56, 0.72, 0.22, 0.12],
	[6, 0.13, 0.78, 0.34, 0.7, 0.2, 0.08],
]
const PEONY: Array = [
	[5, 0.08, 0.1, 0.62, 0.8, 0.0, 0.1],
	[6, 0.12, 0.2, 0.72, 0.7, 0.02, 0.16],
	[8, 0.16, 0.3, 0.76, 0.56, 0.03, 0.22],
	[8, 0.18, 0.44, 0.72, 0.58, 0.05, 0.24],
	[9, 0.2, 0.6, 0.6, 0.52, 0.08, 0.22],
	[7, 0.18, 0.86, 0.32, 0.64, 0.1, 0.1],
]
const TULIP: Array = [
	[3, 0.14, 0.32, 1.5, 1.08, 0.0, 0.27],
	[3, 0.16, 0.44, 1.46, 1.12, 0.05, 0.27],
]


func radius() -> float:
	return size


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 3571
	var rings: Array = [ROSE, PEONY, TULIP][style]
	var turn: float = rng.randf() * TAU
	for r in range(rings.size()):
		var ring: Array = rings[r]
		var count: int = ring[0]
		turn += PI / float(count) + rng.randf_range(-0.25, 0.25)
		for i in range(count):
			var a: float = turn + TAU * float(i) / float(count) + rng.randf_range(-0.07, 0.07)
			_petal(out, rng, a, ring, float(r) / float(rings.size() - 1))
	if style == Style.PEONY:
		_stamens(out, rng)
	return out


func _petal(out: MeshArrays, rng: RandomNumberGenerator, angle: float, ring: Array, outer: float) -> void:
	var foot: float = ring[1]
	var lip: float = float(ring[2]) * rng.randf_range(0.95, 1.05)
	var tall: float = float(ring[3]) * rng.randf_range(0.93, 1.05)
	var span: float = ring[4]
	var roll: float = float(ring[5]) * rng.randf_range(0.75, 1.25)
	var bulge: float = ring[6]
	var wave := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf_range(0.7, 1.3))
	var ruffle: float = 0.05 if style == Style.PEONY else 0.012
	var tulip: bool = style == Style.TULIP
	var place: Callable = func(u: float, v: float) -> Vector3:
		var s: float = u * 2.0 - 1.0
		# Narrow at the foot, broad above; the top corners are rounded off, or
		# drawn up to a point.
		var wide: float = lerpf(0.55, 1.0, sin(minf(v * 1.5, 1.0) * PI * 0.5))
		# In the bud the outer edge of each petal slants down across the next
		# one and the hidden edge stays up, so the rims read as a spiral.
		var open: float = minf(outer * 1.4, 1.0) if style == Style.ROSE else 1.0
		var spiral: float = (0.7 if s > 0.0 else 0.04) * pow(absf(s), 2.4)
		var drop: float = lerpf(spiral, 0.26 * pow(absf(s), 2.6), open) - 0.035 * outer * exp(-s * s * 26.0)
		if tulip:
			wide = sin(PI * clampf(pow(v, 0.62) * 0.9 + 0.06, 0.0, 1.0)) * 0.98 + 0.05
			drop = 0.0
		var up: float = v * (1.0 - drop * smoothstep(0.1, 0.8, v))
		var ripple: float = ruffle * up * up * (sin(s * 3.6 + wave.x) + 0.55 * sin(s * 6.5 + wave.y)) * wave.z
		if style == Style.PEONY:
			# A soft notch or two along the lip.
			up -= 0.045 * v * v * (0.5 + 0.5 * cos(s * 5.5 + wave.y))
		var r: float = lerpf(foot, lip, sin(up * PI * 0.5)) + bulge * sin(PI * pow(up, 0.8)) + ripple
		var y: float = tall * lerpf(up, 1.0 - cos(up * PI * 0.5), 0.75 * outer if not tulip else 0.0)
		# The lip rolls out and over, its corners first.
		var k: float = clampf((up - 0.62 + 0.12 * s * s) / 0.38, 0.0, 1.2)
		r += roll * k * k
		y -= roll * 0.75 * k * k * k
		# One side tucks under its neighbour, the other lies over it.
		r += s * 0.04 * (0.7 + 0.6 * outer) + (0.03 * s * s if tulip else 0.0)
		var a: float = angle + s * span * wide
		return Vector3(cos(a) * r, y + 0.02 + 0.15 * r * outer, sin(a) * r) * size
	var deep: Color = Color(0.84, 0.6, 0.56).lerp(Color(0.96, 0.84, 0.81), outer)
	var paint: Callable = func(u: float, v: float) -> Color:
		var s: float = absf(u * 2.0 - 1.0)
		var c: Color = deep.lerp(Color.WHITE, smoothstep(0.35, 0.95, v))
		if tulip:
			# Paler at the foot and toward the edges, deeper up the middle.
			c = Color(1.0, 0.9, 0.88).lerp(Color.WHITE, smoothstep(0.1, 0.9, s)).lerp(Color(1.0, 1.0, 0.86), 1.0 - smoothstep(0.0, 0.25, v))
		return Color(c, 1.0)
	var under: Callable = func(u: float, v: float) -> Color:
		var c: Color = paint.call(u, v)
		return Color(c.lerp(Color(1.0, 0.97, 0.94), 0.5), 1.0)
	var rows: int = 9 if tulip else 8
	var columns: int = 10 if style == Style.PEONY or outer < 0.3 else 9
	# The outside of the cup is the side add_petal calls the top.
	add_petal(out, rows, columns, place, under, paint, size * 0.018)


## A tuft of golden stamens in the peony's heart.
func _stamens(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var gold := Color(stamen_color, 0.0)
	for k in range(12):
		var a: float = float(k) * 2.39996
		var d: float = sqrt((float(k) + 0.5) / 12.0) * 0.12
		var tip := Vector3(cos(a) * d, rng.randf_range(0.42, 0.52), sin(a) * d) * size
		add_blob(out, Transform3D(Basis.IDENTITY, tip), size * 0.032, gold, Vector3(1.0, 1.5, 1.0), 4, 6)
