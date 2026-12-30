extends BakeStep
## Pour: the bowl is in the hand and the tin stands where it stood. Hold the
## button and move over the tin; the batter piles up where it lands, then
## spreads and runs level by itself.
##
## A marble cake has two bowls: the pale batter first, then the dark, and at
## the end a skewer draws them through each other. It is done when the player
## lets go and leaves it.

const AT_COUNTER: bool = true
const LIP: float = 2.0
## How far the skewer is drawn before letting go means "done", how long it
## then rests, and how far it can go at most (in parts of the tin's radius).
const DRAWN: float = 3.6
const DRAWN_MOST: float = 15.0
const REST: float = 1.2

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
## The bowls in the order they are poured, and which one it is.
var _bowls: Array[MixingBowl] = []
var _round: int = 0
var _home := Vector3.ZERO
var _colors: Array[Color] = []
var _pattern: MarblePattern
var _pool: float = 0.0
var _pooled := Vector2.ZERO
var _coil: float = 0.0
var _skewer: Node3D
var _drawing: bool = false
var _drawn: float = 0.0
var _resting: float = 0.0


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
	_batter.material_override = BakeProps.sponge_material(recipe, 0.0, stage.notes)
	_batter.position.y = 0.021
	_batter.visible = false
	_tin.add_child(_batter)
	_bowl = counter.bowl
	_bowl.smooth_out()
	var color: Color = recipe.final_batter(float(stage.notes.get("burst", 0.0)))
	if recipe.marbled:
		color = recipe.second_batter
	_bowl.turn_from(color, color)
	_bowl.flavour(1.0)
	_bowl.show_bits(1.0)
	_bowl.show_berries(1.0, float(stage.notes.get("burst", 0.0)))
	_bowls = [_bowl]
	_colors = [color]
	if recipe.marbled:
		_begin_marble()
	for each in recipe.specials:
		counter.item_of(each).used = true
		counter.cross_off(each, true)
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(_colors[0], false, 0.12)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_up", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_tin, "position", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.12)
	tween.tween_callback(stage.play.bind(&"tock", -8.0, 0.7))


## The dark half waits out of the way while the little bowl is poured.
func _begin_marble() -> void:
	var little: MixingBowl = counter.bring_second_bowl(1.0)
	_bowl.show_left(MixingBowl.HALF, 0.0)
	_bowl.create_tween().tween_property(_bowl, "position", Vector3(-6.5, 0.0, 1.0), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_bowls = [little, _bowl]
	_colors = [recipe.batter, recipe.second_batter]
	_bowl = little
	_home = KitchenCounter.SECOND
	_pattern = MarblePattern.new()
	BakeProps.put_marble(_batter.material_override as ShaderMaterial, recipe, _pattern.picture(), order.radius)


## This one is empty; the next one comes.
func _next_bowl() -> void:
	var empty: MixingBowl = _bowl
	empty.show_left(0.0, 0.0)
	var away: Tween = empty.create_tween().set_parallel(true)
	away.tween_property(empty, "rotation:z", 0.0, 0.3)
	away.tween_property(empty, "position", KitchenCounter.SECOND + Vector3(4.6, 0.8, 1.6), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_round += 1
	_bowl = _bowls[_round]
	_home = _bowl.position
	_tilt = 0.0
	_up = 0.0
	_stream.setup(_colors[_round], false, 0.12)
	stage.hint_changed.emit("Now the dark one, here and there")
	create_tween().tween_property(self, "_up", 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _hold_bowl() -> void:
	_bowl.hold_over(_spot, LIP, _tilt, _up, _home)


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
		if _round > 0:
			# It spreads, but it stays where it is poured.
			# It lies in coils, wider ones for as long as it is poured in one
			# place, and the pale batter shows between them.
			_pool = clampf(_pool + delta * 0.3 - _spot.distance_to(_pooled) * 0.3, 0.27, 0.7)
			_pooled = _spot
			_coil += delta * 1.5 / _pool
			_pattern.pour((_spot / order.radius + Vector2.from_angle(_coil) * _pool).limit_length(0.93), 0.17, delta * 10.0)
			_pattern.picture()
		if _field.average() >= _goal * float(_round + 1) / float(_bowls.size()):
			if _round < _bowls.size() - 1:
				_next_bowl()
			else:
				_fill_up()
	if not _full:
		var part: float = 1.0 / float(_bowls.size())
		var left: float = 1.0 - (_field.average() / _goal - part * float(_round)) / part
		_bowl.show_left(clampf(left, 0.0, 1.0) * (MixingBowl.HALF if _round > 0 else 1.0), _bowl.rotation.z)
	for k in range(2):
		_field.settle(0.21)
	if _drawing:
		_draw_through(delta)
	_field.build(_mesh, Color.WHITE, false)
	_batter.visible = _field.average() > 0.0005
	if _full:
		_levelling += delta
		if _levelling > 0.15 and not _drawing:
			# The last of it runs flat while the tin is tapped.
			var flatness: float = 1.0 - exp(-5.0 * delta)
			for i in range(_field.heights.size()):
				_field.heights[i] = lerpf(_field.heights[i], _goal, flatness)
		if _levelling > 0.95:
			_levelling = -100.0
			if recipe.marbled:
				_take_skewer()
				return
			stage.finish(0.65 + 0.35 * clampf(_spread() / (order.radius * 0.3), 0.0, 1.0), 0.45)


# --- The skewer -------------------------------------------------------------------------------

func _take_skewer() -> void:
	_skewer = MarketThings.skewer()
	_skewer.position = Vector3(2.6, 3.2, 1.6)
	_skewer.rotation = Vector3(0.28, 0.0, -0.3)
	counter.top.add_child(_skewer)
	stage.look(Vector3(0.0, 0.55, 0.05), 0.98, 6.2)
	_places.clear()
	var tween: Tween = _skewer.create_tween()
	tween.tween_property(_skewer, "position", Vector3(_spot.x, _goal + 0.35, _spot.y), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_drawing = true
		stage.hint_changed.emit("Hold and draw the skewer through, any pattern you like"))


func _draw_through(delta: float) -> void:
	var goal: Vector3 = counter.top.to_local(stage.on_level(KitchenCounter.THICK + _goal))
	var before: Vector2 = _spot
	_spot = _spot.lerp(Vector2(goal.x, goal.z).limit_length(order.radius * 0.95), 1.0 - exp(-16.0 * delta))
	var deep: float = -0.12 if stage.pressed else 0.32
	_skewer.position = _skewer.position.lerp(Vector3(_spot.x, _goal + deep, _spot.y), 1.0 - exp(-22.0 * delta))
	var lean: Vector2 = (_spot - before) / maxf(delta, 0.001) * 0.03
	_skewer.rotation = Vector3(0.28 + clampf(lean.y, -0.2, 0.2), 0.0, -0.3 - clampf(lean.x, -0.2, 0.2))
	var moved: float = _spot.distance_to(before) / order.radius
	if stage.pressed and _skewer.position.y < _goal + 0.05 and moved > 0.0005:
		# In small steps, so that quick hands draw as smoothly as slow ones.
		var steps: int = mini(ceili(moved / 0.07), 8)
		for k in range(steps):
			var at: Vector2 = before.lerp(_spot, float(k + 1) / float(steps)) / order.radius
			_pattern.draw(at, (_spot - before) / order.radius / float(steps), 0.12)
			_field.add(at * order.radius, -0.012 * moved / float(steps) / 0.05, 0.09)
		_pattern.picture()
		_drawn += moved
		stage.audio.hold_loop(&"trickle", clampf(moved / maxf(delta, 0.001) * 0.12, 0.05, 0.35), 0.55, 8.0)
	_resting = _resting + delta if _drawn >= DRAWN and not stage.pressed else 0.0
	if _drawn >= DRAWN and _places.is_empty():
		_places.append(_spot)
		stage.hint_changed.emit("Let go when you like it")
	if _resting > REST or _drawn >= DRAWN_MOST:
		_drawing = false
		stage.notes["pattern"] = _pattern.packed()
		_skewer.create_tween().tween_property(_skewer, "position", _skewer.position + Vector3(2.4, 3.0, 1.2), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		stage.play(&"tok", -10.0, 1.3)
		stage.finish(1.0, 0.6)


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
