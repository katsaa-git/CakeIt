class_name SettingsPanel
extends PanelContainer
## Sound, screen and leaving. Used by the decorating screen (under the top bar)
## and by the main menu. Changes count at once and are kept for next time.

signal menu_requested
signal quit_requested

var _sliders: Dictionary = {}
var _size_slider: HSlider
var _fullscreen_button: Button


## `with_exits`: also offers the way to the main menu and out of the game.
func setup(with_exits: bool) -> void:
	name = "Settings"
	var style := UiTheme.panel_style(22, 20.0)
	style.bg_color = UiTheme.PANEL_SOLID
	add_theme_stylebox_override("panel", style)
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	column.add_child(UiTheme.heading("Sound"))
	var grid := _grid(column)
	for row: Array in [
		["Volume", "master", "Everything"],
		["Effects", "effects", "Piping, sprinkles, tools and buttons"],
		["Seaside", "ambience", "The waves outside the bakery window"],
	]:
		var key: String = row[1]
		_sliders[key] = _slider(grid, row[0], key.capitalize(), row[2], 0.0, 1.0, Settings.volume(key), func(value: float) -> void:
			Settings.set_volume(key, value)
			AudioManager.apply_volumes())
	column.add_child(UiTheme.heading("Screen"))
	var screen := _grid(column)
	_size_slider = _slider(screen, "Interface size", "UiScale", "How big the buttons and words are", Settings.MIN_UI_SCALE, Settings.MAX_UI_SCALE, Settings.ui_scale, Callable())
	# Resizing while dragging would pull the slider out of the hand.
	_size_slider.drag_ended.connect(func(_c: bool) -> void:
		Settings.ui_scale = snappedf(_size_slider.value, 0.05)
		_size_slider.set_value_no_signal(Settings.ui_scale)
		Settings.apply_window(get_window())
		Settings.save_settings())
	screen.add_child(UiTheme.caption("Full screen", false, 16))
	_fullscreen_button = Shelves.boxed("", "F11")
	_fullscreen_button.name = "Fullscreen"
	_fullscreen_button.toggle_mode = true
	_fullscreen_button.pressed.connect(toggle_fullscreen)
	screen.add_child(_fullscreen_button)
	refresh()
	if not with_exits:
		return
	column.add_child(HSeparator.new())
	var menu := Shelves.boxed("Save and go to the main menu", "Your cake is kept")
	menu.name = "Menu"
	menu.pressed.connect(func() -> void: menu_requested.emit())
	column.add_child(menu)
	var quit := Shelves.boxed("Save and close the game", "Your cake is kept")
	quit.name = "Quit"
	quit.pressed.connect(func() -> void: quit_requested.emit())
	column.add_child(quit)


func toggle_fullscreen() -> void:
	Settings.fullscreen = not Settings.fullscreen
	Settings.apply_window(get_window())
	Settings.save_settings()
	refresh()


## Shows the settings as they are now (the other panel may have changed them).
func refresh() -> void:
	for key: String in _sliders:
		(_sliders[key] as HSlider).set_value_no_signal(Settings.volume(key))
	_size_slider.set_value_no_signal(Settings.ui_scale)
	_fullscreen_button.set_pressed_no_signal(Settings.fullscreen)
	_fullscreen_button.text = "On" if Settings.fullscreen else "Off"


func _grid(column: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	return grid


func _slider(grid: Control, title: String, id: String, hint: String, low: float, high: float, value: float, changed: Callable) -> HSlider:
	var label := UiTheme.caption(title, false, 16)
	label.tooltip_text = hint
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.custom_minimum_size.x = 110.0
	grid.add_child(label)
	var slider := HSlider.new()
	slider.name = id
	slider.custom_minimum_size = Vector2(200.0, 26.0)
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.focus_mode = Control.FOCUS_NONE
	slider.tooltip_text = hint
	slider.value = value
	if changed.is_valid():
		slider.value_changed.connect(func(new_value: float) -> void:
			changed.call(new_value)
			Settings.save_settings())
	grid.add_child(slider)
	return slider
