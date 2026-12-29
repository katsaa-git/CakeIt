class_name OrderCard
extends PaperSlip
## The order, torn from the pad and pinned to the top left while baking and
## decorating: who it is for and what they hope for, with ticks as the wishes come true.

signal hand_over

var order: OrderDefinition

var _name: Label
var _cake: Label
var _wishes: VBoxContainer
var _marks: Array[Control] = []
var _met: Array[bool] = []
var _button: Button


func _init() -> void:
	super._init(PaperSlip.Cut.PAGE, Vector2(20.0, 12.0))
	name = "OrderCard"
	mouse_filter = Control.MOUSE_FILTER_STOP
	rotation = -0.012
	custom_minimum_size.x = 268.0
	offset_left = 22.0
	offset_top = 20.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_name = PaperSlip.write("", 21, PaperSlip.RED_INK)
	column.add_child(_name)
	_cake = PaperSlip.write("", 15, Color(PaperSlip.INK, 0.75), true)
	column.add_child(_cake)
	_wishes = VBoxContainer.new()
	_wishes.add_theme_constant_override("separation", 1)
	column.add_child(_wishes)
	_button = PaperSlip.button("Hand it over", "Give the finished cake to the customer")
	_button.name = "HandOver"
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
		row.add_child(PaperSlip.write(wish.text, 17))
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


## A small box drawn by hand, and a tick in red pencil.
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
			draw_polyline(PackedVector2Array([center + Vector2(-7.0, -6.5), center + Vector2(6.5, -7.0), center + Vector2(7.0, 6.5), center + Vector2(-6.5, 7.0), center + Vector2(-7.0, -7.0)]), Color(PaperSlip.INK, 0.6), 1.5, true)
			return
		draw_polyline(PackedVector2Array([center + Vector2(-7.0, 0.0), center + Vector2(-2.0, 6.0), center + Vector2(9.0, -8.5)]), PaperSlip.RED_INK, 2.8, true)
