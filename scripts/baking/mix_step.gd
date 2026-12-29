extends BakeStep
## Mix: click the glasses to tip them into the bowl, then stir in circles
## until the batter is one smooth colour.

const SIZE: float = 1.25
## How far round the spoon has to go in all (radians).
const WORK: float = TAU * 6.5

var _glasses: Array[MeasureGlass] = []
var _homes: Array[Vector3] = []
var _tipped: Array[bool] = []
var _surface: MeshInstance3D
var _material: ShaderMaterial
var _spoon: Node3D
var _stream: PourStream
var _busy: bool = false
var _filled: float = 0.0
var _done: float = 0.0
var _swirl: float = 0.0
var _speed: float = 0.0
var _wake: float = 0.0
var _round: float = 0.0
var _loose: float = 0.0
var _spot := Vector2(0.4, 0.3)
var _finished: bool = false


func hint() -> String:
	return "Click each glass to tip it into the bowl"


func build() -> void:
	stage.look(Vector3(0.0, 0.75, 0.1), 0.82, 9.0)
	var bowl := BakeProps.node(Props.bowl_mesh(), Props.painted_glaze())
	bowl.scale = Vector3.ONE * SIZE
	add_child(bowl)
	_surface = MeshInstance3D.new()
	_surface.mesh = _disc()
	_material = ShaderMaterial.new()
	_material.shader = BakeProps.BATTER
	_material.set_shader_parameter("batter", recipe.batter)
	_surface.material_override = _material
	_surface.visible = false
	add_child(_surface)
	_stream = PourStream.new()
	add_child(_stream)
	var count: int = recipe.ingredients.size()
	for i in range(count):
		var glass := MeasureGlass.new()
		add_child(glass)
		glass.setup(StoryContent.ingredient(recipe.ingredients[i]), recipe.marks[i], 0.05)
		glass.show_line(false)
		glass.set_level(recipe.marks[i])
		# Half on the left, half on the right of the bowl.
		var left: bool = i < (count + 1) / 2
		var row: int = i if left else i - (count + 1) / 2
		glass.position = Vector3(-2.75 if left else 2.75, 0.0, -0.75 + 1.5 * float(row))
		_glasses.append(glass)
		_homes.append(glass.position)
		_tipped.append(false)


static func _disc() -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 34, 88, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU) * (1.0 - v), 0.0, sin(u * TAU) * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var mesh: ArrayMesh = out.to_mesh()
	# The shader lifts it off its flat plane.
	mesh.custom_aabb = AABB(Vector3(-1.0, -0.3, -1.0), Vector3(2.0, 0.6, 2.0))
	return mesh


## How wide the bowl is inside at this height (before scaling).
static func _inside(y: float) -> float:
	return lerpf(0.75, 1.08, clampf((y - 0.3) / 0.36, 0.0, 1.0)) + 0.012


func _show_batter() -> void:
	var y: float = lerpf(0.3, 0.64, _filled)
	_surface.visible = _filled > 0.02
	_surface.position.y = y * SIZE
	var wide: float = _inside(y) * SIZE
	_surface.scale = Vector3(wide, SIZE, wide)


func press() -> void:
	if _spoon != null:
		stage.begun()
		return
	if _busy:
		return
	var best: int = -1
	var nearest: float = 150.0
	for i in range(_glasses.size()):
		if _tipped[i]:
			continue
		var away: float = stage.on_screen(_homes[i] + Vector3(0.0, 0.6, 0.0)).distance_to(stage.pointer)
		if away < nearest:
			nearest = away
			best = i
	if best < 0 and stage.on_level(0.8).length() < 1.8:
		best = _tipped.find(false)
	if best >= 0:
		_tip(best)


func _tip(i: int) -> void:
	_busy = true
	_tipped[i] = true
	stage.begun()
	var glass: MeasureGlass = _glasses[i]
	var side: float = signf(_homes[i].x)
	var powder: bool = glass.ingredient.kind == IngredientDefinition.Kind.POWDER
	_stream.setup(glass.ingredient.color, powder, 0.09)
	var over := Vector3(side * 1.55, 2.0, 0.1)
	var full: float = glass.level
	var from: float = _filled
	var tween: Tween = glass.create_tween()
	stage.play(&"swish", -10.0, 1.2)
	tween.tween_property(glass, "position", over, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(glass, "rotation:z", side * 1.95, 0.24).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(t: float) -> void:
		glass.set_level(full * (1.0 - t))
		_filled = from + t / float(_glasses.size())
		_show_batter()
		var lip: Vector3 = glass.to_global(Vector3(-side * 0.3, BakeProps.GLASS_HEIGHT, 0.0))
		_stream.flow(lip, Vector3(lip.x * 0.85, _surface.position.y, lip.z))
		stage.audio.hold_loop(&"powder" if powder else &"trickle", 0.7, 1.0, 10.0), 0.0, 1.0, 0.5)
	tween.tween_callback(func() -> void:
		if powder:
			stage.juice.puff(Vector3(0.0, 1.2, 0.2), glass.ingredient.color, 22, 0.16)
		stage.play(&"pat", -4.0))
	tween.tween_property(glass, "rotation:z", 0.0, 0.18)
	# Out of the way: the empty glasses leave room for stirring.
	tween.tween_property(glass, "position", _homes[i] + Vector3(side * 3.6, 0.0, -0.6), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_callback(func() -> void:
		_busy = false
		if not _tipped.has(false):
			_take_spoon()).set_delay(1.12)


func _take_spoon() -> void:
	_spoon = BakeProps.spoon()
	add_child(_spoon)
	_spoon.position = Vector3(_spot.x, 3.4, _spot.y)
	stage.hint_changed.emit("Hold the mouse button and stir in circles")


func work(delta: float) -> void:
	if _spoon == null or _finished:
		return
	var wide: float = _surface.scale.x
	var before: Vector2 = _spot
	if stage.pressed:
		var goal: Vector3 = stage.on_level(_surface.position.y)
		var flat := Vector2(goal.x, goal.z).limit_length(wide * 0.74)
		_spot = _spot.lerp(flat, 1.0 - exp(-16.0 * delta))
	var moved: Vector2 = _spot - before
	var turned: float = 0.0
	if _spot.length() > 0.14 and before.length() > 0.14:
		turned = wrapf(_spot.angle() - before.angle(), -PI, PI)
	# Round and round counts most, but any stirring gets there.
	var effort: float = maxf(absf(turned), moved.length() / wide * 0.6)
	_round += absf(turned)
	_loose += maxf(effort - absf(turned), 0.0)
	_done = minf(_done + effort / WORK, 1.0)
	# The batter follows the spoon, and coasts a little.
	_speed = lerpf(_speed, turned / maxf(delta, 0.001), 1.0 - exp(-5.0 * delta))
	_swirl += _speed * delta * 0.9
	_wake = lerpf(_wake, clampf(moved.length() / maxf(delta, 0.001) * 0.35, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	_material.set_shader_parameter("smoothed", _done)
	_material.set_shader_parameter("swirl", -_swirl)
	_material.set_shader_parameter("spoon", _spot / wide)
	_material.set_shader_parameter("wake", _wake)
	var foot := Vector3(_spot.x, _surface.position.y - 0.16, _spot.y)
	_spoon.position = _spoon.position.lerp(foot, 1.0 - exp(-14.0 * delta))
	_spoon.rotation = Vector3(-0.3 + _spot.y * 0.16 + moved.y * 2.0, _spot.angle() * 0.12, -0.3 - _spot.x * 0.16 - moved.x * 2.0)
	if effort > 0.002:
		stage.audio.hold_loop(&"trickle", clampf(effort / maxf(delta, 0.001) * 0.05, 0.0, 0.4), 0.62 + 0.12 * _done, 5.0)
		stage.audio.play_limited(&"tok", 0.42, -17.0, 0.8)
	if _done >= 1.0:
		_finished = true
		_spoon.create_tween().tween_property(_spoon, "position:y", 4.4, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		stage.finish(0.7 + 0.3 * _round / maxf(_round + _loose * 3.0, 0.01), "Silky smooth!", Vector3(0.0, 1.1, 0.4))
