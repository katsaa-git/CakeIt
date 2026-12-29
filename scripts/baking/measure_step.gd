extends BakeStep
## Measure: hold the button to scoop or pour up to the rose line, and let go.
## Anywhere in the soft band is right, and it settles onto the line by itself.

const ZONE: float = 0.075
const RATE: float = 0.36

var _glasses: Array[MeasureGlass] = []
var _names: Array[Label] = []
var _current: int = 0
var _vessel: Node3D
var _stream: PourStream
var _tilt: float = 0.0
var _busy: bool = false
var _care: float = 0.0


func hint() -> String:
	return "Hold the mouse button to pour, and let go at the pink line"


func build() -> void:
	stage.look(Vector3(0.0, 1.12, 0.0), 0.24, 8.8)
	var count: int = recipe.ingredients.size()
	for i in range(count):
		var glass := MeasureGlass.new()
		add_child(glass)
		glass.setup(StoryContent.ingredient(recipe.ingredients[i]), recipe.marks[i], ZONE)
		glass.position = Vector3((float(i) - float(count - 1) * 0.5) * 1.5, 0.0, 0.2)
		glass.show_band(i == 0)
		_glasses.append(glass)
		var label: Label = stage.tag(glass.position + Vector3(0.0, -0.12, 0.55), glass.ingredient.display_name)
		label.modulate.a = 1.0 if i == 0 else 0.6
		_names.append(label)
	_stream = PourStream.new()
	add_child(_stream)
	_take_vessel()


func _is_powder() -> bool:
	return _glasses[_current].ingredient.kind == IngredientDefinition.Kind.POWDER


## The jug or scoop for this glass comes in from above.
func _take_vessel() -> void:
	var glass: MeasureGlass = _glasses[_current]
	_vessel = BakeProps.scoop(glass.ingredient.color) if _is_powder() else BakeProps.jug()
	add_child(_vessel)
	_stream.setup(glass.ingredient.color, _is_powder(), 0.055)
	_tilt = 0.0
	_hold_vessel()
	var rest: Vector3 = _vessel.position
	_vessel.position += Vector3(0.0, 1.6, 0.0)
	_vessel.create_tween().tween_property(_vessel, "position", rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_busy = true
	create_tween().tween_callback(func() -> void: _busy = false).set_delay(0.3)


## Its mouth stays over the glass however far it is tipped.
func _hold_vessel() -> void:
	var lip := Vector2(0.44, 0.02) if _is_powder() else Vector2(0.48, 0.9)
	var turn: float = lerpf(0.12, -0.85, _tilt) if _is_powder() else lerpf(-0.12, -1.3, _tilt)
	var at: Vector2 = lip.rotated(turn)
	var glass: MeasureGlass = _glasses[_current]
	_vessel.rotation.z = turn
	_vessel.position = glass.position + Vector3(-at.x - 0.05 * _tilt, BakeProps.GLASS_HEIGHT + 0.42 - at.y, 0.0)


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	if _busy or _current >= _glasses.size():
		return
	_tilt = move_toward(_tilt, 1.0 if stage.pressed else 0.0, delta * 4.5)
	_hold_vessel()
	var glass: MeasureGlass = _glasses[_current]
	if stage.pressed and _tilt > 0.7:
		var close: bool = glass.level > glass.mark - ZONE
		glass.set_level(glass.level + RATE * delta * (0.5 if close else 1.0))
		var mouth: Vector3 = Vector3(glass.global_position.x, BakeProps.GLASS_HEIGHT + 0.4, glass.global_position.z)
		_stream.flow(mouth, glass.top())
		stage.audio.hold_loop(&"powder" if _is_powder() else &"trickle", 0.6, 0.85 + glass.level * 0.5, 12.0)
		if glass.level >= glass.mark + ZONE:
			_settle(0.6)
	elif not stage.pressed and glass.level >= glass.mark - ZONE:
		_settle(1.0 - 0.4 * absf(glass.level - glass.mark) / ZONE)


## Close enough: it settles onto the line with a little shake.
func _settle(care: float) -> void:
	_busy = true
	_care += care
	var glass: MeasureGlass = _glasses[_current]
	glass.show_band(false)
	var tween: Tween = glass.create_tween()
	tween.tween_method(glass.set_level, glass.level, glass.mark, 0.22).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(glass, "rotation:z", 0.05, 0.07)
	tween.tween_property(glass, "rotation:z", -0.04, 0.09)
	tween.tween_property(glass, "rotation:z", 0.0, 0.09)
	stage.play(&"twinkle", -4.0, 0.9 + 0.12 * float(_current))
	stage.juice.puff(glass.top(), glass.ingredient.color, 8, 0.05)
	_names[_current].modulate.a = 1.0
	_names[_current].add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.2))
	var used: Node3D = _vessel
	var away: Tween = used.create_tween().set_parallel(true)
	away.tween_property(used, "rotation:z", 0.0, 0.2)
	away.tween_property(used, "position:y", used.position.y + 2.6, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	away.chain().tween_callback(used.queue_free)
	create_tween().tween_callback(_next).set_delay(0.36)


func _next() -> void:
	_current += 1
	if _current >= _glasses.size():
		stage.finish(_care / float(_glasses.size()), "Measured!", Vector3(0.0, 1.2, 0.8))
		return
	_glasses[_current].show_band(true)
	_names[_current].modulate.a = 1.0
	_take_vessel()
