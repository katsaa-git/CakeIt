extends SignatureAct
## Folding in: hold to scatter the sprinkles over the batter, then draw the
## spatula through it a few times. Those on top go under and turn up again
## all through it.

enum Phase { SCATTER, TAKE, FOLD, LAST, DONE }

const TIME: float = 1.7
## A few strokes across the bowl.
const FOLDS: int = 5

var phase: Phase = Phase.SCATTER
## How many pieces.
var count: int = 170
var folds: int = 0

var _rods: MultiMeshInstance3D
var _at := PackedVector2Array()
## How far each has fallen, how it lies, and how much of it is still on top.
var _fall := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _on_top := PackedFloat32Array()
var _out: float = 0.0
var _spatula: Node3D
var _way: float = 0.0
var _spin: float = 0.0
var _since: float = 0.0
var _speed := Vector2.ZERO


func hint() -> String:
	return "Hold to scatter the sprinkles"


func build() -> void:
	_rods = MultiMeshInstance3D.new()
	_rods.multimesh = ShelfThings.rod_field(count)
	_rods.multimesh.visible_instance_count = 0
	_rods.material_override = ShelfThings.rod_material()
	_rods.custom_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.0, 4.0))
	add_child(_rods)
	var colors: PackedColorArray = counter.recipe.bit_colors
	for i in range(count):
		_rods.multimesh.set_instance_color(i, colors[i * 7 % colors.size()] if not colors.is_empty() else item.ingredient.color)


func begin() -> void:
	look_at_bowl(6.8)
	pick_up()


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	match phase:
		Phase.SCATTER:
			_scatter(delta)
		Phase.FOLD:
			_fold(delta)
		Phase.LAST:
			_last(delta)
	_draw_rods(delta)


# --- Scatter -------------------------------------------------------------------------------

func _scatter(delta: float) -> void:
	carry(delta, 0.95, -2.1)
	var pouring: bool = stage.pressed and up >= 1.0
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 4.5)
	if not pouring or tilt < 0.75:
		return
	# (A little shake keeps them coming.)
	item.node.rotation.z += sin(_out * 70.0) * 0.05
	_out = minf(_out + delta / TIME, 1.0)
	_sound_of_falling()
	while _at.size() < int(_out * float(count)):
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.42
		_at.append((spot + off).limit_length(counter.bowl.wide() * 0.86))
		_fall.append(0.0)
		_turn.append(randf() * TAU)
		_on_top.append(1.0)
	if _out >= 1.0:
		phase = Phase.TAKE
		put_down()
		_take_spatula()


func _sound_of_falling() -> void:
	stage.audio.hold_loop(&"powder", 0.5, 1.75, 12.0)
	stage.audio.play_limited(&"tick", 0.06, -24.0, 1.5)


func _take_spatula() -> void:
	_spatula = Node3D.new()
	_spatula.add_child(Pantry.spatula())
	_spatula.position = Vector3(1.4, 4.2, 0.6)
	_spatula.rotation = Vector3(-0.35, 0.0, -0.5)
	add_child(_spatula)
	spot = Vector2(0.6, 0.3)
	var tween: Tween = create_tween()
	tween.tween_property(_spatula, "position", Vector3(spot.x, level() + 0.3, spot.y), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.2)
	tween.tween_callback(func() -> void:
		phase = Phase.FOLD
		stage.hint_changed.emit(_fold_hint()))


func _fold_hint() -> String:
	return "Hold and fold them in, right across the bowl"


# --- Fold ----------------------------------------------------------------------------------

func _fold(delta: float) -> void:
	var before: Vector2 = spot
	spot = spot.lerp(hand(), 1.0 - exp(-9.0 * delta))
	var moved: Vector2 = spot - before
	_speed = _speed.lerp(moved / maxf(delta, 0.001), 1.0 - exp(-10.0 * delta))
	var deep: float = -0.16 if stage.pressed else 0.3
	_spatula.position = _spatula.position.lerp(Vector3(spot.x, level() + deep, spot.y), 1.0 - exp(-18.0 * delta))
	_spatula.rotation = Vector3(-0.35 + clampf(_speed.y * 0.05, -0.3, 0.3), 0.0, -0.3 - spot.x * 0.16 - clampf(_speed.x * 0.05, -0.3, 0.3))
	var touches := PackedVector2Array()
	if stage.pressed and moved.length() > 0.0004:
		var side: Vector2 = moved.normalized().orthogonal() * 0.12
		touches = PackedVector2Array([spot - side, spot + side])
		var whole: float = counter.bowl.wide() * 1.7
		_way += moved.length()
		if int(_way / whole) > folds:
			folds += 1
			_spin += 1.3
			stage.play(&"squish", -10.0, 0.75 + 0.04 * float(folds))
			_on_fold()
		stage.audio.hold_loop(&"trickle", clampf(_speed.length() * 0.09, 0.0, 0.5), 0.6, 6.0)
		for i in range(_at.size()):
			var near: float = 1.0 - _at[i].distance_to(spot) / 0.42
			if near > 0.0:
				_at[i] = (_at[i] + moved * near * 0.8).limit_length(counter.bowl.wide() * 0.86)
				_turn[i] += moved.length() * near * 5.0
				_on_top[i] = maxf(_on_top[i] - moved.length() * near * 0.55, 0.0)
		_mixed(_way / whole)
	if _is_enough(delta):
		phase = Phase.LAST
		var away: Tween = _spatula.create_tween()
		away.tween_property(_spatula, "position:y", level() + 0.8, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		away.tween_interval(0.2)
		away.tween_property(_spatula, "position", Vector3(2.4, 5.2, 0.4), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_go_round(touches, delta)


## What another act does differently: how the batter changes, what every fold
## brings, and when it is enough.
func _mixed(folded: float) -> void:
	counter.bowl.show_bits(smoothstep(0.0, 1.0, minf(folded / float(FOLDS), 1.0)))


func _on_fold() -> void:
	pass


func _is_enough(_delta: float) -> bool:
	return folds >= FOLDS


func _settle_bits() -> void:
	counter.bowl.show_bits(1.0)


func _last(delta: float) -> void:
	_since += delta
	_sink(delta)
	_settle_bits()
	_go_round(PackedVector2Array(), delta)
	if _since > 1.0:
		phase = Phase.DONE
		_rods.visible = false
		finish(1.0)


func _sink(delta: float) -> void:
	for i in range(_on_top.size()):
		_on_top[i] = maxf(_on_top[i] - delta * 1.4, 0.0)


## The batter turns a little with every fold, and what lies on it too.
func _go_round(touches: PackedVector2Array, delta: float) -> void:
	_spin *= exp(-2.2 * delta)
	counter.bowl.furrow(touches, _spin, delta, 1.3)
	counter.bowl.stir(1.0, _spin, delta)
	for i in range(_at.size()):
		_at[i] = _at[i].rotated(_spin * delta * 0.72)


func _draw_rods(delta: float) -> void:
	var many: MultiMesh = _rods.multimesh
	many.visible_instance_count = _at.size()
	var wide: float = counter.bowl.wide()
	for i in range(_at.size()):
		_fall[i] = minf(_fall[i] + delta * 3.2, 1.0)
		var r: float = _at[i].length() / wide
		var y: float = level() + 0.046 * r * r + 0.012 + 0.9 * (1.0 - _fall[i] * _fall[i])
		var lie := Basis(Vector3.UP, _turn[i]) * Basis(Vector3.RIGHT, PI * 0.5 + 0.5 * (1.0 - _fall[i]) * sin(_turn[i] * 3.0))
		many.set_instance_transform(i, Transform3D(lie.scaled(Vector3.ONE * maxf(smoothstep(0.0, 0.5, _on_top[i]), 0.001)), Vector3(_at[i].x, y - 0.03 * (1.0 - _on_top[i]), _at[i].y)))
