class_name LookShelf
extends HBoxContainer
## The everyday piping shelf: ready-made things to pipe, a tab at a time, with
## the player's favourites first. One choice sets tip and technique together.
## Only the bag's colours, three sizes and "Full ring" stand beside it; "All
## tips" opens the full shelf (Shelves.PipeShelf) for mixing your own.

signal all_tips_wanted

const MINE: StringName = &"mine"
const PER_PAGE: int = 7

var context: EditorContext
var thumbnails: ThumbnailRenderer

var _tab: StringName = &""
var _tabs: Dictionary = {}
var _strip: CardStrip
var _cards: Array[TipCard] = []
var _group := ButtonGroup.new()
var _empty: Label
var _now: Label
var _pictures: Dictionary = {}
var _asked: Dictionary = {}
var _bag: HBoxContainer
var _slots: Array[SwatchButton] = []
var _fewer: Button
var _more: Button
var _sizes: Array[Button] = []
var _ring: Button
var _all: Button


func setup(new_context: EditorContext) -> void:
	context = new_context
	add_theme_constant_override("separation", 14)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	add_child(left)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	left.add_child(tabs)
	var tab_group := ButtonGroup.new()
	for entry: Array in [[MINE, "Favourites"]] + PipingLook.CATEGORIES:
		var id: StringName = entry[0]
		var tab := Shelves.pill(entry[1], "The ones you gave a heart, and what you piped last" if id == MINE else "", tab_group)
		tab.custom_minimum_size = Vector2(0.0, 34.0)
		tab.add_theme_font_size_override("font_size", 15)
		tab.pressed.connect(func() -> void: show_tab(id))
		tabs.add_child(tab)
		_tabs[id] = tab
	_strip = CardStrip.new(PER_PAGE)
	# The shelf keeps its size from tab to tab.
	_strip.custom_minimum_size = Vector2(PER_PAGE * 86.0 + 66.0, 112.0)
	left.add_child(_strip)
	_empty = Shelves.hint("Nothing here yet. Point at any card and click its heart to keep it here.")
	_empty.custom_minimum_size = _strip.custom_minimum_size
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left.add_child(_empty)
	for look in Content.looks():
		_add_card(look, look.category)
	add_child(Shelves.divider())

	var bag := Shelves.section("Colours")
	bag.custom_minimum_size.x = 128.0
	add_child(bag)
	_bag = HBoxContainer.new()
	_bag.add_theme_constant_override("separation", 4)
	bag.add_child(_bag)
	for i in range(3):
		var slot := SwatchButton.make(Color.WHITE, "%s colour in the bag: click, then pick from the palette" % ["Main", "Second", "Third"][i], 34.0)
		slot.pressed.connect(func() -> void: context.set_color_slot(i))
		_bag.add_child(slot)
		_slots.append(slot)
	var amount := HBoxContainer.new()
	amount.add_theme_constant_override("separation", 6)
	bag.add_child(amount)
	_fewer = Shelves.boxed("\u2212", "One colour less in the bag")
	_more = Shelves.boxed("+", "One more colour in the bag: stripes, and petals that blush")
	for button: Button in [_fewer, _more]:
		button.custom_minimum_size = Vector2(38.0, 36.0)
		amount.add_child(button)
	_fewer.pressed.connect(func() -> void: context.set_bag_colors(context.bag_colors - 1))
	_more.pressed.connect(func() -> void:
		context.set_bag_colors(context.bag_colors + 1)
		context.set_color_slot(context.bag_colors - 1))
	add_child(Shelves.divider())

	var right := Shelves.section("Size")
	add_child(right)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	right.add_child(row)
	var size_group := ButtonGroup.new()
	for i in range(3):
		var button := Shelves.pill("", "Size (%d). For anything in between: Ctrl + wheel, or [ and ]" % (i + 1), size_group)
		button.pressed.connect(func() -> void: context.set_size_index(i))
		row.add_child(button)
		_sizes.append(button)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 6)
	right.add_child(last)
	_ring = Shelves.boxed("Full ring", "One click pipes the whole way round the cake, evenly spaced  (G)")
	_ring.name = "Ring"
	_ring.toggle_mode = true
	_ring.pressed.connect(func() -> void: context.set_guide(PipingGuides.Mode.RING if _ring.button_pressed else PipingGuides.Mode.GUIDED))
	last.add_child(_ring)
	var all := Shelves.boxed("All tips", "Every tip and every technique, to mix your own")
	all.name = "AllTips"
	all.pressed.connect(func() -> void: all_tips_wanted.emit())
	last.add_child(all)
	_all = all
	_now = UiTheme.caption("", true, 14)
	_now.custom_minimum_size.x = 210.0
	_now.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	right.add_child(_now)

	context.tip_changed.connect(func(_t: TipDefinition) -> void: _refresh())
	context.technique_changed.connect(func(_t: TechniqueDefinition) -> void: _refresh())
	context.route_changed.connect(_refresh)
	context.guide_changed.connect(func(_m: int) -> void: _refresh())
	context.size_changed.connect(func(_s: float, _i: int) -> void: _refresh())
	context.stripe_changed.connect(func(_on: bool, _c: Color) -> void: _refresh_bag())
	context.color_slot_changed.connect(func(_s: int) -> void: _refresh_bag())
	context.color_changed.connect(_on_color)
	context.favourites.changed.connect(_on_hearts)
	context.unlocks.changed.connect(_on_unlocks)
	visibility_changed.connect(_offer)
	show_tab(&"borders")
	_refresh_bag()


## The card for a ready-made look, on its own tab.
func card_of(id: StringName) -> TipCard:
	for card in _cards:
		if (card.get_meta("look") as PipingLook).id == id and card.get_meta("tab") != MINE:
			return card
	return null


func show_tab(id: StringName) -> void:
	_tab = id
	(_tabs[id] as Button).button_pressed = true
	if id == MINE:
		_rebuild_mine()
	_strip.set_filter(func(card: Control) -> bool: return _shown().has(card))
	var shown: int = _shown().size()
	_strip.visible = shown > 0
	_empty.visible = shown == 0
	_order_pictures()
	_offer()
	_refresh()


func _shown() -> Array[TipCard]:
	return _on_tab(_tab)


func _on_tab(tab: StringName) -> Array[TipCard]:
	return _cards.filter(func(card: TipCard) -> bool: return card.get_meta("tab") == tab and context.unlocks.allows(&"looks", (card.get_meta("look") as PipingLook).id))


func _first_tab() -> StringName:
	for entry: Array in PipingLook.CATEGORIES:
		if not _on_tab(entry[0]).is_empty():
			return entry[0]
	return &"borders"


## Shows what is unlocked, and only the tabs with something on them.
func _on_unlocks() -> void:
	var all: bool = context.unlocks.everything
	for id: StringName in _tabs:
		(_tabs[id] as Control).visible = all or (id != MINE and not _on_tab(id).is_empty())
	_all.visible = all
	for card in _cards:
		card.has_heart = all
	show_tab(_tab if all else _first_tab())


func _add_card(look: PipingLook, tab: StringName) -> void:
	var card := TipCard.make_look(look)
	card.set_meta("tab", tab)
	card.button_group = _group
	card.color = context.color
	card.thumbnail = _pictures.get(look.key())
	card.liked = context.favourites.likes_look(look)
	card.pressed.connect(func() -> void: look.apply(context))
	card.heart_pressed.connect(func() -> void: context.favourites.toggle_look(look))
	_strip.add_card(card)
	_cards.append(card)


## Favourites change; the other tabs never do.
func _rebuild_mine() -> void:
	for card: TipCard in _cards.filter(func(each: TipCard) -> bool: return each.get_meta("tab") == MINE):
		_cards.erase(card)
		_strip.remove_card(card)
	for look in context.favourites.looks_to_show():
		_add_card(look, MINE)


func _on_hearts() -> void:
	for card in _cards:
		card.liked = context.favourites.likes_look(card.get_meta("look"))
	# (On the Favourites tab a card whose heart is taken away stays until the
	# tab is opened again, so a slip of the hand is easily put right.)
	if _tab == MINE and _shown().is_empty():
		show_tab.call_deferred(MINE)


## Tells the keyboard what Tab goes through.
func _offer() -> void:
	context.looks_at_hand.clear()
	if visible:
		for card in _shown():
			context.looks_at_hand.append(card.get_meta("look"))


## Asks for the pictures of this tab, once each.
func _order_pictures() -> void:
	if thumbnails == null:
		return
	var wanted: Array[PipingLook] = []
	for card in _shown():
		var look: PipingLook = card.get_meta("look")
		if not _asked.has(look.key()):
			_asked[look.key()] = true
			wanted.append(look)
	if not wanted.is_empty():
		thumbnails.render_looks(wanted)


func start_pictures(renderer: ThumbnailRenderer) -> void:
	thumbnails = renderer
	_order_pictures()


func set_thumbnail(key: Resource, texture: Texture2D) -> void:
	var look := key as PipingLook
	if look == null:
		return
	_pictures[look.key()] = texture
	for card in _cards:
		if (card.get_meta("look") as PipingLook).key() == look.key():
			card.thumbnail = texture


func _on_color(color: Color) -> void:
	for card in _cards:
		card.color = color
	_refresh_bag()


func _refresh() -> void:
	var now: PipingLook = PipingLook.of(context)
	if now == null:
		return
	for card in _cards:
		var chosen: bool = card.get_meta("tab") == _tab and (card.get_meta("look") as PipingLook).key() == now.key()
		if chosen:
			_strip.reveal(card)
		if card.button_pressed != chosen:
			card.set_pressed_no_signal(chosen)
			card.queue_redraw()
	_now.text = now.display_name
	_now.tooltip_text = now.description
	for i in range(3):
		_sizes[i].text = context.tip.preset_name(i)
		_sizes[i].set_pressed_no_signal(i == context.size_index)
	_ring.set_pressed_no_signal(context.guide == PipingGuides.Mode.RING)


func _refresh_bag() -> void:
	var colors: Array[Color] = [context.color, context.stripe_color, context.stripe_color_2]
	for i in range(3):
		_slots[i].visible = i < context.bag_colors
		_slots[i].color = colors[i]
		_slots[i].selected = context.bag_colors > 1 and context.color_slot == i
		_slots[i].queue_redraw()
	_fewer.disabled = context.bag_colors <= 1
	_more.disabled = context.bag_colors >= 3
