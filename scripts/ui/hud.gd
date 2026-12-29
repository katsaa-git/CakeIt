class_name Hud
extends CanvasLayer
## The decorating interface, built entirely in code:
##   left    tool rail (pipe, coat, spatula, decorate, tiers)
##   bottom  the active tool's shelf (tips and sizes, coat style, tier sizes...)
##   right   colour palette
##   top     undo, redo, clear, photo, help
##   corner  turntable ring
## Plus gentle toasts, a first-time hint, a help card and a clear-all confirm.

signal photo_requested
signal clear_confirmed
signal gallery_requested
signal quit_requested
signal first_cake_wanted

const TOOL_BUTTONS: Array = [
	[&"pipe", "Piping bag", "B"],
	[&"coat", "Frosting coat", "C"],
	[&"spatula", "Spatula: dabs, blending, texture, smoothing", "F"],
	[&"decorate", "Decorations", "V"],
	[&"arrange", "Arrange decorations and piping", "M"],
	[&"dust", "Glitter: edible sparkles", "L"],
	[&"tiers", "Tiers", "T"],
]

var context: EditorContext
var tools: ToolController

var _root: Control
var _shelf_panel: PanelContainer
## Room kept for the shelf: as tall as the tallest one so far, so the view
## stays put when another tool is chosen.
var _shelf_room: float = 172.0
## 0 = the shelf is up, 1 = out of the way of a stroke coming near.
var _duck: float = 0.0
var _shelves: Dictionary = {}
## The ready-made piping shelf, shown instead of the full one unless the player
## wants every tip.
var _looks: LookShelf
var all_tips: bool = false
var first_cake: FirstCake
var _tool_buttons: Dictionary = {}
var _palette: PalettePanel
var _toast: Label
var _route_bar: RouteBar
var _toast_tween: Tween
var _hint: Label
var _help: PanelContainer
var _confirm: Control
var _undo_button: IconButton
var _redo_button: IconButton
var _photo_button: IconButton
var _settings: PanelContainer
var _fullscreen_button: Button
var _cake_name: LineEdit
var _saved_note: Label
var _confirm_title: Label
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_action: Callable
var store: CakeStore
var gallery: Gallery


func setup(new_context: EditorContext, new_tools: ToolController) -> void:
	context = new_context
	tools = new_tools
	layer = 10
	name = "Hud"
	_root = Control.new()
	_root.name = "Root"
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	if tools.tools.has(&"arrange"):
		var handles := PieceHandles.new()
		handles.setup(tools.tools[&"arrange"])
		_root.add_child(handles)
	_build_tool_rail()
	_build_shelf()
	_build_palette()
	_build_top_bar()
	_build_turntable_dial()
	_build_toast_and_hint()
	_build_help()
	_build_settings()
	first_cake = FirstCake.new()
	first_cake.setup(self)
	_root.add_child(first_cake)
	_root.move_child(first_cake, _help.get_index())
	_build_confirm()

	context.tool_changed.connect(_on_tool_changed)
	context.message.connect(show_toast)
	context.spatula_changed.connect(func() -> void:
		if context.tool_id == &"spatula":
			_refresh_palette()
			_fit_shelf())
	context.commands.changed.connect(func(_c: CakeCommand, _d: int) -> void: _refresh_undo())
	_root.resized.connect(_fit_shelf)
	_on_tool_changed(context.tool_id)
	_refresh_undo()


func set_interface_visible(shown: bool) -> void:
	_root.visible = shown


func is_modal_open() -> bool:
	return UiMotion.is_open(_confirm) or UiMotion.is_open(_help) or (gallery != null and UiMotion.is_open(gallery))


func show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 0.0
	_toast.scale = Vector2(0.92, 0.92)
	_toast.pivot_offset = _toast.size * 0.5
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(2.2)
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.5)


func hide_first_hint() -> void:
	if _hint.visible and _hint.modulate.a > 0.0:
		var tween := create_tween()
		tween.tween_property(_hint, "modulate:a", 0.0, 0.8)
		tween.tween_callback(func() -> void: _hint.visible = false)


func toggle_settings() -> void:
	if _settings.visible:
		_settings.visible = false
	else:
		UiMotion.pop_in(_settings, Vector2(1.0, 0.0))


func toggle_help() -> void:
	if UiMotion.is_open(_help):
		UiMotion.pop_out(_help)
	else:
		UiMotion.pop_in(_help)


func ask_clear() -> void:
	if context.model.is_bare():
		show_toast("The cake is already bare")
		return
	ask("Start the decorating over?", "All piping and decorations come off. The tiers and their coats stay,\nand you can always undo it.", "Clear it all", func() -> void: clear_confirmed.emit())


## A question with a way out. `action` runs only on a yes.
func ask(title: String, text: String, yes: String, action: Callable) -> void:
	_confirm_title.text = title
	_confirm_text.text = text
	_confirm_yes.text = yes
	_confirm_action = action
	UiMotion.fade_in(_confirm, 0.12)
	UiMotion.pop_in(_confirm.get_child(0))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and (is_modal_open() or _settings.visible):
		# One thing at a time, the topmost first.
		if UiMotion.is_open(_confirm):
			UiMotion.fade_out(_confirm)
		elif gallery != null and UiMotion.is_open(gallery):
			gallery.close()
		elif UiMotion.is_open(_help):
			UiMotion.pop_out(_help)
		else:
			_settings.visible = false
		get_viewport().set_input_as_handled()


# --- Building --------------------------------------------------------------------

func _build_tool_rail() -> void:
	var rail := PanelContainer.new()
	rail.name = "ToolRail"
	rail.add_theme_stylebox_override("panel", UiTheme.panel_style(26, 8.0))
	rail.anchor_top = 0.5
	rail.anchor_bottom = 0.5
	rail.offset_left = 22.0
	rail.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(rail)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	rail.add_child(column)
	var group := ButtonGroup.new()
	for entry: Array in TOOL_BUTTONS:
		var id: StringName = entry[0]
		var button := IconButton.make(&"knife" if id == &"spatula" else id, entry[1], entry[2], String(entry[1]).get_slice(" ", 0).trim_suffix(":"), 72.0)
		button.toggle_mode = true
		button.button_group = group
		button.disabled = not tools.tools.has(id)
		button.pressed.connect(func() -> void: tools.select_tool(id))
		# Changing tool has its own sound.
		button.set_meta("silent", true)
		column.add_child(button)
		_tool_buttons[id] = button


func _build_shelf() -> void:
	_shelf_panel = PanelContainer.new()
	_shelf_panel.name = "Shelf"
	_shelf_panel.add_theme_stylebox_override("panel", UiTheme.panel_style(24, 14.0))
	_shelf_panel.anchor_left = 0.5
	_shelf_panel.anchor_right = 0.5
	_shelf_panel.anchor_top = 1.0
	_shelf_panel.anchor_bottom = 1.0
	_shelf_panel.offset_bottom = -22.0
	# A little left of the middle, so the turntable ring keeps its corner.
	_shelf_panel.offset_left = -64.0
	_shelf_panel.offset_right = -64.0
	_shelf_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_shelf_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_shelf_panel)

	var pipe := Shelves.PipeShelf.new()
	pipe.setup(context)
	_shelves[&"pipe"] = pipe
	_looks = LookShelf.new()
	_looks.setup(context)
	_looks.visible = false
	_shelf_panel.add_child(_looks)
	_looks.all_tips_wanted.connect(func() -> void: show_all_tips(true))
	pipe.simple_wanted.connect(func() -> void: show_all_tips(false))
	context.route_changed.connect(_refresh_route_bar)
	# Little 3D pictures for the shelf cards, rendered once in the background.
	var thumbnails := ThumbnailRenderer.new()
	thumbnails.name = "Thumbnails"
	add_child(thumbnails)
	thumbnails.rendered.connect(pipe.set_thumbnail)
	thumbnails.rendered.connect(_looks.set_thumbnail)
	thumbnails.render_tips.call_deferred(Content.shelf_tips())
	pipe.thumbnails = thumbnails
	# (After the full shelf, so that these are done first.)
	_looks.start_pictures.call_deferred(thumbnails)
	_route_bar = RouteBar.new()
	_route_bar.name = "RouteBar"
	_route_bar.setup(context)
	_route_bar.anchor_left = 0.5
	_route_bar.anchor_right = 0.5
	_route_bar.anchor_top = 1.0
	_route_bar.anchor_bottom = 1.0
	_route_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_route_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_route_bar)
	if tools.tools.has(&"decorate"):
		var decorate := Shelves.DecorationShelf.new()
		decorate.setup(context)
		_shelves[&"decorate"] = decorate
		thumbnails.rendered.connect(decorate.set_thumbnail)
		decorate.thumbnails = thumbnails
		thumbnails.render_decorations.call_deferred(Content.decorations())
	if tools.tools.has(&"arrange"):
		var arrange := Shelves.ArrangeShelf.new()
		arrange.setup(context, tools.tools[&"arrange"])
		_shelves[&"arrange"] = arrange
		thumbnails.rendered.connect(arrange.set_thumbnail)
	var coat := Shelves.CoatShelf.new()
	coat.setup(context)
	_shelves[&"coat"] = coat
	if tools.tools.has(&"dust"):
		var dust := Shelves.DustShelf.new()
		dust.setup(context)
		_shelves[&"dust"] = dust
	var spatula := Shelves.SpatulaShelf.new()
	spatula.setup(context)
	_shelves[&"spatula"] = spatula
	if tools.tools.has(&"tiers"):
		var tiers := Shelves.TierShelf.new()
		tiers.setup(context, tools.tools[&"tiers"])
		_shelves[&"tiers"] = tiers
	for shelf: Control in _shelves.values():
		shelf.visible = false
		_shelf_panel.add_child(shelf)


func _build_palette() -> void:
	_palette = PalettePanel.new()
	_palette.add_theme_stylebox_override("panel", UiTheme.panel_style(26, 10.0))
	_palette.setup(context)
	_palette.anchor_left = 1.0
	_palette.anchor_right = 1.0
	_palette.anchor_top = 0.5
	_palette.anchor_bottom = 0.5
	_palette.offset_right = -22.0
	_palette.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_palette.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_palette)


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "TopBar"
	bar.add_theme_stylebox_override("panel", UiTheme.panel_style(22, 6.0))
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_right = -22.0
	bar.offset_top = 20.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	bar.add_child(row)
	_undo_button = IconButton.make(&"undo", "Undo", "Ctrl+Z", "", 54.0)
	_undo_button.pressed.connect(tools.undo)
	# Undo and redo have their own whoosh, so their buttons stay quiet.
	_undo_button.set_meta("silent", true)
	row.add_child(_undo_button)
	_redo_button = IconButton.make(&"redo", "Redo", "Ctrl+Y", "", 54.0)
	_redo_button.pressed.connect(tools.redo)
	_redo_button.set_meta("silent", true)
	row.add_child(_redo_button)
	var clear := IconButton.make(&"clear", "Clear all piping and decorations", "", "", 54.0)
	clear.pressed.connect(ask_clear)
	row.add_child(clear)
	var photo: IconButton = IconButton.make(&"photo", "Photo mode", "P", "", 54.0)
	photo.pressed.connect(func() -> void: photo_requested.emit())
	row.add_child(photo)
	_photo_button = photo
	var settings := IconButton.make(&"settings", "Sound, screen and quitting", "", "", 54.0)
	settings.pressed.connect(toggle_settings)
	row.add_child(settings)
	var help := IconButton.make(&"help", "Controls", "H", "", 54.0)
	help.pressed.connect(toggle_help)
	row.add_child(help)


func _build_turntable_dial() -> void:
	var dial := TurntableDial.new()
	dial.name = "TurntableDial"
	dial.setup(context.turntable, context.camera)
	dial.anchor_left = 1.0
	dial.anchor_right = 1.0
	dial.anchor_top = 1.0
	dial.anchor_bottom = 1.0
	dial.offset_left = -150.0
	dial.offset_top = -150.0
	dial.offset_right = -26.0
	dial.offset_bottom = -26.0
	dial.auto_spin_toggled.connect(func(on: bool) -> void: show_toast("Auto-spin on" if on else "Auto-spin off"))
	_root.add_child(dial)


func _build_toast_and_hint() -> void:
	_toast = Label.new()
	_toast.name = "Toast"
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -360.0
	_toast.offset_right = 360.0
	_toast.offset_top = 28.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_font_override("font", UiTheme.font(true))
	_toast.add_theme_font_size_override("font_size", 20)
	var style := UiTheme.panel_style(20, 10.0)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	_toast.add_theme_stylebox_override("normal", style)
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	_hint = Label.new()
	_hint.name = "FirstHint"
	_hint.text = "Hold the left mouse button on the cake to pipe  ·  right-drag to look around"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 0.0
	_hint.offset_right = 0.0
	# Above the shelf and the little bar over it.
	_hint.offset_top = -248.0
	_hint.offset_bottom = -248.0
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 17)
	var hint_style := UiTheme.panel_style(18, 8.0)
	hint_style.bg_color = Color(UiTheme.PANEL_SOLID, 0.82)
	hint_style.shadow_size = 6
	hint_style.content_margin_left = 18.0
	hint_style.content_margin_right = 18.0
	_hint.add_theme_stylebox_override("normal", hint_style)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(_hint)


func _build_help() -> void:
	_help = PanelContainer.new()
	_help.name = "Help"
	_help.add_theme_stylebox_override("panel", UiTheme.panel_style(26, 26.0))
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help.visible = false
	_root.add_child(_help)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_help.add_child(column)
	var title := Label.new()
	title.text = "How to decorate"
	title.add_theme_font_override("font", UiTheme.font(true))
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	var rows: Array = [
		["Left mouse", "Use the tool (hold and drag to pipe)"],
		["Right-drag  ·  wheel", "Look around  ·  zoom"],
		["Middle-drag", "Look higher or lower"],
		["E", "Look straight down on the cake, and back"],
		["Turntable ring, stand rim, Space + drag", "Spin the cake (flick it to let it coast)"],
		["A / D  ·  R", "Spin smoothly  ·  auto-spin"],
		["B  C  F  V  M  L  T", "Piping, coat, spatula, decorations, arrange, glitter, tiers"],
		["1 2 3  ·  [ ]  ·  Ctrl + wheel", "Size presets  ·  fine-tune size"],
		[",  .  ·  Shift + wheel", "Turn a decoration, before or after placing it"],
		["Ctrl + arrows  ·  Delete  ·  Ctrl+D", "Lean, remove or copy what is chosen (piping too)"],
		["Tab  ·  Q", "Next thing to pipe  ·  next technique, or spatula mode"],
		["G  ·  ,  .", "Free, guided or full-ring piping  ·  closer or further apart"],
		["N  ·  X  ·  -  =", "Straight, swags or waves  ·  repeat round the cake  ·  fewer or more"],
		["(Spatula)  ,  .  ·  Shift + wheel", "Thickness, strength or depth"],
		["Ctrl+Z  ·  Ctrl+Y", "Undo  ·  redo"],
		["P  ·  Ctrl+O  ·  F11", "Photo mode  ·  my cakes  ·  full screen"],
	]
	for row: Array in rows:
		var key := Label.new()
		key.text = row[0]
		key.add_theme_font_override("font", UiTheme.font(true))
		key.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.25))
		grid.add_child(key)
		var what := Label.new()
		what.text = row[1]
		grid.add_child(what)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var lesson := Shelves.boxed("Show me a first cake", "Six small steps on a fresh cake. The one on the stand is kept in My cakes")
	lesson.name = "FirstCake"
	lesson.pressed.connect(func() -> void:
		toggle_help()
		first_cake_wanted.emit())
	buttons.add_child(lesson)
	var close := Shelves.boxed("Back to decorating", "Close (Esc or H)")
	close.pressed.connect(toggle_help)
	buttons.add_child(close)


func _build_confirm() -> void:
	_confirm = ColorRect.new()
	(_confirm as ColorRect).color = Color(0.3, 0.2, 0.15, 0.25)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.visible = false
	_root.add_child(_confirm)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(26, 26.0))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_confirm.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_confirm_title = _heading("")
	_confirm_title.add_theme_font_size_override("font_size", 24)
	column.add_child(_confirm_title)
	_confirm_text = UiTheme.caption("", true, 16)
	column.add_child(_confirm_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var keep := Shelves.boxed("No, keep it", "")
	keep.name = "No"
	keep.pressed.connect(func() -> void: UiMotion.fade_out(_confirm))
	row.add_child(keep)
	var clear := Shelves.pill("", "")
	clear.name = "Yes"
	_confirm_yes = clear
	clear.add_theme_stylebox_override("normal", UiTheme.button_style(UiTheme.ACCENT_SOFT, UiTheme.ACCENT))
	clear.pressed.connect(func() -> void:
		UiMotion.fade_out(_confirm)
		_confirm_action.call())
	row.add_child(clear)


func tool_button(id: StringName) -> Control:
	return _tool_buttons[id]


func looks_shelf() -> LookShelf:
	return _looks


func photo_button() -> Control:
	return _photo_button


# --- Updates ---------------------------------------------------------------------

func _on_tool_changed(tool_id: StringName) -> void:
	# The first-time hint is about piping; it goes once another tool is chosen.
	if tool_id != &"pipe":
		_hint.visible = false
	if _tool_buttons.has(tool_id):
		(_tool_buttons[tool_id] as IconButton).button_pressed = true
	for id: StringName in _shelves:
		(_shelves[id] as Control).visible = id == tool_id and (id != &"pipe" or all_tips)
	_looks.visible = tool_id == &"pipe" and not all_tips
	_shelf_panel.visible = _shelves.has(tool_id)
	_refresh_route_bar()
	_refresh_palette()
	_fit_shelf()
	if _shelf_panel.visible:
		UiMotion.pop_in(_shelf_panel, Vector2(0.5, 1.0), 0.97)


## Every tip and technique, or the ready-made shelf.
func show_all_tips(on: bool) -> void:
	if on == all_tips:
		return
	all_tips = on
	Settings.all_tips = on
	if not Settings.hands_off:
		Settings.save_settings()
	_on_tool_changed(context.tool_id)


## The simple shelf only shows the line's own bar when there is something on it
## to set: how many swags, waves or repeats.
func _refresh_route_bar() -> void:
	_route_bar.visible = context.tool_id == &"pipe" and (all_tips or context.route.is_curved() or context.repeat_around)


## Colours show when they matter: the spatula only needs them for dabs.
func _refresh_palette() -> void:
	_palette.visible = context.tool_id in [&"pipe", &"coat", &"decorate", &"arrange", &"dust"] or (context.tool_id == &"spatula" and context.spatula_mode == SpatulaTool.Mode.DABS)


func _fit_shelf() -> void:
	# Collapse to zero size at the anchor; the panel then grows up and out to
	# exactly fit the new shelf (its minimum size).
	_shelf_panel.offset_left = 0.0
	_shelf_panel.offset_right = 0.0
	_shelf_panel.offset_top = -22.0
	_shelf_panel.offset_bottom = -22.0
	# A little left of the middle, so the turntable ring keeps its corner.
	_shelf_panel.offset_left = -64.0
	_shelf_panel.offset_right = -64.0
	# Between the left edge and the turntable ring, whatever the window.
	_route_bar.offset_left = -64.0
	_route_bar.offset_right = -64.0
	_route_bar.offset_bottom = -22.0 - _shelf_panel.get_combined_minimum_size().y - 8.0
	_route_bar.offset_top = _route_bar.offset_bottom
	_shelf_room = maxf(_shelf_room, _shelf_panel.get_combined_minimum_size().y)
	context.camera.lift_goal = clampf((_shelf_room + 22.0) * 0.5 / maxf(_root.size.y, 1.0), OrbitCamera.MIN_LIFT, 0.14)
	_duck = 0.0
	UiMotion.fit_width(_shelf_panel, 2.0 * minf(_root.size.x * 0.5 - 64.0 - 22.0, _root.size.x * 0.5 + 64.0 - 164.0), Vector2(0.5, 1.0))


## Out of the way while a stroke comes close, back when it is done.
func _duck_shelf(delta: float) -> void:
	var near: bool = false
	if tools.active != null and tools.active.is_busy() and _shelf_panel.visible:
		var rect: Rect2 = _shelf_panel.get_global_rect()
		rect.position.y = _root.size.y - 22.0 - rect.size.y
		# (Once down it stays down until the button is let go.)
		near = _duck > 0.0 or rect.grow(56.0).has_point(tools.pointer_position())
	var goal: float = 1.0 if near else 0.0
	if is_equal_approx(_duck, goal):
		return
	var before: float = _duck
	_duck = move_toward(_duck, goal, delta / 0.16)
	var step: float = (smoothstep(0.0, 1.0, _duck) - smoothstep(0.0, 1.0, before)) * (_shelf_panel.size.y + _route_bar.size.y + 40.0)
	for panel: Control in [_shelf_panel, _route_bar]:
		panel.offset_top += step
		panel.offset_bottom += step


func _process(delta: float) -> void:
	_duck_shelf(delta)


func _refresh_undo() -> void:
	_undo_button.disabled = not context.commands.can_undo()
	_redo_button.disabled = not context.commands.can_redo()
	_undo_button.queue_redraw()
	_redo_button.queue_redraw()


## Sound, window and leaving, under the top bar. Changes count at once and
## are kept for next time.
func _build_settings() -> void:
	_settings = PanelContainer.new()
	_settings.name = "Settings"
	var style := UiTheme.panel_style(22, 20.0)
	style.bg_color = UiTheme.PANEL_SOLID
	_settings.add_theme_stylebox_override("panel", style)
	_settings.anchor_left = 1.0
	_settings.anchor_right = 1.0
	_settings.offset_right = -22.0
	_settings.offset_top = 100.0
	_settings.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings.visible = false
	_root.add_child(_settings)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_settings.add_child(column)
	column.add_child(_heading("Sound"))
	var grid := _settings_grid(column)
	for row: Array in [
		["Volume", "master", "Everything"],
		["Effects", "effects", "Piping, sprinkles, tools and buttons"],
		["Seaside", "ambience", "The waves outside the bakery window"],
	]:
		var key: String = row[1]
		_settings_slider(grid, row[0], key.capitalize(), row[2], 0.0, 1.0, Settings.volume(key), func(value: float) -> void:
			Settings.set_volume(key, value)
			AudioManager.apply_volumes())
	column.add_child(_heading("Screen"))
	var screen := _settings_grid(column)
	var size_slider := _settings_slider(screen, "Interface size", "UiScale", "How big the buttons and words are", Settings.MIN_UI_SCALE, Settings.MAX_UI_SCALE, Settings.ui_scale, Callable())
	# Resizing while dragging would pull the slider out of the hand.
	size_slider.drag_ended.connect(func(_c: bool) -> void:
		Settings.ui_scale = snappedf(size_slider.value, 0.05)
		size_slider.set_value_no_signal(Settings.ui_scale)
		Settings.apply_window(get_window())
		Settings.save_settings())
	var label := UiTheme.caption("Full screen", false, 16)
	screen.add_child(label)
	_fullscreen_button = Shelves.boxed("", "F11")
	_fullscreen_button.name = "Fullscreen"
	_fullscreen_button.toggle_mode = true
	_fullscreen_button.pressed.connect(toggle_fullscreen)
	screen.add_child(_fullscreen_button)
	_refresh_fullscreen()
	var line := HSeparator.new()
	column.add_child(line)
	var quit := Shelves.boxed("Save and close the game", "Your cake is kept")
	quit.name = "Quit"
	quit.pressed.connect(func() -> void: quit_requested.emit())
	column.add_child(quit)


func _heading(text: String) -> Label:
	var title := Label.new()
	title.text = text
	title.add_theme_font_override("font", UiTheme.font(true))
	title.add_theme_font_size_override("font_size", 20)
	return title


func _settings_grid(column: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	return grid


func _settings_slider(grid: Control, title: String, id: String, hint: String, low: float, high: float, value: float, changed: Callable) -> HSlider:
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


func toggle_fullscreen() -> void:
	Settings.fullscreen = not Settings.fullscreen
	Settings.apply_window(get_window())
	Settings.save_settings()
	_refresh_fullscreen()


func _refresh_fullscreen() -> void:
	_fullscreen_button.set_pressed_no_signal(Settings.fullscreen)
	_fullscreen_button.text = "On" if Settings.fullscreen else "Off"


# --- The cake on the stand ----------------------------------------------------------

## Top left: the way to the gallery, and this cake's name.
func attach_store(new_store: CakeStore, photo_folder: String) -> void:
	store = new_store
	var bar := PanelContainer.new()
	bar.name = "CakeBar"
	bar.add_theme_stylebox_override("panel", UiTheme.panel_style(22, 6.0))
	bar.offset_left = 22.0
	bar.offset_top = 20.0
	_root.add_child(bar)
	_root.move_child(bar, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	var button := IconButton.make(&"cakes", "My cakes and photos  (Ctrl + O)", "", "", 54.0)
	button.name = "Cakes"
	button.pressed.connect(func() -> void: gallery_requested.emit())
	row.add_child(button)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	row.add_child(words)
	_cake_name = LineEdit.new()
	_cake_name.name = "CakeName"
	_cake_name.placeholder_text = "Name your cake"
	_cake_name.max_length = 40
	_cake_name.custom_minimum_size = Vector2(200.0, 0.0)
	_cake_name.context_menu_enabled = false
	_cake_name.add_theme_font_override("font", UiTheme.font(true))
	var plain := UiTheme.button_style(Color(1.0, 1.0, 1.0, 0.0), Color(0, 0, 0, 0), 10)
	plain.content_margin_left = 6.0
	plain.content_margin_top = 2.0
	plain.content_margin_bottom = 2.0
	_cake_name.add_theme_stylebox_override("normal", plain)
	_cake_name.text_submitted.connect(func(_t: String) -> void: _cake_name.release_focus())
	_cake_name.focus_exited.connect(func() -> void: store.rename(store.current.id, _cake_name.text))
	words.add_child(_cake_name)
	_saved_note = UiTheme.caption("", true, 13)
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_left", 7)
	inset.add_child(_saved_note)
	words.add_child(inset)
	store.opened.connect(func(_f: CakeFile) -> void: refresh_cake())
	store.cakes_changed.connect(refresh_cake)
	store.saved.connect(func(error: Error) -> void:
		if error != OK:
			show_toast("The cake could not be saved just now. Trying again soon."))
	context.commands.changed.connect(func(_c: CakeCommand, _d: int) -> void: refresh_cake())
	gallery = Gallery.new()
	gallery.setup(store)
	gallery.photo_folder = photo_folder
	gallery.ask = ask
	gallery.toast = show_toast
	_root.add_child(gallery)
	# Questions and messages stay on top of it.
	_root.move_child(_confirm, -1)
	_root.move_child(_toast, -1)
	refresh_cake()


func refresh_cake() -> void:
	if not _cake_name.has_focus():
		_cake_name.text = store.current.cake_name
	_saved_note.text = "Saving…" if store.is_dirty() else "Saved" if store.is_kept() else "A fresh cake"
