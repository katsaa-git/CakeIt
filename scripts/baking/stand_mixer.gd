class_name StandMixer
extends MixTool
## The stand mixer: click to lower its head into the bowl, then hold the
## button; it goes round and round by itself.

const UP: float = 0.6
const COLUMN: float = -2.05
const HINGE: float = 2.62
const HUB: float = 2.05

var _head: Node3D
var _whisk: Node3D
var _knob: Node3D
var _power: float = 0.0
var _lowered: bool = false
var _orbit: float = 0.0
var _held: float = 0.0
var _filled: bool = false


func pot_place() -> Vector3:
	return Vector3(0.0, 0.3, 0.0)


func look() -> void:
	stage.look(Vector3(-0.25, 1.45, 0.2), 0.52, 11.4)


## In a row in front, so that nothing stands behind the mixer.
func place(i: int, count: int) -> Vector3:
	return Vector3((float(i) - float(count - 1) * 0.5) * 1.5 + 0.2, 0.0, 2.55)


func build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var enamel: StandardMaterial3D = Props.glaze(KitchenProps.BLUE, 0.2)
	var cream: StandardMaterial3D = Props.glaze(KitchenProps.CREAM, 0.22)
	# The foot, with room for the bowl, and the neck growing out of it.
	_body.add_child(KitchenProps.node(KitchenProps.loft([[Vector3(-0.85, 0.0, 0.0), 0.0, 0.0], [Vector3(-0.85, 0.0, 0.0), 2.0, 1.06], [Vector3(-0.85, 0.04, 0.0), 2.1, 1.16], [Vector3(-0.85, 0.16, 0.0), 2.12, 1.18], [Vector3(-0.85, 0.26, 0.0), 2.02, 1.08], [Vector3(-0.85, 0.3, 0.0), 1.8, 0.9], [Vector3(-0.85, 0.3, 0.0), 0.0, 0.0]], 0.62, 72).to_mesh(), enamel))
	_body.add_child(KitchenProps.node(KitchenProps.loft([[Vector3(COLUMN, 0.2, 0.0), 0.78, 0.86], [Vector3(COLUMN, 0.4, 0.0), 0.62, 0.72], [Vector3(COLUMN, 0.9, 0.0), 0.47, 0.57], [Vector3(COLUMN, 1.7, 0.0), 0.44, 0.52], [Vector3(COLUMN, 2.3, 0.0), 0.5, 0.54], [Vector3(COLUMN, 2.6, 0.0), 0.46, 0.5], [Vector3(COLUMN, 2.72, 0.0), 0.0, 0.0]], 0.8).to_mesh(), enamel))
	var plate := CylinderMesh.new()
	plate.top_radius = 0.84
	plate.bottom_radius = 0.88
	plate.height = 0.06
	plate.radial_segments = 64
	_body.add_child(KitchenProps.node(plate, KitchenProps.brass(), Vector3(0.0, 0.3, 0.0)))
	_knob = Node3D.new()
	_knob.position = Vector3(COLUMN, 1.25, 0.55)
	_body.add_child(_knob)
	var button := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.19, 0.03), Vector2(0.17, 0.12), Vector2(0.0, 0.14)], 32), cream)
	button.rotation.x = PI * 0.5
	_knob.add_child(button)
	_knob.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.04, 0.24, 0.05), 0.018), KitchenProps.brass(), Vector3(0.0, 0.0, 0.14)))
	_head = Node3D.new()
	_head.position = Vector3(COLUMN, HINGE, 0.0)
	_head.rotation.z = UP
	_body.add_child(_head)
	# Lies along +x: a long soft loaf with a cream band and a brass cap.
	var along := Basis(Vector3.BACK, -PI * 0.5)
	var body: MeshArrays = KitchenProps.loft([[Vector3(0.0, -0.78, 0.0), 0.0, 0.0], [Vector3(0.0, -0.76, 0.0), 0.26, 0.28], [Vector3(0.0, -0.58, 0.0), 0.47, 0.5], [Vector3(0.0, -0.1, 0.0), 0.6, 0.64], [Vector3(0.0, 0.7, 0.0), 0.63, 0.67], [Vector3(0.0, 1.5, 0.0), 0.6, 0.64], [Vector3(0.0, 2.2, 0.0), 0.52, 0.56], [Vector3(0.0, 2.62, 0.0), 0.36, 0.39], [Vector3(0.0, 2.74, 0.0), 0.2, 0.22], [Vector3(0.0, 2.75, 0.0), 0.0, 0.0]], 0.86, 64)
	_head.add_child(KitchenProps.node(KitchenProps.laid(body, along, Vector3(0.0, 0.34, 0.0)), enamel))
	var band: MeshArrays = KitchenProps.loft([[Vector3(0.0, 1.02, 0.0), 0.61, 0.65], [Vector3(0.0, 1.05, 0.0), 0.64, 0.68], [Vector3(0.0, 1.17, 0.0), 0.638, 0.678], [Vector3(0.0, 1.2, 0.0), 0.605, 0.645]], 0.86, 64)
	_head.add_child(KitchenProps.node(KitchenProps.laid(band, along, Vector3(0.0, 0.34, 0.0)), cream))
	var cap := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.22, 0.03), Vector2(0.2, 0.1), Vector2(0.0, 0.13)], 40), KitchenProps.brass(), Vector3(2.68, 0.34, 0.0))
	cap.rotation.z = -PI * 0.5
	_head.add_child(cap)
	var badge: MeshInstance3D = KitchenProps.heart(0.2, KitchenProps.PINK, 0.07)
	badge.position = Vector3(0.45, 0.4, 0.64)
	_head.add_child(badge)
	var hub := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.26, 0.0), Vector2(0.3, 0.04), Vector2(0.3, 0.14), Vector2(0.34, 0.3), Vector2(0.0, 0.3)], 48), KitchenProps.brass(), Vector3(HUB, -0.36, 0.0))
	_head.add_child(hub)
	_whisk = Node3D.new()
	_whisk.position = Vector3(HUB, -0.3, 0.0)
	_head.add_child(_whisk)
	_whisk.add_child(KitchenProps.node(KitchenProps.whisk(1.34, 0.42, 5, 0.02), BakeProps.steel(), Vector3(0.0, -0.22, 0.0)))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.07
	stem.bottom_radius = 0.09
	stem.height = 0.42
	_whisk.add_child(KitchenProps.node(stem, BakeProps.steel(), Vector3(0.0, -0.18, 0.0)))


func hint() -> String:
	return "Hold the mouse button and let it whisk" if _lowered else "Click the mixer to lower its head"


func arrive() -> void:
	_filled = true
	ready_to_mix = true


func press() -> void:
	super.press()
	if _filled and not _lowered:
		_lowered = true
		ready_to_mix = false
		stage.play(&"swish", -9.0, 0.8)
		var tween: Tween = create_tween()
		tween.tween_property(_head, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			stage.play(&"thunk", -5.0, 1.2)
			stage.context.camera.nudge(Vector3.DOWN, 0.025))
		tween.tween_property(_head, "rotation:z", 0.018, 0.07)
		tween.tween_property(_head, "rotation:z", 0.0, 0.1)
		tween.tween_callback(func() -> void:
			ready_to_mix = true
			stage.hint_changed.emit(hint()))
	elif _lowered:
		stage.play(&"tick", -8.0, 0.8)


func touches() -> PackedVector2Array:
	return PackedVector2Array([spot]) if _lowered and _power > 0.1 else PackedVector2Array()


func work(delta: float) -> float:
	if not _lowered:
		return 0.0
	_time += delta
	_power = move_toward(_power, 1.0 if stage.pressed else 0.0, delta * (1.1 if stage.pressed else 1.6))
	_knob.rotation.z = -1.5 * _power
	_orbit += _power * delta * lerpf(4.2, 6.4, done)
	spot = Vector2.from_angle(_orbit) * 0.46
	_whisk.position = Vector3(HUB + spot.x, -0.3, spot.y)
	_whisk.rotation.y -= _power * delta * 15.0
	spin = lerpf(spin, _power * lerpf(2.6, 4.6, done), 1.0 - exp(-2.5 * delta))
	var hum: float = 0.004 * _power * (1.6 - done)
	_head.position = Vector3(COLUMN + sin(_time * 61.0) * hum, HINGE + sin(_time * 73.0) * hum, 0.0)
	if _power > 0.02:
		stage.audio.hold_loop(&"whir", 0.5 * _power, 0.45 + 0.35 * _power + 0.1 * done, 9.0)
		stage.audio.hold_loop(&"trickle", 0.25 * _power, 0.6 + 0.3 * done, 6.0)
	return delta * _power * 0.19


func care() -> float:
	return 1.0


func leave() -> void:
	ready_to_mix = false
	stage.play(&"tick", -8.0, 0.7)
	create_tween().tween_property(_head, "rotation:z", UP, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
