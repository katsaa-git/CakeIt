class_name EggStation
extends MeasureStation
## Eggs: click one and it hops to the bowl, taps on the rim, and opens.

const SHELLS: Array[Color] = [Color(0.95, 0.82, 0.7), Color(0.98, 0.93, 0.86), Color(0.78, 0.88, 0.86)]

var _eggs: Array[Node3D] = []
var _next: int = 0
var _busy: bool = false
var _time: float = 0.0


func build() -> void:
	glass.position = FRONT
	var tray: Node3D = KitchenProps.egg_tray(glass.eggs)
	tray.position = BACK + Vector3(0.0, 0.0, 0.35)
	add_child(tray)
	for i in range(glass.eggs):
		var egg := Node3D.new()
		egg.position = tray.position + KitchenProps.egg_place(i, glass.eggs)
		egg.rotation = Vector3(-0.12, 0.0, 0.08 if i % 2 == 0 else -0.1)
		egg.add_child(KitchenProps.node(KitchenProps.egg_mesh(), KitchenProps.shell_material(SHELLS[i % SHELLS.size()])))
		add_child(egg)
		_eggs.append(egg)


func hint() -> String:
	return "Click an egg to crack it into the bowl"


func _process(delta: float) -> void:
	_time += delta
	if active and not _busy and _next < _eggs.size():
		# The next one can hardly wait.
		_eggs[_next].rotation.z = 0.13 * sin(_time * 7.0) * maxf(sin(_time * 2.2), 0.0)


func press() -> void:
	if _busy or _next >= _eggs.size():
		return
	stage.begun()
	_crack(_next)
	_next += 1


func _crack(index: int) -> void:
	_busy = true
	var egg: Node3D = _eggs[index]
	var color: Color = SHELLS[index % SHELLS.size()]
	var from: Vector3 = egg.position
	var side: float = 0.66
	var rim: Vector3 = FRONT + Vector3(side + EGG_GAP, 0.62, 0.1)
	stage.play(&"plip", -8.0, 1.2)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		egg.position = from.lerp(rim, t) + Vector3(0.0, sin(t * PI) * 0.7, 0.0)
		egg.rotation = Vector3(0.0, 0.0, 1.2 * t), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE)
	for k in range(2):
		tween.tween_property(egg, "position", rim + Vector3(-0.12, -0.14, 0.0), 0.07).set_ease(Tween.EASE_IN)
		tween.tween_callback(stage.play.bind(&"crack", -6.0 + 3.0 * float(k), 1.15 - 0.15 * float(k)))
		tween.tween_property(egg, "position", rim, 0.1).set_ease(Tween.EASE_OUT)
	var over: Vector3 = FRONT + Vector3(0.0, 1.0, 0.0) + (glass.yolk_place(index) - Vector3(0.0, 0.1, 0.0))
	tween.tween_property(egg, "position", over, 0.2).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(egg, "rotation:z", PI * 0.5, 0.2)
	tween.tween_callback(_open.bind(egg, color, index))


const EGG_GAP: float = 0.12

func _open(egg: Node3D, color: Color, index: int) -> void:
	egg.get_child(0).queue_free()
	var halves: Array[MeshInstance3D] = []
	for upper: bool in [true, false]:
		var half := KitchenProps.node(KitchenProps.shell_half(upper), KitchenProps.shell_material(color))
		egg.add_child(half)
		halves.append(half)
	var yolk: Node3D = KitchenProps.yolk()
	glass.lay(yolk)
	var rest: Vector3 = glass.yolk_place(index)
	yolk.position = rest + Vector3(0.0, 0.85, 0.0)
	yolk.scale = Vector3(0.5, 1.4, 0.5)
	var tween: Tween = create_tween()
	# The halves part (the egg lies on its side, so they part left and right).
	tween.tween_property(halves[0], "position", Vector3(-0.12, 0.22, 0.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(halves[1], "position", Vector3(-0.12, -0.22, 0.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(halves[0], "rotation:z", 0.55, 0.2)
	tween.parallel().tween_property(halves[1], "rotation:z", -0.55, 0.2)
	tween.parallel().tween_property(yolk, "position", rest, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: stage.play(&"plop", -4.0, 1.0 + 0.12 * float(index)))
	tween.tween_property(yolk, "scale", Vector3(1.2, 0.6, 1.2), 0.08)
	tween.tween_property(yolk, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# The shells go back to their place in the tray, one half in the other.
	var home: Vector3 = BACK + Vector3(0.0, 0.0, 0.35) + KitchenProps.egg_place(index, glass.eggs)
	var tidy: Tween = create_tween()
	tidy.tween_interval(0.34)
	tidy.tween_property(egg, "position", home + Vector3(0.0, -0.04, 0.0), 0.34).set_trans(Tween.TRANS_CUBIC)
	tidy.parallel().tween_property(egg, "rotation", Vector3.ZERO, 0.34)
	tidy.parallel().tween_property(halves[1], "transform", Transform3D(Basis.IDENTITY, Vector3.ZERO), 0.34)
	tidy.parallel().tween_property(halves[0], "transform", Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0.0, 0.06, 0.0)), 0.34)
	tidy.tween_callback(func() -> void:
		_busy = false
		if _next >= _eggs.size():
			glass.set_level(1.0)
			finish(1.0))
