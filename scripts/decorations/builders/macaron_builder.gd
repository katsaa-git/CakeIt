@tool
class_name MacaronBuilder
extends DecorationBuilder
## A French macaron: two smooth, gently domed shells in the picked colour,
## each with a frilly, airy foot, a little askew on a fat layer of filling.

## Width of the macaron, in game units (0.34 = 3.4 cm).
@export_range(0.1, 0.8) var size: float = 0.34
@export var filling: Color = Color(1.0, 0.93, 0.8)
@export var shape_seed: int = 1
## Thin threads of chocolate over the top.
@export var drizzled: bool = false


func radius() -> float:
	return size * 0.5


func build() -> MeshArrays:
	var out := MeshArrays.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 7919
	var r: float = size * 0.5
	var shell: float = size * 0.155
	var foot: float = size * 0.085
	var cream: float = size * 0.13
	var half := MeshArrays.new()
	_half(half, r, foot, shell, rng)
	# The lower half is the same thing upside down.
	add_transformed(out, half, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0.0, shell + foot, 0.0)))
	# The filling, piped in and pressed until it bulges, more on one side.
	var lean: float = rng.randf() * TAU
	var from: float = shell + foot
	add_surface(out, 8, 44, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var t: float = v * 2.0 - 1.0
		var bulge: float = sqrt(maxf(1.0 - t * t, 0.0))
		var ring: float = r * (0.82 + 0.13 * bulge + (0.016 * sin(a * 5.0 + lean) + 0.02 * cos(a - lean) + 0.01 * sin(a * 11.0)) * bulge)
		return Vector3(cos(a) * ring, from + cream * (0.5 + 0.62 * t), sin(a) * ring),
		func(_u: float, _v: float) -> Color: return Color(filling, 0.0), SweetSkin.charted(SweetSkin.Kind.CREAM))
	# The upper half never sits quite straight.
	var top := MeshArrays.new()
	_half(top, r, foot, shell, rng)
	if drizzled:
		_threads(top, r, foot, shell, rng)
	var tilt := Basis(Vector3(cos(lean + 1.5), 0.0, sin(lean + 1.5)), 0.05) * Basis(Vector3.UP, 1.9)
	add_transformed(out, top, Transform3D(tilt, Vector3(cos(lean) * r * 0.03, from + cream, sin(lean) * r * 0.03)))
	return out


## Height of the dome above the foot, `d` (0..1) out from the middle.
static func _dome(d: float) -> float:
	return pow(maxf(1.0 - pow(d, 3.2), 0.0), 0.62)


## A shell on its foot, dome up, standing on y = 0.
func _half(out: MeshArrays, r: float, foot: float, shell: float, rng: RandomNumberGenerator) -> void:
	var turn: float = rng.randf() * TAU
	# A slightly oval, slightly wavy outline, as piped by hand.
	var outline: Callable = func(a: float) -> float: return r * (1.0 + 0.014 * sin(a * 2.0 + turn) + 0.007 * sin(a * 3.0 + turn * 2.0))
	add_surface(out, 16, 56, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		# From the rim (v = 0) in to the middle, closer together at the rim.
		var d: float = cos(v * PI * 0.5)
		return Vector3(cos(a) * outline.call(a) * d, foot + shell * _dome(d), sin(a) * outline.call(a) * d),
		func(_u: float, _v: float) -> Color: return TINTABLE, SweetSkin.charted(SweetSkin.Kind.SHELL))
	add_surface(out, 7, 112, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var frill: float = 0.5 + 0.3 * sin(a * 21.0 + sin(a * 5.0 + turn) * 1.6) + 0.2 * sin(a * 34.0 + v * 4.0 + turn)
		var out_by: float = 0.94 + (0.05 + 0.045 * frill) * sin(PI * clampf(v * 0.86 + 0.1, 0.0, 1.0))
		return Vector3(cos(a) * outline.call(a) * out_by, foot * (v * 1.04) - foot * 0.1 * frill * (1.0 - v), sin(a) * outline.call(a) * out_by),
		func(_u: float, v: float) -> Color:
			# Shadow in the groove under the shell.
			var dim: float = 1.0 - 0.24 * smoothstep(0.7, 1.0, v) - 0.1 * smoothstep(0.25, 0.0, v)
			return Color(dim, dim * 0.98, dim * 0.95, 1.0), SweetSkin.charted(SweetSkin.Kind.FOOT))
	# The underside of the shell's rim, over the foot.
	add_surface(out, 1, 56, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var ring: float = outline.call(a) * lerpf(1.0, 0.86, v)
		return Vector3(cos(a) * ring, foot, sin(a) * ring),
		func(_u: float, _v: float) -> Color: return Color(0.82, 0.8, 0.77, 1.0), SweetSkin.charted(SweetSkin.Kind.FOOT), true)
	# The flat underside, in toward the filling.
	add_surface(out, 1, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var ring: float = r * lerpf(0.97, 0.7, v)
		return Vector3(cos(a) * ring, 0.0, sin(a) * ring),
		func(_u: float, _v: float) -> Color: return Color(0.8, 0.78, 0.75, 1.0), SweetSkin.charted(SweetSkin.Kind.FOOT), true)


func _threads(out: MeshArrays, r: float, foot: float, shell: float, rng: RandomNumberGenerator) -> void:
	var from: int = out.vertex_count()
	var run := PackedVector3Array()
	var radii := PackedFloat32Array()
	var phase: float = rng.randf() * TAU
	for k in range(170):
		var t: float = float(k) / 169.0
		var p := Vector2(sin(t * TAU * 5.5 + phase) * 0.9, lerpf(-0.86, 0.86, t))
		p *= minf(1.0, 0.9 / maxf(p.length(), 0.001))
		run.append(Vector3(p.x * r, foot + shell * _dome(p.length()), p.y * r))
		radii.append(size * (0.0085 + 0.002 * sin(t * 60.0)))
	add_tube(out, run, radii, Color(0.27, 0.13, 0.07, 0.0), 7)
	SweetSkin.paint(out, from, SweetSkin.Kind.GLAZE)
