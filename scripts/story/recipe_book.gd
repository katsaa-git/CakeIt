class_name RecipeBook
extends Control
## Grandmother's recipe book, lying open: a picture of the cake on the left,
## how it is made on the right, and a paper tab for each recipe she has let us
## have so far. If the customer asked for a cake, the book is open there.

signal picked(id: StringName)
signal turned
## The button for playtesting was pressed (debug builds only).
signal everything_wanted

const SIZE := Vector2(1080.0, 640.0)
const COVER := Color(0.42, 0.25, 0.2)
const PAGE := Color(0.95, 0.91, 0.82)

var recipes: Array[RecipeDefinition] = []
var shown: int = 0

var _asked: StringName = &""
var _who: String = ""
var _view: SubViewport
var _slice: Node3D
var _photo: Control
var _under: Label
var _right: VBoxContainer
var _title: Label
var _about: Label
var _lists: HBoxContainer
var _how: Label
var _note: Label
var _go: Button
var _tabs: VBoxContainer
var _all: Button
## A page on its way over: 0 lies on the right, 1 on the left.
var _turning: float = -1.0
var _back: bool = false
var _tween: Tween


func setup() -> void:
	name = "RecipeBook"
	custom_minimum_size = SIZE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = -SIZE.y * 0.5 + 10.0
	offset_bottom = SIZE.y * 0.5 + 10.0
	_tabs = VBoxContainer.new()
	_tabs.position = Vector2(SIZE.x - 12.0, 46.0)
	_tabs.add_theme_constant_override("separation", 7)
	add_child(_tabs)
	var pages := Pages.new()
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pages)
	_build_left()
	_build_right()
	var leaf := Leaf.new()
	leaf.book = self
	leaf.name = "Leaf"
	leaf.set_anchors_preset(Control.PRESET_FULL_RECT)
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(leaf)
	if OS.is_debug_build():
		_all = PaperSlip.button("Testing: show all cakes")
		_all.name = "AllCakes"
		_all.position = Vector2(82.0, SIZE.y + 14.0)
		_all.pressed.connect(func() -> void: everything_wanted.emit())
		add_child(_all)


func _build_left() -> void:
	_photo = Control.new()
	_photo.position = Vector2(82.0, 84.0)
	_photo.size = Vector2(388.0, 420.0)
	_photo.pivot_offset = _photo.size * 0.5
	_photo.rotation = -0.022
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	var card := Photo.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.add_child(card)
	var box := SubViewportContainer.new()
	box.position = Vector2(18.0, 18.0)
	box.size = Vector2(352.0, 330.0)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(_view)
	_build_studio()
	_under = PaperSlip.write("", 23)
	_under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_under.position = Vector2(18.0, 356.0)
	_under.size = Vector2(352.0, 44.0)
	_photo.add_child(_under)
	# The card and the tape: the tape goes over it.
	var tape := Tape.new()
	tape.set_anchors_preset(Control.PRESET_FULL_RECT)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.add_child(tape)


## Where the slice is photographed: a cloth, a plate, light from the window.
func _build_studio() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.72, 0.66, 0.55)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.93, 0.85)
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.0
	sun.basis = Basis.looking_at(Vector3(0.62, -0.62, -0.5).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.shadow_blur = 3.0
	sun.directional_shadow_max_distance = 12.0
	_view.add_child(sun)
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(16.0, 16.0)
	_view.add_child(Pantry.node(cloth, Materials.standard(Color(0.82, 0.76, 0.64), 0.95)))
	var plate := Pantry.node(Props._lathe([Vector2(0.0, 0.02), Vector2(0.7, 0.02), Vector2(0.76, 0.0), Vector2(0.84, 0.02), Vector2(1.28, 0.13), Vector2(1.31, 0.15), Vector2(1.28, 0.165), Vector2(0.86, 0.07), Vector2(0.0, 0.06)], 72), Props.glaze(Color(0.93, 0.91, 0.86), 0.2))
	plate.scale = Vector3(1.08, 1.0, 1.08)
	_view.add_child(plate)
	var camera := Camera3D.new()
	camera.fov = 26.0
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(-1.5, 2.6, 5.6), Vector3(0.0, 0.62, 0.0))


func _build_right() -> void:
	_right = VBoxContainer.new()
	_right.position = Vector2(600.0, 58.0)
	_right.size = Vector2(400.0, 510.0)
	_right.add_theme_constant_override("separation", 6)
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right)
	_note = PaperSlip.write("", 17, PaperSlip.RED_INK)
	_right.add_child(_note)
	_title = PaperSlip.write("", 29)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_constant_override("line_spacing", -8)
	_right.add_child(_title)
	_right.add_child(_gap(4.0))
	_about = PaperSlip.write("", 17, Color(PaperSlip.INK, 0.8), true)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(_about)
	_lists = HBoxContainer.new()
	_lists.add_theme_constant_override("separation", 26)
	_lists.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(_gap(8.0))
	_right.add_child(_lists)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(space)
	_how = PaperSlip.write("", 17, PaperSlip.RED_INK)
	_how.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_right.add_child(_how)
	_go = PaperSlip.button("Bake this one")
	_go.name = "BakeThis"
	_go.add_theme_font_size_override("font_size", 22)
	_go.size_flags_horizontal = Control.SIZE_SHRINK_END
	_go.pressed.connect(func() -> void:
		if UiMotion.is_open(self):
			UiMotion.pop_out(self)
			picked.emit(recipes[shown].id))
	_right.add_child(_go)


static func _gap(tall: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## For playtesting: every recipe there is, whatever was asked for.
func open_everything() -> void:
	if _turning >= 0.0:
		return
	var everything: Array[RecipeDefinition] = []
	everything.assign(StoryContent.all(&"recipes"))
	show_recipes(everything, &"", _who)


## `asked`: what the customer wants ("" = anything).
func show_recipes(all: Array[RecipeDefinition], asked: StringName, who: String) -> void:
	recipes = all.duplicate()
	_asked = asked
	_who = who
	var there: bool = false
	for each in recipes:
		there = there or each.id == asked
	if asked != &"" and not there:
		recipes.append(StoryContent.recipe(asked))
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	if _all != null:
		_all.visible = recipes.size() < StoryContent.all(&"recipes").size() or asked != &""
	shown = 0
	for i in range(recipes.size()):
		if recipes[i].id == asked:
			shown = i
		var tab := Tab.new(recipes[i].short_name, recipes[i].sponge if recipes[i].bit_colors.is_empty() else recipes[i].bit_colors[0])
		tab.name = "Tab_%s" % recipes[i].id
		tab.pressed.connect(turn_to.bind(i))
		_tabs.add_child(tab)
	if _tween != null:
		_tween.kill()
	_turning = -1.0
	_right.modulate.a = 1.0
	_photo.modulate.a = 1.0
	_show_page()


func turn_to(index: int) -> void:
	if index == shown or _turning >= 0.0 or not UiMotion.is_open(self):
		return
	_back = index < shown
	shown = index
	turned.emit()
	_turning = 0.0
	_tween = create_tween()
	var fading: Control = _photo if _back else _right
	var rest: Control = _right if _back else _photo
	_tween.tween_property(fading, "modulate:a", 0.0, 0.12)
	_tween.parallel().tween_property(self, "_turning", 0.5, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		_show_page()
		fading.modulate.a = 1.0
		rest.modulate.a = 0.0)
	_tween.tween_property(self, "_turning", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(rest, "modulate:a", 1.0, 0.16).set_delay(0.12)
	_tween.tween_callback(func() -> void: _turning = -1.0)


func _show_page() -> void:
	var recipe: RecipeDefinition = recipes[shown]
	for i in range(_tabs.get_child_count()):
		(_tabs.get_child(i) as Tab).set_open(i == shown)
	if _slice != null:
		_slice.queue_free()
	_slice = BakeProps.slice(recipe)
	_slice.position = Vector3(-0.72, 0.075, 0.1)
	_slice.rotation.y = 0.42
	_view.add_child(_slice)
	_under.text = recipe.short_name.to_lower()
	_title.text = recipe.display_name
	_about.text = recipe.about
	for child in _lists.get_children():
		_lists.remove_child(child)
		child.queue_free()
	var fetched: Array[StringName] = recipe.from_pantry()
	var plain := PackedStringArray()
	var special := PackedStringArray()
	for id in recipe.everything():
		var one: IngredientDefinition = StoryContent.ingredient(id)
		var words: String = one.display_name.to_lower()
		if one.kind == IngredientDefinition.Kind.EGG:
			words = "%d %s" % [recipe.eggs, words if recipe.eggs > 1 else words.trim_suffix("s")]
		if fetched.has(id):
			special.append(words)
		else:
			plain.append(words)
	_list("on the counter", plain)
	if not special.is_empty():
		_list("from the pantry", special)
	_how.text = "bake at %d°" % recipe.oven
	var may: bool = _asked == &"" or _asked == recipe.id
	_go.disabled = not may
	_go.modulate.a = 1.0 if may else 0.0
	if _asked == &"":
		_note.text = "%s said: surprise me" % _who
	else:
		_note.text = "%s asked for this one" % _who if may else "Another day. %s asked for %s" % [_who, StoryContent.recipe(_asked).short_name.to_lower()]


func _list(title: String, lines: PackedStringArray) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -5)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(PaperSlip.write(title, 15, Color(PaperSlip.INK, 0.62), true))
	for line in lines:
		column.add_child(PaperSlip.write(line, 19))
	_lists.add_child(column)


func _process(_delta: float) -> void:
	if visible and _turning >= 0.0:
		get_node("Leaf").queue_redraw()
	elif visible and (get_node("Leaf") as Leaf).drawn:
		get_node("Leaf").queue_redraw()


## The cover, the block of pages, and the two that are open.
class Pages extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		for k in range(5):
			draw_style_box(_box(Color(0.2, 0.11, 0.06, 0.06), 16), Rect2(Vector2(-4.0 - float(k), 4.0 + 3.0 * float(k)), Vector2(w + 8.0 + 2.0 * float(k), h)))
		draw_style_box(_box(RecipeBook.COVER, 14), Rect2(0.0, 0.0, w, h))
		draw_style_box(_box(RecipeBook.COVER.lightened(0.08), 11), Rect2(4.0, 4.0, w - 8.0, h - 8.0))
		for k in range(5):
			var out: float = 14.0 - 2.0 * float(k)
			draw_rect(Rect2(28.0 - out, 24.0 + float(k), w - 56.0 + out * 2.0, h - 46.0), RecipeBook.PAGE.darkened(0.2 - 0.035 * float(k)))
		var middle: float = w * 0.5
		for side: float in [-1.0, 1.0]:
			var far: float = middle + side * (w * 0.5 - 28.0)
			draw_rect(Rect2(minf(middle, far), 22.0, absf(far - middle), h - 46.0), RecipeBook.PAGE)
			# It dips into the fold.
			for k in range(26):
				var x: float = float(k) * 3.0
				draw_rect(Rect2(middle + side * x - (3.0 if side < 0.0 else 0.0), 22.0, 3.0, h - 46.0), Color(0.42, 0.28, 0.17, 0.27 * pow(1.0 - float(k) / 26.0, 2.0)))
			for k in range(12):
				draw_rect(Rect2(far - side * float(k) * 4.0 - (4.0 if side > 0.0 else 0.0), 22.0, 4.0, h - 46.0), Color(0.62, 0.45, 0.27, 0.1 * (1.0 - float(k) / 12.0)))
		draw_line(Vector2(middle, 22.0), Vector2(middle, h - 24.0), Color(0.36, 0.24, 0.16, 0.5), 1.4, true)
		# Butter fingers and a tea cup, years ago.
		for spot: Array in [[Vector2(w * 0.9, h * 0.8), 34.0, 0.05], [Vector2(w * 0.09, h * 0.88), 22.0, 0.07], [Vector2(w * 0.56, h * 0.1), 14.0, 0.06]]:
			draw_circle(spot[0], spot[1], Color(0.65, 0.45, 0.2, spot[2]), true, -1.0, true)
		draw_arc(Vector2(w * 0.83, h * 0.7), 44.0, 0.5, 5.4, 60, Color(0.55, 0.36, 0.2, 0.13), 3.5, true)

	static func _box(color: Color, corner: int) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(corner)
		box.anti_aliasing_size = 1.0
		return box


class Photo extends Control:
	func _draw() -> void:
		for k in range(4):
			draw_rect(Rect2(Vector2(2.0 + float(k), 3.0 + float(k) * 1.5), size), Color(0.25, 0.15, 0.08, 0.06))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.98, 0.96, 0.9))


class Tape extends Control:
	func _draw() -> void:
		for each: Array in [[Vector2(-4.0, 10.0), -0.72], [Vector2(size.x + 4.0, 10.0), 0.7]]:
			draw_set_transform(each[0], each[1])
			draw_rect(Rect2(-42.0, -13.0, 84.0, 26.0), Color(0.86, 0.76, 0.54, 0.75))
			draw_line(Vector2(-42.0, -13.0), Vector2(-42.0, 13.0), Color(0.6, 0.48, 0.3, 0.3), 1.0)
			draw_line(Vector2(42.0, -13.0), Vector2(42.0, 13.0), Color(0.6, 0.48, 0.3, 0.3), 1.0)


## The page that is being turned: a sheet that stands up and lies down again.
class Leaf extends Control:
	var book: RecipeBook
	var drawn: bool = false

	func _draw() -> void:
		drawn = book != null and book._turning >= 0.0
		if not drawn:
			return
		var t: float = 1.0 - book._turning if book._back else book._turning
		var a: float = t * PI
		var middle: float = size.x * 0.5
		var x: float = cos(a) * (middle - 28.0)
		var lift: float = sin(a) * 34.0
		var sheet := PackedVector2Array([Vector2(middle, 22.0), Vector2(middle + x, 22.0 - lift), Vector2(middle + x, size.y - 24.0 - lift * 0.5), Vector2(middle, size.y - 24.0)])
		if absf(x) < 2.0:
			return
		draw_colored_polygon(sheet, RecipeBook.PAGE.lerp(Color(0.78, 0.66, 0.48), 0.1 + 0.4 * sin(a)))
		draw_polyline(sheet, Color(0.5, 0.36, 0.22, 0.4), 1.2, true)


## A slip of coloured paper stuck to the edge of a page.
class Tab extends Button:
	var _color: Color
	var _open: bool = false

	func _init(words: String, color: Color) -> void:
		text = words
		_color = PaperSlip.PAPER.lerp(color, 0.42)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(142.0, 44.0)
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font", PaperSlip.hand())
		add_theme_font_size_override("font_size", 18)
		for state in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = _color.lightened(0.12) if state == "hover" else _color
			box.border_color = PaperSlip.EDGE
			box.border_width_right = 1
			box.border_width_bottom = 1
			box.border_width_top = 1
			box.corner_radius_top_right = 6
			box.corner_radius_bottom_right = 6
			box.content_margin_left = 22.0
			box.shadow_color = Color(0.24, 0.14, 0.08, 0.14)
			box.shadow_size = 3
			add_theme_stylebox_override(state, box)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var ink: Color = PaperSlip.INK if _color.get_luminance() > 0.35 else Color(0.98, 0.94, 0.86)
		for each in ["font_color", "font_hover_color", "font_pressed_color"]:
			add_theme_color_override(each, ink)

	func set_open(on: bool) -> void:
		custom_minimum_size.x = 156.0 if on else 134.0
		size.x = custom_minimum_size.x
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
