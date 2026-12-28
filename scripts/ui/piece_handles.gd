class_name PieceHandles
extends Control
## The controls that float round what is chosen: a ring with knobs to turn it,
## resize it and lean it over, and a small bar to copy, take the whole set,
## straighten or remove. They follow the piece as the cake or the camera
## turns, and step aside while it is being dragged.

const MIN_RADIUS: float = 46.0
const MAX_RADIUS: float = 170.0
## Where the knobs sit on the ring (screen angles).
const TURN_AT: float = -PI * 0.25
const SIZE_AT: float = PI * 0.25
const TILT_AT: float = PI
## How far a piece leans for each pixel the tilt knob is dragged.
const TILT_PER_PIXEL: float = 0.011
## Used instead when the shelf would cover the size knob.
const SIZE_AT_HIGH: float = -PI * 0.75
const SHELF_ROOM: float = 185.0


## A round grip that can be dragged.
class Knob extends Control:
	signal grabbed
	signal dragged(at: Vector2)
	signal let_go
	var icon: StringName
	var held: bool = false
	var _over: bool = false

	func _init(new_icon: StringName, hint: String) -> void:
		icon = new_icon
		tooltip_text = hint
		size = Vector2(40.0, 40.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_over = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_over = false
			queue_redraw())

	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size * 0.5) < 22.0

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.button_index == MOUSE_BUTTON_LEFT:
			held = button.pressed
			queue_redraw()
			if held:
				grabbed.emit()
			else:
				let_go.emit()
			accept_event()
		elif event is InputEventMouseMotion and held:
			dragged.emit((event as InputEventMouseMotion).global_position)
			accept_event()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var r: float = 18.0 if _over or held else 16.0
		draw_circle(center + Vector2(0.0, 2.0), r + 1.5, UiTheme.SHADOW)
		draw_circle(center, r, UiTheme.ACCENT_SOFT if _over or held else UiTheme.PANEL_SOLID, true, -1.0, true)
		draw_arc(center, r, 0.0, TAU, 40, UiTheme.ACCENT, 2.0, true)
		UiIcons.draw(self, icon, Rect2(center - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), UiTheme.TEXT)


var tool: ArrangeTool
var turn_knob: Knob
var size_knob: Knob
var tilt_knob: Knob
var bar: PanelContainer

var _set_button: IconButton
var _upright_button: IconButton
var _readout: Label
var _center := Vector2.ZERO
var _radius: float = 60.0
var _ring: bool = true
var _size_at: float = SIZE_AT
var _alpha: float = 0.0
var _last_angle: float = 0.0
var _swept: float = 0.0
var _applied: float = 0.0
var _start_distance: float = 1.0
var _start_size: float = 1.0
var _drawn: Array = []
var _tilt_from := Vector2.ZERO
var _tilt_shift := Vector2.ZERO


func setup(new_tool: ArrangeTool) -> void:
	tool = new_tool
	name = "PieceHandles"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_knob = Knob.new(&"turn", "Drag to turn  ( ,  .  or Shift + wheel; hold Shift for neat steps)")
	turn_knob.grabbed.connect(_begin_turn)
	turn_knob.dragged.connect(_turn_to)
	turn_knob.let_go.connect(_end)
	add_child(turn_knob)
	size_knob = Knob.new(&"resize", "Drag to resize  ( [  ]  or Ctrl + wheel)")
	size_knob.grabbed.connect(_begin_size)
	size_knob.dragged.connect(_size_to)
	size_knob.let_go.connect(_end)
	add_child(size_knob)
	tilt_knob = Knob.new(&"tilt", "Drag any way to lean it over  (Ctrl + arrow keys)")
	tilt_knob.grabbed.connect(_begin_tilt)
	tilt_knob.dragged.connect(_tilt_to)
	tilt_knob.let_go.connect(_end)
	add_child(tilt_knob)
	bar = PanelContainer.new()
	bar.name = "Bar"
	bar.add_theme_stylebox_override("panel", UiTheme.panel_style(20, 4.0))
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	bar.add_child(row)
	var copy := IconButton.make(&"copy", "Make a copy", "Ctrl+D", "", 44.0)
	copy.hotkey = ""
	copy.pressed.connect(tool.duplicate_selected)
	row.add_child(copy)
	_set_button = IconButton.make(&"set", "Take everything placed along with it  (or double-click)", "", "", 44.0)
	_set_button.pressed.connect(tool.select_set)
	row.add_child(_set_button)
	_upright_button = IconButton.make(&"upright", "Straighten: level and facing you", "", "", 44.0)
	_upright_button.pressed.connect(tool.straighten)
	row.add_child(_upright_button)
	var remove := IconButton.make(&"trash", "Take it off the cake", "Delete", "", 44.0)
	remove.hotkey = ""
	remove.set_meta("silent", true)
	remove.pressed.connect(tool.remove_selected)
	row.add_child(remove)
	for button: IconButton in row.get_children():
		button.icon_size = 28.0
	_readout = Label.new()
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.add_theme_font_override("font", UiTheme.font(true))
	_readout.add_theme_font_size_override("font_size", 17)
	_readout.add_theme_stylebox_override("normal", UiTheme.tooltip_style())
	_readout.visible = false
	add_child(_readout)
	tool.selection_changed.connect(_refresh_buttons)
	visible = false


func _process(delta: float) -> void:
	var wanted: Dictionary = {}
	if tool != null and tool.context.tool_id == tool.tool_id and tool.has_selection() and not tool.is_dragging():
		wanted = tool.screen_bounds()
	_alpha = move_toward(_alpha, 1.0 if not wanted.is_empty() else 0.0, delta * 9.0)
	visible = _alpha > 0.01
	modulate.a = _alpha
	if wanted.is_empty():
		_set_live(false)
		return
	_set_live(true)
	_center = wanted["center"]
	_ring = wanted["ring"]
	# The knob in the hand stays under the pointer.
	_radius = clampf(float(wanted["radius"]), MIN_RADIUS, MAX_RADIUS)
	turn_knob.visible = _ring
	size_knob.visible = tool.can_resize()
	tilt_knob.visible = _ring and tool.can_tilt()
	tilt_knob.position = _center + Vector2.from_angle(TILT_AT) * _radius + (_tilt_shift if tilt_knob.held else Vector2.ZERO) - tilt_knob.size * 0.5
	turn_knob.position = _center + Vector2.from_angle(TURN_AT + (_swept if turn_knob.held else 0.0)) * _radius - turn_knob.size * 0.5
	if not size_knob.held:
		_size_at = SIZE_AT_HIGH if _center.y + _radius * 0.71 + 22.0 > size.y - SHELF_ROOM else SIZE_AT
	size_knob.position = _center + Vector2.from_angle(_size_at) * _radius - size_knob.size * 0.5
	bar.reset_size()
	var screen: Vector2 = size
	var place := Vector2(_center.x - bar.size.x * 0.5, _center.y - _radius - bar.size.y - 26.0)
	if place.y < 90.0:
		place.y = _center.y + _radius + 26.0
	bar.position = place.clamp(Vector2(130.0, 90.0), Vector2(screen.x - 270.0 - bar.size.x, screen.y - 210.0 - bar.size.y))
	bar.visible = not turn_knob.held and not size_knob.held and not tilt_knob.held
	if _readout.visible:
		_readout.reset_size()
		_readout.position = _center - Vector2(_readout.size.x * 0.5, _radius + _readout.size.y + 16.0)
	var state: Array = [_center, _radius, _ring]
	if state != _drawn:
		_drawn = state
		queue_redraw()


## While fading out nothing here can be clicked.
func _set_live(live: bool) -> void:
	var filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	turn_knob.mouse_filter = filter
	size_knob.mouse_filter = filter
	tilt_knob.mouse_filter = filter
	bar.mouse_filter = filter
	for button: Control in bar.get_child(0).get_children():
		button.mouse_filter = filter


func _draw() -> void:
	if not _ring:
		return
	draw_arc(_center, _radius, 0.0, TAU, 96, Color(0.35, 0.2, 0.12, 0.18), 5.0, true)
	draw_arc(_center, _radius, 0.0, TAU, 96, Color(UiTheme.PANEL_SOLID, 0.95), 2.5, true)


func _refresh_buttons() -> void:
	_set_button.visible = tool.has_more_in_set()
	var stands: bool = false
	for piece in tool.selection():
		stands = stands or not PieceMoves.goes_round(Content.decoration(piece.def_id) as DecorationDefinition)
	_upright_button.visible = stands


func _begin_turn() -> void:
	tool.adjusting = true
	_last_angle = (turn_knob.global_position + turn_knob.size * 0.5 - _center).angle()
	_swept = 0.0
	_applied = 0.0
	_show_readout("0°")


func _turn_to(at: Vector2) -> void:
	var angle: float = (at - _center).angle()
	_swept += wrapf(angle - _last_angle, -PI, PI)
	_last_angle = angle
	var goal: float = snappedf(_swept, ArrangeTool.TURN_STEP) if Input.is_key_pressed(KEY_SHIFT) else _swept
	if not is_equal_approx(goal, _applied):
		# Clockwise on the screen is clockwise seen from outside the cake.
		tool.turn_by(-(goal - _applied))
		_applied = goal
	_show_readout("%d°" % roundi(rad_to_deg(_applied)))


func _begin_tilt() -> void:
	tool.adjusting = true
	_tilt_from = tilt_knob.global_position + tilt_knob.size * 0.5
	_tilt_shift = Vector2.ZERO
	_show_readout("Lean")


func _tilt_to(at: Vector2) -> void:
	var goal: Vector2 = at - _tilt_from
	var step: Vector2 = (goal - _tilt_shift) * TILT_PER_PIXEL
	tool.tilt_by(Vector2(step.x, -step.y))
	_tilt_shift = goal
	_show_readout("%d°" % roundi(rad_to_deg(tool.shown_tilt())))


func _begin_size() -> void:
	tool.adjusting = true
	_start_distance = maxf((size_knob.global_position + size_knob.size * 0.5).distance_to(_center), 1.0)
	_start_size = tool.shown_size()
	_show_readout("%d%%" % roundi(_start_size * 100.0))


func _size_to(at: Vector2) -> void:
	var goal: float = _start_size * at.distance_to(_center) / _start_distance
	tool.resize_by(goal / maxf(tool.shown_size(), 0.001))
	_show_readout("%d%%" % roundi(tool.shown_size() * 100.0))


func _end() -> void:
	tool.adjusting = false
	tool.finish_now()
	_swept = 0.0
	_readout.visible = false


func _show_readout(text: String) -> void:
	_readout.text = text
	_readout.visible = true
