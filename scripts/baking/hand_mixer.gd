class_name HandMixer
extends MixTool
## The electric hand mixer: hold the button and it whirs; it does the work by
## itself, faster if it wanders round the bowl.

## It is held turned, so that its side shows.
const TURNED: float = -1.12
const APART: float = 0.21

var _beaters: Array[Node3D] = []
var _slider: Node3D
var _power: float = 0.0
var _wander: float = 0.0


func hint() -> String:
	return "Hold the button to whisk, and wander round the bowl"


func arrive() -> void:
	_body = model(_beaters)
	add_child(_body)
	_slider = _body.find_child("Slider", true, false)
	_body.position = pot + Vector3(spot.x, 4.2, spot.y)
	ready_to_mix = true


func press() -> void:
	super.press()
	stage.play(&"tock", -10.0, 0.7)


func touches() -> PackedVector2Array:
	if _power < 0.15:
		return PackedVector2Array()
	var side := Vector2(cos(_body.rotation.y), -sin(_body.rotation.y)) * APART
	return PackedVector2Array([spot + side, spot - side])


func work(delta: float) -> float:
	_time += delta
	var before: Vector2 = spot
	follow(delta, lerpf(70.0, 170.0, done), 7.0)
	_power = move_toward(_power, 1.0 if stage.pressed else 0.0, delta * (3.0 if stage.pressed else 2.2))
	var moved: float = (spot - before).length() / maxf(delta, 0.001)
	_wander = lerpf(_wander, clampf(moved * 0.8, 0.0, 1.0), 1.0 - exp(-2.5 * delta))
	var turned: float = 0.0
	if spot.length() > 0.14 and before.length() > 0.14:
		turned = wrapf(spot.angle() - before.angle(), -PI, PI) / maxf(delta, 0.001)
	spin = lerpf(spin, turned * 0.7 + 3.2 * _power, 1.0 - exp(-3.0 * delta))
	_slider.position.z = lerpf(0.3, -0.02, _power)
	for k in range(2):
		_beaters[k].rotation.y += (1.0 if k == 0 else -1.0) * _power * 23.0 * delta
	# It hums in the hand, and works harder while there are lumps.
	var hum: float = 0.012 * _power * (1.0 + (1.0 - done))
	var foot := pot + Vector3(spot.x + sin(_time * 71.0) * hum, level - pot.y - 0.14 + sin(_time * 83.0) * hum + 0.22 * (1.0 - _power) * (0.0 if stage.pressed else 1.0), spot.y)
	_body.position = _body.position.lerp(foot, 1.0 - exp(-18.0 * delta))
	_body.rotation = Vector3(0.12 + speed.y * 0.02, TURNED, -speed.x * 0.02)
	if _power > 0.02:
		stage.audio.hold_loop(&"whir", 0.5 * _power, 0.55 + 0.4 * _power + 0.12 * done, 9.0)
		stage.audio.hold_loop(&"trickle", 0.22 * _power, 0.7 + 0.3 * done, 6.0)
	_round += _power * delta * _wander
	_loose += _power * delta * (1.0 - _wander)
	return delta * _power * (0.09 + 0.08 * _wander)


func care() -> float:
	return 0.8 + 0.2 * clampf(_round / maxf(_round + _loose, 0.01) * 1.5, 0.0, 1.0)


func leave() -> void:
	super.leave()
	stage.play(&"tock", -10.0, 0.6)


## Standing on its beaters: an old hand mixer in two halves of sage and cream
## enamel, with its speed slider, a button to let go of the beaters, vents for
## the motor and a cord.
static func model(beaters: Array[Node3D]) -> Node3D:
	var root := Node3D.new()
	var enamel: ShaderMaterial = Pantry.homeware("mixer_sage", {"paint": Color(0.56, 0.63, 0.5), "under": Color(0.75, 0.73, 0.68), "wear": 0.12, "mottle": 0.03, "rough": 0.24, "glazed": 0.55, "metal_under": 0.6})
	var cream: ShaderMaterial = Pantry.homeware("mixer_cream", {"paint": Color(0.92, 0.88, 0.78), "wear": 0.0, "mottle": 0.03, "rough": 0.3, "glazed": 0.5})
	var chrome: StandardMaterial3D = BakeProps.steel()
	var dark: StandardMaterial3D = Materials.standard(Color(0.17, 0.14, 0.13), 0.6)
	const HIGH: float = 1.42
	for side: float in [-1.0, 1.0]:
		var beater := Node3D.new()
		beater.position = Vector3(side * APART, HIGH, 0.0)
		root.add_child(beater)
		beater.add_child(Pantry.node(Pantry.kept("beater", _beater), chrome))
		beaters.append(beater)
	# The body lies along z, its nose towards the back of the counter.
	var back := Basis(Vector3.RIGHT, PI * 0.5)
	var at := Vector3(0.0, HIGH + 0.24, 0.1)
	var rows: Array = [[-0.64, 0.0, 0.0], [-0.62, 0.17, 0.13], [-0.52, 0.31, 0.24], [-0.3, 0.4, 0.31], [0.05, 0.43, 0.335], [0.45, 0.415, 0.32], [0.82, 0.36, 0.28], [1.02, 0.25, 0.19], [1.08, 0.12, 0.09], [1.085, 0.0, 0.0]]
	var whole: Array = []
	for row: Array in rows:
		whole.append([Vector3(0.0, row[0], 0.0), row[1], row[2]])
	root.add_child(Pantry.node(Pantry.kept("mixer_body", func() -> ArrayMesh: return KitchenProps.laid(KitchenProps.loft(whole, 0.8), back)), enamel, at))
	# The lower half is cream and stands out a hair; a chrome strip hides the seam.
	root.add_child(Pantry.node(Pantry.kept("mixer_belly", func() -> ArrayMesh:
		var out := MeshArrays.new()
		DecorationBuilder.add_surface(out, 40, 30, func(u: float, v: float) -> Vector3:
			var f: float = clampf(v, 0.001, 0.999) * float(rows.size() - 1)
			var i: int = mini(int(f), rows.size() - 2)
			var a: Array = rows[maxi(i - 1, 0)]
			var b: Array = rows[i]
			var c: Array = rows[i + 1]
			var d: Array = rows[mini(i + 2, rows.size() - 1)]
			var t: float = f - float(i)
			var turn: float = lerpf(PI + 0.12, TAU - 0.12, u)
			var x: float = cos(turn)
			var y: float = sin(turn)
			var grow: float = 1.022
			return Vector3(signf(x) * pow(absf(x), 0.8) * maxf(cubic_interpolate(b[1], c[1], a[1], d[1], t), 0.0) * grow, signf(y) * pow(absf(y), 0.8) * maxf(cubic_interpolate(b[2], c[2], a[2], d[2], t), 0.0) * grow, cubic_interpolate(b[0], c[0], a[0], d[0], t)),
			func(_u: float, _v: float) -> Color: return Color(1.0, 0.0, 0.0))
		return out.to_mesh()), _both_sides(cream), at))
	var strip := MeshArrays.new()
	for side: float in [-1.0, 1.0]:
		var line: Array = []
		var thick: Array = []
		for row: Array in rows.slice(1, 9):
			line.append(Vector3(side * float(row[1]) * 1.005, -0.03, row[0]))
			thick.append(0.017)
		Pantry.add_curve(strip, line, thick, 8)
	root.add_child(Pantry.node(strip.to_mesh(), chrome, at))
	# The handle: one piece with a softer grip let into its underside.
	var bow: Array = [Vector3(0.0, 0.44, -0.3), Vector3(0.0, 0.68, -0.31), Vector3(0.0, 0.85, -0.16), Vector3(0.0, 0.89, 0.18), Vector3(0.0, 0.87, 0.58), Vector3(0.0, 0.76, 0.86), Vector3(0.0, 0.55, 0.95), Vector3(0.0, 0.36, 0.88)]
	root.add_child(Pantry.node(Pantry._tube(bow, [0.14, 0.115, 0.105, 0.1, 0.105, 0.108, 0.115, 0.14], 18), enamel, Vector3(0.0, HIGH, 0.0)))
	root.add_child(Pantry.node(Pantry._tube([Vector3(0.0, 0.825, 0.0), Vector3(0.0, 0.835, 0.2), Vector3(0.0, 0.82, 0.5), Vector3(0.0, 0.79, 0.64)], [0.05, 0.094, 0.094, 0.05], 16), cream, Vector3(0.0, HIGH, 0.0)))
	# Under the thumb: the slot with its marks, the slider, and the red button.
	var slot := Pantry.node(BakeProps.rounded_box(Vector3(0.075, 0.03, 0.46), 0.014), dark, Vector3(0.0, HIGH + 0.985, 0.15))
	root.add_child(slot)
	for k in range(4):
		root.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.03, 0.006, 0.008), 0.002), Materials.standard(Color(0.95, 0.92, 0.84), 0.6), Vector3(0.063, HIGH + 0.982, 0.3 - 0.107 * float(k))))
	var slider := Node3D.new()
	slider.name = "Slider"
	slider.position = Vector3(0.0, HIGH + 1.0, 0.3)
	root.add_child(slider)
	slider.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.1, 0.06, 0.09), 0.02), chrome))
	for k in range(3):
		slider.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.085, 0.014, 0.01), 0.004), dark, Vector3(0.0, 0.03, -0.022 + 0.022 * float(k))))
	var eject := Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.062, 0.0), Vector2(0.066, 0.02), Vector2(0.05, 0.05), Vector2(0.0, 0.056)], 24), Materials.standard(Color(0.64, 0.24, 0.18), 0.35), Vector3(0.0, HIGH + 0.92, -0.2))
	eject.rotation.x = -0.75
	root.add_child(eject)
	for side: float in [-1.0, 1.0]:
		root.add_child(Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.078, 0.03), Vector2(0.078, 0.07), Vector2(0.1, 0.09), Vector2(0.1, 0.16), Vector2(0.0, 0.17)], 28), chrome, Vector3(side * APART, HIGH - 0.13, 0.0)))
		# Slits for the motor to breathe, and the maker's name.
		for k in range(5):
			var slit := Pantry.node(BakeProps.rounded_box(Vector3(0.03, 0.15 - 0.012 * absf(float(k) - 2.0), 0.024), 0.01), dark, Vector3(side * 0.402, HIGH + 0.3, 0.5 + 0.062 * float(k)))
			slit.rotation.z = side * 0.18
			root.add_child(slit)
		var words: Label3D = Pantry.flat_words("Mabel", 0.17, Color(0.93, 0.89, 0.79), PaperSlip.hand())
		words.position = Vector3(side * 0.442, HIGH + 0.3, 0.08)
		words.rotation = Vector3(0.0, side * PI * 0.5, 0.0)
		root.add_child(words)
	# The cord leaves at the back of the hand and hangs off over the counter.
	root.add_child(Pantry.node(Pantry._tube([Vector3(0.0, 0.3, 1.12), Vector3(0.0, 0.29, 1.3)], [0.055, 0.036], 12), dark, Vector3(0.0, HIGH, 0.0)))
	# (It lies along the counter, not along the mixer, and ends out of sight.)
	var cord := Pantry.node(Pantry._tube([Vector3.ZERO, Vector3(-0.42, -0.07, 0.17), Vector3(-1.1, -0.36, 0.14), Vector3(-2.1, -0.56, -0.05), Vector3(-3.6, -0.5, -0.25), Vector3(-8.5, 0.3, -0.5)], [0.026, 0.026, 0.026, 0.026, 0.026, 0.026], 9), Materials.standard(Color(0.45, 0.33, 0.25), 0.95), Vector3(0.0, HIGH + 0.29, 1.28))
	cord.rotation.y = -TURNED
	root.add_child(cord)
	root.scale = Vector3.ONE * 0.95
	return root


## The enamel again, for a thin skin that is open at its edges.
static func _both_sides(material: ShaderMaterial) -> ShaderMaterial:
	return material


## Four flat strips bent round a rod, joined at the foot. Hangs from y = 0.
static func _beater() -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_tube(out, PackedVector3Array([Vector3(0.0, 0.05, 0.0), Vector3(0.0, -0.7, 0.0), Vector3(0.0, -1.34, 0.0)]), PackedFloat32Array([0.034, 0.03, 0.026]), Color.WHITE, 12)
	# A collar, and the little cross that catches in the mixer.
	DecorationBuilder.add_tube(out, PackedVector3Array([Vector3(0.0, -0.2, 0.0), Vector3(0.0, -0.21, 0.0), Vector3(0.0, -0.27, 0.0), Vector3(0.0, -0.28, 0.0)]), PackedFloat32Array([0.03, 0.055, 0.055, 0.03]), Color.WHITE, 16)
	DecorationBuilder.add_tube(out, PackedVector3Array([Vector3(0.0, -0.64, 0.0), Vector3(0.0, -0.65, 0.0), Vector3(0.0, -0.69, 0.0), Vector3(0.0, -0.7, 0.0)]), PackedFloat32Array([0.03, 0.05, 0.05, 0.03]), Color.WHITE, 14)
	for k in range(4):
		var turn: float = TAU * float(k) / 4.0
		var side := Vector3(cos(turn), 0.0, sin(turn))
		var across := Vector3(-sin(turn), 0.0, cos(turn))
		var line: Array = [Vector2(0.03, -0.67), Vector2(0.14, -0.74), Vector2(0.2, -0.9), Vector2(0.2, -1.12), Vector2(0.14, -1.29), Vector2(0.02, -1.35)]
		DecorationBuilder.add_surface(out, 14, 30, func(u: float, v: float) -> Vector3:
			var f: float = v * 4.999
			var i: int = int(f)
			var p: Vector2 = (line[i] as Vector2).cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, 5)], f - float(i))
			var q: Vector2 = Vector2.from_angle(-u * TAU) * Vector2(0.008, 0.036)
			return side * (p.x + q.x) + across * q.y + Vector3(0.0, p.y, 0.0),
			func(_u: float, _v: float) -> Color: return Color.WHITE)
	return out.to_mesh()
