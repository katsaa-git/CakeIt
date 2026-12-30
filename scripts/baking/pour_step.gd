extends BakeStep
## Pour: the bowl is in the hand and the tin stands where it stood. Hold the
## button and move over the tin; the batter piles up where it lands, then
## spreads and runs level by itself.

const AT_COUNTER: bool = true
const LIP: float = 2.0

var _tin: Node3D
var _tin_height: float
var _field: HeightField
var _mesh := ArrayMesh.new()
var _goal: float
var _batter: MeshInstance3D
var _bowl: MixingBowl
var _stream: PourStream
var _tilt: float = 0.0
## How far the bowl has been picked up.
var _up: float = 0.0
var _spot := Vector2.ZERO
var _full: bool = false
var _levelling: float = 0.0
var _places: Array[Vector2] = []


func hint() -> String:
	return "Hold the button over the tin to pour, right out to the edges"


## (Everything here stands on the counter's wood.)
func build() -> void:
	stand_at_counter(true)
	counter.make_room()
	stage.look(Vector3(-0.15, 1.1, 0.0), 0.66, 8.8)
	_tin_height = BakeProps.tin_height(order)
	_goal = order.height * 0.46
	_tin = BakeProps.tin(order.radius, _tin_height)
	counter.top.add_child(_tin)
	_tin.position = Vector3(1.2, 0.0, 6.0)
	_field = HeightField.new(order.radius - 0.005)
	_field.fill(0.0)
	_batter = MeshInstance3D.new()
	_batter.mesh = _mesh
	_batter.material_override = BakeProps.sponge_material(recipe, 0.0)
	_batter.position.y = 0.021
	_batter.visible = false
	_tin.add_child(_batter)
	_bowl = counter.bowl
	_bowl.smooth_out()
	_bowl.flavour(1.0)
	_bowl.show_bits(1.0)
	for each in recipe.specials:
		counter.item_of(each).used = true
		counter.cross_off(each, true)
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(recipe.batter, false, 0.12)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_up", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_tin, "position", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.12)
	tween.tween_callback(stage.play.bind(&"tock", -8.0, 0.7))


func _hold_bowl() -> void:
	var turn: float = lerpf(-0.08, -1.28, _tilt) * _up
	var lip: Vector2 = Vector2(MixingBowl.RIM + 0.02, MixingBowl.TALL).rotated(turn)
	var held := Vector3(_spot.x - lip.x, LIP + 0.3 * (1.0 - _tilt) - lip.y, _spot.y)
	_bowl.rotation = Vector3(0.0, _bowl.rotation.y * (1.0 - _up), turn)
	_bowl.position = Vector3.ZERO.lerp(held, _up)


func press() -> void:
	stage.begun()


## (Also while the step slides in, so the bowl is on its way at once.)
func _process(_delta: float) -> void:
	if not _full:
		_hold_bowl()


func work(delta: float) -> void:
	var goal: Vector3 = counter.top.to_local(stage.on_level(KitchenCounter.THICK + _tin_height * 0.5))
	var flat := Vector2(goal.x, goal.z).limit_length(order.radius * 0.72)
	_spot = _spot.lerp(flat, 1.0 - exp(-9.0 * delta))
	var pouring: bool = stage.pressed and not _full and _up >= 1.0
	_tilt = move_toward(_tilt, 1.0 if pouring else 0.0, delta * 3.2)
	if pouring and _tilt > 0.8:
		var reach: float = 0.36
		_field.add(_spot, 0.14 * delta * order.radius * order.radius / (reach * reach), reach)
		var base: Vector3 = counter.top.global_position
		_stream.flow(base + Vector3(_spot.x, LIP, _spot.y), base + Vector3(_spot.x, _field.at(_spot) + 0.04, _spot.y))
		stage.audio.hold_loop(&"trickle", 0.65, 0.72, 10.0)
		if _places.is_empty() or _places.back().distance_to(_spot) > 0.15:
			_places.append(_spot)
		if _field.average() >= _goal:
			_fill_up()
	if not _full:
		_bowl.show_left(1.0 - _field.average() / _goal, _bowl.rotation.z)
	for k in range(2):
		_field.settle(0.21)
	_field.build(_mesh, Color.WHITE, false)
	_batter.visible = _field.average() > 0.0005
	if _full:
		_levelling += delta
		if _levelling > 0.15:
			# The last of it runs flat while the tin is tapped.
			var flatness: float = 1.0 - exp(-5.0 * delta)
			for i in range(_field.heights.size()):
				_field.heights[i] = lerpf(_field.heights[i], _goal, flatness)
		if _levelling > 0.95:
			_levelling = -100.0
			stage.finish(0.65 + 0.35 * clampf(_spread() / (order.radius * 0.3), 0.0, 1.0), 0.45)


## How far apart the batter was poured: all over the tin is the careful way.
func _spread() -> float:
	var sum: float = 0.0
	for place in _places:
		sum += place.length()
	return sum / maxf(float(_places.size()), 1.0)


func _fill_up() -> void:
	_full = true
	_bowl.show_left(0.0, 0.0)
	var away: Tween = _bowl.create_tween().set_parallel(true)
	away.tween_property(_bowl, "rotation:z", 0.0, 0.3)
	away.tween_property(_bowl, "position", _bowl.position + Vector3(-6.0, 1.6, -0.5), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Two taps on the counter bring up the bubbles.
	var taps: Tween = _tin.create_tween()
	taps.tween_interval(0.25)
	for k in range(2):
		taps.tween_property(_tin, "position:y", 0.14, 0.09).set_ease(Tween.EASE_OUT)
		taps.tween_property(_tin, "position:y", 0.0, 0.07).set_ease(Tween.EASE_IN)
		taps.tween_callback(stage.play.bind(&"thunk", -8.0, 1.3))
