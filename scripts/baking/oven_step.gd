extends BakeStep
## Bake: turn the dial to the recipe's heart, carry the tin into the warm
## oven, watch the cake rise and turn golden, and open the door when it rings.
## It takes care of itself and cannot burn.

## This step is done at the oven, not at the counter (BakeStep.is_elsewhere).
const ELSEWHERE: bool = true
const FLOOR_SHADER: Shader = preload("res://art/shaders/kitchen_floor.gdshader")
const TILES: Shader = preload("res://art/shaders/tiles.gdshader")
const TIME: float = 4.6
## This close to the heart, the dial goes the rest of the way by itself.
const PULL: float = 9.0
const REST := Vector3(5.35, 0.05, -1.3)
const MOUTH := Vector3(0.0, 1.0, 1.6)

var oven: BakeryOven

var _tin: Node3D
var _cake := ArrayMesh.new()
var _material: ShaderMaterial
var _hot: bool = false
var _open: bool = false
var _held: bool = false
var _in: bool = false
var _golden: bool = false
var _out: bool = false
var _tries: int = 0
var _tick: int = 0
var _time: float = 0.0
var _heat: float = 0.0
var _steady: float = 0.0
var _grip := Vector3.ZERO


func hint() -> String:
	return "Turn the dial to the heart: %d°" % recipe.oven


func build() -> void:
	_build_corner()
	oven = BakeryOven.new()
	add_child(oven)
	oven.setup(recipe.oven)
	_tin = Node3D.new()
	add_child(_tin)
	_tin.add_child(BakeProps.tin(order.radius, BakeProps.tin_height(order)))
	_material = BakeProps.sponge_material(recipe, 0.0)
	var cake := MeshInstance3D.new()
	cake.mesh = _cake
	cake.material_override = _material
	_tin.add_child(cake)
	_tin.position = REST
	_rise(0.0)
	# The whole oven first, then up to its dial.
	stage.look(Vector3(0.6, -0.1, 0.0), 0.1, 21.5)
	create_tween().tween_callback(func() -> void:
		if not _hot:
			stage.look(Vector3(0.45, 3.35, 0.0), 0.06, 9.6)).set_delay(1.1)


## The baking corner: floor, wall, a counter either side.
func _build_corner() -> void:
	var low: float = BakeryOven.FLOOR
	var wall_z: float = -4.75
	var tiled := Materials.set_shader(TILES).duplicate() as ShaderMaterial
	var plaster: StandardMaterial3D = Materials.standard(Color(0.95, 0.88, 0.81), 0.92)
	var ground := ShaderMaterial.new()
	ground.shader = FLOOR_SHADER
	var plain: Array = [
		[Vector3(44.0, 0.3, 30.0), Vector3(0.0, low - 0.15, 8.0), ground],
		[Vector3(44.0, 4.2 - low, 0.3), Vector3(0.0, (4.2 + low) * 0.5, wall_z - 0.15), tiled],
		[Vector3(44.0, 12.0, 0.3), Vector3(0.0, 10.2, wall_z - 0.15), plaster],
	]
	for each: Array in plain:
		var box := BoxMesh.new()
		box.size = each[0]
		var slab := KitchenProps.node(box, each[2], each[1])
		# (The sun still comes in from the window behind.)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(slab)
	var wooden: StandardMaterial3D = Props.wood(Color(0.78, 0.6, 0.44))
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(44.0, 0.22, 0.24), 0.08), wooden, Vector3(0.0, 4.25, wall_z + 0.08)))
	var stone: StandardMaterial3D = Materials.standard(Color(0.95, 0.9, 0.85), 0.35)
	var cream: StandardMaterial3D = Materials.standard(Color(0.97, 0.92, 0.85), 0.5)
	var long: float = 8.0
	for side: float in [-1.0, 1.0]:
		var x: float = side * (BakeryOven.WIDE * 0.5 + 0.12 + long * 0.5)
		add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(long, 0.34, 4.5), 0.1), stone, Vector3(x, -0.12, -2.35)))
		add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(long - 0.1, -low - 0.8, 4.1), 0.05), cream, Vector3(x, (low + 0.5) * 0.5 - 0.02, -2.5)))
		for k in range(2):
			var at := Vector3(side * (BakeryOven.WIDE * 0.5 + 1.95 + 3.7 * float(k)), -3.1, -0.42)
			add_child(KitchenProps.node(KitchenProps.frame(Vector2(3.4, 4.9), Vector2(2.6, 4.1), 0.16, 0.08, 0.12, 0.04), cream, at))
			var knob := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.06, 0.08), Vector2(0.13, 0.15), Vector2(0.1, 0.24), Vector2(0.0, 0.26)], 28), KitchenProps.brass(), at + Vector3(-side * 1.48, 1.2, 0.05))
			knob.rotation.x = PI * 0.5
			add_child(knob)
	# What the morning left on them.
	var cloth: MeshInstance3D = KitchenProps.cloth(Vector2(3.4, 3.2), KitchenProps.BLUE)
	cloth.position = Vector3(REST.x, 0.05, -1.75)
	cloth.rotation.y = 0.08
	add_child(cloth)
	var x: float = -4.6
	for id in recipe.ingredients:
		var each: IngredientDefinition = StoryContent.ingredient(id)
		if each.kind == IngredientDefinition.Kind.POWDER or each.kind == IngredientDefinition.Kind.LIQUID:
			var source: Node3D = KitchenProps.source(each)
			source.position = Vector3(x, 0.05, -2.2 - 0.7 * absf(sin(x * 2.0)))
			source.rotation.y = 0.25 * sin(x * 3.0)
			add_child(source)
			x -= 1.3
	var jug: Node3D = Props.flower_jug()
	jug.position = Vector3(8.3, 0.05, -2.9)
	jug.scale = Vector3.ONE * 1.5
	add_child(jug)
	var shelf_y: float = 5.6
	for side: float in [-1.0, 1.0]:
		add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(5.4, 0.2, 1.3), 0.07), wooden, Vector3(side * 7.2, shelf_y, wall_z + 0.7)))
	var place: float = -8.9
	for entry: Array in [[Color(0.98, 0.97, 0.94), 1.3], [Color(0.97, 0.78, 0.82), 1.0], [Color(0.55, 0.37, 0.27), 1.5]]:
		var jar: Node3D = Props.storage_jar(entry[0], entry[1])
		jar.position = Vector3(place, shelf_y + 0.1, wall_z + 0.7)
		add_child(jar)
		place += 1.35
	var plates: Node3D = Props.plate_stack(4)
	plates.position = Vector3(6.2, shelf_y + 0.1, wall_z + 0.75)
	plates.scale = Vector3.ONE * 0.9
	add_child(plates)
	var herb: Node3D = Props.herb_pot()
	herb.position = Vector3(8.4, shelf_y + 0.1, wall_z + 0.7)
	herb.scale = Vector3.ONE * 1.3
	add_child(herb)


## 0 is flat, wet batter; 1 a risen, golden cake.
func _rise(t: float) -> void:
	var up: float = smoothstep(0.0, 0.85, t)
	BakeProps.tin_cake(_cake, order.radius - 0.005, lerpf(order.height * 0.46, order.height * 0.84, up), order.height * 0.2 * up)
	_material.set_shader_parameter("baked", smoothstep(0.25, 1.0, t))


func press() -> void:
	if _golden:
		if not _out:
			_take_out()
	elif _hot and _open and not _in:
		if stage.on_screen(_tin.position + Vector3(0.0, 0.5, 0.0)).distance_to(stage.pointer) < 230.0:
			_held = true
			_grip = _tin.position - stage.on_wall(_tin.position.z)
			stage.begun()
			stage.play(&"tok", -6.0)
	elif not _hot:
		stage.begun()


func release() -> void:
	if not _hot:
		_steady = 0.0
		if absf(oven.degrees - float(recipe.oven)) < 5.0:
			_settle()
		elif oven.degrees > BakeryOven.COLDEST + 4.0:
			_tries += 1
			stage.hint_changed.emit("A little warmer: %d° is at the heart" % recipe.oven if oven.degrees < float(recipe.oven) else "A little cooler: %d° is at the heart" % recipe.oven)
	elif _held:
		_held = false
		if Vector2(_tin.position.x - MOUTH.x, _tin.position.y - MOUTH.y).length() < 2.6:
			_slide_in()


func _process(delta: float) -> void:
	_time += delta
	if not _hot:
		oven.beat(_time)
	elif not _out:
		stage.audio.hold_loop(&"oven", 0.5 * _heat, 0.9 + 0.1 * _heat, 2.0)


func work(delta: float) -> void:
	if not _hot:
		if stage.pressed:
			_turn(delta)
		return
	if _in or not _open:
		return
	var goal: Vector3 = REST
	if _held:
		var hand: Vector3 = stage.on_wall(_tin.position.z) + _grip
		# Off the cloth and round the corner of the counter, to the open door.
		var near: float = smoothstep(3.4, 1.6, hand.x)
		goal = Vector3(clampf(hand.x, -3.0, 7.0), maxf(hand.y, 0.4), lerpf(REST.z, MOUTH.z, smoothstep(5.4, 3.6, hand.x)))
		goal = goal.lerp(MOUTH, near * 0.55)
		if Vector2(_tin.position.x - MOUTH.x, _tin.position.y - MOUTH.y).length() < 0.95:
			_held = false
			_slide_in()
			return
	_tin.position = _tin.position.lerp(goal, 1.0 - exp(-11.0 * delta))
	_tin.rotation.z = lerpf(_tin.rotation.z, clampf((_tin.position.x - goal.x) * 0.12, -0.12, 0.12), 1.0 - exp(-8.0 * delta))


## The dial looks where the mouse is, seen from its middle.
func _turn(delta: float) -> void:
	var hand: Vector3 = stage.on_wall(BakeryOven.DIAL.z + 0.1)
	var way := Vector2(hand.x - BakeryOven.DIAL.x, hand.y - BakeryOven.DIAL.y)
	if way.length() < 0.06 or way.length() > 3.2:
		return
	var a: float = clampf(atan2(way.x, way.y), -BakeryOven.SWEEP, BakeryOven.SWEEP)
	var goal: float = lerpf(BakeryOven.COLDEST, BakeryOven.HOTTEST, (a + BakeryOven.SWEEP) / (BakeryOven.SWEEP * 2.0))
	var wanted: float = float(recipe.oven)
	var close: bool = absf(goal - wanted) < PULL
	if close:
		goal = wanted
	# (Never the short way round, through the gap at the bottom.)
	oven.set_degrees(lerpf(oven.degrees, goal, 1.0 - exp(-14.0 * delta)))
	var tick: int = roundi(oven.degrees / 10.0)
	if tick != _tick:
		_tick = tick
		stage.audio.play_limited(&"tick", 0.03, -9.0, 0.7 + 0.02 * float(tick - 10))
	# Resting on the heart is as good as letting go there.
	_steady = _steady + delta if close and absf(oven.degrees - wanted) < 1.5 else 0.0
	if _steady > 0.45:
		_settle()


## Just right: a click, the lamp, and warmth spreads.
func _settle() -> void:
	if _hot:
		return
	_hot = true
	oven.set_degrees(float(recipe.oven))
	oven.beat(0.0)
	stage.hint_changed.emit("")
	stage.play(&"tock", -3.0, 0.9)
	stage.play(&"twinkle", -5.0)
	stage.juice.hearts(oven.dial_point(float(recipe.oven), 0.75) + Vector3(0.0, 0.0, 0.3), 5)
	var tween: Tween = create_tween()
	tween.tween_interval(0.3)
	tween.tween_callback(func() -> void: stage.play(&"redo", -12.0, 0.6))
	tween.tween_method(_warm, 0.0, 1.0, 0.8)
	tween.tween_callback(func() -> void:
		stage.look(Vector3(1.75, 1.35, 0.0), 0.2, 13.4)
		stage.play(&"tok", -6.0, 0.7))
	tween.tween_method(oven.set_door, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_open = true
		stage.hint_changed.emit("Carry the tin into the warm oven"))


func _warm(amount: float) -> void:
	_heat = amount
	oven.set_heat(amount)


func _slide_in() -> void:
	_in = true
	stage.hint_changed.emit("")
	stage.play(&"swish", -8.0)
	var tween: Tween = create_tween()
	tween.tween_property(_tin, "position", Vector3(0.0, BakeryOven.RACK + 0.12, 0.9), 0.24).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_tin, "rotation:z", 0.0, 0.2)
	tween.tween_property(_tin, "position", Vector3(0.0, BakeryOven.RACK, -1.85), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: stage.play(&"tock", -7.0, 0.7))
	tween.tween_method(oven.set_door, 1.0, 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"thunk", -2.0, 0.85)
		stage.context.camera.nudge(Vector3.DOWN, 0.03)
		stage.look(Vector3(0.0, 1.62, -0.8), 0.07, 7.6)
		stage.hint_changed.emit("Watch it rise…"))
	tween.tween_interval(0.35)
	tween.tween_method(_rise, 0.0, 1.0, TIME)
	tween.tween_callback(func() -> void:
		_golden = true
		stage.play(&"ding", -1.0)
		stage.juice.hearts(Vector3(0.0, 2.2, 0.8), 6)
		stage.hint_changed.emit("It's golden! Click the oven to open it"))


func _take_out() -> void:
	_out = true
	stage.begun()
	stage.play(&"tok", -5.0, 0.8)
	stage.look(Vector3(0.0, 1.15, 0.8), 0.36, 9.0)
	var tween: Tween = create_tween()
	tween.tween_method(oven.set_door, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_callback(func() -> void: stage.juice.steam(Vector3(0.0, 2.6, 0.3), 1.0, 16)).set_delay(0.15)
	var mitts: Node3D = _mitts()
	_tin.add_child(mitts)
	mitts.visible = false
	tween.tween_callback(func() -> void:
		mitts.visible = true
		mitts.position.z = 2.2)
	tween.tween_property(mitts, "position:z", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_tin, "position", Vector3(0.0, BakeryOven.RACK + 0.1, 1.5), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_method(_warm, 1.0, 0.45, 0.6)
	tween.tween_callback(func() -> void:
		var top: Vector3 = _tin.position + Vector3(0.0, order.height + 0.15, 0.0)
		stage.juice.steam(top, 0.7, 18)
		stage.juice.hearts(top + Vector3(0.0, 0.2, 0.6), 7)
		stage.finish(clampf(1.0 - 0.08 * float(_tries), 0.7, 1.0), "Golden!", top + Vector3(0.0, 0.1, 0.6)))


## Two quilted oven gloves, holding the tin from the left and the right.
func _mitts() -> Node3D:
	var root := Node3D.new()
	var quilt: StandardMaterial3D = Materials.standard(KitchenProps.PINK, 0.9)
	var hem: StandardMaterial3D = Materials.standard(KitchenProps.CREAM, 0.9)
	for side: float in [-1.0, 1.0]:
		var mitt := Node3D.new()
		mitt.position = Vector3(side * (order.radius + 0.17), 0.3, 0.25)
		# Fingers point away from the viewer and a little inwards.
		mitt.rotation = Vector3(-PI * 0.5 + 0.3, 0.0, side * 0.42)
		root.add_child(mitt)
		mitt.add_child(KitchenProps.node(KitchenProps.loft([[Vector3(0.0, -0.75, 0.0), 0.0, 0.0], [Vector3(0.0, -0.75, 0.0), 0.2, 0.3], [Vector3(0.0, -0.4, 0.0), 0.19, 0.31], [Vector3(0.0, 0.0, 0.0), 0.2, 0.38], [Vector3(0.0, 0.4, 0.0), 0.18, 0.36], [Vector3(0.0, 0.66, 0.0), 0.12, 0.24], [Vector3(0.0, 0.76, 0.0), 0.0, 0.0]], 0.9, 36).to_mesh(), quilt))
		mitt.add_child(KitchenProps.node(KitchenProps.loft([[Vector3(0.0, -0.72, 0.0), 0.15, 0.25], [Vector3(0.0, -0.98, 0.0), 0.19, 0.29], [Vector3(0.0, -1.02, 0.0), 0.22, 0.32], [Vector3(0.0, -0.98, 0.0), 0.255, 0.355], [Vector3(0.0, -0.78, 0.0), 0.255, 0.355], [Vector3(0.0, -0.74, 0.0), 0.2, 0.3]], 0.9, 36).to_mesh(), hem))
		var thumb := MeshArrays.new()
		DecorationBuilder.add_blob(thumb, Transform3D(Basis(Vector3.FORWARD, side * 0.6), Vector3(-side * 0.2, 0.06, -0.2)), 0.17, Color.WHITE, Vector3(0.85, 1.9, 0.95), 12, 20)
		mitt.add_child(KitchenProps.node(thumb.to_mesh(), quilt))
	return root
