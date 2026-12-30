class_name ItemPlace
extends Node3D
## Somewhere ingredients stand and can be pointed at: the kitchen counter and
## the pantry's shelves. Everything is a child of `top`, and every place is
## given by hand.

var stage: BakingStage
var top: Node3D
var items: Array[CounterItem] = []
var hovered: CounterItem
## The player may take something.
var choosing: bool = false

var _tag: PaperSlip
var _tag_words: Label


## The paper tag with the name of what is pointed at.
func make_tag() -> void:
	_tag = PaperSlip.new(PaperSlip.Cut.TAG, Vector2(16.0, 1.0))
	_tag_words = PaperSlip.write("", 21)
	_tag.add_child(_tag_words)
	_tag.visible = false
	stage.add_label(_tag)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_tag):
		_tag.queue_free()


## Stands an ingredient at `at`: [where, how it is turned, how far up it
## reaches, how wide it is to the pointer].
func place(ingredient: IngredientDefinition, at: Array) -> CounterItem:
	var item := CounterItem.new()
	item.ingredient = ingredient
	item.node = Pantry.vessel(ingredient)
	item.place = at[0]
	item.turn = at[1]
	item.reach = at[3]
	item.foot = item.place + Vector3(0.0, minf(float(at[2]) * 0.5, item.reach), 0.0)
	item.top = item.place + Vector3(0.0, maxf(float(at[2]) - item.reach * 0.6, item.foot.y - item.place.y), 0.0)
	top.add_child(item.node)
	item.settle(false, 0.0)
	items.append(item)
	return item


func item_of(id: StringName) -> CounterItem:
	for item in items:
		if item.ingredient.id == id:
			return item
	return null


## What the pointer means. Things overlap, so it is not simply what is drawn
## there: something the recipe needs wins, then whatever is pointed at most
## nearly in the middle, and what is hovered already keeps a small lead.
func pointed_at() -> CounterItem:
	var best: CounterItem = null
	var score: float = 0.22
	var tall: float = stage.get_viewport().get_visible_rect().size.y
	for item in items:
		if item.taken or item.used:
			continue
		var a: Vector2 = stage.on_screen(top.to_global(item.foot))
		var b: Vector2 = stage.on_screen(top.to_global(item.top))
		var side: Vector3 = stage.context.camera.global_basis.x * item.reach
		var wide: float = maxf(stage.on_screen(top.to_global(item.foot) + side).distance_to(a), 24.0)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(stage.pointer, a, b)
		# (0 in the middle, 1 at its edge; small things get some room around.)
		var off: float = near.distance_to(stage.pointer) / maxf(wide, tall * 0.035)
		var mine: float = off - 1.0 - (0.45 if item.needed else 0.0) - (0.12 if item == hovered else 0.0)
		if off < (1.3 if item.needed else 1.05) and mine < score:
			score = mine
			best = item
	return best


func _process(delta: float) -> void:
	hovered = pointed_at() if choosing and stage.is_working() else null
	for item in items:
		item.settle(item == hovered, delta)
	_tag.visible = hovered != null
	if hovered != null:
		_tag_words.text = hovered.ingredient.display_name.to_lower()
		_tag.reset_size()
		var at: Vector2 = stage.on_screen(top.to_global(hovered.top + Vector3(0.0, hovered.reach * 0.8 + 0.35, 0.0)))
		_tag.position = (at - Vector2(_tag.size.x * 0.5, _tag.size.y + 4.0)).round()
		_tag.pivot_offset = _tag.size * 0.5
		_tag.rotation = -0.035


## Not in this recipe: it only rocks a little.
func shake(item: CounterItem) -> void:
	item.taken = true
	var tween: Tween = create_tween()
	for turn: float in [0.05, -0.045, 0.025, 0.0]:
		tween.tween_property(item.node, "rotation:z", turn, 0.07)
	tween.tween_callback(func() -> void: item.taken = false)
