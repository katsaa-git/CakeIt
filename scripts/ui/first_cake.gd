class_name FirstCake
extends Control
## A gentle walk through a first cake: a small card with one thing to try at a
## time, and a soft glow round the button it talks about. It only watches; the
## whole game stays open, nothing is wrong, and every step can be skipped.
## It starts by itself the very first time, and from the help card after that.

enum Step { LOOK, COAT, BORDER, RING, DECORATE, PHOTO, DONE }

## title, what to do first (choose the tool), then what to do with it.
const WORDS: Array = [
	["Have a look around", "", "Hold the right mouse button and drag to look around your cake. The wheel brings you closer, and the ring in the corner spins the stand."],
	["Give it a coat", "Choose Frosting on the left.", "Pick a colour you like on the right, then click the cake."],
	["Pipe a border", "Choose Piping on the left.", "Hold the left mouse button and draw along the bottom of the cake. The bag helps you stay on the edge."],
	["All the way round", "Press Full ring on the shelf.", "Now click near the top edge, and watch it go all the way round."],
	["Add something sweet", "Choose Decorations on the left.", "Pick anything from the shelf and click the top of the cake. Add as many as you like."],
	["Take a picture", "Press the camera, top right.", "Turn the cake until you love it, then take the photo."],
	["Your very first cake!", "", "It is kept in My cakes, top left. Carry on decorating, or start another one from there."],
]
const COMFORT: String = "Not quite right? Ctrl+Z takes it back."

var step: int = Step.LOOK

var _hud: Hud
var _main: Node
var _context: EditorContext
var _card: PanelContainer
var _title: Label
var _text: Label
var _comfort: Label
var _dots: Control
var _skip: Button
var _leave: Button
var _glow: Control
var _target: Control
var _time: float = 0.0
var _start_view := Vector3.ZERO
var _resting: bool = false


func setup(hud: Hud) -> void:
	_hud = hud
	name = "FirstCake"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_glow = Control.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_card = PanelContainer.new()
	_card.name = "Card"
	var style := UiTheme.panel_style(24, 20.0)
	style.bg_color = UiTheme.PANEL_SOLID
	_card.add_theme_stylebox_override("panel", style)
	_card.offset_left = 130.0
	_card.offset_top = 112.0
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size.x = 292.0
	_card.add_child(column)
	_dots = Control.new()
	_dots.custom_minimum_size = Vector2(0.0, 12.0)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	column.add_child(_dots)
	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.font(true))
	_title.add_theme_font_size_override("font_size", 23)
	column.add_child(_title)
	_text = UiTheme.caption("", false, 17)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 292.0
	column.add_child(_text)
	_comfort = UiTheme.caption(COMFORT, true, 15)
	column.add_child(_comfort)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	_leave = Shelves.pill("I'll explore", "Put this card away. It is always there under the ? button")
	_leave.name = "Leave"
	_leave.pressed.connect(finish.bind(true))
	row.add_child(_leave)
	_skip = Shelves.boxed("Skip this", "On to the next step")
	_skip.name = "Skip"
	_skip.pressed.connect(func() -> void:
		if step == Step.DONE:
			finish()
		else:
			_go_to(step + 1))
	row.add_child(_skip)
	set_process(false)


## Listens to everything that can complete a step.
func watch(main: Node) -> void:
	_main = main
	_context = main.get("context")
	var tools: Dictionary = (main.get("tools") as ToolController).tools
	(tools[&"coat"] as CoatTool).coat_applied.connect(func(_at: Vector3, _c: Color) -> void: _did(Step.COAT))
	(tools[&"pipe"] as PipingTool).stroke_finished.connect(func(_stroke: StrokeData) -> void:
		if step == Step.BORDER:
			_did(Step.BORDER)
		elif _context.guide == PipingGuides.Mode.RING:
			_did(Step.RING))
	(tools[&"decorate"] as DecorationTool).placed.connect(func(_at: Vector3, _count: int) -> void: _did(Step.DECORATE))
	(main.get("photo_mode") as PhotoMode).photo_taken.connect(func(_i: Image, _p: String) -> void: _did(Step.PHOTO))
	# Another cake on the stand: the walk is over.
	(main.get("store") as CakeStore).opened.connect(func(_f: CakeFile) -> void:
		if visible:
			finish())


func is_running() -> bool:
	return visible and UiMotion.is_open(self)


func start() -> void:
	_hud.hide_first_hint()
	UiMotion.fade_in(self)
	set_process(true)
	_go_to(Step.LOOK)


## Puts the card away for good (it stays on the help card).
func finish(early: bool = false) -> void:
	if not visible:
		return
	set_process(false)
	UiMotion.fade_out(self)
	Settings.first_cake_done = true
	if not Settings.hands_off:
		Settings.save_settings()
	if early:
		_context.toast("Have fun! These steps are always under the ? button")


## Off the screen for now (the menu): it is there again next time.
func put_away() -> void:
	set_process(false)
	visible = false


func _go_to(new_step: int) -> void:
	step = new_step
	_resting = false
	_title.text = WORDS[step][0]
	_leave.visible = step != Step.DONE
	_skip.text = "Lovely!" if step == Step.DONE else "Skip this"
	_skip.tooltip_text = "" if step == Step.DONE else "On to the next step"
	_start_view = _view()
	if step == Step.BORDER:
		# The simple shelf, with an easy border in hand.
		_hud.show_all_tips(false)
		_hud.looks_shelf().show_tab(&"borders")
		_context.set_guide(PipingGuides.Mode.GUIDED)
		Content.look(&"shell_border").apply(_context)
		_show_up_on(_context.model.tiers[0].coat_color)
	elif step == Step.DONE:
		_celebrate()
	_dots.queue_redraw()
	_say()
	# Its height follows the words.
	_card.reset_size()
	UiMotion.pop_in(_card, Vector2(0.0, 0.0), 0.97)


## The bag still holds the colour of the coat: a border in it would hardly be
## seen, so the first one gets cream on a coloured cake, or pink on a pale one.
func _show_up_on(coat: Color) -> void:
	var bag: Color = _context.color
	if Vector3(bag.r - coat.r, bag.g - coat.g, bag.b - coat.b).length() > 0.3:
		return
	var colors: PackedColorArray = (Content.palette(&"frosting") as SwatchPalette).colors
	var pale: bool = coat.s < 0.16 and coat.v > 0.8
	_context.set_color(colors[3] if pale else colors[0])


## A step is done: a moment to enjoy it, then the next.
func _did(done: int) -> void:
	if not visible or step != done or _resting:
		return
	_resting = true
	_text.text = ["", "Lovely colour.", "That's a border!", "Look at that.", "Perfect.", "Beautiful.", ""][done]
	_comfort.visible = false
	_dots.queue_redraw()
	await get_tree().create_timer(1.1).timeout
	# (The end of the walk waits until the photo is put down.)
	while is_inside_tree() and (_main.get("photo_mode") as PhotoMode).is_open():
		await get_tree().process_frame
	if visible and step == done and _resting:
		_go_to(done + 1)


func _process(delta: float) -> void:
	# (Not before the walk starts: there is no view to compare with yet.)
	if not visible:
		return
	_time += delta
	if step == Step.LOOK and not _resting and _view().distance_to(_start_view) > 0.35:
		_resting = true
		_text.text = "Just like that."
		_dots.queue_redraw()
		get_tree().create_timer(1.1).timeout.connect(func() -> void:
			if visible and step == Step.LOOK:
				_go_to(Step.COAT))
	if not _resting:
		_say()
	_glow.queue_redraw()


## How the cake is looked at: orbit, distance and turn of the stand.
func _view() -> Vector3:
	return Vector3(_context.camera.yaw_goal, _context.camera.pitch_goal, _context.camera.distance_goal * 0.3 + _context.turntable.spin_root.rotation.y)


## The words and the glow for where the player is within the step.
func _say() -> void:
	_target = null
	match step:
		Step.COAT:
			_target = _button_unless(&"coat")
		Step.BORDER:
			_target = _button_unless(&"pipe")
		Step.RING:
			_target = _button_unless(&"pipe")
			if _target == null and _context.guide != PipingGuides.Mode.RING:
				_target = _hud.looks_shelf().find_child("Ring", true, false)
				# On the full shelf the words are enough.
				if not _target.is_visible_in_tree():
					_target = null
		Step.DECORATE:
			_target = _button_unless(&"decorate")
		Step.PHOTO:
			_target = _hud.photo_button()
	var first: bool = _target != null or (step == Step.RING and _context.guide != PipingGuides.Mode.RING)
	var words: String = WORDS[step][1 if first else 2]
	# Nothing to take back while still choosing a tool.
	_comfort.visible = not first and step in [Step.BORDER, Step.RING, Step.DECORATE]
	if step == Step.DONE and _context.model.is_bare():
		_title.text = "That's all there is to it"
		words = "The cake is all yours. These steps are always under the ? button."
	if step == Step.RING and _context.tool_id != &"pipe":
		words = WORDS[Step.BORDER][1]
	if _text.text != words:
		_text.text = words
		_card.reset_size()


func _button_unless(tool: StringName) -> Control:
	return null if _context.tool_id == tool else _hud.tool_button(tool)


func _celebrate() -> void:
	var juice: Juice = _main.get_node("Juice")
	var top: Vector3 = _context.turntable.spin_root.global_position + Vector3(0.0, _context.model.total_height(), 0.0)
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		juice.sparkle(top + Vector3(cos(a), 0.15, sin(a)) * 0.8, [Color("ffd9e2"), Color("fff3d6"), Color("d9f0e6")][i % 3])


func _draw_glow() -> void:
	if _target == null or _resting or not _target.is_visible_in_tree():
		return
	var breath: float = 0.5 + 0.5 * sin(_time * 3.2)
	var to_here: Transform2D = _glow.get_global_transform().affine_inverse() * _target.get_global_transform()
	var box: Rect2 = (to_here * Rect2(Vector2.ZERO, _target.size)).grow(3.0 + breath * 4.0)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(UiTheme.ACCENT, 0.95 - breath * 0.35)
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(20)
	ring.shadow_color = Color(UiTheme.ACCENT, 0.28)
	ring.shadow_size = roundi(6.0 + breath * 6.0)
	_glow.draw_style_box(ring, box)


func _draw_dots() -> void:
	for i in range(Step.DONE):
		var done: bool = i < step or (i == step and _resting)
		var here: bool = i == step
		_dots.draw_circle(Vector2(6.0 + float(i) * 19.0, 6.0), 5.5 if here else 4.5, UiTheme.ACCENT if done or here else UiTheme.PANEL_BORDER, true, -1.0, true)
