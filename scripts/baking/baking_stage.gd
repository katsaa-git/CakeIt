class_name BakingStage
extends Node3D
## The counter while baking: brings one step after another in from the right,
## looks after the camera, the mouse, the light and the paper tags, and lets a
## finished step settle before the next. The steps themselves are in measure_step.gd and so on.

## A step is finished and has had its moment. `care` is 0 to 1.
signal step_done(id: StringName, care: float)
signal hint_changed(text: String)
## The player has got the hang of it: the hint may go.
signal hint_done

const STEPS: Dictionary = {
	&"pantry": preload("res://scripts/baking/pantry_step.gd"),
	&"measure": preload("res://scripts/baking/measure_step.gd"),
	&"mix": preload("res://scripts/baking/mix_step.gd"),
	&"special": preload("res://scripts/baking/signature_step.gd"),
	&"pour": preload("res://scripts/baking/pour_step.gd"),
	&"bake": preload("res://scripts/baking/oven_step.gd"),
	&"cut": preload("res://scripts/baking/cut_step.gd"),
	&"fill": preload("res://scripts/baking/fill_step.gd"),
}
const SLIDE: float = 10.5
## The counter with its butcher block is wider.
const FAR: float = 17.0

var context: EditorContext
var juice: Juice
var audio: AudioManager
var bakery: BakerySet
var step: BakeStep
var step_id: StringName = &""
## The mouse, in pixels, and whether its button is down.
var pointer := Vector2.ZERO
var pressed: bool = false
## What the batter is mixed with (EquipmentDefinition in the slot &"mixer").
var mixer: StringName = &"spoon"
## What is being baked (set before a step starts).
var recipe: RecipeDefinition
## The recipes in the book: what they need is what the pantry holds.
var open_recipes: Array[RecipeDefinition] = []
## What one step leaves for a later one (&"dense": how heaped the flour was).
var notes: Dictionary = {}

var _ready_to_work: bool = false
var _tags: Control
## Closes for a moment on the way to the oven and back.
var _veil: ColorRect
var _tidy: Node3D
var _light: StudioLighting
## The room's own light, and how far it has turned into baking light.
var _room: Dictionary = {}
var _side: float = 0.0
var _turning: Tween


func setup(main: Node3D) -> void:
	name = "Baking"
	context = main.get("context")
	juice = main.get("juice")
	audio = main.get("audio")
	bakery = main.get("bakery")
	_light = main.get("lighting")
	var layer := CanvasLayer.new()
	layer.name = "Tags"
	layer.layer = 9
	add_child(layer)
	_tags = Control.new()
	_tags.theme = UiTheme.get_theme()
	_tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_tags)
	_veil = ColorRect.new()
	_veil.color = Color(0.98, 0.94, 0.89)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	layer.add_child(_veil)
	set_process(false)


func is_working() -> bool:
	return step != null and _ready_to_work


## Brings the step in; the one before slides away. `at_once` when a curtain hides it.
func start(id: StringName, new_order: OrderDefinition, at_once: bool = false) -> void:
	if not at_once and (STEPS[id] as GDScript).get_script_constant_map().has("ELSEWHERE") != (step != null and step.is_elsewhere()):
		_walk_over(id, new_order)
		return
	var order: OrderDefinition = new_order
	var before: BakeStep = step
	var had_stand: bool = before == null and context.turntable.visible or before != null and before.needs_stand()
	_ready_to_work = false
	pressed = false
	step_id = id
	step = (STEPS[id] as GDScript).new() as BakeStep
	step.name = String(id).capitalize()
	step.stage = self
	step.order = order
	notes["radius"] = order.radius
	step.recipe = recipe
	add_child(step)
	# From mixing to pouring nobody leaves the counter.
	var stays: bool = not at_once and before != null and before.counter != null and step.is_at_counter()
	if stays:
		step.counter = before.counter
	step.build()
	_dress_counter(false)
	_turn_light(true, at_once)
	if step.is_tidy() and _tidy == null:
		_tidy = KitchenCounter.tidied()
		add_child(_tidy)
	elif not step.is_tidy():
		_clear_tidy()
	bakery.visible = not step.is_elsewhere()
	context.view.visible = false
	set_process(true)
	hint_changed.emit(step.hint())
	var stand: Turntable = context.turntable
	if at_once:
		if before != null:
			before.queue_free()
		stand.visible = step.needs_stand()
		stand.position.x = 0.0
		_ready_to_work = true
		return
	if stays:
		before.queue_free()
		_ready_to_work = true
		return
	step.position.x = FAR if step.counter != null else SLIDE
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(step, "position:x", 0.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.12)
	if step.needs_stand() != had_stand:
		stand.visible = true
		stand.position.x = SLIDE if step.needs_stand() else 0.0
		tween.tween_property(stand, "position:x", 0.0 if step.needs_stand() else -SLIDE, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if step.needs_stand() else Tween.EASE_IN_OUT).set_delay(0.12)
	if before != null:
		tween.tween_property(before, "position:x", -FAR if before.counter != null else -SLIDE, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	play(&"swish", -8.0)
	var current: BakeStep = step
	tween.chain().tween_callback(func() -> void:
		if before != null:
			before.queue_free()
		if step == current:
			stand.visible = current.needs_stand()
			stand.position.x = 0.0
			_ready_to_work = true)


## To the oven and back: the picture closes softly, and opens on the other place.
func _walk_over(id: StringName, order: OrderDefinition) -> void:
	_ready_to_work = false
	var leaving: BakeStep = step
	_veil.modulate.a = 0.0
	_veil.visible = true
	play(&"swish", -9.0, 0.9)
	var tween: Tween = create_tween()
	tween.tween_property(_veil, "modulate:a", 1.0, 0.28)
	tween.tween_callback(func() -> void:
		if step == leaving:
			start(id, order, true)
			context.camera.jump())
	tween.tween_interval(0.12)
	tween.tween_property(_veil, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func() -> void: _veil.visible = false)


## Clears the counter for decorating (or for the menu).
func stop() -> void:
	_ready_to_work = false
	set_process(false)
	for child in get_children():
		if child is BakeStep:
			child.queue_free()
	step = null
	step_id = &""
	context.turntable.visible = true
	context.turntable.position.x = 0.0
	context.view.visible = true
	bakery.visible = true
	_clear_tidy()
	_dress_counter(true)
	_turn_light(false, false)


func _clear_tidy() -> void:
	if _tidy != null:
		_tidy.queue_free()
		_tidy = null


## Baking has a window at the side: soft light from the left that gives every
## jar a bright and a shaded cheek. Decorating keeps the light it was tuned for.
func _turn_light(on: bool, at_once: bool) -> void:
	if _light == null or on == (_side > 0.0) and (on or _room.is_empty()):
		return
	if _room.is_empty():
		_room = {"sun": _light.sun.quaternion, "energy": _light.sun.light_energy, "blur": _light.sun.shadow_blur, "fill": _light.fill.light_energy, "shade": _light.environment.ambient_light_color, "dim": _light.environment.ambient_light_energy, "probe_dim": _light.probe.ambient_color_energy, "haze": _light.environment.fog_density, "probe": _light.probe.ambient_color}
	for part in ["SunLeft", "SunRight", "SunAbove", "SunBelow", "SunBar"]:
		var mask := bakery.find_child(part, true, false) as Node3D
		if mask != null:
			mask.visible = not on
	if _turning != null:
		_turning.kill()
	if at_once:
		_set_light(1.0 if on else 0.0)
		return
	_turning = create_tween()
	_turning.tween_method(_set_light, _side, 1.0 if on else 0.0, 0.6).set_trans(Tween.TRANS_SINE)


func _set_light(t: float) -> void:
	_side = t
	if t <= 0.0:
		_light.sun.quaternion = _room["sun"]
		_light.sun.light_energy = _room["energy"]
		_light.sun.shadow_blur = _room["blur"]
		_light.fill.light_energy = _room["fill"]
		_light.environment.ambient_light_color = _room["shade"]
		_light.probe.ambient_color = _room["probe"]
		_light.environment.ambient_light_energy = _room["dim"]
		_light.probe.ambient_color_energy = _room["probe_dim"]
		_light.environment.fog_density = _room["haze"]
		_room = {}
		return
	_light.sun.quaternion = (_room["sun"] as Quaternion).slerp(Basis.looking_at(Vector3(0.74, -0.58, -0.2).normalized(), Vector3.UP).get_rotation_quaternion(), t)
	_light.sun.light_energy = lerpf(_room["energy"], 1.2, t)
	_light.sun.shadow_blur = lerpf(_room["blur"], 4.5, t)
	_light.fill.light_energy = lerpf(_room["fill"], 0.5, t)
	_light.environment.ambient_light_color = (_room["shade"] as Color).lerp(Color(1.0, 0.95, 0.88), t)
	_light.environment.ambient_light_energy = lerpf(_room["dim"], 0.36, t)
	_light.probe.ambient_color_energy = lerpf(_room["probe_dim"], 0.33, t)
	_light.environment.fog_density = lerpf(_room["haze"], 0.0006, t)
	_light.probe.ambient_color = (_room["probe"] as Color).lerp(Color(1.0, 0.94, 0.86), t)


## The cloth and the spare bowl make room while baking.
func _dress_counter(on: bool) -> void:
	for prop: String in ["Cloth", "MixingBowl", "Plates", "SprinkleJar"]:
		var each := bakery.get_node_or_null(prop) as Node3D
		if each != null:
			each.visible = on
	# From straight in front the marble would throw the window's glare right
	# where the work is.
	((bakery.get_node("Counter") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("gloss", 1.0 if on else 0.0)


# --- For the steps ----------------------------------------------------------------

func play(cue: StringName, volume: float = 0.0, pitch: float = 1.0) -> void:
	audio.play(cue, volume, pitch)


func look(at: Vector3, pitch: float, distance: float, yaw: float = 0.0) -> void:
	var camera: OrbitCamera = context.camera
	camera.yaw_goal = yaw
	camera.pitch_goal = pitch
	camera.distance_goal = distance
	camera.pan_goal = 0.0
	camera.lift_goal = OrbitCamera.MIN_LIFT
	camera.target_goal = at
	camera.focus_point = at


## Where the mouse points on a level plane at height `y`.
func on_level(y: float) -> Vector3:
	return _on_plane(Plane(Vector3.UP, y), Vector3(0.0, y, 0.0))


## Where the mouse points on an upright plane at depth `z`.
func on_wall(z: float) -> Vector3:
	return _on_plane(Plane(Vector3.BACK, z), Vector3(0.0, 0.0, z))


func _on_plane(plane: Plane, otherwise: Vector3) -> Vector3:
	var camera: Camera3D = context.camera
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(pointer), camera.project_ray_normal(pointer))
	return hit if hit != null else otherwise


func on_screen(at: Vector3) -> Vector2:
	return context.camera.unproject_position(at)


## The player has begun: the hint fades.
func begun() -> void:
	hint_done.emit()


## Paper that belongs to something on the counter; whoever makes it moves it.
func add_label(label: Control) -> void:
	_tags.add_child(label)


## The step is finished: it is quiet for a moment, then on.
func finish(care: float, rest: float = 0.8) -> void:
	if not _ready_to_work:
		return
	_ready_to_work = false
	hint_done.emit()
	var done: BakeStep = step
	var id: StringName = step_id
	get_tree().create_timer(rest).timeout.connect(func() -> void:
		if is_instance_valid(done) and step == done:
			step_done.emit(id, clampf(care, 0.0, 1.0)))


func _process(delta: float) -> void:
	if step == null:
		return
	if _ready_to_work:
		step.work(delta)


func _unhandled_input(event: InputEvent) -> void:
	if step == null:
		return
	if event is InputEventMouseMotion:
		pointer = (event as InputEventMouseMotion).position
		if _ready_to_work:
			step.move()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pointer = (event as InputEventMouseButton).position
		pressed = (event as InputEventMouseButton).pressed
		if _ready_to_work:
			if pressed:
				step.press()
			else:
				step.release()
	elif OS.is_debug_build() and step_id == &"mix" and event is InputEventKey and event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_K:
		# While the shop is not there yet: K tries the next mixer. Nothing is saved.
		mixer = EquipmentDefinition.MIXERS[(EquipmentDefinition.MIXERS.find(mixer) + 1) % EquipmentDefinition.MIXERS.size()]
		start(step_id, step.order, true)
