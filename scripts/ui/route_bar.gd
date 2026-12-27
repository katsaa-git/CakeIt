class_name RouteBar
extends PanelContainer
## A small bar above the piping shelf: the line's course (straight, swags or
## waves), how many go round the cake, how deep they hang, and whether what is
## piped repeats all the way round. Every tip and technique can use them.

var context: EditorContext
var _courses: Array[IconButton] = []
var _count: Label
var _depth: HSlider
var _depth_box: Control
var _repeat: IconButton
var _count_box: Control


func setup(new_context: EditorContext) -> void:
	context = new_context
	add_theme_stylebox_override("panel", UiTheme.panel_style(20, 6.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var start := Control.new()
	start.custom_minimum_size = Vector2(2.0, 0.0)
	row.add_child(start)
	row.add_child(_word("Line"))
	var group := ButtonGroup.new()
	var icons: Array[StringName] = [&"line_straight", &"line_swags", &"line_waves"]
	var hints: Array[String] = [
		"Straight borders",
		"Swags: the line hangs from point to point, like garlands on a vintage cake.\nWorks with every tip and technique, by hand or as a full ring",
		"Waves: the line rises and falls round the cake"]
	var courses := HBoxContainer.new()
	courses.add_theme_constant_override("separation", 2)
	row.add_child(courses)
	for i in range(icons.size()):
		var button := IconButton.make(icons[i], hints[i] + "  (N for the next)", "", "", 40.0)
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(func() -> void: context.set_course(i))
		courses.add_child(button)
		_courses.append(button)
	row.add_child(_line())
	_repeat = IconButton.make(&"repeat", "Repeat: pipe it once and it appears all the way round the cake  (X)", "", "", 40.0)
	_repeat.toggle_mode = true
	_repeat.toggled.connect(func(on: bool) -> void:
		if on != context.repeat_around:
			context.set_repeat_around(on))
	row.add_child(_word("Repeat"))
	row.add_child(_repeat)
	_count_box = HBoxContainer.new()
	_count_box.add_theme_constant_override("separation", 0)
	row.add_child(_count_box)
	_count_box.add_child(_step("\u2212", "Fewer round the cake  ( - )", -1))
	_count = UiTheme.caption("8", false, 17)
	_count.custom_minimum_size = Vector2(30.0, 0.0)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_STOP
	_count.tooltip_text = "How many swags, waves or repeats go round the cake"
	_count_box.add_child(_count)
	_count_box.add_child(_step("+", "More round the cake  ( = )", 1))
	_depth_box = HBoxContainer.new()
	_depth_box.add_theme_constant_override("separation", 8)
	row.add_child(_depth_box)
	_depth_box.add_child(_word("Depth"))
	_depth = HSlider.new()
	_depth.custom_minimum_size = Vector2(90.0, 24.0)
	_depth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_depth.min_value = 0.1
	_depth.max_value = 0.6
	_depth.step = 0.02
	_depth.focus_mode = Control.FOCUS_NONE
	_depth.tooltip_text = "How deep the swags hang"
	_depth.value_changed.connect(func(value: float) -> void:
		if not is_equal_approx(value, context.route.depth):
			context.set_route_depth(value))
	_depth_box.add_child(_depth)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(4.0, 0.0)
	_depth_box.add_child(gap)
	context.route_changed.connect(_refresh)
	context.guide_changed.connect(func(_mode: int) -> void: _refresh())
	_refresh()


func _word(text: String) -> Label:
	var word := UiTheme.caption(text, true, 15)
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return word


func _line() -> Control:
	var line: Control = Shelves.divider()
	line.custom_minimum_size.y = 30.0
	return line


func _step(text: String, hint: String, by: int) -> Button:
	var button := Shelves.pill(text, hint)
	button.custom_minimum_size = Vector2(32.0, 36.0)
	button.pressed.connect(func() -> void: context.set_route_count(context.route.count + by))
	return button


func _refresh() -> void:
	for i in range(_courses.size()):
		_courses[i].set_pressed_no_signal(i == context.route.course)
		_courses[i].queue_redraw()
	_repeat.set_pressed_no_signal(context.repeat_around)
	_repeat.queue_redraw()
	# A full ring is already all the way round.
	_repeat.disabled = context.guide == PipingGuides.Mode.RING
	_repeat.modulate.a = 0.4 if _repeat.disabled else 1.0
	_count.text = str(context.route.count)
	var curved: bool = context.route.is_curved()
	_count_box.modulate.a = 1.0 if curved or context.copies() > 1 else 0.4
	_depth.set_value_no_signal(context.route.depth)
	_depth.editable = curved
	_depth_box.modulate.a = 1.0 if curved else 0.4
