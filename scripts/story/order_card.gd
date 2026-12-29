class_name OrderCard
extends PanelContainer
## The order, pinned to the top left while baking and decorating: who it is
## for and what they hope for, with ticks as the wishes come true.

signal hand_over

var order: OrderDefinition

var _name: Label
var _cake: Label
var _wishes: VBoxContainer
var _marks: Array[Control] = []
var _met: Array[bool] = []
var _button: Button


func _init() -> void:
	name = "OrderCard"
	var style := UiTheme.panel_style(18, 14.0)
	style.bg_color = Color(UiTheme.PANEL_SOLID, 0.95)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.border_width_top = 7
	style.border_color = ShopSign.STRIPE
	add_theme_stylebox_override("panel", style)
	custom_minimum_size.x = 268.0
	offset_left = 22.0
	offset_top = 20.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_name = UiTheme.heading("", 19)
	column.add_child(_name)
	_cake = UiTheme.caption("", true, 14)
	column.add_child(_cake)
	_wishes = VBoxContainer.new()
	_wishes.add_theme_constant_override("separation", 1)
	column.add_child(_wishes)
	_button = Shelves.boxed("Hand it over", "Give the finished cake to the customer")
	_button.name = "HandOver"
	UiTheme.make_main(_button)
	_button.pressed.connect(func() -> void: hand_over.emit())
	column.add_child(_button)


func show_order(new_order: OrderDefinition, can_hand_over: bool) -> void:
	order = new_order
	_name.text = "For %s" % StoryContent.customer(order.customer).display_name
	_cake.text = StoryContent.recipe(order.recipe).display_name
	_button.visible = can_hand_over
	for child in _wishes.get_children():
		_wishes.remove_child(child)
		child.queue_free()
	_marks.clear()
	_met.clear()
	for wish in order.wishes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mark := Mark.new()
		row.add_child(mark)
		row.add_child(UiTheme.caption(wish.text, false, 16))
		_wishes.add_child(row)
		_marks.append(mark)
		_met.append(false)
	reset_size.call_deferred()


## Ticks off what is on the cake. True if a wish has just come true.
func refresh(model: CakeModel) -> bool:
	var news: bool = false
	for i in range(_marks.size()):
		var met: bool = order.wishes[i].is_met(model)
		if met and not _met[i]:
			news = true
		if met != _met[i]:
			_met[i] = met
			(_marks[i] as Mark).set_on(met)
	return news


func open_wishes() -> PackedStringArray:
	var out := PackedStringArray()
	for i in range(_met.size()):
		if not _met[i]:
			out.append(order.wishes[i].text)
	return out


## A small ring that fills in with a tick.
class Mark extends Control:
	var _on: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(20.0, 26.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_on(on: bool) -> void:
		_on = on
		queue_redraw()
		if on:
			pivot_offset = size * 0.5
			scale = Vector2.ONE * 1.7
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var center := size * 0.5
		if not _on:
			draw_arc(center, 8.0, 0.0, TAU, 28, Color(UiTheme.TEXT_MUTED, 0.6), 1.8, true)
			return
		draw_circle(center, 9.5, UiTheme.ACCENT, true, -1.0, true)
		draw_polyline(PackedVector2Array([center + Vector2(-4.0, 0.2), center + Vector2(-1.2, 3.2), center + Vector2(4.4, -3.4)]), Color.WHITE, 2.4, true)
