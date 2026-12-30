extends SignatureAct
## Half of the batter goes into a second, smaller bowl and stays pale; the
## other half is about to turn dark.

const TIME: float = 1.5

var _other: MixingBowl
var _home := Vector3.ZERO
var _poured: float = 0.0
var _over := Vector2.ZERO
var _stream: PourStream
var _done: bool = false


func hint() -> String:
	return "Hold to pour half of it into the little bowl"


func build() -> void:
	_other = counter.bring_second_bowl(0.0)
	_other.position = KitchenCounter.SECOND + Vector3(3.5, 0.6, 2.5)
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(counter.recipe.plain_batter, false, 0.1)


func begin() -> void:
	stage.look(Vector3(0.35, 0.8, 0.9), 0.62, 8.6)
	_other.create_tween().tween_property(_other, "position", KitchenCounter.SECOND, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(self, "up", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.2)


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	if _done:
		return
	var middle := Vector2(KitchenCounter.SECOND.x, KitchenCounter.SECOND.z)
	var mouse: Vector3 = on_level(0.8)
	_over = middle + (Vector2(mouse.x, mouse.z) - middle).limit_length(0.3)
	spot = spot.lerp(_over, 1.0 - exp(-9.0 * delta)) if up >= 1.0 else middle
	var pouring: bool = stage.pressed and up >= 1.0
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 3.4)
	if pouring and tilt > 0.7:
		_poured = minf(_poured + delta / TIME, 1.0)
		var lip: Vector3 = to_global(Vector3(spot.x, 1.55, spot.y))
		_stream.flow(lip, Vector3(lip.x, _other.global_position.y + _other.level() * _other.scale.y, lip.z))
		stage.audio.hold_loop(&"trickle", 0.6, 0.8, 10.0)
	counter.bowl.hold_over(spot, 1.55, tilt * (0.72 + 0.12 * _poured), up, _home)
	counter.bowl.show_left(1.0 - (1.0 - MixingBowl.HALF) * _poured, counter.bowl.rotation.z)
	_other.show_left(_poured, 0.0)
	if _poured >= 1.0:
		_done = true
		var back: Tween = counter.bowl.create_tween()
		back.tween_method(func(t: float) -> void:
			counter.bowl.hold_over(spot, 1.55, tilt * t, t, _home)
			counter.bowl.show_left(MixingBowl.HALF, counter.bowl.rotation.z), 1.0, 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		back.tween_callback(func() -> void:
			counter.bowl.rotation = Vector3.ZERO
			stage.play(&"tock", -8.0, 0.75)
			finish(1.0))
