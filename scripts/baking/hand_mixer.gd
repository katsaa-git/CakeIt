class_name HandMixer
extends MixTool
## The electric hand mixer: hold the button and it whirs; it does the work by
## itself, faster if it wanders round the bowl.

const APART: float = 0.21

var _beaters: Array[Node3D] = []
var _power: float = 0.0
var _wander: float = 0.0


func hint() -> String:
	return "Hold the mouse button to whisk, and wander round the bowl"


func arrive() -> void:
	_body = model(_beaters)
	add_child(_body)
	_body.position = pot + Vector3(spot.x, 4.2, spot.y)
	ready_to_mix = true


func press() -> void:
	super.press()
	stage.play(&"tick", -8.0, 0.8)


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
	for k in range(2):
		_beaters[k].rotation.y += (1.0 if k == 0 else -1.0) * _power * 23.0 * delta
	# It hums in the hand, and works harder while there are lumps.
	var hum: float = 0.012 * _power * (1.0 + (1.0 - done))
	var foot := pot + Vector3(spot.x + sin(_time * 71.0) * hum, level - pot.y - 0.14 + sin(_time * 83.0) * hum + 0.22 * (1.0 - _power) * (0.0 if stage.pressed else 1.0), spot.y)
	_body.position = _body.position.lerp(foot, 1.0 - exp(-18.0 * delta))
	_body.rotation = Vector3(0.12 + speed.y * 0.02, -0.5, -speed.x * 0.02)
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
	stage.play(&"tick", -8.0, 0.7)


## Standing on its beaters: a round pastel body with a loop to hold it by.
static func model(beaters: Array[Node3D]) -> Node3D:
	var root := Node3D.new()
	var enamel: StandardMaterial3D = Props.glaze(KitchenProps.MINT, 0.22)
	var cream: StandardMaterial3D = Props.glaze(KitchenProps.CREAM, 0.24)
	const HIGH: float = 1.42
	for side: float in [-1.0, 1.0]:
		var beater := Node3D.new()
		beater.position = Vector3(side * APART, HIGH, 0.0)
		root.add_child(beater)
		beater.add_child(KitchenProps.node(KitchenProps.whisk(0.74, 0.2, 3, 0.017), BakeProps.steel(), Vector3(0.0, -0.68, 0.0)))
		var rod := CylinderMesh.new()
		rod.top_radius = 0.032
		rod.bottom_radius = 0.032
		rod.height = 0.8
		beater.add_child(KitchenProps.node(rod, BakeProps.steel(), Vector3(0.0, -0.36, 0.0)))
		beaters.append(beater)
	# The body lies along z, its nose towards the back of the counter.
	var back := Basis(Vector3.RIGHT, PI * 0.5)
	var body: MeshArrays = KitchenProps.loft([[Vector3(0.0, -0.62, 0.0), 0.0, 0.0], [Vector3(0.0, -0.6, 0.0), 0.2, 0.15], [Vector3(0.0, -0.46, 0.0), 0.36, 0.27], [Vector3(0.0, -0.05, 0.0), 0.43, 0.33], [Vector3(0.0, 0.45, 0.02), 0.41, 0.31], [Vector3(0.0, 0.9, 0.05), 0.33, 0.25], [Vector3(0.0, 1.05, 0.05), 0.18, 0.14], [Vector3(0.0, 1.07, 0.05), 0.0, 0.0]], 0.8)
	root.add_child(KitchenProps.node(KitchenProps.laid(body, back), enamel, Vector3(0.0, HIGH + 0.24, 0.1)))
	var band: MeshArrays = KitchenProps.loft([[Vector3(0.0, -0.06, 0.0), 0.425, 0.325], [Vector3(0.0, -0.04, 0.0), 0.447, 0.347], [Vector3(0.0, 0.04, 0.0), 0.447, 0.347], [Vector3(0.0, 0.06, 0.0), 0.425, 0.325]], 0.8)
	root.add_child(KitchenProps.node(KitchenProps.laid(band, back), cream, Vector3(0.0, HIGH + 0.24, 0.12)))
	var grip := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for p: Vector3 in [Vector3(0.0, 0.42, -0.24), Vector3(0.0, 0.68, -0.27), Vector3(0.0, 0.83, -0.12), Vector3(0.0, 0.86, 0.2), Vector3(0.0, 0.84, 0.6), Vector3(0.0, 0.72, 0.86), Vector3(0.0, 0.5, 0.92), Vector3(0.0, 0.38, 0.86)]:
		points.append(p + Vector3(0.0, HIGH, 0.0))
		radii.append(0.11)
	var smooth := PackedVector3Array()
	var even := PackedFloat32Array()
	for i in range(points.size() - 1):
		for k in range(6):
			smooth.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / 6.0))
			even.append(0.105)
	DecorationBuilder.add_tube(grip, smooth, even, Color.WHITE, 16)
	root.add_child(KitchenProps.node(grip.to_mesh(), cream))
	# A button for the thumb, two collars for the beaters, a heart on each side.
	root.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.13, 0.09, 0.2), 0.04), Props.glaze(KitchenProps.PINK, 0.3), Vector3(0.0, HIGH + 0.96, 0.08)))
	for side: float in [-1.0, 1.0]:
		var collar := CylinderMesh.new()
		collar.top_radius = 0.09
		collar.bottom_radius = 0.075
		collar.height = 0.12
		root.add_child(KitchenProps.node(collar, KitchenProps.brass(), Vector3(side * APART, HIGH - 0.05, 0.0)))
		var badge: MeshInstance3D = KitchenProps.heart(0.12, KitchenProps.PINK, 0.05)
		badge.rotation.y = side * PI * 0.5
		badge.position = Vector3(side * 0.4, HIGH + 0.26, 0.42)
		root.add_child(badge)
	root.scale = Vector3.ONE * 0.95
	return root
