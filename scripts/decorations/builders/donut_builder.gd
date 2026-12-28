@tool
class_name DonutBuilder
extends DecorationBuilder
## A mini donut: a golden ring of dough with a glossy glaze over its top in
## the picked colour, dripping a little at the edge, and a scatter of tiny
## rainbow sprinkles.

## Outer width, in game units (0.36 = 3.6 cm).
@export_range(0.1, 0.8) var size: float = 0.36
@export var dough: Color = Color(0.8, 0.5, 0.22)
## Over the glaze: rainbow sprinkles, a chocolate zigzag, or chopped nuts.
enum Topping { SPRINKLES, DRIZZLE, NUTS }
@export var topping: Topping = Topping.SPRINKLES
@export var shape_seed: int = 1

const AROUND: int = 56
const TUBE: int = 16


func radius() -> float:
	return size * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var ring: float = size * 0.31
	var tube: float = size * 0.185
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 21
	var turn: float = rng.randf() * TAU
	# The dough: golden brown, with the pale band fried doughnuts have.
	add_surface(out, 22, AROUND, func(u: float, v: float) -> Vector3: return _on_ring(u, v * TAU, ring, tube, 0.0),
		func(u: float, v: float) -> Color:
			var side: float = sin(v * TAU)
			var pale: float = 1.0 - smoothstep(0.06, 0.3, absf(side - 0.1 + 0.05 * sin(u * TAU * 4.0)))
			return Color(dough.lerp(Color(0.98, 0.8, 0.48), pale * 0.8), 0.0), SweetSkin.charted(SweetSkin.Kind.DOUGH))
	# The glaze sits on the upper half only, so golden dough shows all round;
	# here and there it ran further down.
	var outer_edge: Callable = func(u: float) -> float:
		var a: float = u * TAU + turn
		var run: float = pow(0.5 + 0.5 * sin(a * 7.0 + sin(a * 2.0) * 1.4), 3.0) * (0.5 + 0.5 * sin(a * 3.0 + 1.0))
		return 0.5 + 0.07 * sin(a * 2.0) + 0.05 * sin(a * 5.0 + 2.0) - 0.62 * run
	var glaze_at: Callable = func(u: float, v: float) -> Vector3:
		var from: float = outer_edge.call(u)
		var to: float = PI - 0.2 + 0.12 * sin(u * TAU * 5.0 + turn)
		var angle: float = lerpf(from, to, v)
		var depth: float = size * 0.024 * pow(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 12.0), 0.0), 0.5)
		# It gathers into a fat lip along the lower edge.
		depth *= 1.0 + 0.6 * exp(-pow((v - 0.06) / 0.06, 2.0))
		return _on_ring(u, angle, ring, tube, depth)
	add_surface(out, TUBE + 6, 84, func(u: float, v: float) -> Vector3: return glaze_at.call(u, 0.5 - 0.5 * cos(PI * v)),
		func(_u: float, _v: float) -> Color: return TINTABLE, SweetSkin.charted(SweetSkin.Kind.GLAZE))
	match topping:
		Topping.SPRINKLES:
			_sprinkle(out, glaze_at, rng)
		Topping.DRIZZLE:
			_drizzle(out, glaze_at)
		Topping.NUTS:
			_nuts(out, glaze_at, rng)
	return out


## Where a point of the glaze is and how it stands: Y out of the surface.
func _seat(glaze_at: Callable, u: float, v: float, turn: float) -> Transform3D:
	var p: Vector3 = glaze_at.call(u, v)
	var side_u: Vector3 = (glaze_at.call(u + 0.004, v) - p).normalized()
	var side_v: Vector3 = (glaze_at.call(u, v + 0.01) - p).normalized()
	var n: Vector3 = side_v.cross(side_u).normalized()
	var along: Vector3 = (side_u * cos(turn) + side_v * sin(turn)).normalized()
	return Transform3D(Basis(n.cross(along).normalized(), n, along), p)


## Sugar strands, half sunk in the glaze, more of them on top.
func _sprinkle(out: MeshArrays, glaze_at: Callable, rng: RandomNumberGenerator) -> void:
	var colours: Array[Color] = [Color(0.94, 0.26, 0.44), Color(0.25, 0.6, 0.93), Color(1.0, 0.76, 0.16), Color(0.32, 0.72, 0.4), Color(1.0, 0.98, 0.94), Color(0.62, 0.42, 0.88), Color(1.0, 0.5, 0.2)]
	const COUNT: int = 76
	for k in range(COUNT):
		var u: float = fposmod(float(k) * 0.61803, 1.0)
		var v: float = 0.5 + 0.36 * rng.randf_range(-1.0, 1.0) * sqrt(rng.randf_range(0.3, 1.0))
		var seat: Transform3D = _seat(glaze_at, u, v, rng.randf() * PI)
		var long: float = size * rng.randf_range(0.024, 0.034)
		var thin: float = size * 0.0088
		var from: int = out.vertex_count()
		var strand := MeshArrays.new()
		add_sphere(strand, Vector3.ZERO, 1.0, Color(colours[rng.randi() % colours.size()], 0.0), 6, 7)
		# A rod with round ends: the sphere pulled apart in the middle.
		for i in range(strand.vertex_count()):
			var n: Vector3 = strand.verts[i]
			strand.verts[i] = Vector3(n.x * thin, n.z * thin, n.y * thin + signf(roundf(n.y * 100.0)) * (long - thin))
			strand.normals[i] = Vector3(n.x, n.z, n.y)
		for i in range(0, strand.indices.size(), 3):
			var swap: int = strand.indices[i + 1]
			strand.indices[i + 1] = strand.indices[i + 2]
			strand.indices[i + 2] = swap
		add_transformed(out, strand, Transform3D(seat.basis, seat.origin + seat.basis.y * thin * 0.55))
		SweetSkin.paint(out, from, SweetSkin.Kind.PLAIN)


func _drizzle(out: MeshArrays, glaze_at: Callable) -> void:
	var from: int = out.vertex_count()
	var run := PackedVector3Array()
	var radii := PackedFloat32Array()
	const STEPS: int = 380
	for k in range(STEPS + 1):
		var t: float = float(k) / float(STEPS)
		run.append(glaze_at.call(t, 0.5 + 0.37 * sin(t * TAU * 15.0)))
		radii.append(size * (0.0125 + 0.0025 * sin(t * 71.0)))
	add_tube(out, run, radii, Color(0.24, 0.11, 0.055, 0.0), 8)
	SweetSkin.paint(out, from, SweetSkin.Kind.GLAZE)


func _nuts(out: MeshArrays, glaze_at: Callable, rng: RandomNumberGenerator) -> void:
	var colours: Array[Color] = [Color(0.9, 0.68, 0.38), Color(0.96, 0.82, 0.56), Color(0.72, 0.44, 0.2), Color(0.88, 0.6, 0.3)]
	for k in range(95):
		var seat: Transform3D = _seat(glaze_at, fposmod(float(k) * 0.61803, 1.0), rng.randf_range(0.14, 0.84), rng.randf() * TAU)
		var from: int = out.vertex_count()
		var big: float = size * rng.randf_range(0.012, 0.027)
		var tumble := Basis.from_euler(Vector3(rng.randf() * 0.7, 0.0, rng.randf() * 0.7))
		add_blob(out, Transform3D(seat.basis * tumble, seat.origin + seat.basis.y * big * 0.35), big, Color(colours[rng.randi() % colours.size()], 0.0), Vector3(1.0, 0.7, rng.randf_range(0.9, 1.5)), 4, 5)
		SweetSkin.paint(out, from, SweetSkin.Kind.CRUMB)


## A point on the ring lying on the cake: `u` round the ring, `angle` round
## the dough (0 outside, PI/2 on top), pushed out by `lift`.
func _on_ring(u: float, angle: float, ring: float, tube: float, lift: float) -> Vector3:
	var a: float = u * TAU
	var radial := Vector3(cos(a), 0.0, sin(a))
	var r: float = tube * (1.0 + 0.025 * sin(a * 3.0)) + lift
	return radial * (ring + cos(angle) * r) + Vector3.UP * (tube * 0.86 + sin(angle) * r * 0.86)
