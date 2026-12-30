extends SignatureAct
## Food colouring: hold, and it falls drop by drop. Each one opens like a
## flower on the batter; then the colour winds through all of it.

const COUNT: int = 9
const GAP: float = 0.2

var _fallen: int = 0
var _wait: float = 0.0
var _landed: int = 0
var _drop: Mesh
var _since: float = 0.0
var _red: float = 0.0


func hint() -> String:
	return "Hold to let some red drops fall"


func build() -> void:
	counter.bowl.expect_topping(item.ingredient.color, 0.0)
	var ball := SphereMesh.new()
	ball.radius = 0.034
	ball.height = 0.085
	ball.radial_segments = 14
	ball.rings = 8
	_drop = ball


func begin() -> void:
	look_at_bowl(6.4)
	pick_up()


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	if _fallen < COUNT:
		carry(delta, 0.7, -2.2)
		var pouring: bool = stage.pressed and up >= 1.0
		tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 4.5)
		_wait -= delta
		if pouring and tilt > 0.8 and _wait <= 0.0:
			_wait = GAP
			_let_go()
			if _fallen == COUNT:
				create_tween().tween_callback(put_down).set_delay(0.15)
	elif _landed == COUNT:
		_since += delta
	var goal: float = float(_landed) / float(COUNT) * (1.0 if _since > 0.0 else 0.45)
	_red = move_toward(_red, goal, delta * (0.85 if _since > 0.0 else 0.35))
	counter.bowl.flavour(smoothstep(0.0, 1.0, _red))
	counter.bowl.take_in(1.0 - exp(-(2.4 if _since > 0.35 else 0.28) * delta), 0.45 * minf(float(_landed), 4.0) * 0.25 + 1.7 * smoothstep(0.0, 0.4, _since), delta)
	counter.bowl.furrow(PackedVector2Array(), 0.0, delta, 0.8)
	if _since > 1.5 and _red >= 1.0:
		_since = -100.0
		_landed = 0
		counter.bowl.flavour(1.0)
		finish(1.0)


func _let_go() -> void:
	_fallen += 1
	var from: Vector3 = to_local(mouth_at())
	var at := Vector2(from.x, from.z)
	var node := Pantry.node(_drop, Materials.standard(item.ingredient.color, 0.12), from)
	node.scale = Vector3.ONE * 0.3
	add_child(node)
	var tween: Tween = node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE, 0.1)
	tween.tween_property(node, "position:y", level(), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		node.queue_free()
		_landed += 1
		counter.bowl.drop_topping(at, 0.13, 1.6)
		counter.bowl.drop_topping(at, 0.24, 0.35)
		counter.bowl.furrow(PackedVector2Array([at]), 0.0, 0.0, 0.0, 0.5)
		stage.play(&"plip", -9.0, 1.1 + 0.05 * float(_landed)))
