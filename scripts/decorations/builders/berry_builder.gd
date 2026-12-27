@tool
class_name BerryBuilder
extends DecorationBuilder
## Fresh berries: a raspberry (a soft cone of crowded drupelets, open at the
## foot), a blackberry (rounder, with fewer, plumper and glossier drupelets)
## or a blueberry (a slightly flattened ball with a star-shaped crown).
## `shape_seed` gives a different berry, so a decoration can mix several.

enum Kind { RASPBERRY, BLUEBERRY, BLACKBERRY }

@export var kind: Kind = Kind.RASPBERRY
## Height of the berry, in game units.
@export_range(0.03, 0.4) var size: float = 0.17
@export var shape_seed: int = 1


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 6151
	if kind == Kind.BLUEBERRY:
		_blueberry(out, rng)
	else:
		_drupelets(out, rng)
	return out


func radius() -> float:
	return size * 0.45


## Radius of the berry (as a fraction of its height) at height `t`.
func _outline(t: float) -> float:
	if kind == Kind.BLACKBERRY:
		return 0.36 * pow(maxf(sin(PI * (0.14 + 0.86 * pow(t, 0.95))), 0.0), 0.62)
	return 0.41 * pow(maxf(sin(PI * (0.3 + 0.7 * pow(t, 1.12))), 0.0), 0.72)


## Beads packed in staggered rows over the outline, each one a little oval,
## pushed about by its neighbours.
func _drupelets(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var black: bool = kind == Kind.BLACKBERRY
	var bead: float = 0.105 if black else 0.08
	var lean: Vector2 = Vector2.from_angle(rng.randf() * TAU) * 0.05
	var squash: float = rng.randf_range(0.92, 1.0)
	# The flesh behind the beads, so no gap shows through.
	var core := Color(0.5, 0.5, 0.5, 1.0)
	add_surface(out, 8, 14, func(u: float, v: float) -> Vector3:
		var r: float = _outline(v) * 0.86
		return Vector3(cos(u * TAU) * r + lean.x * v * v, 0.06 + v * 0.84, sin(u * TAU) * r * squash + lean.y * v * v) * size,
		func(_u: float, _v: float) -> Color: return core,
		func(_u: float, _v: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.DRUPELET, Vector2.ZERO))
	# Rows are spaced evenly along the outline's length, not its height.
	var heights := PackedFloat32Array()
	var travelled: float = 0.0
	var step: float = bead * 1.42
	var last := Vector2(_outline(0.0), 0.0)
	heights.append(0.0)
	for k in range(1, 201):
		var t: float = float(k) / 200.0
		var here := Vector2(_outline(t), t * 0.84)
		travelled += here.distance_to(last)
		last = here
		if travelled >= step:
			travelled -= step
			heights.append(t)
	for row in range(heights.size()):
		var t: float = heights[row]
		var ring: float = _outline(t)
		var count: int = maxi(int(round(TAU * ring / (bead * 1.72))), 1)
		if ring < bead * 0.8:
			count = 1
			ring = 0.0
		var slope := Vector2(_outline(minf(t + 0.01, 1.0)) - _outline(maxf(t - 0.01, 0.0)), 0.0168).normalized()
		for k in range(count):
			var a: float = TAU * (float(k) + 0.5 * float(row % 2) + rng.randf_range(-0.09, 0.09)) / float(count)
			var y: float = 0.09 + t * 0.84 + rng.randf_range(-0.012, 0.012)
			var radial := Vector3(cos(a), 0.0, sin(a))
			var outward: Vector3 = (radial * slope.y - Vector3.UP * slope.x).normalized() if ring > 0.0 else Vector3.UP
			var middle: Vector3 = Vector3(radial.x * ring + lean.x * t * t, y, radial.z * ring * squash + lean.y * t * t)
			var shade: float = rng.randf_range(0.86, 1.0)
			var r: float = bead * rng.randf_range(0.94, 1.07)
			var basis := Basis(TubeBuilder.any_perpendicular(outward), outward, Vector3.ZERO)
			basis.z = basis.x.cross(basis.y)
			_bead(out, basis, middle * size, size * r, rng.randf_range(0.98, 1.16), shade)
			# A dried-up little hair still sticks out of some of them.
			if rng.randf() < 0.2:
				var root: Vector3 = (middle + outward * r * 0.9) * size
				var sway: Vector3 = (basis.x * rng.randf_range(-1.0, 1.0) + basis.z * rng.randf_range(-1.0, 1.0)) * size
				add_tube(out, PackedVector3Array([root, root + outward * size * 0.035 + sway * 0.012, root + outward * size * 0.055 + sway * 0.035]), PackedFloat32Array([size * 0.0055, size * 0.004, size * 0.002]), Color(0.3, 0.17, 0.1, 0.0) if black else Color(0.5, 0.3, 0.16, 0.0), 3)


## The outer part of one bead (its foot is buried in the berry), round where it
## is seen. The texture coordinates say how far out each point is, for the
## shadow between the beads.
func _bead(out: MeshArrays, basis: Basis, middle: Vector3, r: float, tall: float, shade: float) -> void:
	const RINGS: int = 5
	var around: int = 15 if kind == Kind.BLACKBERRY else 11
	var start: int = out.vertex_count()
	for i in range(RINGS + 1):
		var phi: float = PI * 0.64 * float(i) / float(RINGS)
		for j in range(around + 1):
			var a: float = TAU * float(j) / float(around)
			var way: Vector3 = basis.x * cos(a) * sin(phi) + basis.y * cos(phi) + basis.z * sin(a) * sin(phi)
			var place: Vector3 = middle + (way + basis.y * cos(phi) * (tall - 1.0)) * r
			out.add_vertex(place, way, Color(shade, shade, shade, 1.0), FruitSkin.chart(FruitSkin.Kind.DRUPELET, Vector2(0.0, clampf(0.36 + 0.64 * cos(phi), 0.0, 1.0))))
	for i in range(RINGS):
		for j in range(around):
			var a: int = start + i * (around + 1) + j
			var c: int = a + around + 1
			out.add_triangle(a, c, a + 1)
			out.add_triangle(a + 1, c, c + 1)


## A flattened ball whose top is drawn up into a crown: a little crater
## ringed by five pointed flaps.
func _blueberry(out: MeshArrays, rng: RandomNumberGenerator) -> void:
	var r: float = size * 0.5
	var lobes: float = rng.randf() * TAU
	var tall: float = rng.randf_range(0.82, 0.92)
	var skin: float = 0.76
	add_surface(out, 26, 30, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var side := Vector3(cos(a), 0.0, sin(a))
		var flap: float = pow(0.5 + 0.5 * cos(a * 5.0 + lobes), 1.4)
		if v <= skin:
			var phi: float = PI * 0.9 * v / skin
			var bump: float = 1.0 + 0.02 * cos(a * 2.0 + lobes) * sin(phi)
			return (side * sin(phi) * bump + Vector3.UP * (1.0 - cos(phi)) * tall) * r
		# From the shoulder (0.31 r out) up the flaps, then down into the crater.
		var t: float = (v - skin) / (1.0 - skin)
		var top: float = (1.0 + cos(PI * 0.1)) * tall
		var rim: float = 0.33 + 0.15 * flap
		if t < 0.4:
			var f: float = t / 0.4
			return (side * lerpf(0.309, rim, f * f) + Vector3.UP * (top + (0.05 + 0.15 * flap) * sin(f * PI * 0.5))) * r
		var g: float = (t - 0.4) / 0.6
		return (side * rim * (1.0 - g) * (1.0 - 0.18 * sin(g * PI)) + Vector3.UP * (top + lerpf(0.05 + 0.15 * flap, -0.1, smoothstep(0.0, 0.7, g)))) * r,
		func(u: float, v: float) -> Color:
			var t: float = smoothstep(skin, 1.0, v)
			var dark: float = lerpf(1.0, 0.42, smoothstep(0.5, 0.9, t))
			return Color(dark, dark, dark, 1.0),
		func(u: float, v: float) -> Vector2: return FruitSkin.chart(FruitSkin.Kind.BLOOM, Vector2(u, v)))
