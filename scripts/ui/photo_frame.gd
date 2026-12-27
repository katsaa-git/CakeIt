class_name PhotoFrame
extends Control
## The frame round a photo: none, a white print with room for the name, a
## lace edge, or a card with a label. The same drawing is used over the live
## view in photo mode and on the finished picture.

const STYLES: Array[StringName] = [&"none", &"print", &"lace", &"card"]
const STYLE_NAMES: Array[String] = ["None", "Print", "Lace", "Card"]
const PAPER := Color(1.0, 0.985, 0.962)

var style: StringName = &"none"
var caption: String = ""
## Where the frame goes in this control. Everything outside is dimmed.
var area := Rect2()
var show_thirds: bool = false

var _vignette: ColorRect
static var _hand: SystemFont


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette = ColorRect.new()
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.show_behind_parent = true
	var material := ShaderMaterial.new()
	material.shader = StudioLighting.VIGNETTE
	_vignette.material = material
	add_child(_vignette)


func set_all(new_style: StringName, new_caption: String, new_area: Rect2) -> void:
	style = new_style
	caption = new_caption
	area = new_area
	var hole: Rect2 = opening(area, style)
	_vignette.position = hole.position
	_vignette.size = hole.size
	queue_redraw()


## The part of `outer` that shows the picture.
static func opening(outer: Rect2, of_style: StringName) -> Rect2:
	var unit: float = minf(outer.size.x, outer.size.y)
	match of_style:
		&"print":
			return outer.grow_individual(-unit * 0.045, -unit * 0.045, -unit * 0.045, -unit * 0.15)
		&"lace":
			return outer.grow(-unit * 0.045)
		&"card":
			return outer.grow(-unit * 0.05)
	return outer


func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	_ring(screen, area, Color(0.2, 0.13, 0.1, 0.55))
	var hole: Rect2 = opening(area, style)
	var unit: float = minf(area.size.x, area.size.y)
	match style:
		&"print":
			_ring(area, hole, PAPER)
			draw_rect(hole, Color(0.4, 0.3, 0.25, 0.25), false, maxf(unit * 0.0015, 1.0))
			_words(Rect2(area.position.x, hole.end.y, area.size.x, area.end.y - hole.end.y), unit * 0.062, hand_font())
		&"lace":
			_lace(hole, unit)
		&"card":
			_ring(area, hole, PAPER)
			draw_rect(area.grow(-unit * 0.025), UiTheme.ACCENT, false, maxf(unit * 0.0028, 1.0), true)
			if not caption.is_empty():
				_label(hole, unit)
	if show_thirds:
		for i in range(1, 3):
			var x: float = hole.position.x + hole.size.x * float(i) / 3.0
			var y: float = hole.position.y + hole.size.y * float(i) / 3.0
			draw_line(Vector2(x, hole.position.y), Vector2(x, hole.end.y), Color(1.0, 1.0, 1.0, 0.45), 1.0)
			draw_line(Vector2(hole.position.x, y), Vector2(hole.end.x, y), Color(1.0, 1.0, 1.0, 0.45), 1.0)


func _ring(outer: Rect2, inner: Rect2, color: Color) -> void:
	draw_rect(Rect2(outer.position, Vector2(outer.size.x, inner.position.y - outer.position.y)), color)
	draw_rect(Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y), color)
	draw_rect(Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y), color)
	draw_rect(Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y), color)


## A paper doily edge: scallops reaching into the picture, pricked with holes.
func _lace(hole: Rect2, unit: float) -> void:
	_ring(area, hole, PAPER)
	var step: float = unit * 0.05
	for side in range(4):
		var along: bool = side < 2
		var length: float = hole.size.x if along else hole.size.y
		var count: int = maxi(roundi(length / step), 1)
		var wide: float = length / float(count)
		for i in range(count):
			var t: float = (float(i) + 0.5) * wide
			var at: Vector2
			var inward: Vector2
			match side:
				0:
					at = hole.position + Vector2(t, 0.0)
					inward = Vector2.DOWN
				1:
					at = Vector2(hole.position.x + t, hole.end.y)
					inward = Vector2.UP
				2:
					at = hole.position + Vector2(0.0, t)
					inward = Vector2.RIGHT
				3:
					at = Vector2(hole.end.x, hole.position.y + t)
					inward = Vector2.LEFT
			draw_circle(at, wide * 0.5, PAPER, true, -1.0, true)
			draw_circle(at + inward * wide * 0.16, wide * 0.12, Color(UiTheme.ACCENT, 0.75), true, -1.0, true)
			draw_circle(at - inward * wide * 0.38, wide * 0.06, Color(UiTheme.ACCENT, 0.5), true, -1.0, true)


func _label(hole: Rect2, unit: float) -> void:
	var font: Font = hand_font()
	var height: float = unit * 0.05
	var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, int(height)).x
	var box := Rect2(hole.get_center().x - width * 0.5 - unit * 0.035, hole.end.y - unit * 0.125, width + unit * 0.07, unit * 0.085)
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(int(box.size.y * 0.5))
	paper.corner_detail = 12
	paper.border_color = UiTheme.ACCENT
	paper.set_border_width_all(maxi(int(unit * 0.0028), 1))
	draw_style_box(paper, box)
	_words(box, height, font)


func _words(box: Rect2, height: float, font: Font) -> void:
	var points: int = int(height)
	while points > 8 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > box.size.x * 0.92:
		points -= 1
	var middle: float = box.get_center().y + (font.get_ascent(points) - font.get_descent(points)) * 0.5
	draw_string(font, Vector2(box.position.x, middle), caption, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, points, UiTheme.TEXT)


static func hand_font() -> Font:
	if _hand == null:
		_hand = SystemFont.new()
		_hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Segoe UI"])
		_hand.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _hand
