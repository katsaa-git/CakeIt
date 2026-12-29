class_name PaperSlip
extends PanelContainer
## Words in the kitchen are written on paper: a torn strip for a hint, a tag
## with a hole for a name, a kitchen-pad page for the order. Each is a little
## uneven and never quite straight.

enum Cut { STRIP, TAG, PAGE }

const PAPER := Color(0.95, 0.91, 0.82)
const KRAFT := Color(0.85, 0.74, 0.58)
const INK := Color(0.25, 0.2, 0.18)
const RED_INK := Color(0.55, 0.24, 0.2)
const EDGE := Color(0.62, 0.5, 0.37, 0.55)

static var _hand: SystemFont
static var _serif: Array[SystemFont] = []

var cut: Cut = Cut.STRIP
var paper: Color = PAPER


## Handwriting. (Fonts that come with Windows; nothing is bundled.)
static func hand() -> Font:
	if _hand == null:
		_hand = SystemFont.new()
		_hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand ITC", "Georgia"])
		_hand.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _hand


## Printed words: an old-fashioned book type.
static func serif(bold: bool = false) -> Font:
	if _serif.is_empty():
		for weight in [400, 700]:
			var font := SystemFont.new()
			font.font_names = PackedStringArray(["Georgia", "Constantia", "Times New Roman"])
			font.font_weight = weight
			font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			_serif.append(font)
	return _serif[1 if bold else 0]


func _init(new_cut: Cut = Cut.STRIP, margins := Vector2(26.0, 9.0)) -> void:
	cut = new_cut
	paper = KRAFT if cut == Cut.TAG else PAPER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var room := StyleBoxEmpty.new()
	room.content_margin_left = margins.x + (16.0 if cut == Cut.TAG else 0.0)
	room.content_margin_right = margins.x
	room.content_margin_top = margins.y
	room.content_margin_bottom = margins.y
	add_theme_stylebox_override("panel", room)
	resized.connect(queue_redraw)


static func write(text: String, size: int, color: Color = INK, printed: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", serif(false) if printed else hand())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A button on kraft paper with the corners cut, for the kitchen.
static func button(text: String, tip: String = "") -> Button:
	var out := Button.new()
	out.text = text
	out.tooltip_text = tip
	out.focus_mode = Control.FOCUS_NONE
	out.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	out.add_theme_font_override("font", hand())
	out.add_theme_font_size_override("font_size", 18)
	for each in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		out.add_theme_color_override(each, INK)
	for each: Array in [["normal", 0.0], ["hover", 0.07], ["pressed", -0.08], ["disabled", 0.0]]:
		var style := StyleBoxFlat.new()
		style.bg_color = KRAFT.lightened(each[1]) if float(each[1]) >= 0.0 else KRAFT.darkened(-float(each[1]))
		style.border_color = EDGE
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		style.corner_detail = 1
		style.content_margin_left = 18.0
		style.content_margin_right = 18.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 5.0
		style.shadow_color = Color(0.24, 0.14, 0.08, 0.16)
		style.shadow_size = 3
		style.shadow_offset = Vector2(1.0, 2.0)
		out.add_theme_stylebox_override(each[0], style)
	out.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return out


func _draw() -> void:
	var outline: PackedVector2Array = _outline()
	for k in range(3):
		draw_set_transform(Vector2(1.0 + float(k), 2.0 + 1.6 * float(k)))
		draw_colored_polygon(outline, Color(0.24, 0.14, 0.08, 0.075))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(outline, paper)
	if cut == Cut.PAGE:
		# Faint lines, as in a kitchen pad.
		var y: float = 58.0
		while y < size.y - 14.0:
			draw_line(Vector2(9.0, y), Vector2(size.x - 9.0, y), Color(0.45, 0.52, 0.58, 0.16), 1.0)
			y += 27.0
	var edge: PackedVector2Array = outline.duplicate()
	edge.append(outline[0])
	draw_polyline(edge, EDGE, 1.0, true)
	if cut == Cut.TAG:
		var hole := Vector2(15.0, size.y * 0.5)
		draw_circle(hole, 6.5, Color(0.72, 0.58, 0.42), true, -1.0, true)
		draw_circle(hole, 3.6, Color(0.33, 0.24, 0.18), true, -1.0, true)


func _outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var w: float = size.x
	var h: float = size.y
	match cut:
		Cut.TAG:
			out.append_array([Vector2(0.0, h * 0.3), Vector2(12.0, 0.0), Vector2(w, 1.0), Vector2(w - 1.0, h), Vector2(12.0, h - 1.0), Vector2(0.0, h * 0.7)])
		Cut.STRIP:
			# Torn off at both ends.
			out.append(Vector2(4.0, 1.0))
			out.append(Vector2(w - 3.0, 0.0))
			_tear(out, Vector2(w - 3.0, 0.0), Vector2(w - 5.0, h), 3)
			out.append(Vector2(w - 5.0, h))
			out.append(Vector2(2.0, h - 1.0))
			_tear(out, Vector2(2.0, h - 1.0), Vector2(4.0, 1.0), 8)
		Cut.PAGE:
			out.append(Vector2(0.0, 0.0))
			out.append(Vector2(w, 0.0))
			out.append(Vector2(w - 1.0, h - 5.0))
			_tear(out, Vector2(w - 1.0, h - 5.0), Vector2(1.0, h - 3.0), 5)
			out.append(Vector2(1.0, h - 3.0))
	return out


## An uneven edge between two points (the same every time for `seed_value`).
static func _tear(out: PackedVector2Array, from: Vector2, to: Vector2, seed_value: int) -> void:
	var steps: int = maxi(int(from.distance_to(to) / 7.0), 2)
	var side: Vector2 = (to - from).normalized().orthogonal()
	for k in range(1, steps):
		var rough: float = sin(float(k * seed_value) * 1.7) * 1.7 + sin(float(k) * 4.1 + float(seed_value)) * 1.5
		out.append(from.lerp(to, float(k) / float(steps)) + side * rough)


## Paper with a tea stain and a few specks, for things in the room.
static func stained(wide: int, tall: int) -> ImageTexture:
	var image := Image.create_empty(wide, tall, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 21
	noise.frequency = 0.02
	for y in range(tall):
		for x in range(wide):
			var p := Vector2(float(x), float(y))
			var color: Color = PAPER.darkened(0.035 + 0.05 * noise.get_noise_2dv(p))
			var rim: float = minf(minf(p.x, float(wide) - p.x), minf(p.y, float(tall) - p.y))
			color = color.lerp(Color(0.74, 0.6, 0.42), 0.35 * (1.0 - smoothstep(0.0, 11.0, rim + 5.0 * noise.get_noise_2dv(p * 4.0))))
			var ring: float = absf(p.distance_to(Vector2(float(wide) * 0.82, float(tall) * 0.8)) - 27.0 + 2.0 * noise.get_noise_2dv(p * 3.0))
			color = color.lerp(Color(0.62, 0.44, 0.28), 0.32 * (1.0 - smoothstep(0.6, 3.0, ring)) * smoothstep(-0.4, 0.2, noise.get_noise_2dv(p * 2.0 + Vector2(90.0, 0.0))))
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
