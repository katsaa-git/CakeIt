class_name StoryUi
extends CanvasLayer
## What the Story shows over the bakery: the opening letter, the customer and
## what they say, the order card, the baking hints, the pay slip and the card
## at the end.

signal letter_read
signal talk_done
signal paid
signal finished_closed
signal menu_wanted

const PLACEHOLDER: String = "Placeholder text"

var card: OrderCard

var _root: Control
var _letter: ShopSign
var _letter_text: Label
var _letter_sign: Label
var _letter_note: Label
var _letter_next: Button
var _pages: PackedStringArray
var _page: int = 0

var _talk: Control
var _portrait: CustomerPortrait
var _who: Label
var _about: Label
var _note: Label
var _said: Label
var _go: Button
var _skip: Button
var _more: Label
var _lines: PackedStringArray
var _line: int = 0
var _last_word: String = ""
var _typed: float = 0.0

var _hint: Label
var _praise: Label
var _dots: Dots
var _menu: Button
var _slip: PanelContainer
var _slip_rows: VBoxContainer
var _slip_title: Label
var _end: ShopSign
var audio: AudioManager


func setup() -> void:
	name = "StoryUi"
	layer = 9
	_root = Control.new()
	_root.name = "Root"
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_baking()
	_build_talk()
	_build_letter()
	_build_slip()
	_build_end()
	# In front of the customer, who takes every other click.
	_root.move_child(_menu, -1)
	hide_all()


func hide_all() -> void:
	for each: Control in [_letter, _talk, _slip, _end, _hint, _praise, _dots, _menu, card]:
		each.visible = false


func _button(text: String, main: bool = false) -> Button:
	var button := Shelves.boxed(text, "")
	button.custom_minimum_size = Vector2(150.0, 48.0)
	button.add_theme_font_size_override("font_size", 19)
	if main:
		UiTheme.make_main(button)
	return button


func _centered(panel: Control) -> void:
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH


## A quiet mark on words that still have to be written.
static func _placeholder_note() -> Label:
	var note := UiTheme.caption(PLACEHOLDER, true, 13)
	var style := UiTheme.button_style(Color(0.99, 0.93, 0.75), Color(0.9, 0.76, 0.45), 9)
	style.content_margin_top = 1.0
	style.content_margin_bottom = 2.0
	style.set_border_width_all(1)
	note.add_theme_stylebox_override("normal", style)
	return note


# --- The letter ---------------------------------------------------------------------

func _build_letter() -> void:
	_letter = ShopSign.new()
	_letter.name = "Letter"
	_centered(_letter)
	_root.add_child(_letter)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(600.0, 340.0)
	column.add_theme_constant_override("separation", 14)
	_letter.add_child(column)
	_letter_text = UiTheme.caption("", false, 23)
	_letter_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_letter_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter_text.add_theme_constant_override("line_spacing", 7)
	column.add_child(_letter_text)
	_letter_sign = UiTheme.heading("", 24)
	_letter_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_letter_sign)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_letter_note = _placeholder_note()
	_letter_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_letter_note)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	var skip := _button("Skip")
	skip.name = "SkipLetter"
	skip.pressed.connect(_close_letter)
	row.add_child(skip)
	_letter_next = _button("Next", true)
	_letter_next.name = "NextPage"
	_letter_next.pressed.connect(func() -> void:
		_page += 1
		if _page >= _pages.size():
			_close_letter()
		else:
			_show_page())
	row.add_child(_letter_next)


func show_letter(intro: StoryIntro) -> void:
	_pages = intro.pages
	_letter_sign.text = intro.signed
	_letter_note.modulate.a = 1.0 if intro.placeholder else 0.0
	_page = 0
	_show_page()
	UiMotion.pop_in(_letter)


func _show_page() -> void:
	_letter_text.text = _pages[_page]
	_letter_text.modulate.a = 0.0
	_letter_text.create_tween().tween_property(_letter_text, "modulate:a", 1.0, 0.35)
	var last: bool = _page == _pages.size() - 1
	_letter_sign.modulate.a = 1.0 if last else 0.0
	_letter_next.text = "Put the lights on" if last else "Next"


func _close_letter() -> void:
	if not UiMotion.is_open(_letter):
		return
	UiMotion.pop_out(_letter)
	letter_read.emit()


# --- The customer --------------------------------------------------------------------

func _build_talk() -> void:
	_talk = Control.new()
	_talk.name = "Talk"
	_talk.set_anchors_preset(Control.PRESET_FULL_RECT)
	_talk.gui_input.connect(_on_talk_input)
	_root.add_child(_talk)
	_portrait = CustomerPortrait.new()
	_portrait.setup(Vector2i(560, 560))
	_portrait.anchor_left = 0.5
	_portrait.anchor_right = 0.5
	_portrait.anchor_top = 1.0
	_portrait.anchor_bottom = 1.0
	_portrait.offset_left = -590.0
	_portrait.offset_top = -724.0
	_portrait.offset_right = -30.0
	_portrait.offset_bottom = -164.0
	_talk.add_child(_portrait)
	var panel := PanelContainer.new()
	panel.name = "Words"
	var style := UiTheme.panel_style(26, 24.0)
	style.bg_color = Color(UiTheme.PANEL_SOLID, 0.98)
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -540.0
	panel.offset_right = 540.0
	panel.offset_top = -218.0
	panel.offset_bottom = -30.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_talk.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	_who = UiTheme.heading("", 23)
	_who.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.22))
	top.add_child(_who)
	_about = UiTheme.caption("", true, 16)
	_about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_about)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	_note = _placeholder_note()
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_note)
	_said = UiTheme.caption("", false, 22)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_said.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	column.add_child(_said)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = 48.0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_more = UiTheme.caption("Click to go on", true, 15)
	_more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_more)
	_skip = _button("Skip")
	_skip.name = "SkipTalk"
	_skip.pressed.connect(func() -> void:
		_line = _lines.size() - 1
		_say(true))
	row.add_child(_skip)
	_go = _button("", true)
	_go.name = "Accept"
	_go.pressed.connect(_close_talk)
	row.add_child(_go)


## The customer says these lines; `answer` is on the button after the last one.
func talk(who: CustomerDefinition, lines: PackedStringArray, answer: String, happy: bool, placeholder: bool) -> void:
	_portrait.show_customer(who)
	_portrait.figure.happy = happy
	_who.text = who.display_name
	_about.text = who.about
	_note.visible = placeholder
	_lines = lines
	_last_word = answer
	_line = 0
	UiMotion.fade_in(_talk, 0.25)
	_portrait.pivot_offset = Vector2(280.0, 560.0)
	_portrait.scale = Vector2(0.92, 0.86)
	_portrait.create_tween().tween_property(_portrait, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_say(false)


func _say(at_once: bool) -> void:
	var last: bool = _line >= _lines.size() - 1
	_said.text = _lines[_line]
	_typed = 100000.0 if at_once else 0.0
	_said.visible_characters = -1 if at_once else 0
	_go.text = _last_word
	_go.visible = last
	_skip.visible = not last
	_more.visible = not last


func _on_talk_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _said.visible_characters >= 0:
		_typed = 100000.0
	elif _line < _lines.size() - 1:
		_line += 1
		_say(false)


func _close_talk() -> void:
	if UiMotion.is_open(_talk):
		UiMotion.fade_out(_talk, 0.2)
		talk_done.emit()


# --- Baking ----------------------------------------------------------------------------

func _build_baking() -> void:
	card = OrderCard.new()
	_root.add_child(card)
	_hint = UiTheme.caption("", false, 21)
	_hint.name = "Hint"
	var style := UiTheme.panel_style(24, 12.0)
	style.bg_color = Color(UiTheme.PANEL_SOLID, 0.95)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	_hint.add_theme_stylebox_override("normal", style)
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_top = 26.0
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(_hint)
	_praise = UiTheme.heading("", 50)
	_praise.name = "Praise"
	_praise.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.08))
	_praise.add_theme_color_override("font_outline_color", UiTheme.PANEL_SOLID)
	_praise.add_theme_constant_override("outline_size", 18)
	_praise.anchor_left = 0.5
	_praise.anchor_right = 0.5
	_praise.anchor_top = 0.065
	_praise.anchor_bottom = 0.065
	_praise.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(_praise)
	_dots = Dots.new()
	_dots.anchor_left = 0.5
	_dots.anchor_right = 0.5
	_dots.anchor_top = 1.0
	_dots.anchor_bottom = 1.0
	_dots.offset_left = -120.0
	_dots.offset_right = 120.0
	_dots.offset_top = -56.0
	_dots.offset_bottom = -26.0
	_root.add_child(_dots)
	_menu = Shelves.boxed("Menu", "Back to the main menu. Your Story is kept")
	_menu.name = "ToMenu"
	_menu.anchor_left = 1.0
	_menu.anchor_right = 1.0
	_menu.offset_left = -122.0
	_menu.offset_right = -22.0
	_menu.offset_top = 20.0
	_menu.offset_bottom = 62.0
	_menu.pressed.connect(func() -> void: menu_wanted.emit())
	_root.add_child(_menu)


func show_menu_button(on: bool) -> void:
	_menu.visible = on


func show_baking(step: int) -> void:
	_dots.visible = step >= 0
	_dots.step = step
	_dots.queue_redraw()


func show_hint(text: String) -> void:
	if text.is_empty():
		UiMotion.fade_out(_hint, 0.3)
		return
	_hint.text = text
	_hint.offset_left = 0.0
	_hint.offset_right = 0.0
	UiMotion.pop_in(_hint, Vector2(0.5, 0.0))


func fade_hint() -> void:
	UiMotion.fade_out(_hint, 0.6)


func praise(word: String) -> void:
	_praise.text = word
	_praise.offset_left = 0.0
	_praise.offset_right = 0.0
	UiMotion.pop_in(_praise, Vector2(0.5, 0.5), 0.6)
	_praise.create_tween().tween_callback(func() -> void: UiMotion.fade_out(_praise, 0.3)).set_delay(0.95)


# --- Paying, and the end ------------------------------------------------------------------

func _build_slip() -> void:
	_slip = PanelContainer.new()
	_slip.name = "PaySlip"
	var style := UiTheme.panel_style(24, 28.0)
	style.bg_color = Color(UiTheme.PANEL_SOLID, 0.98)
	style.border_width_top = 9
	style.border_color = ShopSign.STRIPE
	_slip.add_theme_stylebox_override("panel", style)
	_centered(_slip)
	# Beside the cake, where the customer stood.
	_slip.anchor_left = 0.31
	_slip.anchor_right = 0.31
	_root.add_child(_slip)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380.0
	column.add_theme_constant_override("separation", 14)
	_slip.add_child(column)
	_slip_title = UiTheme.heading("", 32)
	_slip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_slip_title)
	_slip_rows = VBoxContainer.new()
	_slip_rows.add_theme_constant_override("separation", 6)
	column.add_child(_slip_rows)
	var button := _button("Into the till", true)
	button.name = "TakePay"
	button.pressed.connect(func() -> void:
		if UiMotion.is_open(_slip):
			UiMotion.pop_out(_slip)
			paid.emit())
	column.add_child(button)


func show_slip(result: Dictionary, coins_after: int) -> void:
	var delighted: bool = result.get("delighted", false)
	_slip_title.text = "Delighted!" if delighted else "Happy with it!"
	for child in _slip_rows.get_children():
		_slip_rows.remove_child(child)
		child.queue_free()
	_slip_row("The cake", int(result["price"]), false)
	if int(result.get("care", 0)) > 0:
		_slip_row("Careful baking", int(result["care"]), false)
	if int(result.get("tip", 0)) > 0:
		_slip_row("A happy tip", int(result["tip"]), false)
	_slip_row("In the till", coins_after, true)
	UiMotion.pop_in(_slip)


func _slip_row(text: String, coins: int, total: bool) -> void:
	if total:
		var line := ColorRect.new()
		line.color = UiTheme.PANEL_BORDER
		line.custom_minimum_size.y = 2.0
		_slip_rows.add_child(line)
	var row := HBoxContainer.new()
	var label: Label = UiTheme.heading(text, 20) if total else UiTheme.caption(text, false, 20)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(UiTheme.heading(str(coins) if total else "+%d" % coins, 20))
	var coin := Coin.new()
	row.add_child(coin)
	_slip_rows.add_child(row)


func _build_end() -> void:
	_end = ShopSign.new()
	_end.name = "TheEnd"
	_centered(_end)
	_root.add_child(_end)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 460.0
	column.add_theme_constant_override("separation", 16)
	_end.add_child(column)
	var title := UiTheme.heading("Closed for today", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var text := UiTheme.caption("That is every order for now. More customers are on their way.", false, 20)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	var button := _button("Back to the menu", true)
	button.name = "EndToMenu"
	button.pressed.connect(func() -> void: finished_closed.emit())
	column.add_child(button)


func show_end() -> void:
	UiMotion.pop_in(_end)


func _process(delta: float) -> void:
	if not _talk.visible or _portrait.figure == null:
		return
	if _said.visible_characters >= 0:
		_typed += delta * 46.0
		var count: int = int(_typed)
		if count >= _said.text.length():
			_said.visible_characters = -1
		elif count > _said.visible_characters:
			if audio != null and count % 3 == 0:
				audio.play_limited(&"tick", 0.07, -22.0, 1.25)
			_said.visible_characters = count
	_portrait.figure.talking = _said.visible_characters >= 0
	_more.modulate.a = 0.0 if _said.visible_characters >= 0 else 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.004)


## Six dots: which baking step it is, without counting time.
class Dots extends Control:
	var step: int = 0

	func _init() -> void:
		name = "Dots"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var count: int = StoryProgress.BAKING.size()
		var back := UiTheme.panel_style(15, 0.0)
		back.shadow_size = 5
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		for i in range(count):
			var at := Vector2(size.x * 0.5 + (float(i) - float(count - 1) * 0.5) * 32.0, size.y * 0.5)
			if i < step:
				draw_circle(at, 6.0, UiTheme.ACCENT, true, -1.0, true)
			elif i == step:
				draw_circle(at, 8.0, UiTheme.ACCENT, true, -1.0, true)
				draw_circle(at, 3.4, Color.WHITE, true, -1.0, true)
			else:
				draw_circle(at, 5.0, Color(UiTheme.TEXT_MUTED, 0.3), true, -1.0, true)


## A little gold coin.
class Coin extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(26.0, 26.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var at := size * 0.5
		draw_circle(at, 10.0, Color(0.86, 0.62, 0.24), true, -1.0, true)
		draw_circle(at, 7.6, Color(0.98, 0.82, 0.44), true, -1.0, true)
		draw_arc(at, 4.4, PI * 0.9, PI * 1.6, 12, Color(1.0, 0.95, 0.75), 1.8, true)
