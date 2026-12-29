class_name MainMenu
extends CanvasLayer
## The first thing after the start screen: the bakery with the last cake on its
## stand, and the shop sign with Story, Sandbox, Settings and Quit. It only
## asks; `main.gd` does what is chosen.

signal sandbox_wanted
signal story_continued
signal story_started
signal quit_wanted

## Asked for the line under Continue: "" when there is no Story to go on with.
var story_line: Callable

var _root: Control
var _sign: ShopSign
var _pages: Dictionary = {}
var _continue: Button
var _settings: SettingsPanel
var _ask: AskPanel
var _context: EditorContext
var _time: float = 0.0


func setup(context: EditorContext) -> void:
	_context = context
	name = "Menu"
	layer = 20
	_root = Control.new()
	_root.name = "Root"
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	_sign = ShopSign.new()
	_sign.name = "Sign"
	_sign.anchor_top = 0.5
	_sign.anchor_bottom = 0.5
	_sign.offset_left = 150.0
	_sign.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_sign)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380.0
	column.add_theme_constant_override("separation", 2)
	_sign.add_child(column)
	var title := UiTheme.heading(String(ProjectSettings.get_setting("application/config/name", "")), 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var line := UiTheme.caption("A little bakery by the sea", true, 19)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)
	var space := Control.new()
	space.custom_minimum_size.y = 26.0
	column.add_child(space)

	var first := _page(column, &"first")
	_button(first, "Story", "Reopen the old bakery, one cake and one customer at a time", _show_page.bind(&"story"), true)
	_button(first, "Sandbox", "Every tool, tip and decoration. Just you and a cake", func() -> void: sandbox_wanted.emit(), true)
	_button(first, "Settings", "Sound and screen", _toggle_settings)
	_button(first, "Quit", "See you soon", func() -> void: quit_wanted.emit())

	var story := _page(column, &"story")
	_continue = _button(story, "Continue", "", func() -> void: story_continued.emit(), true)
	_button(story, "New Story", "From the very first morning", _new_story)
	_button(story, "Back", "", _show_page.bind(&"first"))

	_settings = SettingsPanel.new()
	_settings.setup(false)
	_settings.anchor_top = 0.5
	_settings.anchor_bottom = 0.5
	_settings.offset_left = 640.0
	_settings.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_settings)
	_ask = AskPanel.new()
	_root.add_child(_ask)
	set_process(false)


func _page(column: Control, id: StringName) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = String(id).capitalize()
	page.add_theme_constant_override("separation", 10)
	page.visible = id == &"first"
	# Both pages are as tall as the longer one, so the sign keeps its size.
	page.custom_minimum_size.y = 4.0 * 62.0 + 3.0 * 10.0
	column.add_child(page)
	_pages[id] = page
	return page


func _button(page: Control, text: String, hint: String, action: Callable, main: bool = false) -> Button:
	var button := Shelves.boxed(text, hint)
	button.name = text.replace(" ", "")
	button.custom_minimum_size.y = 62.0
	button.add_theme_font_size_override("font_size", 24)
	if main:
		UiTheme.make_main(button)
	button.pressed.connect(action)
	page.add_child(button)
	return button


func is_open() -> bool:
	return UiMotion.is_open(_root)


func open() -> void:
	_show_page(&"first")
	_settings.visible = false
	_ask.visible = false
	_time = 0.0
	UiMotion.fade_in(_root, 0.35)
	UiMotion.pop_in(_sign, Vector2(0.5, 0.0), 0.97)
	set_process(true)
	_look()


func close() -> void:
	set_process(false)
	UiMotion.fade_out(_root, 0.25)


func _show_page(id: StringName) -> void:
	_settings.visible = false
	if id == &"story":
		var line: String = story_line.call()
		_continue.visible = not line.is_empty()
		_continue.tooltip_text = line
		_continue.text = "Continue" if line.is_empty() else "Continue\n%s" % line
		_continue.add_theme_font_size_override("font_size", 20)
	for key: StringName in _pages:
		(_pages[key] as Control).visible = key == id


func _new_story() -> void:
	if String(story_line.call()).is_empty():
		story_started.emit()
		return
	_ask.ask("Start the Story again?", "Your Story so far, with its cakes and coins, makes way for the new one.\nYour Sandbox cakes are not touched.", "Start again", func() -> void: story_started.emit(), "No, keep my Story")


func _toggle_settings() -> void:
	if _settings.visible:
		_settings.visible = false
	else:
		_settings.refresh()
		UiMotion.pop_in(_settings, Vector2(0.0, 0.5))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_open() or key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11:
		_settings.toggle_fullscreen()
	elif key.keycode == KEY_ESCAPE:
		if _ask.is_open():
			_ask.close()
		else:
			_show_page(&"first")
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	_look()


## The cake stands to the right of the sign, and the view drifts a little.
func _look() -> void:
	var camera: OrbitCamera = _context.camera
	camera.yaw_goal = 0.16 + sin(_time * 0.16) * 0.1
	camera.pitch_goal = 0.09 + sin(_time * 0.11 + 1.0) * 0.02
	camera.distance_goal = 10.6
	camera.pan_goal = 0.0
	camera.lift_goal = OrbitCamera.MIN_LIFT
	var middle: Vector3 = _context.turntable.spin_root.global_position + Vector3(0.0, 0.95, 0.0)
	camera.target_goal = middle + Vector3.UP * 0.95 - Vector3(cos(camera.yaw_goal), 0.0, -sin(camera.yaw_goal)) * 2.2
	camera.focus_point = middle
