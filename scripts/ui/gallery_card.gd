class_name GalleryCard
extends PanelContainer
## One card in the gallery: a rounded picture you can click, a name you can
## type over, a line of small print, and little buttons that show on hover.

signal chosen

var _button: Button
var _column: VBoxContainer
var _foot: HBoxContainer
var _actions: HBoxContainer
var _here: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 6)
	add_child(_column)


func setup_plus(title: String, words: String) -> void:
	_picture_button(null)
	_button.text = "+"
	_button.add_theme_font_size_override("font_size", 84)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_button.add_theme_color_override(state, UiTheme.ACCENT)
	var label := UiTheme.caption(title, false, 18)
	label.add_theme_font_override("font", UiTheme.font(true))
	label.custom_minimum_size.y = 36.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_column.add_child(label)
	_small_print(words)
	_dress(false)


func setup_picture(image: Image, words: String, here: bool) -> void:
	_here = here
	_picture_button(image)
	_small_print(words)
	_dress(false)


func add_name(text: String, changed: Callable) -> void:
	var edit := LineEdit.new()
	edit.name = "CakeName"
	edit.text = text
	edit.placeholder_text = "Give it a name"
	edit.max_length = 40
	edit.custom_minimum_size.x = Gallery.CARD.x
	edit.context_menu_enabled = false
	edit.add_theme_font_override("font", UiTheme.font(true))
	var plain := UiTheme.button_style(Color(1.0, 1.0, 1.0, 0.0), Color(0, 0, 0, 0), 10)
	plain.content_margin_left = 4.0
	edit.add_theme_stylebox_override("normal", plain)
	var before: Array[String] = [text]
	var keep := func(_t: String = "") -> void:
		if edit.text != before[0]:
			before[0] = edit.text
			changed.call(edit.text)
	edit.text_submitted.connect(func(_t: String) -> void: edit.release_focus())
	edit.focus_exited.connect(keep)
	_column.add_child(edit)
	_column.move_child(edit, 1)


func add_action(icon: StringName, hint: String, action: Callable) -> void:
	var button := IconButton.make(icon, hint, "", "", 34.0)
	button.name = String(icon).capitalize()
	button.icon_size = 22.0
	button.pressed.connect(action)
	_actions.add_child(button)


## Photos are shown whole, frame and all.
func show_whole() -> void:
	for picture in find_children("*", "TextureRect", true, false):
		(picture as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _picture_button(image: Image) -> void:
	var clip := Panel.new()
	clip.custom_minimum_size = Gallery.CARD
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var shape := StyleBoxFlat.new()
	shape.bg_color = Color(0.965, 0.925, 0.885)
	shape.set_corner_radius_all(14)
	clip.add_theme_stylebox_override("panel", shape)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if image != null:
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(picture)
	_column.add_child(clip)
	_button = Button.new()
	_button.name = "Open"
	_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_button.focus_mode = Control.FOCUS_NONE
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed"]:
		var light: float = {"normal": 0.0, "hover": 0.14, "pressed": 0.0}[state]
		_button.add_theme_stylebox_override(state, UiTheme.button_style(Color(1.0, 1.0, 1.0, light), Color(0, 0, 0, 0)))
	_button.pressed.connect(func() -> void: chosen.emit())
	_button.mouse_entered.connect(_dress.bind(true))
	_button.mouse_exited.connect(_dress.bind(false))
	clip.add_child(_button)


func _small_print(words: String) -> void:
	_foot = HBoxContainer.new()
	_foot.custom_minimum_size.y = 34.0
	_column.add_child(_foot)
	var label := UiTheme.caption(words, not _here, 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	if _here:
		label.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.25))
	_foot.add_child(label)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 0)
	_foot.add_child(_actions)


func _dress(hover: bool) -> void:
	var style := UiTheme.button_style(UiTheme.HOVER if hover else Color(1.0, 1.0, 1.0, 0.55), UiTheme.ACCENT if _here or hover else UiTheme.PANEL_BORDER, 20)
	style.set_content_margin_all(10.0)
	style.set_border_width_all(2 if _here or hover else 1)
	add_theme_stylebox_override("panel", style)
