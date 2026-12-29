class_name BakingStage
extends Node3D
## The counter while baking: brings one step after another in from the right,
## looks after the camera, the mouse and the labels, and celebrates when a
## step is done. The steps themselves are in measure_step.gd and so on.

## A step is finished and has had its moment. `care` is 0 to 1.
signal step_done(id: StringName, care: float)
signal hint_changed(text: String)
## The player has got the hang of it: the hint may go.
signal hint_done
signal praised(word: String)

const STEPS: Dictionary = {
	&"measure": preload("res://scripts/baking/measure_step.gd"),
	&"mix": preload("res://scripts/baking/mix_step.gd"),
	&"pour": preload("res://scripts/baking/pour_step.gd"),
	&"bake": preload("res://scripts/baking/oven_step.gd"),
	&"cut": preload("res://scripts/baking/cut_step.gd"),
	&"fill": preload("res://scripts/baking/fill_step.gd"),
}
const SLIDE: float = 10.5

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

var _ready_to_work: bool = false
var _tags: Control
var _anchors: Dictionary = {}
## Closes for a moment on the way to the oven and back.
var _veil: ColorRect


func setup(main: Node3D) -> void:
	name = "Baking"
	context = main.get("context")
	juice = main.get("juice")
	audio = main.get("audio")
	bakery = main.get("bakery")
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
	if not at_once and step != null and (STEPS[id] as GDScript).get_script_constant_map().has("ELSEWHERE") != step.is_elsewhere():
		_walk_over(id, new_order)
		return
	var order: OrderDefinition = new_order
	var before: BakeStep = step
	var had_stand: bool = before == null and context.turntable.visible or before != null and before.needs_stand()
	_clear_tags()
	_ready_to_work = false
	pressed = false
	step_id = id
	step = (STEPS[id] as GDScript).new() as BakeStep
	step.name = String(id).capitalize()
	step.stage = self
	step.order = order
	step.recipe = StoryContent.recipe(order.recipe)
	add_child(step)
	step.build()
	_dress_counter(false)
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
	step.position.x = SLIDE
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(step, "position:x", 0.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.12)
	if step.needs_stand() != had_stand:
		stand.visible = true
		stand.position.x = SLIDE if step.needs_stand() else 0.0
		tween.tween_property(stand, "position:x", 0.0 if step.needs_stand() else -SLIDE, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if step.needs_stand() else Tween.EASE_IN_OUT).set_delay(0.12)
	if before != null:
		tween.tween_property(before, "position:x", -SLIDE, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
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
		if step == leaving and is_instance_valid(leaving):
			start(id, order, true)
			context.camera.jump())
	tween.tween_interval(0.12)
	tween.tween_property(_veil, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func() -> void: _veil.visible = false)


## Clears the counter for decorating (or for the menu).
func stop() -> void:
	_clear_tags()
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
	_dress_counter(true)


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


## A name under something on the counter.
func tag(at: Vector3, text: String) -> Label:
	var label := UiTheme.heading(text, 18)
	var style := UiTheme.panel_style(14, 5.0)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.shadow_size = 5
	label.add_theme_stylebox_override("normal", style)
	_tags.add_child(label)
	_anchors[label] = at
	return label


func move_tag(label: Label, at: Vector3) -> void:
	_anchors[label] = at


func _clear_tags() -> void:
	for label: Label in _anchors:
		label.queue_free()
	_anchors.clear()


## The step is finished: a chime, a sparkle and a kind word, then on.
func finish(care: float, word: String, at: Vector3) -> void:
	if not _ready_to_work:
		return
	_ready_to_work = false
	hint_done.emit()
	play(&"chime", -3.0)
	juice.sparkle(at, Color(1.0, 0.95, 0.85))
	praised.emit(word)
	var done: BakeStep = step
	var id: StringName = step_id
	get_tree().create_timer(0.95).timeout.connect(func() -> void:
		if is_instance_valid(done) and step == done:
			step_done.emit(id, clampf(care, 0.0, 1.0)))


func _process(delta: float) -> void:
	if step == null:
		return
	if _ready_to_work:
		step.work(delta)
	var camera: Camera3D = context.camera
	for label: Label in _anchors:
		var at: Vector3 = (_anchors[label] as Vector3) + Vector3(step.position.x, 0.0, 0.0)
		label.visible = not camera.is_position_behind(at)
		label.position = camera.unproject_position(at) - Vector2(label.size.x * 0.5, 0.0)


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
