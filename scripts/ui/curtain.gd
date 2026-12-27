class_name Curtain
extends CanvasLayer
## A cream curtain for changing cakes: it closes, the new cake is put on the
## stand behind it, and it opens again.

const TIME: float = 0.22

var _cover: ColorRect
var _label: Label


func _ready() -> void:
	name = "Curtain"
	layer = 90
	_cover = ColorRect.new()
	_cover.color = UiTheme.PANEL_SOLID
	_cover.theme = UiTheme.get_theme()
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	add_child(_cover)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_cover.add_child(_label)


func close(text: String) -> void:
	_label.text = text
	# Only cakes that take a while need words.
	_label.modulate.a = 0.0
	var words: Tween = _label.create_tween()
	words.tween_interval(0.5)
	words.tween_property(_label, "modulate:a", 1.0, 0.2)
	UiMotion.fade_in(_cover, TIME)
	await get_tree().create_timer(TIME).timeout


func open() -> void:
	UiMotion.fade_out(_cover, TIME * 1.6)
