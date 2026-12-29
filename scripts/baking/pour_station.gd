class_name PourStation
extends MeasureStation
## Sugar and milk: hold the button to pour into the jug up to the red line,
## let go to stop. Close is good enough, and it settles by itself. The jug then
## tips it into the bowl.

const ZONE: float = 0.075
const RATE: float = 0.42

var jug: MeasuringJug

var _mouth: Vector3
var _stream: PourStream
var _stopper: Node3D
var _stopper_rest: Transform3D
var _rest: Transform3D
var _tilt: float = 0.0
var _up: float = 0.0
var _time: float = 0.0
var _busy: bool = true
var _held: bool = false


func build() -> void:
	jug = counter.jug
	_mouth = (item.node.get_node("Mouth") as Node3D).position
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(item.ingredient.color, _is_powder(), 0.05)
	_stopper = item.node.get_node_or_null("Stopper")


func _is_powder() -> bool:
	return item.ingredient.kind == IngredientDefinition.Kind.POWDER


func hint() -> String:
	return "Hold to pour, let go at the red line"


func begin() -> void:
	jug.expect(item.ingredient, item.mark)
	stage.look(Vector3(-1.75, 1.05, 0.15), 0.4, 7.8, -0.06)
	_rest = item.node.transform
	_rest.origin = item.place
	var wait: float = 0.0
	if _stopper != null:
		# The cork comes off and waits where it stood.
		_stopper_rest = _stopper.transform
		_stopper.reparent(counter.top)
		wait = 0.14
		stage.play(&"tok", -7.0, 1.35)
		var off: Tween = _stopper.create_tween()
		off.tween_property(_stopper, "position", _stopper.position + Vector3(0.1, 0.35, 0.1), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		off.tween_property(_stopper, "position", item.place + Vector3(0.1, 0.02 if _is_powder() else 0.15, 0.1), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		off.parallel().tween_property(_stopper, "rotation", Vector3(0.0, 0.7, 0.0), 0.3)
	var tween: Tween = create_tween()
	tween.tween_interval(wait)
	tween.tween_callback(func() -> void: _held = true)
	tween.tween_property(self, "_up", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void: _busy = false)


## Its mouth stays over the jug however far it is tipped.
func _hold() -> void:
	var turn: float = lerpf(-0.12, -1.42 if _is_powder() else -1.6, _tilt)
	# A little shake, so the sugar keeps coming.
	if _is_powder():
		turn += sin(_time * 24.0) * 0.025 * smoothstep(0.7, 1.0, _tilt)
	var at: Vector3 = Vector3(_mouth.x, _mouth.y, 0.0).rotated(Vector3.BACK, turn)
	var over: Vector3 = KitchenCounter.JUG + Vector3(-0.08 * _tilt - at.x, MeasuringJug.TALL + 0.36 - at.y, 0.0)
	over.x -= 0.3 * (1.0 - _tilt)
	item.node.position = _rest.origin.lerp(over, _up) + Vector3(0.0, 0.5 * sin(_up * PI), 0.0)
	item.node.rotation = Vector3(0.0, item.turn * (1.0 - _up), turn * _up)


func press() -> void:
	stage.begun()


func _process(delta: float) -> void:
	_time += delta
	if _held:
		_hold()


func work(delta: float) -> void:
	if _busy:
		return
	_tilt = move_toward(_tilt, 1.0 if stage.pressed else 0.0, delta * 4.2)
	if stage.pressed and _tilt > 0.75:
		var close: bool = jug.level > jug.mark - ZONE
		jug.set_level(jug.level + RATE * delta * (0.5 if close else 1.0))
		_stream.flow(to_global(KitchenCounter.JUG + Vector3(-0.08, MeasuringJug.TALL + 0.34, 0.0)), jug.surface())
		# The fuller the jug, the higher it sings.
		stage.audio.hold_loop(&"powder" if _is_powder() else &"trickle", 0.6, 0.8 + jug.level * 0.7, 12.0)
		if jug.level >= jug.mark + ZONE:
			_settle(0.6)
	elif not stage.pressed and jug.level >= jug.mark - ZONE:
		_settle(1.0 - 0.4 * absf(jug.level - jug.mark) / ZONE)


## Close enough. The jar goes home and the jug goes to the bowl.
func _settle(care: float) -> void:
	_busy = true
	jug.create_tween().tween_method(jug.set_level, jug.level, jug.mark, 0.2).set_trans(Tween.TRANS_SINE)
	var back: Tween = create_tween()
	back.tween_property(self, "_tilt", 0.0, 0.18)
	back.tween_property(self, "_up", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	back.tween_callback(func() -> void:
		_held = false
		item.node.transform = _rest
		stage.play(&"tock", -10.0, 0.8)
		if _stopper != null:
			_stopper.reparent(item.node)
			var on: Tween = _stopper.create_tween()
			on.tween_property(_stopper, "position", _stopper_rest.origin + Vector3(0.0, 0.3, 0.0), 0.14)
			on.parallel().tween_property(_stopper, "rotation", _stopper_rest.basis.get_euler(), 0.14)
			on.tween_property(_stopper, "position", _stopper_rest.origin, 0.1).set_ease(Tween.EASE_IN)
			on.tween_callback(stage.play.bind(&"tok", -12.0, 1.1)))
	stage.look(Vector3(-0.9, 0.95, 0.0), 0.5, 8.8)
	var pour: Callable = counter.bowl.pour_in(item.ingredient)
	pour.call(0.0)
	var full: float = jug.mark
	var over := Vector3(-MixingBowl.RIM - 0.12, MixingBowl.TALL + 0.62, 0.12)
	var tip: Tween = create_tween()
	tip.tween_interval(0.16)
	tip.tween_callback(jug.done)
	tip.tween_property(jug, "position", over, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tip.tween_property(jug, "rotation:z", -1.5, 0.22).set_trans(Tween.TRANS_SINE)
	tip.tween_method(func(t: float) -> void:
		jug.set_level(full * (1.0 - t))
		jug.rotation.z = -1.5 - 0.5 * t
		pour.call(t)
		var lip: Vector3 = jug.spout()
		_stream.flow(lip, Vector3(lip.x + 0.18, counter.bowl.global_position.y + counter.bowl.level() + 0.05, lip.z))
		stage.audio.hold_loop(&"powder" if _is_powder() else &"trickle", 0.7, 1.15 - 0.3 * t, 10.0), 0.0, 1.0, 0.55)
	if _is_powder():
		tip.tween_callback(func() -> void: stage.juice.puff(counter.bowl.global_position + Vector3(-0.4, 0.9, 0.3), item.ingredient.color, 8, 0.1))
	tip.tween_callback(func() -> void: finish(care))
	tip.tween_property(jug, "rotation:z", 0.0, 0.2)
	tip.tween_property(jug, "position", KitchenCounter.JUG, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tip.tween_callback(stage.play.bind(&"tock", -13.0, 1.2))
