class_name Shelves
extends RefCounted
## The bottom shelf for each tool. Each shelf is a row of controls inside the
## shared shelf panel; the HUD swaps them when the tool changes.


static func pill(text: String, hint: String, group: ButtonGroup = null) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0.0, 40.0)
	if group != null:
		button.toggle_mode = true
		button.button_group = group
	return button


## A pill with an edge, for buttons that stand alone.
static func boxed(text: String, hint: String) -> Button:
	var button := pill(text, hint)
	button.add_theme_stylebox_override("normal", UiTheme.button_style(Color(1.0, 1.0, 1.0, 0.7), UiTheme.PANEL_BORDER))
	button.add_theme_stylebox_override("hover", UiTheme.button_style(UiTheme.HOVER, UiTheme.ACCENT))
	return button


static func section(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var label := UiTheme.caption(title)
	box.add_child(label)
	return box


static func divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(UiTheme.PANEL_BORDER, 0.9)
	line.custom_minimum_size = Vector2(1.5, 64.0)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func hint(text: String) -> Label:
	var label := UiTheme.caption(text, true, 15)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


## Piping: the tip, the technique, the bag's colours, size, spacing and help.
class PipeShelf extends HBoxContainer:
	signal simple_wanted
	var context: EditorContext
	var _keep: IconButton
	var _cards: Dictionary = {}
	var _size_buttons: Array[Button] = []
	var _slider: HSlider
	var _size_label: Label
	var _updating: bool = false
	var _strip: CardStrip
	var _bag_buttons: Array[Button] = []
	var _slots: Array[SwatchButton] = []
	## The technique cards, and pictures of them by tip and technique.
	var thumbnails: ThumbnailRenderer:
		set(value):
			thumbnails = value
			_refresh_techniques()
	var _technique_strip: CardStrip
	var _technique_cards: Dictionary = {}
	var _pictures: Dictionary = {}
	var _asked: Dictionary = {}
	var _spacing: HSlider
	var _spacing_label: Label
	var _guide_buttons: Array[Button] = []

	func setup(new_context: EditorContext) -> void:
		context = new_context
		add_theme_constant_override("separation", 14)
		# The tips, a page at a time (arrows, the wheel, or Tab for the next tip).
		_strip = CardStrip.new(4)
		var tip_box := Shelves.section("Tip")
		tip_box.add_child(_strip)
		add_child(tip_box)
		var group := ButtonGroup.new()
		for tip in Content.shelf_tips():
			var card := TipCard.make(tip, "\nTab: next tip")
			card.button_group = group
			card.color = context.color
			card.pressed.connect(func() -> void: context.set_tip(tip))
			_strip.add_card(card)
			_cards[tip.id] = card
		add_child(Shelves.divider())
		_add_techniques()
		add_child(Shelves.divider())
		_add_bag_section()
		add_child(Shelves.divider())
		var sizes := Shelves.section("Size")
		add_child(sizes)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		sizes.add_child(row)
		var size_group := ButtonGroup.new()
		for i in range(3):
			var button := Shelves.pill(str(i + 1), "Size preset (%d)" % (i + 1), size_group)
			button.pressed.connect(func() -> void: context.set_size_index(i))
			row.add_child(button)
			_size_buttons.append(button)
		var fine := HBoxContainer.new()
		fine.add_theme_constant_override("separation", 8)
		sizes.add_child(fine)
		_slider = HSlider.new()
		_slider.custom_minimum_size = Vector2(150.0, 24.0)
		_slider.step = 0.001
		_slider.focus_mode = Control.FOCUS_NONE
		_slider.tooltip_text = "Fine-tune the size  (Ctrl + wheel, or [ and ])"
		_slider.value_changed.connect(_on_slider)
		fine.add_child(_slider)
		_size_label = UiTheme.caption("", false, 15)
		_size_label.custom_minimum_size = Vector2(58.0, 0.0)
		fine.add_child(_size_label)
		add_child(Shelves.divider())
		_add_help_section()
		add_child(Shelves.divider())
		var ways := VBoxContainer.new()
		ways.alignment = BoxContainer.ALIGNMENT_CENTER
		ways.add_theme_constant_override("separation", 6)
		add_child(ways)
		_keep = IconButton.make(&"heart_empty", "Keep this tip, technique, size and line among your favourites", "", "", 42.0)
		_keep.name = "Keep"
		_keep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_keep.pressed.connect(func() -> void:
			var look: PipingLook = PipingLook.of(context)
			context.favourites.toggle_look(look)
			if look != null:
				context.toast("%s: %s" % [look.display_name, "kept in Favourites" if context.favourites.likes_look(look) else "no longer a favourite"]))
		ways.add_child(_keep)
		var simple := Shelves.boxed("Simple", "Back to the ready-made shelf")
		simple.name = "Simple"
		simple.pressed.connect(func() -> void: simple_wanted.emit())
		ways.add_child(simple)
		context.favourites.changed.connect(_refresh_keep)
		context.route_changed.connect(_refresh_keep)
		_refresh_keep()
		context.tip_changed.connect(func(_tip: TipDefinition) -> void:
			_refresh()
			_refresh_techniques())
		context.technique_changed.connect(func(_technique: TechniqueDefinition) -> void: _refresh_techniques())
		_refresh_techniques()
		context.size_changed.connect(func(_size: float, _index: int) -> void: _refresh())
		context.color_changed.connect(_on_color)
		_refresh()

	func _refresh_keep() -> void:
		_keep.icon_id = &"heart_full" if context.favourites.likes_look(PipingLook.of(context)) else &"heart_empty"
		_keep.queue_redraw()

	## What to do with the tip. Only what suits the chosen tip is shown.
	func _add_techniques() -> void:
		_technique_strip = CardStrip.new(5)
		var box := Shelves.section("Technique")
		box.add_child(_technique_strip)
		add_child(box)
		var group := ButtonGroup.new()
		for technique in Content.techniques():
			var card := TipCard.make_technique(technique, "\nQ: next technique")
			card.button_group = group
			card.color = context.color
			card.pressed.connect(func() -> void: context.set_technique(technique))
			_technique_strip.add_card(card)
			_technique_cards[technique.id] = card

	func _refresh_techniques() -> void:
		var fitting: Array[TechniqueDefinition] = Content.techniques_for(context.tip)
		if context.tip.retired:
			fitting = []
		var wanted: Array[TipDefinition] = []
		for technique in fitting:
			var recipe: TipDefinition = Content.recipe(context.tip.id, technique.id)
			var card: TipCard = _technique_cards[technique.id]
			card.tip = context.tip
			card.thumbnail = _pictures.get(recipe.id)
			if thumbnails != null and not _asked.has(recipe.id):
				_asked[recipe.id] = true
				wanted.append(recipe)
		if not wanted.is_empty():
			thumbnails.render_tips(wanted, true)
		_technique_strip.set_filter(func(card: Control) -> bool: return fitting.has(card.get_meta("technique")))
		if context.technique != null:
			(_technique_cards[context.technique.id] as TipCard).button_pressed = true
			_technique_strip.reveal(_technique_cards[context.technique.id])
		_refresh_help()
		if _keep != null:
			_refresh_keep()

	## How much help the hand gets, and how far apart things fall.
	func _add_help_section() -> void:
		var box := Shelves.section("Help")
		add_child(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		box.add_child(row)
		var group := ButtonGroup.new()
		var hints: Array[String] = ["Pipe exactly where you point", "The bag is gently drawn to a tier's edge and base, and a ring closes itself", "One click pipes the whole way round, evenly spaced"]
		for i in range(PipingGuides.MODE_NAMES.size()):
			var button := Shelves.pill(PipingGuides.MODE_NAMES[i], hints[i] + "  (G)", group)
			button.pressed.connect(func() -> void: context.set_guide(i))
			row.add_child(button)
			_guide_buttons.append(button)
		var spread := HBoxContainer.new()
		spread.add_theme_constant_override("separation", 8)
		box.add_child(spread)
		spread.add_child(UiTheme.caption("Spacing", true, 15))
		_spacing = HSlider.new()
		_spacing.custom_minimum_size = Vector2(110.0, 24.0)
		_spacing.min_value = 0.6
		_spacing.max_value = 2.0
		_spacing.step = 0.05
		_spacing.focus_mode = Control.FOCUS_NONE
		_spacing.tooltip_text = "How far apart shells, dots and waves fall  ( ,  and  . )"
		_spacing.value_changed.connect(func(value: float) -> void:
			if not is_equal_approx(value, context.spacing):
				context.set_spacing(value))
		spread.add_child(_spacing)
		_spacing_label = UiTheme.caption("", false, 15)
		_spacing_label.custom_minimum_size = Vector2(44.0, 0.0)
		spread.add_child(_spacing_label)
		context.guide_changed.connect(func(_mode: int) -> void: _refresh_help())
		context.spacing_changed.connect(func(_value: float) -> void: _refresh_help())

	func _refresh_help() -> void:
		if _spacing == null:
			return
		for i in range(_guide_buttons.size()):
			_guide_buttons[i].button_pressed = i == context.guide
		_spacing.set_value_no_signal(context.spacing)
		_spacing.editable = context.has_spacing()
		(_spacing.get_parent() as Control).modulate.a = 1.0 if context.has_spacing() else 0.4
		_spacing_label.text = "%d%%" % roundi(context.spacing * 100.0)

	## The bag: one to three colours, and which one the palette is setting.
	func _add_bag_section() -> void:
		var bag := Shelves.section("Bag")
		add_child(bag)
		var counts := HBoxContainer.new()
		counts.add_theme_constant_override("separation", 2)
		bag.add_child(counts)
		var count_group := ButtonGroup.new()
		var hints: Array[String] = ["One colour in the bag", "Two colours side by side: stripes, swirls and petals that blush into the second", "Three colours side by side"]
		for i in range(3):
			var button := Shelves.pill(str(i + 1), hints[i], count_group)
			button.custom_minimum_size = Vector2(34.0, 40.0)
			button.pressed.connect(func() -> void:
				context.set_bag_colors(i + 1)
				context.set_color_slot(i))
			counts.add_child(button)
			_bag_buttons.append(button)
		var slots := HBoxContainer.new()
		slots.add_theme_constant_override("separation", 6)
		bag.add_child(slots)
		for i in range(3):
			var slot := SwatchButton.make(Color.WHITE, "%s colour: click, then pick from the palette" % ["Main", "Second", "Third"][i], 30.0)
			slot.pressed.connect(func() -> void:
				if context.bag_colors <= i:
					context.set_bag_colors(i + 1)
				context.set_color_slot(i))
			slots.add_child(slot)
			_slots.append(slot)
		context.stripe_changed.connect(func(_on: bool, _c: Color) -> void: _refresh_bag())
		context.color_slot_changed.connect(func(_s: int) -> void: _refresh_bag())
		_refresh_bag()

	func _refresh_bag() -> void:
		var colors: Array[Color] = [context.color, context.stripe_color, context.stripe_color_2]
		for i in range(3):
			_bag_buttons[i].button_pressed = context.bag_colors == i + 1
			_slots[i].color = colors[i]
			_slots[i].modulate.a = 1.0 if i < context.bag_colors else 0.35
			_slots[i].selected = context.bag_colors > 1 and context.color_slot == i
			_slots[i].queue_redraw()

	func set_thumbnail(key: Resource, texture: Texture2D) -> void:
		var tip := key as TipDefinition
		if tip == null:
			return
		_pictures[tip.id] = texture
		if _cards.has(tip.id):
			(_cards[tip.id] as TipCard).thumbnail = texture
		for technique in Content.techniques_for(context.tip):
			if Content.recipe(context.tip.id, technique.id) == tip:
				(_technique_cards[technique.id] as TipCard).thumbnail = texture

	func _on_color(color: Color) -> void:
		for card: TipCard in _cards.values() + _technique_cards.values():
			card.color = color
		_refresh_bag()

	func _on_slider(value: float) -> void:
		if _updating or context.tip == null:
			return
		context.adjust_size(value / context.size)

	func _refresh() -> void:
		var tip: TipDefinition = context.tip
		if tip == null:
			return
		_updating = true
		if _cards.has(tip.id):
			(_cards[tip.id] as TipCard).button_pressed = true
			_strip.reveal(_cards[tip.id])
		for i in range(_size_buttons.size()):
			_size_buttons[i].text = tip.preset_name(i)
			_size_buttons[i].button_pressed = i == context.size_index
		if context.size_index < 0:
			for button in _size_buttons:
				button.button_pressed = false
		_slider.min_value = tip.min_size
		_slider.max_value = tip.max_size
		_slider.value = context.size
		_size_label.text = "%.1f cm" % (context.size * 20.0)
		_updating = false


## Coat: what kind of coat, applied by clicking a tier.
class CoatShelf extends HBoxContainer:
	var context: EditorContext

	func setup(new_context: EditorContext) -> void:
		context = new_context
		add_theme_constant_override("separation", 14)
		var box := Shelves.section("Coat")
		add_child(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		box.add_child(row)
		var group := ButtonGroup.new()
		var buttons: Dictionary = {}
		for style in CoatStyle.all():
			var button := Shelves.pill(style.title, style.hint, group)
			button.button_pressed = style.id == context.coat_style
			button.pressed.connect(context.set_coat_style.bind(style.id))
			row.add_child(button)
			buttons[style.id] = button
		add_child(Shelves.divider())
		var hint := Shelves.hint("")
		add_child(hint)
		var tell := func(id: StringName) -> void:
			(buttons[id] as Button).set_pressed_no_signal(true)
			hint.text = "%s.\nPick a colour, then click a tier." % CoatStyle.of(id).hint
		context.coat_style_changed.connect(tell)
		context.unlocks.changed.connect(func() -> void:
			for id: StringName in buttons:
				(buttons[id] as Control).visible = context.unlocks.allows(&"coats", id)
			if not context.unlocks.allows(&"coats", context.coat_style):
				context.set_coat_style(CoatStyle.DEFAULT))
		tell.call(context.coat_style)


## Spatula: what it does, how big and how strong, and the patterns.
class SpatulaShelf extends HBoxContainer:
	const MODE_HINTS: Array[String] = ["Lay thick dabs and strokes of frosting", "Drag colours into each other, a little more each pass", "Comb ridges, waves or swirls into the frosting", "Scrape it smooth again"]
	const HINTS: Array[String] = [
		"Click for a petal, drag for a\nstroke. Colours are on the right.",
		"Go over the join again and again.\nSpin the cake for an even ombre.",
		"Brush the pattern on, or hold\nstill and spin the cake (A / D).",
		"Hold still and spin the cake.\nKeep going for a silky coat."]
	const STRENGTH_NAMES: Array[String] = ["Thickness", "Strength", "Depth", ""]

	var context: EditorContext
	var _modes: Array[IconButton] = []
	var _patterns: Dictionary = {}
	var _pattern_box: Control
	var _sizes: Array[Button] = []
	var _size: HSlider
	var _size_label: Label
	var _strength_box: Control
	var _strength_title: Label
	var _strength: HSlider
	var _strength_label: Label
	var _hint: Label
	var _updating: bool = false

	func setup(new_context: EditorContext) -> void:
		context = new_context
		add_theme_constant_override("separation", 14)
		var mode_row := HBoxContainer.new()
		mode_row.add_theme_constant_override("separation", 4)
		mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(mode_row)
		var modes := ButtonGroup.new()
		var icons: Array[StringName] = [&"knife", &"blend", &"comb", &"spatula"]
		for i in range(icons.size()):
			var button := IconButton.make(icons[i], MODE_HINTS[i] + "  (Q for the next)", "", SpatulaTool.MODE_NAMES[i], 66.0)
			button.toggle_mode = true
			button.button_group = modes
			button.pressed.connect(func() -> void: context.set_spatula_mode(i))
			mode_row.add_child(button)
			_modes.append(button)
		_pattern_box = HBoxContainer.new()
		_pattern_box.add_theme_constant_override("separation", 14)
		add_child(_pattern_box)
		_pattern_box.add_child(Shelves.divider())
		var pattern_row := HBoxContainer.new()
		pattern_row.add_theme_constant_override("separation", 4)
		pattern_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_pattern_box.add_child(pattern_row)
		var patterns := ButtonGroup.new()
		for texture in Content.textures():
			var button := IconButton.make(StringName("texture_%s" % texture.id), texture.hint, "", texture.display_name, 66.0)
			button.toggle_mode = true
			button.button_group = patterns
			button.pressed.connect(func() -> void: context.set_spatula_texture(texture.id))
			pattern_row.add_child(button)
			_patterns[texture.id] = button
		add_child(Shelves.divider())
		var size_box := Shelves.section("Size")
		size_box.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(size_box)
		var size_row := HBoxContainer.new()
		size_row.add_theme_constant_override("separation", 4)
		size_box.add_child(size_row)
		var sizes := ButtonGroup.new()
		sizes.allow_unpress = true
		for i in range(3):
			var button := Shelves.pill(["Small", "Medium", "Large"][i], "Size %d  (%d)" % [i + 1, i + 1], sizes)
			button.pressed.connect(func() -> void: context.set_spatula_size(SpatulaTool.PRESETS[context.spatula_mode][i]))
			size_row.add_child(button)
			_sizes.append(button)
		var size_line: Array = _slider_line(size_box, SpatulaTool.MIN_RADIUS, SpatulaTool.MAX_RADIUS, "Fine-tune the size  ( [ and ], or Ctrl + wheel )")
		_size = size_line[0]
		_size_label = size_line[1]
		_size.value_changed.connect(func(value: float) -> void:
			if not _updating:
				context.set_spatula_size(value))
		_strength_box = VBoxContainer.new()
		(_strength_box as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		_strength_box.add_theme_constant_override("separation", 10)
		add_child(_strength_box)
		_strength_title = UiTheme.caption("")
		_strength_box.add_child(_strength_title)
		var strength_line: Array = _slider_line(_strength_box, 0.0, 1.0, "More or less  ( , and . or Shift + wheel )")
		_strength = strength_line[0]
		_strength_label = strength_line[1]
		_strength.value_changed.connect(func(value: float) -> void:
			if not _updating:
				context.set_spatula_strength(value))
		add_child(Shelves.divider())
		_hint = Shelves.hint("")
		_hint.custom_minimum_size.x = 216.0
		add_child(_hint)
		context.spatula_changed.connect(_refresh)
		_refresh()

	func _slider_line(box: Control, low: float, high: float, tip_text: String) -> Array:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		var slider := HSlider.new()
		slider.min_value = low
		slider.max_value = high
		slider.step = 0.001
		slider.custom_minimum_size = Vector2(128.0, 24.0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		slider.tooltip_text = tip_text
		row.add_child(slider)
		var label := UiTheme.caption("")
		label.custom_minimum_size.x = 54.0
		row.add_child(label)
		return [slider, label]

	func _refresh() -> void:
		var mode: int = context.spatula_mode
		_updating = true
		_modes[mode].button_pressed = true
		_pattern_box.visible = mode == SpatulaTool.Mode.TEXTURE
		if _patterns.has(context.spatula_texture):
			(_patterns[context.spatula_texture] as Button).button_pressed = true
		var radius: float = context.spatula_sizes[mode]
		for i in range(3):
			_sizes[i].button_pressed = absf(radius - SpatulaTool.PRESETS[mode][i]) < 0.002
		_size.value = radius
		_size_label.text = "%.1f cm" % (radius * 20.0)
		_strength_box.visible = mode != SpatulaTool.Mode.SMOOTH
		_strength_title.text = STRENGTH_NAMES[mode]
		_strength.value = context.spatula_strengths[mode]
		_strength_label.text = "%d%%" % roundi(context.spatula_strengths[mode] * 100.0)
		_hint.text = HINTS[mode]
		_updating = false


## Edible glitter: brush size, how rich the shimmer gets, and brushing it off.
class DustShelf extends HBoxContainer:
	var context: EditorContext
	var _sizes: Array[Button] = []
	var _strengths: Array[Button] = []
	var _kinds: Array[Button] = []
	var _erase: Button

	func setup(new_context: EditorContext) -> void:
		context = new_context
		add_theme_constant_override("separation", 14)
		var size_box := Shelves.section("Brush")
		add_child(size_box)
		var size_row := HBoxContainer.new()
		size_row.add_theme_constant_override("separation", 4)
		size_box.add_child(size_row)
		var size_group := ButtonGroup.new()
		for i in range(3):
			var button := Shelves.pill(DustTool.SIZE_NAMES[i], "Brush %d cm across  (%d)" % [roundi(DustTool.SIZES[i] * 20.0), i + 1], size_group)
			button.pressed.connect(func() -> void: context.set_dust(i, context.dust_strength_index, context.dust_erase))
			size_row.add_child(button)
			_sizes.append(button)
		add_child(Shelves.divider())
		var kind_box := Shelves.section("Glitter")
		add_child(kind_box)
		var kind_row := HBoxContainer.new()
		kind_row.add_theme_constant_override("separation", 4)
		kind_box.add_child(kind_row)
		var kind_group := ButtonGroup.new()
		var kind_hints: Array[String] = ["Fine edible glitter", "Big, flat flakes that flash", "Tiny edible stars", "Fairy dust: fine flakes in every colour, over the one you picked"]
		for i in range(4):
			var button := Shelves.pill(DustTool.KIND_NAMES[i], kind_hints[i], kind_group)
			button.pressed.connect(func() -> void: context.set_dust_kind(i))
			kind_row.add_child(button)
			_kinds.append(button)
		add_child(Shelves.divider())
		var strength_box := Shelves.section("How much")
		add_child(strength_box)
		var strength_row := HBoxContainer.new()
		strength_row.add_theme_constant_override("separation", 4)
		strength_box.add_child(strength_row)
		var strength_group := ButtonGroup.new()
		var hints: Array[String] = ["A few sparkles here and there", "A good sprinkling", "Glitter all over"]
		for i in range(3):
			var button := Shelves.pill(DustTool.STRENGTH_NAMES[i], hints[i], strength_group)
			button.pressed.connect(func() -> void: context.set_dust(context.dust_size_index, i, false))
			strength_row.add_child(button)
			_strengths.append(button)
		_erase = Shelves.pill("Brush off", "Brush the glitter away again", strength_group)
		_erase.pressed.connect(func() -> void: context.set_dust(context.dust_size_index, context.dust_strength_index, true))
		strength_row.add_child(_erase)
		add_child(Shelves.divider())
		add_child(Shelves.hint("Pick a colour, then brush over the\ncake: the longer, the more sparkle."))
		context.dust_changed.connect(_refresh)
		_refresh()

	func _refresh() -> void:
		for i in range(_sizes.size()):
			_sizes[i].button_pressed = i == context.dust_size_index
		for i in range(_strengths.size()):
			_strengths[i].button_pressed = not context.dust_erase and i == context.dust_strength_index
		for i in range(_kinds.size()):
			_kinds[i].button_pressed = i == context.dust_kind
		_erase.button_pressed = context.dust_erase


## Tiers: width, height, add and remove.
class TierShelf extends HBoxContainer:
	var context: EditorContext
	var tool: TierTool
	var _width_buttons: Dictionary = {}
	var _height_buttons: Dictionary = {}
	var _shape_buttons: Dictionary = {}
	var _stand_name: Button
	var _flavour_name: Button
	var _remove: Button

	func setup(new_context: EditorContext, tier_tool: TierTool) -> void:
		context = new_context
		tool = tier_tool
		add_theme_constant_override("separation", 14)
		var shape_box := Shelves.section("Shape")
		var shape_row := HBoxContainer.new()
		shape_row.add_theme_constant_override("separation", 4)
		shape_box.add_child(shape_row)
		var shape_group := ButtonGroup.new()
		for shape_id in TierOutline.SHAPES:
			var button := Shelves.pill(String(shape_id).capitalize(), "Make the selected tier %s; what is on it moves along" % shape_id, shape_group)
			button.pressed.connect(tool.set_shape.bind(shape_id))
			shape_row.add_child(button)
			_shape_buttons[shape_id] = button
		add_child(shape_box)
		var width_box := Shelves.section("Width")
		var height_box := Shelves.section("Height")
		var width_row := HBoxContainer.new()
		var height_row := HBoxContainer.new()
		width_row.add_theme_constant_override("separation", 4)
		height_row.add_theme_constant_override("separation", 4)
		width_box.add_child(width_row)
		height_box.add_child(height_row)
		var width_group := ButtonGroup.new()
		var height_group := ButtonGroup.new()
		for res in Content.tier_presets():
			var preset: TierPreset = res as TierPreset
			if preset == null:
				continue
			var value: float = preset.value
			if preset.kind == TierPreset.Kind.WIDTH:
				var button := Shelves.pill(preset.display_name, preset.describe(), width_group)
				button.pressed.connect(func() -> void: tool.set_width(value))
				width_row.add_child(button)
				_width_buttons[value] = button
			else:
				var button := Shelves.pill(preset.display_name, preset.describe(), height_group)
				button.pressed.connect(func() -> void: tool.set_height(value))
				height_row.add_child(button)
				_height_buttons[value] = button
		add_child(width_box)
		add_child(height_box)
		add_child(Shelves.divider())
		var actions := Shelves.section("Tiers")
		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 4)
		actions.add_child(action_row)
		var add_button := Shelves.pill("+ Add on top", "Add a smaller tier on top")
		add_button.pressed.connect(tool.add_tier)
		action_row.add_child(add_button)
		_remove = Shelves.pill("Remove", "Take away the selected tier (you can undo it)")
		_remove.pressed.connect(tool.remove_selected)
		action_row.add_child(_remove)
		add_child(actions)
		add_child(Shelves.divider())
		_flavour_name = _add_stepper("Cake flavour", "flavour", 118.0, _step_flavour)
		_flavour_name.name = "Flavour"
		add_child(Shelves.divider())
		_stand_name = _add_stepper("Cake stand", "stand", 156.0, _step_stand)
		context.model.stand_changed.connect(_refresh)
		context.tier_selection_changed.connect(func(_id: int) -> void: _refresh())
		context.model.tiers_changed.connect(_refresh)
		context.model.reset.connect(_refresh)
		_refresh()

	## ‹ name ›: one thing after another.
	func _add_stepper(title: String, what: String, wide: float, step: Callable) -> Button:
		var box := Shelves.section(title)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		box.add_child(row)
		var back := Shelves.pill("‹", "The %s before" % what)
		back.name = "Before_%s" % what
		back.pressed.connect(step.bind(-1))
		var middle := Shelves.pill("", "")
		middle.custom_minimum_size.x = wide
		middle.pressed.connect(step.bind(1))
		var next := Shelves.pill("›", "The next %s" % what)
		next.name = "Next_%s" % what
		next.pressed.connect(step.bind(1))
		for button: Button in [back, middle, next]:
			row.add_child(button)
		add_child(box)
		return middle

	## Plain sponge, then every recipe: Sandbox knows them all.
	func _step_flavour(by: int) -> void:
		var tier: TierData = tool.selected_tier()
		if tier == null:
			return
		var all: Array[Resource] = [null]
		all.append_array(StoryContent.all(&"recipes"))
		var at: int = maxi(all.find(StoryContent.recipe(tier.flavour)), 0)
		tool.set_flavour(all[posmod(at + by, all.size())] as RecipeDefinition)

	func _step_stand(by: int) -> void:
		var stands: Array[StandDefinition] = Content.stands()
		var at: int = stands.find(Content.stand(context.model.stand_id))
		tool.set_stand(stands[posmod(at + by, stands.size())].id)

	func _refresh() -> void:
		var tier: TierData = context.model.tier_by_id(context.selected_tier_id)
		var stand: StandDefinition = Content.stand(context.model.stand_id)
		_stand_name.text = stand.display_name
		_stand_name.tooltip_text = stand.description
		var recipe: RecipeDefinition = StoryContent.recipe(tier.flavour) if tier != null else null
		_flavour_name.text = recipe.short_name if recipe != null else "Plain"
		_flavour_name.tooltip_text = "What is under the frosting. You see it on a semi-naked tier"
		for shape_id: StringName in _shape_buttons:
			(_shape_buttons[shape_id] as Button).set_pressed_no_signal(tier != null and tier.shape_id == shape_id)
		for value: float in _width_buttons:
			(_width_buttons[value] as Button).button_pressed = tier != null and is_equal_approx(tier.radius, value)
		for value: float in _height_buttons:
			(_height_buttons[value] as Button).button_pressed = tier != null and is_equal_approx(tier.height, value)
		_remove.disabled = context.model.tiers.size() <= 1


## Decorations: category tabs over the items in that category, sizes, and
## the words for a topper sign.
class DecorationShelf extends HBoxContainer:
	var context: EditorContext
	var _tabs: Dictionary = {}
	var _cards: Dictionary = {}
	var _items: CardStrip
	## Asked to picture a tab's decorations first when it is opened.
	var thumbnails: ThumbnailRenderer:
		set(value):
			thumbnails = value
			thumbnails.rendered_colored.connect(func(definition: DecorationDefinition, texture: Texture2D) -> void: (_cards[definition.id] as TipCard).thumbnail = texture)
			_recolor()
	## The colour each real-colour picture was last asked for in.
	var _pictured: Dictionary = {}
	var _category: StringName = &""
	var _size_buttons: Array[Button] = []
	var _hint: Label
	var _nothing: Label
	## What the Favourites tab shows, as it was when it was opened.
	var _mine: Array[StringName] = []
	var _words: VBoxContainer
	var _text: LineEdit
	var _size_slider: HSlider
	var _size_label: Label

	func setup(new_context: EditorContext) -> void:
		context = new_context
		add_theme_constant_override("separation", 14)
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 6)
		add_child(left)
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 4)
		left.add_child(tabs)
		var tab_group := ButtonGroup.new()
		for entry: Array in [[&"mine", "Favourites"]] + DecorationDefinition.CATEGORIES:
			var category: StringName = entry[0]
			var tab := Shelves.pill(entry[1], "", tab_group)
			tab.custom_minimum_size = Vector2(0.0, 34.0)
			tab.add_theme_font_size_override("font_size", 15)
			tab.pressed.connect(func() -> void: _show_category(category))
			tabs.add_child(tab)
			_tabs[category] = tab
		var space := Control.new()
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(space)
		var arrange := Shelves.pill("Move placed ones", "Pick up, turn, lean, resize or remove what is already on the cake, piping too  (M)")
		arrange.custom_minimum_size = Vector2(0.0, 34.0)
		arrange.add_theme_font_size_override("font_size", 15)
		arrange.add_theme_stylebox_override("normal", UiTheme.button_style(UiTheme.PANEL_SOLID, UiTheme.PANEL_BORDER))
		arrange.pressed.connect(func() -> void: context.tool_requested.emit(&"arrange"))
		tabs.add_child(arrange)
		_items = CardStrip.new(8)
		_items.custom_minimum_size.y = 112.0
		left.add_child(_items)
		_nothing = Shelves.hint("Nothing here yet. Point at any decoration and click its heart to keep it here.")
		_nothing.custom_minimum_size.y = 112.0
		_nothing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_nothing.visible = false
		left.add_child(_nothing)
		var card_group := ButtonGroup.new()
		for res in Content.decorations():
			var definition := res as DecorationDefinition
			var card := TipCard.make_for(definition)
			card.button_group = card_group
			card.color = context.decoration_color(definition)
			card.pressed.connect(func() -> void: context.set_decoration(definition))
			card.set_meta("category", definition.category)
			card.set_meta("id", definition.id)
			card.liked = context.favourites.likes_piece(definition.id)
			card.heart_pressed.connect(func() -> void: context.favourites.toggle_piece(definition.id))
			_items.add_card(card)
			_cards[definition.id] = card
		add_child(Shelves.divider())
		var sizes := Shelves.section("Size")
		add_child(sizes)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		sizes.add_child(row)
		var size_group := ButtonGroup.new()
		for i in range(3):
			var button := Shelves.pill(str(i + 1), "Size (%d)" % (i + 1), size_group)
			button.pressed.connect(func() -> void: context.set_decoration_size_index(i))
			row.add_child(button)
			_size_buttons.append(button)
		var fine := HBoxContainer.new()
		fine.add_theme_constant_override("separation", 8)
		sizes.add_child(fine)
		_size_slider = HSlider.new()
		_size_slider.custom_minimum_size = Vector2(150.0, 22.0)
		_size_slider.min_value = PieceMoves.MIN_SIZE
		_size_slider.max_value = PieceMoves.MAX_SIZE
		_size_slider.step = 0.01
		_size_slider.focus_mode = Control.FOCUS_NONE
		_size_slider.tooltip_text = "Any size in between  ( [  ]  or Ctrl + wheel)"
		_size_slider.value_changed.connect(func(value: float) -> void: context.set_decoration_size(context.decoration as DecorationDefinition, value))
		fine.add_child(_size_slider)
		_size_label = UiTheme.caption("", false, 15)
		_size_label.custom_minimum_size = Vector2(48.0, 0.0)
		fine.add_child(_size_label)
		_hint = UiTheme.caption("", true, 14)
		_hint.custom_minimum_size = Vector2(230.0, 0.0)
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sizes.add_child(_hint)
		_words = Shelves.section("Words")
		_text = LineEdit.new()
		_text.text = context.decoration_text
		_text.max_length = 32
		_text.custom_minimum_size = Vector2(220.0, 38.0)
		_text.placeholder_text = "Happy Birthday!"
		_text.text_changed.connect(func(value: String) -> void: context.decoration_text = value)
		# Typing must not trigger shortcuts (B, C, T...); Enter or Esc gives
		# the keys back to the cake.
		_text.text_submitted.connect(func(_value: String) -> void: _text.release_focus())
		_words.add_child(_text)
		add_child(_words)
		context.favourites.changed.connect(func() -> void:
			for card: TipCard in _cards.values():
				card.liked = context.favourites.likes_piece(card.get_meta("id")))
		context.unlocks.changed.connect(_on_unlocks)
		context.decoration_changed.connect(func(_d: Resource) -> void: _refresh())
		context.decoration_size_changed.connect(func(_i: int) -> void: _refresh())
		context.color_changed.connect(func(_c: Color) -> void: _recolor())
		context.mix_changed.connect(func(_m: PackedColorArray) -> void: _recolor())
		if context.decoration == null and not Content.decorations().is_empty():
			context.set_decoration(Content.decorations()[0])
		_refresh()

	func set_thumbnail(key: Resource, texture: Texture2D) -> void:
		var definition := key as DecorationDefinition
		if definition != null and _cards.has(definition.id) and not definition.has_starting_color():
			(_cards[definition.id] as TipCard).thumbnail = texture

	func _recolor() -> void:
		for id: StringName in _cards:
			var definition := Content.decoration(id) as DecorationDefinition
			var color: Color = context.decoration_color(definition)
			(_cards[id] as TipCard).color = color
			if thumbnails != null and definition.has_starting_color() and _pictured.get(id) != color:
				_pictured[id] = color
				thumbnails.render_colored(definition, color)

	func _has(id: StringName) -> bool:
		return context.unlocks.allows(&"decorations", id)

	## Shows what is unlocked, and only the tabs with something on them.
	func _on_unlocks() -> void:
		var all: bool = context.unlocks.everything
		var first: StringName = &""
		for category: StringName in _tabs:
			var some: bool = category != &"mine" and Content.decorations().any(func(each: Resource) -> bool: return each.get("category") == category and _has(each.get("id")))
			(_tabs[category] as Control).visible = all or some
			if some and first == &"":
				first = category
		for card: TipCard in _cards.values():
			card.has_heart = all
		_show_category(_category if all else first)

	func _show_category(category: StringName) -> void:
		_category = category
		if thumbnails != null:
			thumbnails.hurry(category)
		(_tabs[category] as Button).button_pressed = true
		_mine = context.favourites.pieces_to_show()
		_items.visible = category != &"mine" or not _mine.is_empty()
		_nothing.visible = not _items.visible
		if category == &"mine":
			_items.set_filter(func(card: Control) -> bool: return _mine.has(card.get_meta("id")))
			return
		_items.set_filter(func(card: Control) -> bool: return card.get_meta("category") == category and _has(card.get_meta("id")))
		var current := context.decoration as DecorationDefinition
		if current == null or current.category != category or not _has(current.id):
			for res in Content.decorations():
				if (res as DecorationDefinition).category == category and _has((res as DecorationDefinition).id):
					context.set_decoration(res)
					break

	func _refresh() -> void:
		var definition := context.decoration as DecorationDefinition
		if definition == null:
			return
		if definition.category != _category and not (_category == &"mine" and _mine.has(definition.id)):
			_show_category(definition.category)
		(_cards[definition.id] as TipCard).button_pressed = true
		_items.reveal(_cards[definition.id])
		for i in range(_size_buttons.size()):
			_size_buttons[i].text = definition.preset_name(i)
			_size_buttons[i].button_pressed = i == context.decoration_size_index and is_equal_approx(context.decoration_fine_size, 1.0)
		_size_slider.set_value_no_signal(context.decoration_size(definition))
		_size_label.text = "%d%%" % roundi(context.decoration_size(definition) * 100.0)
		match definition.placement:
			DecorationDefinition.Placement.SCATTER:
				_hint.text = "Hold and move to sprinkle."
			DecorationDefinition.Placement.LINE:
				_hint.text = "Click for one, drag for a string."
			DecorationDefinition.Placement.RIM:
				_hint.text = "Drag along the top edge of a tier. Spin the cake to go all the way round."
			DecorationDefinition.Placement.BAND:
				_hint.text = "Drag round the side of a tier, or click to wrap it all the way round."
			DecorationDefinition.Placement.CLUSTER:
				_hint.text = "Drag to build a bank of them, or click for one bunch."
			_:
				_hint.text = "Click to place; turn it with Shift + wheel." + (" Goes on top of a tier." if definition.top_only else "")
		if definition.color_mode == DecorationDefinition.ColorMode.FIXED:
			_hint.text += " Comes in its own colours."
		elif definition.color_mode == DecorationDefinition.ColorMode.MIX:
			_hint.text += " Comes mixed; pick a Mix to change it."
		_words.visible = definition.uses_text()


## Arrange: what is chosen, and everything that can be done with it. With
## nothing chosen it says how to start.
class ArrangeShelf extends HBoxContainer:
	var context: EditorContext
	var tool: ArrangeTool
	var _empty: HBoxContainer
	var _full: HBoxContainer
	var _card: TipCard
	var _count: Label
	var _size_label: Label
	var _size_box: VBoxContainer
	var _straighten: Button
	var _set: Button
	var _words: VBoxContainer
	var _text: LineEdit
	var _pictures: Dictionary = {}

	func setup(new_context: EditorContext, new_tool: ArrangeTool) -> void:
		context = new_context
		tool = new_tool
		custom_minimum_size = Vector2(0.0, 112.0)
		_build_empty()
		_build_full()
		tool.selection_changed.connect(_refresh)
		tool.edited.connect(_refresh_numbers)
		context.model.decoration_added.connect(func(_d: DecorationData) -> void: _refresh_empty.call_deferred())
		context.model.stroke_added.connect(func(_s: StrokeData) -> void: _refresh_empty.call_deferred())
		context.model.reset.connect(func() -> void: _refresh_empty.call_deferred())
		_refresh()

	func set_thumbnail(key: Resource, texture: Texture2D) -> void:
		if key is DecorationDefinition:
			_pictures[(key as DecorationDefinition).id] = texture

	var _empty_title: Label
	var _empty_text: Label
	var _all: Button
	var _all_piping: Button

	func _build_empty() -> void:
		_empty = HBoxContainer.new()
		_empty.add_theme_constant_override("separation", 22)
		add_child(_empty)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_empty.add_child(words)
		_empty_title = UiTheme.caption("", false, 20)
		_empty_title.add_theme_font_override("font", UiTheme.font(true))
		words.add_child(_empty_title)
		_empty_text = UiTheme.caption("", true, 16)
		words.add_child(_empty_text)
		_all_piping = _pill("All piping", "Every line, shell and rose piped on the cake")
		_all_piping.pressed.connect(func() -> void: tool.select_strokes(context.model.strokes.map(func(stroke: StrokeData) -> int: return stroke.id)))
		_all_piping.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_all = _pill("All decorations", "Every decoration on the cake  (Ctrl+A)")
		_all.pressed.connect(tool.select_all)
		_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_empty.add_child(_all)
		_empty.add_child(_all_piping)
		var add := _pill("Add decorations", "Back to placing new ones  (V)")
		add.pressed.connect(func() -> void: context.tool_requested.emit(&"decorate"))
		add.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_empty.add_child(add)

	func _build_full() -> void:
		_full = HBoxContainer.new()
		_full.add_theme_constant_override("separation", 16)
		add_child(_full)
		var who := VBoxContainer.new()
		who.add_theme_constant_override("separation", 0)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		_full.add_child(who)
		_card = TipCard.new()
		_card.custom_minimum_size = Vector2(120.0, 92.0)
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		who.add_child(_card)
		_count = UiTheme.caption("", true, 13)
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		who.add_child(_count)
		_full.add_child(Shelves.divider())
		var turn := Shelves.section("Turn")
		turn.alignment = BoxContainer.ALIGNMENT_CENTER
		_full.add_child(turn)
		var turns := HBoxContainer.new()
		turns.add_theme_constant_override("separation", 4)
		turn.add_child(turns)
		var left := IconButton.make(&"undo", "Turn left  ( , )", "", "", 42.0)
		left.pressed.connect(func() -> void: tool.turn_by(ArrangeTool.TURN_STEP))
		turns.add_child(left)
		var right := IconButton.make(&"redo", "Turn right  ( . )", "", "", 42.0)
		right.pressed.connect(func() -> void: tool.turn_by(-ArrangeTool.TURN_STEP))
		turns.add_child(right)
		_straighten = _pill("Straighten", "Level and facing you")
		_straighten.pressed.connect(tool.straighten)
		turns.add_child(_straighten)
		_size_box = Shelves.section("Size")
		_size_box.alignment = BoxContainer.ALIGNMENT_CENTER
		_full.add_child(_size_box)
		var sizes := HBoxContainer.new()
		sizes.add_theme_constant_override("separation", 2)
		_size_box.add_child(sizes)
		var smaller := IconButton.make(&"minus", "Smaller  ( [ )", "", "", 42.0)
		smaller.pressed.connect(func() -> void: tool.resize_by(1.0 / ArrangeTool.SIZE_STEP))
		sizes.add_child(smaller)
		_size_label = UiTheme.caption("", false, 17)
		_size_label.custom_minimum_size = Vector2(56.0, 0.0)
		_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sizes.add_child(_size_label)
		var bigger := IconButton.make(&"plus", "Bigger  ( ] )", "", "", 42.0)
		bigger.pressed.connect(func() -> void: tool.resize_by(ArrangeTool.SIZE_STEP))
		sizes.add_child(bigger)
		_full.add_child(Shelves.divider())
		var actions := Shelves.section("Piece")
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		_full.add_child(actions)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		actions.add_child(row)
		var copy := _pill("Copy", "Put another one beside it  (Ctrl+D)")
		copy.pressed.connect(tool.duplicate_selected)
		row.add_child(copy)
		_set = _pill("Whole set", "Take everything placed along with it  (or double-click it)")
		_set.pressed.connect(tool.select_set)
		row.add_child(_set)
		var remove := _pill("Remove", "Take it off the cake  (Delete)")
		remove.set_meta("silent", true)
		remove.pressed.connect(tool.remove_selected)
		row.add_child(remove)
		_full.tooltip_text = "Drag to move. Shift-click chooses more."
		_words = Shelves.section("Words")
		_words.alignment = BoxContainer.ALIGNMENT_CENTER
		_full.add_child(_words)
		_text = LineEdit.new()
		_text.max_length = 32
		_text.custom_minimum_size = Vector2(200.0, 38.0)
		_text.text_changed.connect(func(value: String) -> void: tool.set_text(value))
		_text.text_submitted.connect(func(_value: String) -> void: _text.release_focus())
		_words.add_child(_text)

	## A quiet button with a visible edge.
	func _pill(text: String, hint: String) -> Button:
		var button := Shelves.pill(text, hint)
		button.add_theme_stylebox_override("normal", UiTheme.button_style(UiTheme.PANEL_SOLID, UiTheme.PANEL_BORDER))
		return button

	func _refresh_empty() -> void:
		var bare: bool = context.model.item_count() == 0
		_empty_title.text = "Nothing on the cake to arrange yet" if bare else "Click a decoration or some piping to pick it up"
		_empty_text.text = "Pipe or decorate first, then come back to change it." if bare else "Drag it anywhere on the cake, even onto other pieces. Double-click takes a whole string or set."
		_all.visible = not context.model.decorations.is_empty()
		_all_piping.visible = not context.model.strokes.is_empty()

	func _refresh() -> void:
		var pieces: Array[DecorationData] = tool.selection()
		_empty.visible = not tool.has_selection()
		_full.visible = tool.has_selection()
		_refresh_empty()
		if tool.has_piping():
			_refresh_piping()
			return
		_card.tip = null
		if pieces.is_empty():
			if _text.has_focus():
				_text.release_focus()
			return
		var definition := Content.decoration(pieces[0].def_id) as DecorationDefinition
		var same: bool = true
		var words: bool = false
		for piece in pieces:
			same = same and piece.def_id == pieces[0].def_id
			words = words or (Content.decoration(piece.def_id) as DecorationDefinition).uses_text()
		_card.title = definition.display_name if same else "Mixed pieces"
		_card.thumbnail = _pictures.get(definition.id)
		_card.tint_thumbnail = TipCard.make_tint(definition)
		_count.visible = pieces.size() > 1
		_count.text = "%d pieces" % pieces.size()
		_set.visible = tool.has_more_in_set()
		_straighten.visible = pieces.any(func(piece: DecorationData) -> bool: return not PieceMoves.goes_round(Content.decoration(piece.def_id)))
		_words.visible = words
		if words and not _text.has_focus():
			for piece in pieces:
				if (Content.decoration(piece.def_id) as DecorationDefinition).uses_text():
					_text.text = piece.text
					break
		_refresh_numbers()

	func _refresh_piping() -> void:
		var lines: Array[StrokeData] = tool.strokes.selection()
		if lines.is_empty():
			return
		var how: TechniqueDefinition = Content.technique(lines[0].technique_id)
		var same: bool = lines.all(func(stroke: StrokeData) -> bool: return stroke.technique_id == lines[0].technique_id and stroke.tip_id == lines[0].tip_id)
		_card.thumbnail = null
		_card.tint_thumbnail = false
		_card.tip = Content.tip(lines[0].tip_id)
		_card.title = "Piping" if not same or how == null else how.display_name
		_count.visible = lines.size() > 1
		_count.text = "%d strokes" % lines.size()
		_set.visible = tool.has_more_in_set()
		_straighten.visible = false
		_words.visible = false
		_refresh_numbers()

	func _refresh_numbers() -> void:
		if tool.has_piping():
			var lines: Array[StrokeData] = tool.strokes.selection()
			if not lines.is_empty():
				_card.color = lines[0].color
				_card.queue_redraw()
			_size_label.text = "%d%%" % roundi(tool.shown_size() * 100.0)
			_size_box.modulate.a = 1.0
			return
		var pieces: Array[DecorationData] = tool.selection()
		if pieces.is_empty():
			return
		_card.color = pieces[0].color
		_size_label.text = "%d%%" % roundi(tool.shown_size() * 100.0)
		_size_box.modulate.a = 1.0 if tool.can_resize() else 0.4
