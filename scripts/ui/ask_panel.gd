class_name AskPanel
extends ColorRect
## A question with a way out, over a softly dimmed screen. The action runs only
## on a yes.

var _title: Label
var _text: Label
var _yes: Button
var _no: Button
var _action: Callable


func _init() -> void:
	name = "Ask"
	color = Color(0.3, 0.2, 0.15, 0.25)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(26, 26.0))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_title = UiTheme.heading("", 24)
	column.add_child(_title)
	_text = UiTheme.caption("", true, 16)
	column.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_no = Shelves.boxed("", "")
	_no.name = "No"
	_no.pressed.connect(close)
	row.add_child(_no)
	_yes = Shelves.pill("", "")
	_yes.name = "Yes"
	_yes.add_theme_stylebox_override("normal", UiTheme.button_style(UiTheme.ACCENT_SOFT, UiTheme.ACCENT))
	_yes.pressed.connect(func() -> void:
		close()
		_action.call())
	row.add_child(_yes)


func ask(title: String, text: String, yes: String, action: Callable, no: String = "No, keep it") -> void:
	_title.text = title
	_text.text = text
	_yes.text = yes
	_no.text = no
	_action = action
	UiMotion.fade_in(self, 0.12)
	UiMotion.pop_in(get_child(0))


func close() -> void:
	UiMotion.fade_out(self)


func is_open() -> bool:
	return UiMotion.is_open(self)
