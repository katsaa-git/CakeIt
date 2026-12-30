extends SignatureAct
## A splash of vanilla: hold to tip the little bottle over the batter. It
## sinks in brown rings that wind away into the pale.

const TIME: float = 1.25

var _stream: PourStream
var _poured: float = 0.0
var _turned: float = 0.0
var _done: bool = false
var _since: float = 0.0


func hint() -> String:
	return "Hold for a good splash of %s" % item.ingredient.display_name.to_lower()


func build() -> void:
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(item.ingredient.color, false, 0.017)
	counter.bowl.expect_topping(item.ingredient.color.darkened(0.15), 0.0)


func begin() -> void:
	look_at_bowl(6.4)
	pick_up()


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	if not _done:
		carry(delta, 0.62, -2.25)
		var pouring: bool = stage.pressed and up >= 1.0
		tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 4.5)
		if pouring and tilt > 0.7:
			_poured += delta / TIME
			var at := Vector3(mouth_at().x, counter.top.to_global(Vector3(0.0, level(), 0.0)).y, mouth_at().z)
			_stream.flow(mouth_at(), at)
			counter.bowl.drop_topping(spot, 0.24, delta * 3.4)
			stage.audio.hold_loop(&"trickle", 0.35, 1.45, 10.0)
			if _poured >= 1.0:
				_done = true
				put_down()
	else:
		# It goes round once and is gone.
		_since += delta
		if _since > 1.0:
			counter.bowl.flavour(1.0)
			finish(1.0)
	_turned = minf(_turned + delta * 0.5, _poured)
	counter.bowl.flavour(smoothstep(0.0, 1.0, _turned))
	counter.bowl.take_in(1.0 - exp(-(3.2 if _done else 0.5) * delta), 1.5 if _done else 0.5 * _poured, delta)
