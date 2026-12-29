class_name StandMixer
extends MixTool
## The stand mixer: it is set down on the counter and the bowl clicks into its
## plate. Click to lower its head, then hold the button: it does the rest.

const UP: float = 0.56
const COLUMN: float = -2.02
const HINGE: float = 2.42
const HUB: float = 2.02
const PLATE: float = 0.3

var _head: Node3D
var _whisk: Node3D
var _lever: Node3D
var _lock: Node3D
var _power: float = 0.0
var _lowered: bool = false
var _orbit: float = 0.0


func look() -> void:
	if _lowered:
		stage.look(Vector3(-0.35, 1.4, -0.35), 0.48, 10.2)
	else:
		# Room for the head while it is up.
		stage.look(Vector3(-0.25, 1.95, -0.35), 0.44, 11.6)


func build() -> void:
	_body = model()
	add_child(_body)
	_head = _body.get_node("Head")
	_whisk = _head.get_node("Whisk")
	_lever = _head.get_node("Lever")
	_lock = _body.get_node("Lock")
	_head.rotation.z = UP


func hint() -> String:
	return "Hold the button and let it whisk" if _lowered else "Click the mixer to lower its head"


## Two hands carry it in; then the bowl goes onto its plate.
func arrive() -> void:
	counter.make_room()
	var place := Vector3(0.0, KitchenCounter.THICK, 0.0)
	_body.position = place + Vector3(-7.0, 4.2, -0.4)
	var bowl: Node3D = counter.bowl
	var tween: Tween = create_tween()
	tween.tween_property(bowl, "position", Vector3(0.9, 0.0, 1.7), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_body, "position", place + Vector3(0.0, 0.35, 0.0), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position", place, 0.14).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"thunk", -3.0, 0.8)
		stage.context.camera.nudge(Vector3.DOWN, 0.03))
	tween.tween_method(func(t: float) -> void:
		bowl.position = Vector3(0.9, 0.0, 1.7).lerp(Vector3(0.0, PLATE, 0.0), t) + Vector3(0.0, sin(t * PI) * 0.4, 0.0), 0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE)
	# A quarter turn, and it is held.
	tween.tween_property(bowl, "rotation:y", 0.28, 0.14)
	tween.tween_callback(func() -> void:
		stage.play(&"tok", -5.0, 0.8)
		ready_to_mix = true)


func press() -> void:
	super.press()
	if not ready_to_mix:
		return
	if _lowered:
		stage.play(&"tock", -10.0, 0.7)
		return
	_lowered = true
	ready_to_mix = false
	look()
	stage.play(&"swish", -10.0, 0.8)
	var tween: Tween = create_tween()
	tween.tween_property(_head, "rotation:z", 0.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"thunk", -5.0, 1.2)
		stage.context.camera.nudge(Vector3.DOWN, 0.02))
	tween.tween_property(_head, "rotation:z", 0.016, 0.07)
	tween.tween_property(_head, "rotation:z", 0.0, 0.09)
	tween.tween_property(_lock, "rotation:z", -0.75, 0.13)
	tween.tween_callback(func() -> void:
		stage.play(&"tok", -9.0, 1.2)
		ready_to_mix = true
		stage.hint_changed.emit(hint()))


func touches() -> PackedVector2Array:
	return PackedVector2Array([spot]) if _lowered and _power > 0.1 else PackedVector2Array()


func work(delta: float) -> float:
	if not _lowered:
		return 0.0
	_time += delta
	_power = move_toward(_power, 1.0 if stage.pressed else 0.0, delta * (1.3 if stage.pressed else 1.6))
	_lever.position.x = LEVER_FROM + (LEVER_TO - LEVER_FROM) * _power
	_orbit += _power * delta * lerpf(4.2, 6.4, done)
	spot = Vector2.from_angle(_orbit) * 0.4
	_whisk.position = Vector3(HUB + spot.x, -0.3, spot.y)
	_whisk.rotation.y -= _power * delta * 15.0
	spin = lerpf(spin, _power * lerpf(2.6, 4.6, done), 1.0 - exp(-2.5 * delta))
	var hum: float = 0.004 * _power * (1.6 - done)
	_head.position = Vector3(COLUMN + sin(_time * 61.0) * hum, HINGE + sin(_time * 73.0) * hum, 0.0)
	if _power > 0.02:
		stage.audio.hold_loop(&"whir", 0.5 * _power, 0.45 + 0.35 * _power + 0.1 * done, 9.0)
		stage.audio.hold_loop(&"trickle", 0.25 * _power, 0.6 + 0.3 * done, 6.0)
	return delta * _power * 0.2


func care() -> float:
	return 1.0


## The head comes up dripping, the bowl comes off, and the mixer goes back to
## its shelf.
func leave() -> void:
	ready_to_mix = false
	stage.play(&"tock", -10.0, 0.6)
	var bowl: Node3D = counter.bowl
	create_tween().tween_property(_lever, "position:x", LEVER_FROM, 0.2)
	var tween: Tween = create_tween()
	tween.tween_property(_lock, "rotation:z", 0.0, 0.1)
	tween.tween_property(_head, "rotation:z", UP, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.4)
	tween.tween_method(func(t: float) -> void:
		bowl.position = Vector3(0.0, PLATE, 0.0).lerp(Vector3(0.9, 0.0, 1.6), t) + Vector3(0.0, sin(t * PI) * 0.3, 0.0), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(stage.play.bind(&"tock", -9.0, 0.7))
	tween.tween_property(_body, "position", _body.position + Vector3(-7.0, 4.4, -0.4), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(bowl, "position", Vector3.ZERO, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func leaving() -> float:
	return 1.9


func drip() -> Vector3:
	return _whisk.to_global(Vector3(0.0, -1.5, 0.0))


# --- What it looks like ------------------------------------------------------------------

const LEVER_FROM: float = 0.38
const LEVER_TO: float = 0.8


## An old enamelled stand mixer. Its parts that move: Head (with Whisk and
## Lever) and Lock.
static func model() -> Node3D:
	var root := Node3D.new()
	var enamel: ShaderMaterial = Pantry.homeware("mixer_stand", {"paint": Color(0.55, 0.62, 0.49), "under": Color(0.75, 0.73, 0.68), "wear": 0.14, "mottle": 0.03, "rough": 0.22, "glazed": 0.6, "metal_under": 0.6})
	var cream: ShaderMaterial = Pantry.homeware("mixer_cream", {"paint": Color(0.92, 0.88, 0.78), "wear": 0.0, "mottle": 0.03, "rough": 0.3, "glazed": 0.5})
	var chrome: StandardMaterial3D = BakeProps.steel()
	var dark: StandardMaterial3D = Materials.standard(Color(0.17, 0.14, 0.13), 0.6)
	# Rubber feet, the base with room for the bowl, and the neck growing out of it.
	for at: Vector3 in [Vector3(0.75, 0.02, 0.78), Vector3(0.75, 0.02, -0.78), Vector3(-2.35, 0.02, 0.7), Vector3(-2.35, 0.02, -0.7)]:
		var foot := CylinderMesh.new()
		foot.top_radius = 0.17
		foot.bottom_radius = 0.15
		foot.height = 0.07
		root.add_child(Pantry.node(foot, dark, at))
	root.add_child(Pantry.node(_enamelled([[Vector3(-0.85, 0.05, 0.0), 0.0, 0.0], [Vector3(-0.85, 0.05, 0.0), 1.92, 1.0], [Vector3(-0.85, 0.08, 0.0), 2.0, 1.08], [Vector3(-0.85, 0.16, 0.0), 2.03, 1.11], [Vector3(-0.85, 0.235, 0.0), 1.96, 1.04], [Vector3(-0.85, 0.27, 0.0), 1.8, 0.9], [Vector3(-0.85, 0.27, 0.0), 0.0, 0.0]], 0.62), enamel))
	root.add_child(Pantry.node(_enamelled([[Vector3(COLUMN, 0.18, 0.0), 0.8, 0.88], [Vector3(COLUMN + 0.02, 0.36, 0.0), 0.63, 0.73], [Vector3(COLUMN + 0.02, 0.8, 0.0), 0.47, 0.56], [Vector3(COLUMN, 1.5, 0.0), 0.42, 0.49], [Vector3(COLUMN - 0.02, 1.95, 0.0), 0.46, 0.5], [Vector3(COLUMN - 0.02, 2.16, 0.0), 0.5, 0.53], [Vector3(COLUMN - 0.02, 2.22, 0.0), 0.44, 0.48], [Vector3(COLUMN - 0.02, 2.24, 0.0), 0.0, 0.0]], 0.8), enamel))
	# A chrome line round the foot, and the plate the bowl turns into.
	var line := MeshArrays.new()
	Pantry.add_ring(line, 1.0, 0.115, 0.02, func(p: Vector3) -> Vector3:
		return Vector3(-0.85 + signf(p.x) * pow(absf(p.x), 0.62) * 2.025, p.y, signf(p.z) * pow(absf(p.z), 0.62) * 1.105), 120)
	root.add_child(Pantry.node(line.to_mesh(), chrome))
	root.add_child(Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.84, 0.0), Vector2(0.86, 0.02), Vector2(0.86, 0.07), Vector2(0.82, 0.09), Vector2(0.74, 0.09), Vector2(0.72, 0.045), Vector2(0.0, 0.04)], 64), chrome, Vector3(0.0, 0.26, 0.0)))
	for k in range(3):
		var a: float = TAU * float(k) / 3.0 + 0.5
		var lug := Pantry.node(BakeProps.rounded_box(Vector3(0.12, 0.06, 0.24), 0.02), chrome, Vector3(cos(a) * 0.8, 0.36, sin(a) * 0.8))
		lug.rotation.y = -a
		root.add_child(lug)
	# The joint: a pin right through, with a slotted screw at each end.
	var pin := CylinderMesh.new()
	pin.top_radius = 0.1
	pin.bottom_radius = 0.1
	pin.height = 1.12
	var hinge := Pantry.node(pin, chrome, Vector3(COLUMN, 2.12, 0.0))
	hinge.rotation.x = PI * 0.5
	root.add_child(hinge)
	for side: float in [-1.0, 1.0]:
		root.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.13, 0.02, 0.012), 0.005), dark, Vector3(COLUMN, 2.12, side * 0.561)))
	# The lever that locks the head, with its round knob.
	var lock := Node3D.new()
	lock.name = "Lock"
	lock.position = Vector3(COLUMN + 0.05, 1.72, 0.5)
	root.add_child(lock)
	lock.add_child(Pantry.node(Pantry._tube([Vector3(0.0, 0.0, 0.0), Vector3(0.05, 0.0, 0.08), Vector3(0.24, 0.02, 0.1)], [0.045, 0.034, 0.028], 12), chrome))
	lock.add_child(Pantry.node(_ball(0.07), dark, Vector3(0.27, 0.022, 0.1)))
	# The cord, off to the wall.
	root.add_child(Pantry.node(Pantry._tube([Vector3(-2.7, 0.18, -0.3), Vector3(-2.95, 0.16, -0.36)], [0.07, 0.045], 12), dark))
	root.add_child(Pantry.node(Pantry._tube([Vector3(-2.93, 0.16, -0.36), Vector3(-3.15, 0.05, -0.5), Vector3(-3.2, 0.035, -1.0), Vector3(-2.7, 0.035, -1.6), Vector3(-2.9, 0.035, -2.4), Vector3(-3.6, 0.035, -3.6)], [0.032, 0.032, 0.032, 0.032, 0.032, 0.032], 9), Materials.standard(Color(0.82, 0.74, 0.6), 0.9)))
	root.add_child(_head_model(enamel, cream, chrome, dark))
	return root


## Lies along +x from the joint: the motor's long loaf, its cream underside
## and everything that is screwed to it.
static func _head_model(enamel: ShaderMaterial, cream: ShaderMaterial, chrome: StandardMaterial3D, dark: StandardMaterial3D) -> Node3D:
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(COLUMN, HINGE, 0.0)
	const Y: float = 0.36
	var rows: Array = [[-0.78, 0.0, 0.0], [-0.765, 0.2, 0.21], [-0.68, 0.36, 0.38], [-0.45, 0.5, 0.53], [0.0, 0.57, 0.605], [0.7, 0.6, 0.64], [1.5, 0.575, 0.615], [2.1, 0.5, 0.535], [2.45, 0.4, 0.43], [2.6, 0.29, 0.31], [2.63, 0.0, 0.0]]
	var whole: Array = []
	for row: Array in rows:
		whole.append([Vector3(0.0, row[0], 0.0), row[1], row[2]])
	var along := Basis(Vector3.BACK, -PI * 0.5)
	head.add_child(Pantry.node(Pantry.kept("stand_head", func() -> ArrayMesh: return KitchenProps.laid(_red(KitchenProps.loft(whole, 0.86, 64)), along)), enamel, Vector3(0.0, Y, 0.0)))
	# A chrome belt all the way round, low on its sides.
	var belt := MeshArrays.new()
	var low: float = -0.2
	for side: float in [-1.0, 1.0]:
		var line: Array = []
		var thick: Array = []
		for row: Array in rows.slice(2, 10):
			var part: float = clampf(low / float(row[1]), -0.9, 0.9)
			var wide: float = pow(maxf(1.0 - pow(absf(part), 2.0 / 0.86), 0.0), 0.43) * float(row[2])
			line.append(Vector3(row[0], low, side * (wide + 0.004)))
			thick.append(0.026)
		Pantry.add_curve(belt, line, thick, 10)
	head.add_child(Pantry.node(belt.to_mesh(), chrome, Vector3(0.0, Y, 0.0)))
	# The seam where the motor's cap comes off, with its two screws.
	var seam := MeshArrays.new()
	Pantry.add_ring(seam, 1.0, 0.0, 0.011, func(p: Vector3) -> Vector3: return Vector3(-0.3, signf(p.x) * pow(absf(p.x), 0.86) * 0.531, signf(p.z) * pow(absf(p.z), 0.86) * 0.563), 80, 6)
	head.add_child(Pantry.node(seam.to_mesh(), dark, Vector3(0.0, Y, 0.0)))
	for k in range(6):
		var slit := Pantry.node(BakeProps.rounded_box(Vector3(0.036, 0.26 - 0.02 * absf(float(k) - 2.5), 0.05), 0.014), dark, Vector3(-0.36 - 0.068 * float(k), Y + 0.1, 0.528 - 0.022 * float(k) - 0.007 * float(k * k)))
		slit.rotation.y = -0.2 - 0.1 * float(k)
		head.add_child(slit)
	# The hub at the front: a ribbed cap and the knob that holds it.
	var cap := Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.285, 0.03), Vector2(0.285, 0.1), Vector2(0.25, 0.13), Vector2(0.2, 0.135), Vector2(0.19, 0.16), Vector2(0.0, 0.17)], 48), chrome, Vector3(2.55, Y, 0.0))
	cap.rotation.z = -PI * 0.5
	head.add_child(cap)
	head.add_child(Pantry.node(Pantry._tube([Vector3(2.4, Y + 0.02, 0.4), Vector3(2.4, Y + 0.02, 0.56)], [0.035, 0.03], 10), chrome))
	head.add_child(Pantry.node(_ball(0.085), dark, Vector3(2.4, Y + 0.02, 0.6)))
	# The speed lever in its slot, with a mark for every speed.
	head.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.62, 0.075, 0.05), 0.024), dark, Vector3(0.59, Y - 0.03, 0.622)))
	for k in range(6):
		head.add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.012, 0.045, 0.02), 0.004), cream, Vector3(0.35 + 0.096 * float(k), Y + 0.055, 0.633)))
	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = Vector3(LEVER_FROM, Y - 0.03, 0.63)
	head.add_child(lever)
	lever.add_child(Pantry.node(Pantry._tube([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.14)], [0.026, 0.022], 10), chrome))
	lever.add_child(Pantry.node(_ball(0.062), dark, Vector3(0.0, 0.0, 0.17)))
	# The maker's plate.
	var plate := Pantry.node(BakeProps.rounded_box(Vector3(0.86, 0.3, 0.04), 0.018), cream, Vector3(1.42, Y + 0.09, 0.612))
	plate.rotation.y = 0.035
	head.add_child(plate)
	var words: Label3D = Pantry.flat_words("Mabel", 0.24, Color(0.3, 0.25, 0.22), PaperSlip.hand())
	words.position = Vector3(1.42, Y + 0.085, 0.636)
	words.rotation.y = 0.035
	head.add_child(words)
	for x: float in [1.05, 1.79]:
		head.add_child(Pantry.node(_ball(0.022), chrome, Vector3(x, Y + 0.09, 0.632 - (x - 1.42) * 0.035)))
	# Underneath: the gear housing, and the ring the beater goes round in.
	head.add_child(Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.44, 0.0), Vector2(0.46, 0.03), Vector2(0.46, 0.13), Vector2(0.5, 0.3), Vector2(0.0, 0.3)], 56), chrome, Vector3(HUB, -0.36, 0.0)))
	var whisk := Node3D.new()
	whisk.name = "Whisk"
	whisk.position = Vector3(HUB, -0.3, 0.0)
	head.add_child(whisk)
	whisk.add_child(Pantry.node(Pantry.kept("stand_whisk", func() -> ArrayMesh: return KitchenProps.whisk(1.16, 0.4, 6, 0.017)), chrome, Vector3(0.0, -0.33, 0.0)))
	whisk.add_child(Pantry.node(Props._lathe([Vector2(0.0, -0.44), Vector2(0.09, -0.44), Vector2(0.14, -0.38), Vector2(0.15, -0.3), Vector2(0.1, -0.24), Vector2(0.075, -0.2), Vector2(0.075, 0.0), Vector2(0.0, 0.0)], 32), chrome))
	# (The pin that the beater hooks on.)
	var pin := Pantry.node(Pantry._tube([Vector3(-0.12, -0.14, 0.0), Vector3(0.12, -0.14, 0.0)], [0.02, 0.02], 8), chrome)
	whisk.add_child(pin)
	return head


static func _ball(r: float) -> SphereMesh:
	return Pantry.kept("ball%.3f" % r, func() -> SphereMesh:
		var ball := SphereMesh.new()
		ball.radius = r
		ball.height = r * 2.0
		ball.radial_segments = 24
		ball.rings = 12
		return ball)


static func _enamelled(rows: Array, square: float) -> ArrayMesh:
	return _red(KitchenProps.loft(rows, square, 72)).to_mesh()


## (The enamel's shader reads red as "outside".)
static func _red(out: MeshArrays) -> MeshArrays:
	for i in range(out.colors.size()):
		out.colors[i] = Color(1.0, 0.0, 0.0)
	return out
