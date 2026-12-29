extends BakeStep
## Mix: click the measured things to tip them into the bowl, then mix until
## the batter is one silky colour. What it is mixed with (the spoon, the hand
## mixer, the stand mixer) is a MixTool.

const SIZE: float = 1.25
const TRAIL: int = 26

var tool: MixTool
var done: float = 0.0

var _glasses: Array[MeasureGlass] = []
var _homes: Array[Vector3] = []
var _tipped: Array[bool] = []
var _pot: Node3D
var _surface: MeshInstance3D
var _material: ShaderMaterial
var _stream: PourStream
## Butter and yolks that lie on the batter until they are stirred in.
var _afloat: Array[Node3D] = []
var _busy: bool = false
var _filled: float = 0.0
var _swirl: float = 0.0
var _finished: bool = false
## The furrow: x, y (1 = the rim) and how deep it still is.
var _trail := PackedVector3Array()
var _next: int = 0


func hint() -> String:
	return "Click each one to tip it into the bowl"


func build() -> void:
	tool = MixTool.of(stage.mixer)
	tool.stage = stage
	add_child(tool)
	tool.look()
	var cloth: MeshInstance3D = KitchenProps.cloth(Vector2(4.6, 3.9), KitchenProps.PINK)
	cloth.rotation.y = -0.12
	add_child(cloth)
	tool.pot = tool.pot_place()
	tool.build()
	_pot = Node3D.new()
	_pot.position = tool.pot
	add_child(_pot)
	var bowl: Node3D = KitchenProps.bowl()
	bowl.scale = Vector3.ONE * SIZE
	_pot.add_child(bowl)
	_surface = MeshInstance3D.new()
	_surface.mesh = _disc()
	_material = ShaderMaterial.new()
	_material.shader = BakeProps.BATTER
	_material.set_shader_parameter("batter", recipe.batter)
	_trail.resize(TRAIL)
	_material.set_shader_parameter("trail", _trail)
	_surface.material_override = _material
	_surface.visible = false
	_pot.add_child(_surface)
	_stream = PourStream.new()
	add_child(_stream)
	var count: int = recipe.ingredients.size()
	for i in range(count):
		var glass := MeasureGlass.new()
		add_child(glass)
		glass.setup(StoryContent.ingredient(recipe.ingredients[i]), recipe.marks[i], 0.05, recipe.eggs)
		glass.show_line(false)
		glass.fill_up()
		glass.position = tool.place(i, count)
		# The spout looks at the bowl.
		glass.rotation.y = PI if glass.position.x < tool.pot.x and glass.position.z < 2.0 else 0.0
		_glasses.append(glass)
		_homes.append(glass.position)
		_tipped.append(false)
	# What it all came from stands at the back.
	var x: float = -3.4
	for id in recipe.ingredients:
		var each: IngredientDefinition = StoryContent.ingredient(id)
		if each.kind != IngredientDefinition.Kind.BUTTER and each.kind != IngredientDefinition.Kind.EGG:
			var source: Node3D = KitchenProps.source(each)
			source.position = Vector3(x, 0.0, -3.2 + 0.25 * sin(x * 5.0))
			source.rotation.y = 0.2 * sin(x * 3.0)
			add_child(source)
			x += 1.35
		if x > -1.5 and x < 1.8:
			x = 2.1


static func _disc() -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 40, 96, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU) * (1.0 - v), 0.0, sin(u * TAU) * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var mesh: ArrayMesh = out.to_mesh()
	# The shader lifts it off its flat plane.
	mesh.custom_aabb = AABB(Vector3(-1.0, -0.3, -1.0), Vector3(2.0, 0.6, 2.0))
	return mesh


## How wide the bowl is inside at this height (before scaling).
static func _inside(y: float) -> float:
	return lerpf(0.8, 1.09, clampf((y - 0.3) / 0.34, 0.0, 1.0)) + 0.012


func _show_batter() -> void:
	var y: float = lerpf(0.26, 0.58, _filled)
	_surface.visible = _filled > 0.02
	_surface.position.y = y * SIZE
	# (It rises a little towards the wall.)
	var wide: float = _inside(y + 0.04) * SIZE
	_surface.scale = Vector3(wide, SIZE, wide)
	tool.wide = wide
	tool.level = _pot.position.y + y * SIZE


func press() -> void:
	if tool.ready_to_mix:
		tool.press()
		return
	if _busy or not _tipped.has(false):
		return
	var best: int = -1
	var nearest: float = 150.0
	for i in range(_glasses.size()):
		if _tipped[i]:
			continue
		var away: float = stage.on_screen(_homes[i] + Vector3(0.0, _glasses[i].rim() * 0.5, 0.0)).distance_to(stage.pointer)
		if away < nearest:
			nearest = away
			best = i
	# A click on the bowl is good too: in goes the next one.
	if best < 0 and (stage.on_level(0.8) - tool.pot).length() < 1.8:
		best = _tipped.find(false)
	if best >= 0:
		_tip(best)


func _tip(i: int) -> void:
	_busy = true
	_tipped[i] = true
	stage.begun()
	var glass: MeasureGlass = _glasses[i]
	var side: float = 1.0 if is_zero_approx(glass.rotation.y) else -1.0
	var from: float = _filled
	var part: float = 1.0 / float(_glasses.size())
	var tween: Tween = glass.create_tween()
	stage.play(&"swish", -10.0, 1.2)
	var over: Vector3 = tool.pot + Vector3(side * (1.55 if glass.is_glass() else 1.25), 1.9 if glass.is_glass() else 1.75, 0.1)
	tween.tween_property(glass, "position", over, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if glass.is_glass():
		var powder: bool = glass.is_powder()
		_stream.setup(glass.ingredient.color, powder, 0.09)
		var full: float = glass.level
		tween.tween_property(glass, "rotation:z", 1.95, 0.24).set_trans(Tween.TRANS_SINE)
		tween.tween_method(func(t: float) -> void:
			glass.set_level(full * (1.0 - t))
			_filled = from + t * part
			_show_batter()
			var lip: Vector3 = glass.to_global(Vector3(-MeasureGlass.R, MeasureGlass.TALL, 0.0))
			_stream.flow(lip, Vector3(lerpf(lip.x, tool.pot.x, 0.15), tool.level, lip.z))
			stage.audio.hold_loop(&"powder" if powder else &"trickle", 0.7, 1.15 - 0.3 * t, 10.0), 0.0, 1.0, 0.55)
		tween.tween_callback(func() -> void:
			if powder:
				stage.juice.puff(tool.pot + Vector3(0.0, 1.2, 0.2), glass.ingredient.color, 22, 0.16)
			stage.play(&"pat", -4.0))
	else:
		tween.tween_property(glass, "rotation:z", 1.0, 0.2).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(_slide_out.bind(glass, from, part))
		tween.tween_interval(0.5)
	tween.tween_property(glass, "rotation:z", 0.0, 0.18)
	# Out of the way: the empty glasses leave room for stirring.
	tween.tween_property(glass, "position", _homes[i] + (Vector3(side * 4.2, 0.0, -0.6) if _homes[i].z < 2.0 else Vector3(0.0, 0.0, 3.4)), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_callback(func() -> void:
		_busy = false
		if not _tipped.has(false):
			tool.arrive()
			stage.hint_changed.emit(tool.hint())).set_delay(1.16)


## Butter and eggs do not pour: they slide off the dish and plop in.
func _slide_out(glass: MeasureGlass, from: float, part: float) -> void:
	for k in range(glass.pieces.size()):
		var piece: Node3D = glass.pieces[k]
		var start: Transform3D = _pot.global_transform.affine_inverse() * piece.global_transform
		piece.reparent(_pot)
		_afloat.append(piece)
		var a: float = float(_afloat.size()) * 2.3 + 0.6
		var land := Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.36)
		var butter: bool = glass.ingredient.kind == IngredientDefinition.Kind.BUTTER
		var turn := Quaternion(Vector3.UP, a) * (Quaternion(Vector3.RIGHT, 0.25) if butter else Quaternion.IDENTITY)
		var tween: Tween = piece.create_tween()
		tween.tween_interval(0.12 * float(k))
		tween.tween_method(func(t: float) -> void:
			var low: float = _surface.position.y + (0.1 if butter else 0.03)
			piece.position = start.origin.lerp(Vector3(land.x, low, land.z), t) + Vector3(0.0, sin(t * PI) * 0.35, 0.0)
			piece.quaternion = start.basis.get_rotation_quaternion().slerp(turn, t), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			stage.play(&"plop" if not butter else &"pat", -3.0, 0.9 + 0.12 * float(k)))
	var rise: Tween = create_tween()
	rise.tween_method(func(t: float) -> void:
		_filled = from + t * part
		_show_batter(), 0.0, 1.0, 0.4).set_delay(0.2)


## What floats bobs up with the batter, goes round with it, and melts in.
func _drift(delta: float) -> void:
	var left: float = 1.0 - smoothstep(0.04, 0.34, done)
	for piece in _afloat:
		if left <= 0.01:
			piece.visible = false
			continue
		piece.position = piece.position.rotated(Vector3.UP, -tool.spin * delta * 0.7)
		piece.rotate_y(-tool.spin * delta * 0.7)
		piece.position.y = _surface.position.y + 0.1 * left - 0.09
		piece.scale = Vector3.ONE * (0.35 + 0.65 * left)


## (The stage has stopped working by then.)
func _process(delta: float) -> void:
	if _finished:
		tool.spin *= exp(-2.0 * delta)
		_furrow(delta, false)


func work(delta: float) -> void:
	if not tool.ready_to_mix or _finished:
		_furrow(delta, false)
		return
	done = minf(done + tool.work(delta), 1.0)
	tool.done = done
	_swirl += tool.spin * delta * 0.9
	_furrow(delta, true)
	if done > 0.0:
		_drift(delta)
	_material.set_shader_parameter("smoothed", done)
	_material.set_shader_parameter("swirl", _swirl)
	if done >= 1.0:
		_finished = true
		tool.leave()
		# The last ripples close, and a heart comes up.
		create_tween().tween_method(func(t: float) -> void: _material.set_shader_parameter("heart", t), 0.0, 1.0, 0.7).set_delay(0.35)
		stage.juice.hearts(tool.pot + Vector3(0.0, 1.3, 0.2), 8)
		stage.finish(tool.care(), "Silky smooth!", tool.pot + Vector3(0.0, 1.1, 0.4))


## New points where the batter is pushed; the old ones close, in no hurry once
## it is smooth, and are carried along.
func _furrow(delta: float, working: bool) -> void:
	var close: float = lerpf(2.6, 1.0, done) if not _finished else 3.2
	for i in range(TRAIL):
		var each: Vector3 = _trail[i]
		if each.z <= 0.0:
			continue
		var p: Vector2 = Vector2(each.x, each.y).rotated(tool.spin * delta * 0.35)
		_trail[i] = Vector3(p.x, p.y, maxf(each.z - close * delta, 0.0))
	if working:
		for touch in tool.touches():
			var p: Vector2 = touch / tool.wide
			var fresh: bool = true
			for each in _trail:
				if each.z > 0.85 and Vector2(each.x, each.y).distance_to(p) < 0.07:
					fresh = false
			if fresh:
				_trail[_next] = Vector3(p.x, p.y, 1.0)
				_next = (_next + 1) % TRAIL
	_material.set_shader_parameter("trail", _trail)
