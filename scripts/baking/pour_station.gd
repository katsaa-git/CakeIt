class_name PourStation
extends MeasureStation
## Flour, sugar, milk: hold the button to pour up to the rose line, let go to
## stop. Anywhere in the soft band is right, and it settles onto the line.

const ZONE: float = 0.075
const RATE: float = 0.36

var source: Node3D
var _mouth: Vector3
var _stream: PourStream
var _tilt: float = 0.0
var _up: float = 0.0
var _time: float = 0.0
var _busy: bool = true
var _puff: float = 0.0


func build() -> void:
	source = KitchenProps.source(glass.ingredient)
	source.position = BACK
	source.rotation.y = 0.1
	add_child(source)
	_mouth = (source.get_node("Mouth") as Node3D).position * source.scale
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(glass.ingredient.color, glass.is_powder(), 0.055 if glass.ingredient.vessel != "small_bottle" else 0.03)


func hint() -> String:
	return "Hold to pour the %s, and let go at the pink line" % glass.ingredient.display_name.to_lower()


func begin() -> void:
	super.begin()
	stage.play(&"swish", -14.0, 1.25)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_up", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _busy = false)


## Its mouth stays over the glass however far it is tipped; at rest it stands
## at the back.
func _hold() -> void:
	var turn: float = lerpf(-0.08, -1.62 if glass.ingredient.vessel.contains("bottle") else -1.45, _tilt)
	# A little shake, so the flour keeps coming.
	if glass.is_powder():
		turn += sin(_time * 26.0) * 0.03 * smoothstep(0.7, 1.0, _tilt)
	var at: Vector3 = Vector3(_mouth.x, _mouth.y, 0.0).rotated(Vector3.BACK, turn)
	var over: Vector3 = FRONT + Vector3(-0.06 * _tilt - at.x, MeasureGlass.TALL + 0.42 - at.y, 0.0)
	# Upright it waits a little to the left of the glass.
	over.x -= 0.25 * (1.0 - _tilt)
	source.position = BACK.lerp(over, _up)
	source.rotation = Vector3(0.0, 0.1 * (1.0 - _up), turn * _up)


func press() -> void:
	stage.begun()


func _process(delta: float) -> void:
	_time += delta
	if _up > 0.0 or active:
		_hold()


func work(delta: float) -> void:
	if _busy:
		return
	_tilt = move_toward(_tilt, 1.0 if stage.pressed else 0.0, delta * 4.0)
	var powder: bool = glass.is_powder()
	if stage.pressed and _tilt > 0.75:
		var close: bool = glass.level > glass.mark - ZONE
		glass.set_level(glass.level + RATE * delta * (0.5 if close else 1.0))
		_stream.flow(to_global(FRONT + Vector3(-0.06, MeasureGlass.TALL + 0.4, 0.0)), glass.top())
		# The fuller the jug, the higher it sings.
		stage.audio.hold_loop(&"powder" if powder else &"trickle", 0.6, 0.8 + glass.level * 0.7, 12.0)
		_puff -= delta
		if powder and _puff < 0.0 and glass.ingredient.vessel == "sack":
			_puff = 0.28
			stage.juice.puff(glass.top() + Vector3(0.0, 0.1, 0.2), glass.ingredient.color, 6, 0.1)
		if glass.level >= glass.mark + ZONE:
			_settle(0.6)
	elif not stage.pressed and glass.level >= glass.mark - ZONE:
		_settle(1.0 - 0.4 * absf(glass.level - glass.mark) / ZONE)


## Close enough: it settles onto the line with a little shake.
func _settle(care: float) -> void:
	_busy = true
	var tween: Tween = glass.create_tween()
	tween.tween_method(glass.set_level, glass.level, glass.mark, 0.22).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(glass, "rotation:z", 0.05, 0.07)
	tween.tween_property(glass, "rotation:z", -0.04, 0.09)
	tween.tween_property(glass, "rotation:z", 0.0, 0.09)
	var back: Tween = create_tween()
	back.tween_property(self, "_tilt", 0.0, 0.2)
	back.tween_property(self, "_up", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	back.tween_callback(func() -> void: stage.play(&"tock", -12.0, 0.8))
	finish(care)
