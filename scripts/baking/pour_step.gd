extends BakeStep
## Pour: hold the button and move over the tin; the batter piles up where it
## lands, then spreads and runs level by itself.

const BOWL: float = 0.78
const LIP: float = 2.0

var _tin: Node3D
var _tin_height: float
var _field: HeightField
var _mesh := ArrayMesh.new()
var _goal: float
var _batter: MeshInstance3D
var _bowl: Node3D
var _stream: PourStream
var _inside: MeshInstance3D
var _tilt: float = 0.0
var _spot := Vector2.ZERO
var _full: bool = false
var _levelling: float = 0.0
var _places: Array[Vector2] = []


func hint() -> String:
	return "Hold the mouse button over the tin to pour the batter in"


func build() -> void:
	stage.look(Vector3(-0.2, 1.25, 0.0), 0.66, 9.4)
	_tin_height = BakeProps.tin_height(order)
	_goal = order.height * 0.46
	var cloth: MeshInstance3D = KitchenProps.cloth(Vector2(4.8, 3.9), KitchenProps.BLUE)
	cloth.rotation.y = 0.1
	add_child(cloth)
	_tin = BakeProps.tin(order.radius, _tin_height)
	add_child(_tin)
	_field = HeightField.new(order.radius - 0.005)
	_field.fill(0.0)
	var batter := MeshInstance3D.new()
	batter.mesh = _mesh
	batter.material_override = BakeProps.sponge_material(recipe, 0.0)
	batter.position.y = 0.021
	batter.visible = false
	_batter = batter
	_tin.add_child(batter)
	_bowl = Node3D.new()
	add_child(_bowl)
	var shell: Node3D = KitchenProps.bowl()
	shell.scale = Vector3.ONE * BOWL
	_bowl.add_child(shell)
	var pool := CylinderMesh.new()
	pool.top_radius = 1.1 * BOWL
	pool.bottom_radius = 0.8 * BOWL
	pool.height = 0.34 * BOWL
	pool.radial_segments = 56
	_inside = BakeProps.node(pool, Materials.standard(recipe.batter, 0.3), Vector3(0.0, 0.56 * BOWL, 0.0))
	_bowl.add_child(_inside)
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(recipe.batter, false, 0.12)
	_hold_bowl()


func _hold_bowl() -> void:
	var turn: float = lerpf(-0.1, -1.25, _tilt)
	var lip: Vector2 = Vector2(1.27, 0.98).rotated(turn) * BOWL
	_bowl.rotation.z = turn
	_bowl.position = Vector3(_spot.x - lip.x, LIP + 0.35 * (1.0 - _tilt) - lip.y, _spot.y)


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	var goal: Vector3 = stage.on_level(_tin_height * 0.5)
	var flat := Vector2(goal.x, goal.z).limit_length(order.radius * 0.72)
	_spot = _spot.lerp(flat, 1.0 - exp(-9.0 * delta))
	var pouring: bool = stage.pressed and not _full
	_tilt = move_toward(_tilt, 1.0 if pouring else 0.0, delta * 3.2)
	if not _full:
		_hold_bowl()
	if pouring and _tilt > 0.8:
		var reach: float = 0.36
		_field.add(_spot, 0.125 * delta * order.radius * order.radius / (reach * reach), reach)
		_stream.flow(Vector3(_spot.x, LIP, _spot.y), Vector3(_spot.x, _field.at(_spot) + 0.04, _spot.y))
		stage.audio.hold_loop(&"trickle", 0.65, 0.72, 10.0)
		if _places.is_empty() or _places.back().distance_to(_spot) > 0.15:
			_places.append(_spot)
		var left: float = 1.0 - _field.average() / _goal
		_inside.scale = Vector3(lerpf(0.7, 1.0, left), maxf(left, 0.05), lerpf(0.7, 1.0, left))
		if _field.average() >= _goal:
			_fill_up()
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
		if _levelling > 1.0:
			_levelling = -100.0
			stage.finish(0.65 + 0.35 * clampf(_spread() / (order.radius * 0.3), 0.0, 1.0), "Nice and level!", Vector3(0.0, _tin_height + 0.2, 0.5))


## How far apart the batter was poured: all over the tin is the careful way.
func _spread() -> float:
	var sum: float = 0.0
	for place in _places:
		sum += place.length()
	return sum / maxf(float(_places.size()), 1.0)


func _fill_up() -> void:
	_full = true
	var away: Tween = _bowl.create_tween().set_parallel(true)
	away.tween_property(_bowl, "rotation:z", 0.0, 0.3)
	away.tween_property(_bowl, "position", _bowl.position + Vector3(-5.0, 1.6, -0.5), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Two taps on the counter bring up the bubbles.
	var taps: Tween = _tin.create_tween()
	taps.tween_interval(0.25)
	for k in range(2):
		taps.tween_property(_tin, "position:y", 0.14, 0.09).set_ease(Tween.EASE_OUT)
		taps.tween_property(_tin, "position:y", 0.0, 0.07).set_ease(Tween.EASE_IN)
		taps.tween_callback(stage.play.bind(&"thunk", -8.0, 1.3))
