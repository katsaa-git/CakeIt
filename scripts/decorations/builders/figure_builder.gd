@tool
class_name FigureBuilder
extends DecorationBuilder
## Little modelled sugar figures that sit on top of the cake, facing +Z:
##   BUNNY     a round, sitting bunny (in the picked colour) with long ears,
##             pink inner ears, a button nose and a fluffy tail;
##   BEE       a plump striped bee with milky wings and a smile;
##   MUSHROOM  a toadstool with a cap in the picked colour and white spots.

enum Kind { BUNNY, BEE, MUSHROOM }

@export var kind: Kind = Kind.BUNNY
## Overall height, in game units (0.4 = 4 cm).
@export_range(0.1, 1.0) var size: float = 0.4

const EYE := Color(0.14, 0.1, 0.09, 0.0)
const PINK := Color(0.98, 0.7, 0.72, 0.0)


func radius() -> float:
	return size * 0.4


func build() -> MeshArrays:
	var out := MeshArrays.new()
	match kind:
		Kind.BUNNY:
			_bunny(out)
		Kind.BEE:
			_bee(out)
		Kind.MUSHROOM:
			_mushroom(out)
	return out


## A dark eye with a spark of light in it.
func _eye(out: MeshArrays, at: Vector3, r: float) -> void:
	add_sphere(out, at, r, EYE, 7, 10, Vector3(0.9, 1.1, 0.6))
	add_sphere(out, at + Vector3(-r * 0.3, r * 0.42, r * 0.5), r * 0.3, Color(1.0, 1.0, 1.0, 0.0), 4, 6)


## A tiny smile: a curved thread, `wide` from corner to corner.
func _smile(out: MeshArrays, at: Vector3, wide: float, thick: float) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(7):
		var t: float = float(k) / 3.0 - 1.0
		points.append(at + Vector3(t * wide * 0.5, t * t * wide * 0.28, -t * t * wide * 0.12))
		radii.append(thick * (1.0 - 0.4 * absf(t)))
	add_tube(out, points, radii, EYE, 5)


func _bunny(out: MeshArrays) -> void:
	var s: float = size
	var shadow := Color(0.94, 0.92, 0.92, 1.0)
	var cream := Color(1.0, 0.98, 0.95, 0.3)
	# Body: a soft pear sitting on the cake, with a pale tummy.
	add_surface(out, 14, 22, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = 0.225 * pow(maxf(sin(PI * pow(v, 0.78)), 0.0), 0.62) * (1.0 - 0.18 * v)
		return Vector3(cos(a) * r, v * 0.4, sin(a) * r * 0.95 - 0.01) * s,
		func(_u: float, v: float) -> Color: return shadow.lerp(TINTABLE, smoothstep(0.0, 0.3, v)))
	add_blob(out, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, s * 0.17, s * 0.115)), 1.0, cream, Vector3(s * 0.135, s * 0.13, s * 0.1), 9, 16)
	# A big round head with full cheeks.
	var head := Vector3(0.0, s * 0.49, s * 0.03)
	add_sphere(out, head, s * 0.2, TINTABLE, 14, 22, Vector3(1.06, 0.9, 0.95))
	add_sphere(out, head + Vector3(0.0, -s * 0.055, s * 0.135), s * 0.075, cream, 8, 14, Vector3(1.25, 0.8, 0.85))
	add_sphere(out, head + Vector3(0.0, -s * 0.018, s * 0.2), s * 0.02, Color(0.96, 0.52, 0.58, 0.0), 6, 8, Vector3(1.3, 0.85, 0.8))
	_smile(out, head + Vector3(0.0, -s * 0.068, s * 0.2), s * 0.05, s * 0.0055)
	for side in [-1.0, 1.0]:
		# Ears: broad and soft, one leaning a little more than the other.
		var lean: float = 0.2 if side < 0.0 else 0.34
		var ear := Basis(Vector3.BACK, -side * lean) * Basis(Vector3.RIGHT, -0.16)
		var base: Vector3 = head + Vector3(side * s * 0.085, s * 0.13, -s * 0.02)
		add_petal(out, 12, 8, func(u: float, v: float) -> Vector3:
			var t: float = u * 2.0 - 1.0
			var half: float = 0.066 * pow(maxf(sin(PI * clampf(pow(v, 0.85) * 0.88 + 0.1, 0.0, 1.0)), 0.0), 0.6)
			return base + ear * (Vector3(-t * half, v * 0.33, -0.024 * (1.0 - t * t) + 0.02 - 0.05 * v * v) * s),
			func(u: float, v: float) -> Color: return PINK if absf(u * 2.0 - 1.0) < 0.6 and v < 0.86 else TINTABLE,
			func(_u: float, _v: float) -> Color: return TINTABLE, s * 0.034)
		_eye(out, head + Vector3(side * s * 0.088, s * 0.012, s * 0.172), s * 0.027)
		add_sphere(out, head + Vector3(side * s * 0.138, -s * 0.05, s * 0.128), s * 0.032, Color(1.0, 0.72, 0.75, 0.0), 6, 10, Vector3(1.0, 0.62, 0.5))
		# Arms resting on the tummy, and big hind feet with pink toes.
		add_blob(out, Transform3D(Basis(Vector3.BACK, side * 0.5) * Basis(Vector3.RIGHT, 0.7), Vector3(side * s * 0.13, s * 0.25, s * 0.13)), 1.0, TINTABLE, Vector3(s * 0.045, s * 0.085, s * 0.045), 8, 12)
		add_blob(out, Transform3D(Basis(Vector3.UP, side * 0.25) * Basis(Vector3.RIGHT, -0.3), Vector3(side * s * 0.125, s * 0.055, s * 0.2)), 1.0, TINTABLE, Vector3(s * 0.066, s * 0.06, s * 0.1), 9, 14)
		add_sphere(out, Vector3(side * s * 0.142, s * 0.078, s * 0.283), s * 0.026, PINK, 6, 10, Vector3(1.1, 0.9, 0.5))
		for toe in range(3):
			add_sphere(out, Vector3(side * s * 0.142 + (float(toe) - 1.0) * s * 0.032, s * 0.116 - absf(float(toe) - 1.0) * s * 0.008, s * 0.262), s * 0.0125, PINK, 4, 6, Vector3(1.0, 1.0, 0.7))
	# A fluffy tail: a few puffs together.
	for k in range(5):
		var a: float = TAU * float(k) / 5.0
		add_sphere(out, Vector3(cos(a) * s * 0.03, s * 0.12 + sin(a) * s * 0.03, -s * 0.215), s * 0.045, Color(1.0, 0.99, 0.97, 0.15), 6, 8)


func _bee(out: MeshArrays) -> void:
	var s: float = size
	var yellow := Color(1.0, 0.77, 0.2, 0.0)
	var brown := Color(0.25, 0.16, 0.12, 0.0)
	# A fat, egg-shaped body, tail behind, tipped up a little; its stripes are
	# as crisp as strips of fondant.
	var tip := Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, s * 0.34, -s * 0.1))
	var body := MeshArrays.new()
	add_surface(body, 40, 26, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = 0.345 * pow(maxf(sin(PI * pow(v, 0.86)), 0.0), 0.6)
		return Vector3(cos(a) * r, sin(a) * r * 0.95, (v - 0.5) * 0.92) * s,
		func(_u: float, v: float) -> Color:
			var stripe: bool = (v > 0.2 and v < 0.35) or (v > 0.48 and v < 0.63)
			return brown if stripe else yellow, Callable(), true)
	add_transformed(out, body, tip)
	add_tube(out, PackedVector3Array([tip * Vector3(0.0, 0.0, -s * 0.44), tip * Vector3(0.0, s * 0.01, -s * 0.54)]), PackedFloat32Array([s * 0.035, s * 0.006]), brown, 8)
	# The head, snug against the body, with a sweet face.
	var head := Vector3(0.0, s * 0.41, s * 0.34)
	add_sphere(out, head, s * 0.255, yellow, 16, 24, Vector3(1.08, 0.95, 0.9))
	_smile(out, head + Vector3(0.0, -s * 0.045, s * 0.232), s * 0.1, s * 0.0105)
	for side in [-1.0, 1.0]:
		_eye(out, head + Vector3(side * s * 0.112, s * 0.022, s * 0.198), s * 0.041)
		add_sphere(out, head + Vector3(side * s * 0.18, -s * 0.05, s * 0.152), s * 0.043, Color(1.0, 0.56, 0.5, 0.0), 6, 10, Vector3(1.0, 0.66, 0.5))
		var root: Vector3 = head + Vector3(side * s * 0.08, s * 0.215, s * 0.03)
		add_tube(out, PackedVector3Array([root, root + Vector3(side * 0.03, 0.09, 0.01) * s, root + Vector3(side * 0.08, 0.16, 0.05) * s, root + Vector3(side * 0.13, 0.17, 0.09) * s]), PackedFloat32Array([s * 0.013, s * 0.012, s * 0.011, s * 0.011]), brown, 7)
		add_sphere(out, root + Vector3(side * 0.14, 0.168, 0.1) * s, s * 0.031, brown, 7, 10)
		# Two rounded wings a side, thin and milky, with a soft crease.
		for pair in range(2):
			var long: float = s * (0.46 if pair == 0 else 0.33)
			var stand := Basis(Vector3.UP, side * (0.3 + 0.35 * float(pair))) * Basis(Vector3.BACK, -side * (0.62 + 0.42 * float(pair))) * Basis(Vector3.RIGHT, -0.3)
			var foot := Vector3(side * s * 0.09, s * 0.6, -s * (0.1 + 0.1 * float(pair)))
			add_petal(out, 12, 8, func(u: float, v: float) -> Vector3:
				var t: float = u * 2.0 - 1.0
				var half: float = 0.4 * pow(maxf(sin(PI * clampf(pow(v, 1.25) * 0.93 + 0.05, 0.0, 1.0)), 0.0), 0.62)
				return foot + stand * (Vector3(-t * half, v, 0.05 * cos(t * 4.0) * v) * long),
				func(u: float, v: float) -> Color:
					var edge: float = smoothstep(0.6, 1.0, maxf(absf(u * 2.0 - 1.0), v))
					return Color(Color(0.84, 0.92, 1.0).lerp(Color(1.0, 1.0, 1.0), edge), 0.0),
				func(_u: float, _v: float) -> Color: return Color(0.92, 0.96, 1.0, 0.0), s * 0.02)
		# Stubby feet tucked underneath.
		for step in range(2):
			add_sphere(out, Vector3(side * s * 0.14, s * 0.035, s * (0.12 - 0.26 * float(step))), s * 0.05, brown, 6, 10, Vector3(1.0, 0.8, 1.2))


func _mushroom(out: MeshArrays) -> void:
	var s: float = size
	var stem := Color(0.98, 0.94, 0.85, 0.0)
	# A chubby stem, fattest at the foot, leaning a touch.
	add_surface(out, 14, 22, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = lerpf(0.165, 0.1, smoothstep(0.05, 0.75, v)) * smoothstep(-0.12, 0.08, v) * (1.0 + 0.03 * cos(a * 3.0))
		return Vector3(cos(a) * r + 0.02 * v * v, v * 0.52, sin(a) * r) * s,
		func(u: float, v: float) -> Color: return Color(stem.lerp(Color(0.93, 0.84, 0.7), 0.4 * (1.0 - smoothstep(0.0, 0.3, v)) + 0.08 * sin(u * TAU * 9.0)), 0.0))
	# A little frilled skirt under the cap.
	add_petal(out, 4, 40, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = lerpf(0.1, 0.175, v) + 0.01 * v * sin(a * 9.0)
		return Vector3(cos(a) * r + 0.01, 0.4 - 0.07 * v * v + 0.008 * v * sin(a * 9.0 + 1.0), sin(a) * r) * s,
		func(_u: float, _v: float) -> Color: return Color(stem.lightened(0.3), 0.0), func(_u: float, _v: float) -> Color: return stem, s * 0.004)
	# The cap: a plump dome whose rim rolls under to meet the gills.
	var cap: Callable = func(a: float, t: float) -> Vector3:
		# t: 0 under the rim, 1 at the crown.
		var bend: float = lerpf(-0.95, PI * 0.5, t)
		var r: float = 0.33 * cos(maxf(bend, 0.0)) + 0.09 * cos(bend)
		var y: float = 0.5 + (0.31 * sin(bend) if bend > 0.0 else 0.075 * sin(bend))
		return Vector3(cos(a) * r * (1.0 + 0.02 * cos(a * 2.0)) + 0.02, y, sin(a) * r) * s
	add_surface(out, 24, 36, func(u: float, v: float) -> Vector3: return cap.call(u * TAU, v),
		func(_u: float, v: float) -> Color:
			var shade: float = lerpf(0.82, 1.0, smoothstep(0.1, 0.5, v))
			return Color(shade, shade, shade, 1.0))
	add_surface(out, 4, 72, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = lerpf(0.09, 0.39, v)
		return Vector3(cos(a) * r + 0.02, 0.47 - 0.025 * v + 0.012 * cos(a * 36.0) * sin(v * PI), sin(a) * r) * s,
		func(u: float, _v: float) -> Color: return Color(Color(0.95, 0.87, 0.75).darkened(0.12 * (0.5 - 0.5 * cos(u * TAU * 36.0))), 0.0))
	# Raised white spots hugging the cap, big near the crown, small at the rim.
	var spots: Array = [[0.4, 0.93, 0.085], [1.5, 0.66, 0.07], [2.75, 0.72, 0.075], [3.9, 0.64, 0.066], [5.05, 0.74, 0.07], [0.35, 0.56, 0.05], [2.1, 0.46, 0.045], [3.35, 0.47, 0.05], [4.5, 0.45, 0.042], [5.7, 0.49, 0.05], [0.95, 0.42, 0.036]]
	for spot: Array in spots:
		var a: float = float(spot[0])
		var t: float = float(spot[1])
		var p: Vector3 = cap.call(a, t)
		var up: Vector3 = (cap.call(a, t + 0.01) - p).normalized()
		var round_way: Vector3 = (cap.call(a + 0.02, t) - p).normalized()
		var n: Vector3 = up.cross(round_way).normalized()
		add_blob(out, Transform3D(Basis(round_way, n, round_way.cross(n)), p), s * float(spot[2]), Color(1.0, 0.99, 0.95, 0.0), Vector3(1.0, 0.28, 0.9), 6, 12)
