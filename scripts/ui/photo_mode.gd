class_name PhotoMode
extends CanvasLayer
## Photo mode: the tools are put away and the camera is free to come close.
## Choose a shape, a frame, a look and a light, then take the picture. What
## is inside the frame is exactly what is saved, only sharper.

signal opened
signal closed
signal photo_taken(image: Image, path: String)

const SHAPES: Array = [["Wide", 16.0 / 9.0, Vector2i(3840, 2160)], ["Square", 1.0, Vector2i(2400, 2400)], ["Tall", 0.8, Vector2i(2160, 2700)]]
## name, brightness, contrast, saturation, darkest and lightest tint
const LOOKS: Array = [
	["Natural", 1.0, 1.08, 1.15, Color(0.0, 0.0, 0.0), Color(1.0, 1.0, 1.0)],
	["Sunny", 1.04, 1.1, 1.26, Color(0.03, 0.01, 0.0), Color(1.0, 0.985, 0.92)],
	["Dreamy", 1.0, 0.92, 1.02, Color(0.09, 0.06, 0.08), Color(1.0, 0.97, 0.98)],
	["Vintage", 1.03, 1.03, 0.84, Color(0.09, 0.05, 0.05), Color(1.0, 0.96, 0.88)],
]
## name, sun colour, sun, fill, ambient energy
const LIGHTS: Array = [
	["Morning", Color(1.0, 0.95, 0.87), 0.75, 1.3, 0.5],
	["Golden hour", Color(1.0, 0.72, 0.45), 1.35, 0.95, 0.42],
	["Cloudy", Color(0.93, 0.95, 1.0), 0.25, 1.3, 0.62],
]
const TOP_ROOM: float = 28.0
const BOTTOM_ROOM: float = 142.0

var context: EditorContext
var tools: ToolController
var lighting: StudioLighting
var cake_camera: CakeCamera
## Asked for the words on the frame.
var cake_name: Callable
var folder: String = ""

var shape: int = 0
var look: int = 0
var light: int = 0
var frame_style: StringName = &"none"

var _root: Control
var _frame: PhotoFrame
var _bar: PanelContainer
var _flash: ColorRect
var _print: Control
var _shutter: Button
var _busy: bool = false
var _blur: HSlider
var _usual: Dictionary = {}
var _job: int = -1


func setup(new_context: EditorContext, new_tools: ToolController, new_lighting: StudioLighting, new_camera: CakeCamera) -> void:
	name = "PhotoMode"
	layer = 12
	context = new_context
	tools = new_tools
	lighting = new_lighting
	cake_camera = new_camera
	if folder.is_empty():
		folder = default_folder()
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_frame = PhotoFrame.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_frame)
	_build_bar()
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.99, 0.96, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_root.resized.connect(_layout)


## The player's Pictures folder (or the game's own, if there is none).
static func default_folder() -> String:
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return pictures.path_join("Cake It") if not pictures.is_empty() else ProjectSettings.globalize_path("user://photos")


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	var camera: OrbitCamera = context.camera
	_usual = {
		"blur": camera.dof.dof_blur_amount, "yaw": camera.yaw_goal, "pitch": camera.pitch_goal,
		"distance": camera.distance_goal, "pan": camera.pan_goal, "spin": context.turntable.auto_spin,
	}
	tools.set_enabled(false)
	tools.photo_mode = true
	camera.set_photo_mode(true)
	lighting.get_node("Vignette").visible = false
	_blur.set_value_no_signal(camera.dof.dof_blur_amount)
	_root.visible = true
	_layout()
	_apply_look()
	_apply_light()
	UiMotion.pop_in(_bar, Vector2(0.5, 1.0))
	opened.emit()


## Everything goes back to how it was.
func close() -> void:
	if not is_open() or _busy:
		return
	var camera: OrbitCamera = context.camera
	_root.visible = false
	if _print != null:
		_print.queue_free()
		_print = null
	camera.dof.dof_blur_amount = _usual["blur"]
	camera.set_photo_mode(false)
	camera.yaw_goal = _usual["yaw"]
	camera.pitch_goal = _usual["pitch"]
	camera.distance_goal = _usual["distance"]
	camera.pan_goal = _usual["pan"]
	context.turntable.auto_spin = _usual["spin"]
	lighting.get_node("Vignette").visible = true
	lighting.set_look(LOOKS[0])
	lighting.set_light(LIGHTS[0])
	tools.photo_mode = false
	tools.set_enabled(true)
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_open() or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE, KEY_P:
			close()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			shoot()
		KEY_G:
			_frame.show_thirds = not _frame.show_thirds
			_frame.queue_redraw()
		_:
			return
	get_viewport().set_input_as_handled()


# --- The controls ------------------------------------------------------------------

func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.name = "Bar"
	_bar.add_theme_stylebox_override("panel", UiTheme.panel_style(24, 14.0))
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_top = -20.0
	_bar.offset_bottom = -20.0
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_bar.add_child(row)
	var names := func(list: Array) -> Array: return list.map(func(entry: Array) -> String: return entry[0])
	row.add_child(_choice("Shape", names.call(SHAPES), func(i: int) -> void:
		shape = i
		_layout()))
	row.add_child(Shelves.divider())
	row.add_child(_choice("Frame", PhotoFrame.STYLE_NAMES, func(i: int) -> void:
		frame_style = PhotoFrame.STYLES[i]
		_layout()))
	row.add_child(Shelves.divider())
	row.add_child(_choice("Look", names.call(LOOKS), func(i: int) -> void:
		look = i
		_apply_look()))
	row.add_child(Shelves.divider())
	row.add_child(_choice("Light", names.call(LIGHTS), func(i: int) -> void:
		light = i
		_apply_light()))
	row.add_child(Shelves.divider())
	var blur_box := Shelves.section("Soft background")
	blur_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(blur_box)
	_blur = HSlider.new()
	_blur.name = "Blur"
	_blur.min_value = 0.0
	_blur.max_value = 0.3
	_blur.step = 0.005
	_blur.custom_minimum_size = Vector2(120.0, 40.0)
	_blur.focus_mode = Control.FOCUS_NONE
	_blur.tooltip_text = "How soft everything behind the cake is"
	_blur.value_changed.connect(func(value: float) -> void: context.camera.dof.dof_blur_amount = value)
	blur_box.add_child(_blur)
	_shutter = IconButton.make(&"photo", "Take the picture  (Space)  ·  G shows guide lines", "", "", 76.0)
	_shutter.name = "Shutter"
	_shutter.set_meta("silent", true)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var round_style := UiTheme.button_style(UiTheme.ACCENT_SOFT if state != "pressed" else UiTheme.ACCENT.lightened(0.3), UiTheme.ACCENT, 38)
		_shutter.add_theme_stylebox_override(state, round_style)
	_shutter.pressed.connect(shoot)
	row.add_child(_shutter)
	var done := Shelves.boxed("Done", "Back to decorating  (Esc)")
	done.name = "Done"
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	row.add_child(done)


func _choice(title: String, names: Array, chosen: Callable) -> Control:
	var box := Shelves.section(title)
	box.name = title
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	box.add_child(row)
	var group := ButtonGroup.new()
	for i in range(names.size()):
		var button := Shelves.pill(names[i], "", group)
		button.name = String(names[i]).replace(" ", "")
		button.button_pressed = i == 0
		button.pressed.connect(func() -> void: chosen.call(i))
		row.add_child(button)
	return box


## The biggest frame of the chosen shape that fits above the controls.
func _layout() -> void:
	if not is_open():
		return
	UiMotion.fit_width(_bar, _root.size.x - 44.0, Vector2(0.5, 1.0))
	var room := Rect2(24.0, TOP_ROOM, _root.size.x - 48.0, _root.size.y - TOP_ROOM - BOTTOM_ROOM)
	var ratio: float = SHAPES[shape][1]
	var fitted := Vector2(minf(room.size.x, room.size.y * ratio), 0.0)
	fitted.y = fitted.x / ratio
	_frame.set_all(frame_style, _caption(), Rect2(room.get_center() - fitted * 0.5, fitted))


func _caption() -> String:
	return String(cake_name.call()) if cake_name.is_valid() else ""


func _apply_look() -> void:
	lighting.set_look(LOOKS[look])


func _apply_light() -> void:
	lighting.set_light(LIGHTS[light])


# --- Taking the picture --------------------------------------------------------------

func shoot() -> void:
	if _busy or not is_open():
		return
	_busy = true
	_shutter.disabled = true
	_flash.color.a = 0.85
	create_tween().tween_property(_flash, "color:a", 0.0, 0.45).set_ease(Tween.EASE_OUT)
	var image: Image = await compose()
	if image != null:
		var path: String = _new_path()
		_show_print(image)
		photo_taken.emit(image, path)
		var result: Array = [OK]
		_job = WorkerThreadPool.add_task(func() -> void:
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			result[0] = image.save_jpg(path, 0.94), false, "save photo")
		while _job >= 0 and not WorkerThreadPool.is_task_completed(_job):
			await get_tree().process_frame
		_finish_job()
		if result[0] != OK:
			context.toast("The photo could not be saved")
	_shutter.disabled = false
	_busy = false


func _finish_job() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _exit_tree() -> void:
	_finish_job()


## The finished picture, frame and all, at full size.
func compose() -> Image:
	var full: Vector2i = SHAPES[shape][2]
	var hole: Rect2 = PhotoFrame.opening(Rect2(Vector2.ZERO, full), frame_style)
	var seen: Rect2 = PhotoFrame.opening(_frame.area, frame_style)
	var picture: Image = await cake_camera.take_photo(context.camera, seen, _root.size, Vector2i(hole.size.round()))
	if picture == null:
		return null
	var stage := SubViewport.new()
	stage.size = full
	stage.disable_3d = true
	stage.msaa_2d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	var shown := TextureRect.new()
	shown.texture = ImageTexture.create_from_image(picture)
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.position = hole.position
	shown.size = hole.size
	stage.add_child(shown)
	var frame := PhotoFrame.new()
	frame.size = full
	stage.add_child(frame)
	frame.set_all(frame_style, _caption(), Rect2(Vector2.ZERO, full))
	add_child(stage)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out: Image = stage.get_texture().get_image()
	stage.queue_free()
	out.convert(Image.FORMAT_RGB8)
	return out


func _new_path() -> String:
	var title: String = _caption().validate_filename().strip_edges()
	var stamp: String = Time.get_datetime_string_from_system().replace("T", " ").replace(":", ".")
	return folder.path_join("%s %s.jpg" % [title if not title.is_empty() else "Cake", stamp])


## The new photo drops onto the corner of the screen like a fresh print.
func _show_print(image: Image) -> void:
	if _print != null:
		_print.queue_free()
	var small: Image = image.duplicate()
	var wide: float = 250.0 if image.get_width() >= image.get_height() else 200.0
	small.resize(int(wide * 2.0), int(wide * 2.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_BILINEAR)
	var card := PanelContainer.new()
	card.name = "Print"
	card.add_theme_stylebox_override("panel", UiTheme.panel_style(12, 10.0))
	_root.add_child(card)
	_print = card
	var column := VBoxContainer.new()
	card.add_child(column)
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(small)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(wide, wide * image.get_height() / image.get_width())
	column.add_child(picture)
	var open_folder := Shelves.pill("Saved in Pictures  ·  Open", folder)
	open_folder.add_theme_font_size_override("font_size", 15)
	open_folder.pressed.connect(func() -> void: OS.shell_open(folder))
	column.add_child(open_folder)
	card.reset_size()
	card.position = Vector2(34.0, 40.0)
	card.pivot_offset = card.size * 0.5
	card.rotation = -0.2
	card.scale = Vector2.ONE * 1.25
	card.modulate.a = 0.0
	var tween: Tween = card.create_tween().set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.15)
	tween.tween_property(card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "rotation", -0.045, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(5.0)
	tween.chain().tween_property(card, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(func() -> void:
		if _print == card:
			_print = null
		card.queue_free())
