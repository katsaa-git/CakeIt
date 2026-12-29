class_name EditorContext
extends RefCounted
## Shared state for the decorating tools and the interface: the cake, the
## undo history, the scene helpers, and the player's current choices (tip,
## size, colour, active tool). Tools and UI talk through this instead of
## holding references to each other.

## Something on screen (a shelf button) asks for another tool.
signal tool_requested(tool_id: StringName)
signal tool_changed(tool_id: StringName)
signal tip_changed(tip: TipDefinition)
signal technique_changed(technique: TechniqueDefinition)
signal spacing_changed(spacing: float)
## Free, guided or full ring (PipingGuides.Mode).
signal guide_changed(mode: int)
## The line's course (straight, swags, waves), how many, how deep, or whether
## what is piped repeats round the cake.
signal route_changed
signal size_changed(size: float, preset_index: int)
signal color_changed(color: Color)
signal decoration_changed(definition: Resource)
signal message(text: String)
signal tier_selection_changed(tier_id: int)
signal coat_style_changed(id: StringName)
signal decoration_size_changed(index: int)
## A colour mix was picked in the palette (empty = none).
signal mix_changed(colors: PackedColorArray)
## The two-tone bag was switched on or off, or its second colour changed.
signal stripe_changed(on: bool, color: Color)
## Which colour the palette is setting: 0 the main colour, 1 the stripe.
signal color_slot_changed(slot: int)
## The dust brush's size, strength or eraser changed.
signal dust_changed
## The spatula's mode, size, strength or pattern changed.
signal spatula_changed

var model: CakeModel
var commands: CommandStack
var view: CakeView
var picker: CakePicker
var camera: OrbitCamera
var turntable: Turntable

var tool_id: StringName = &"pipe"
## What is on the shelves (everything, except in Story mode).
var unlocks := Unlocks.new()
## Hearts and what was used last.
var favourites := Favourites.new()
## The ready-made looks Tab goes through (set by the shelf; empty while every
## tip and technique is shown, when Tab goes through the tips).
var looks_at_hand: Array[PipingLook] = []
var tip: TipDefinition
## What is done with the tip (null for retired tips: just the tip itself).
var technique: TechniqueDefinition
## How far apart shells, dots and waves fall: 1 = normal.
var spacing: float = 1.0
var guide: int = PipingGuides.Mode.GUIDED
var route := PipingGuides.Route.new()
## True: whatever is piped by hand appears `route.count` times round the cake.
var repeat_around: bool = false
## Current tip radius in game units.
var size: float = 0.06
## 0..2 for a named preset, -1 after fine-tuning.
var size_index: int = 1
var color: Color = Color(1.0, 0.97, 0.92)
var decoration: Resource
## True while the mouse is over an interface panel.
var pointer_over_ui: bool = false
## The tier picked with the tier tool (0 = none).
var selected_tier_id: int = 0
## Coat tool: what the next coat is (see CoatStyle).
var coat_style: StringName = CoatStyle.DEFAULT
## Decorations: the chosen size preset (0..2) and the words for topper signs.
var decoration_size_index: int = 1
## Fine-tuning on top of the preset (1 = exactly the preset).
var decoration_fine_size: float = 1.0
## Extra turn for the next pieces, chosen by the player (radians).
var decoration_turn: float = 0.0
var decoration_text: String = "Happy Birthday!"
## Finish of the picked colour: 0 plain, 1 metallic (metallic swatches).
var shine: float = 0.0
## Decorations with a starting colour of their own keep it until a colour is
## picked with the Decorations tool in hand.
var own_colors: bool = true
## A colour mix picked for decorations (empty = just the one colour).
var mix := PackedColorArray()
var mix_name: String = ""
## Colours in the piping bag (1 to 3), and the second and third.
var bag_colors: int = 1
var two_tone: bool:
	get:
		return bag_colors >= 2
var stripe_color_2: Color = Color(0.72, 0.86, 0.78)
var stripe_color: Color = Color(1.0, 0.97, 0.93)
## 0: the palette sets the main colour; 1 or 2: the second or third.
var color_slot: int = 0
## Dust brush: size and strength presets (0..2) and whether it brushes off.
var dust_size_index: int = 1
var dust_strength_index: int = 1
var dust_erase: bool = false
## What the glitter is made of (ShimmerMask.Kind).
var dust_kind: int = 0
## The spatula: what it does (SpatulaTool.Mode), and its size, strength (0..1)
## in each mode, and the pattern it combs.
var spatula_mode: int = 0
var spatula_sizes := PackedFloat32Array([0.15, 0.24, 0.32, 0.4])
var spatula_strengths := PackedFloat32Array([0.5, 0.6, 0.7, 1.0])
var spatula_texture: StringName = &"lines"


func set_tool(id: StringName) -> void:
	if id == tool_id:
		return
	tool_id = id
	tool_changed.emit(id)


func set_tip(new_tip: TipDefinition) -> void:
	if new_tip == null:
		return
	tip = new_tip
	# Keep the technique if this tip can do it too.
	var fits: bool = technique != null and technique.suits(tip) and not tip.retired
	if not fits:
		technique = Content.technique(tip.default_technique) if not tip.retired else null
	tip_changed.emit(tip)
	if not fits:
		technique_changed.emit(technique)
	# Keep the same named size (Small/Medium/Large) on the new tip.
	set_size_index(size_index if size_index >= 0 else 1)


## Next thing to pipe: the next look on the shelf, or the next tip.
func cycle_tip(step: int) -> void:
	if not looks_at_hand.is_empty():
		var now: PipingLook = PipingLook.of(self)
		var at: int = -1 if step > 0 else 0
		for i in range(looks_at_hand.size()):
			if now != null and looks_at_hand[i].key() == now.key():
				at = i
		looks_at_hand[posmod(at + step, looks_at_hand.size())].apply(self)
		return
	var tips: Array[TipDefinition] = Content.shelf_tips()
	if tips.is_empty():
		return
	var index: int = tips.find(tip)
	set_tip(tips[posmod(index + step, tips.size())])


func set_technique(new_technique: TechniqueDefinition) -> void:
	if new_technique == null or not new_technique.suits(tip) or tip.retired:
		return
	technique = new_technique
	technique_changed.emit(technique)


func cycle_technique(step: int) -> void:
	var fitting: Array[TechniqueDefinition] = Content.techniques_for(tip)
	if not fitting.is_empty() and not tip.retired:
		set_technique(fitting[posmod(fitting.find(technique) + step, fitting.size())])


func technique_id() -> StringName:
	return technique.id if technique != null else &""


## The tip and technique put together: what the bag actually pipes.
func recipe() -> TipDefinition:
	return Content.recipe(tip.id, technique_id()) if tip != null else null


## True if spacing means anything for the current choice.
func has_spacing() -> bool:
	return technique.has_spacing(tip) if technique != null else tip != null and tip.stamp != null


func set_spacing(value: float) -> void:
	spacing = snappedf(clampf(value, 0.6, 2.0), 0.01)
	spacing_changed.emit(spacing)


func set_guide(mode: int) -> void:
	guide = posmod(mode, PipingGuides.MODE_NAMES.size())
	guide_changed.emit(guide)


## Chooses a course. Swags and waves need a guiding hand, so they switch free
## piping to guided.
func set_course(course: int) -> void:
	route.course = posmod(course, PipingGuides.COURSE_NAMES.size())
	if route.is_curved() and guide == PipingGuides.Mode.FREE:
		set_guide(PipingGuides.Mode.GUIDED)
	route_changed.emit()


func set_route_count(count: int) -> void:
	route.count = clampi(count, PipingGuides.MIN_COUNT, PipingGuides.MAX_COUNT)
	route_changed.emit()


func set_route_depth(depth: float) -> void:
	route.depth = clampf(depth, 0.1, 0.6)
	route_changed.emit()


func set_repeat_around(on: bool) -> void:
	repeat_around = on
	route_changed.emit()


## How many times a stroke piped by hand appears.
func copies() -> int:
	return route.count if repeat_around and guide != PipingGuides.Mode.RING else 1


func set_size_index(index: int) -> void:
	size_index = clampi(index, 0, 2)
	size = tip.preset_size(size_index) if tip != null else 0.06
	size_changed.emit(size, size_index)


## Fine-tunes the size by a factor (e.g. 1.08 bigger, 0.92 smaller).
func adjust_size(factor: float) -> void:
	var new_size: float = size * factor
	if tip != null:
		new_size = tip.clamp_size(new_size)
	size = new_size
	size_index = -1
	if tip != null:
		for i in range(tip.size_presets.size()):
			if absf(tip.size_presets[i] - size) < 0.0015:
				size_index = i
	size_changed.emit(size, size_index)


## Picks a colour (and its finish: 1 for metallic swatches). While the
## two-tone bag's stripe slot is chosen, this sets the stripe instead.
func set_color(new_color: Color, new_shine: float = 0.0) -> void:
	if color_slot == 1 and tool_id == &"pipe":
		stripe_color = Color(new_color, 1.0)
		stripe_changed.emit(two_tone, stripe_color)
		return
	if color_slot == 2 and tool_id == &"pipe":
		stripe_color_2 = Color(new_color, 1.0)
		stripe_changed.emit(two_tone, stripe_color)
		return
	if tool_id == &"decorate":
		own_colors = false
	color = Color(new_color, 1.0)
	shine = clampf(new_shine, 0.0, 1.0)
	if not mix.is_empty():
		mix = PackedColorArray()
		mix_name = ""
		mix_changed.emit(mix)
	color_changed.emit(color)


## Every decoration in its own starting colour again.
func use_own_colors() -> void:
	own_colors = true
	mix = PackedColorArray()
	mix_name = ""
	mix_changed.emit(mix)
	color_changed.emit(color)


## Whether this decoration comes in its own starting colour just now.
func in_own_color(definition: DecorationDefinition) -> bool:
	return own_colors and mix.is_empty() and definition != null and definition.has_starting_color()


## The colour the next piece of this decoration gets (unless a mix is picked).
func decoration_color(definition: DecorationDefinition) -> Color:
	return definition.starting_color if in_own_color(definition) else color


## Picks a colour mix for decorations (each piece takes one of its colours).
func set_mix(colors: PackedColorArray, mix_title: String = "") -> void:
	own_colors = false
	mix = colors.duplicate()
	mix_name = mix_title
	mix_changed.emit(mix)


## The stripe colour as stored with a stroke (alpha 0 when the bag is plain).
func stripe() -> Color:
	return stripe_color if two_tone else Color(0.0, 0.0, 0.0, 0.0)


## The third colour, the same way.
func stripe2() -> Color:
	return stripe_color_2 if bag_colors >= 3 else Color(0.0, 0.0, 0.0, 0.0)


func set_two_tone(on: bool) -> void:
	set_bag_colors(2 if on else 1)


func set_bag_colors(count: int) -> void:
	bag_colors = clampi(count, 1, 3)
	if color_slot >= bag_colors:
		set_color_slot(0)
	stripe_changed.emit(two_tone, stripe_color)


func set_color_slot(slot: int) -> void:
	color_slot = clampi(slot, 0, 2)
	color_slot_changed.emit(color_slot)


func set_dust_kind(kind: int) -> void:
	dust_kind = clampi(kind, 0, 3)
	dust_erase = false
	dust_changed.emit()


func set_dust(size_index: int, strength_index: int, erase: bool) -> void:
	dust_size_index = clampi(size_index, 0, 2)
	dust_strength_index = clampi(strength_index, 0, 2)
	dust_erase = erase
	dust_changed.emit()


func set_spatula_mode(mode: int) -> void:
	spatula_mode = posmod(mode, spatula_sizes.size())
	spatula_changed.emit()


func set_spatula_size(radius: float) -> void:
	spatula_sizes[spatula_mode] = clampf(radius, SpatulaTool.MIN_RADIUS, SpatulaTool.MAX_RADIUS)
	spatula_changed.emit()


func set_spatula_strength(strength: float) -> void:
	spatula_strengths[spatula_mode] = clampf(strength, 0.0, 1.0)
	spatula_changed.emit()


func set_spatula_texture(id: StringName) -> void:
	spatula_texture = id
	spatula_changed.emit()


func set_decoration(definition: Resource) -> void:
	decoration = definition
	decoration_changed.emit(definition)


func toast(text: String) -> void:
	message.emit(text)


func select_tier(tier_id: int) -> void:
	if tier_id == selected_tier_id:
		return
	selected_tier_id = tier_id
	tier_selection_changed.emit(tier_id)


func set_coat_style(id: StringName) -> void:
	coat_style = id
	coat_style_changed.emit(id)


## Size of the next `definition` placed (1 = its built size).
func decoration_size(definition: DecorationDefinition) -> float:
	return definition.preset_size(decoration_size_index) * decoration_fine_size


func set_decoration_size(definition: DecorationDefinition, value: float) -> void:
	decoration_fine_size = clampf(value, PieceMoves.MIN_SIZE, PieceMoves.MAX_SIZE) / definition.preset_size(decoration_size_index)
	decoration_size_changed.emit(decoration_size_index)


func set_decoration_size_index(index: int) -> void:
	decoration_size_index = clampi(index, 0, 2)
	decoration_fine_size = 1.0
	decoration_size_changed.emit(decoration_size_index)
