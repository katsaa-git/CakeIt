class_name ShopSign
extends PanelContainer
## A cream board under a striped, scalloped awning: the bakery's sign. The
## main menu and the Story's cards hang their words on it.

const STRIPE := Color(0.95, 0.66, 0.7)
const STRIPE_SHADE := Color(0.89, 0.56, 0.62)
const PALE := Color(1.0, 0.975, 0.945)
const PALE_SHADE := Color(0.94, 0.88, 0.83)

## How tall the awning is, and how far it sticks out on either side.
var awning: float = 74.0
var eaves: float = 22.0


func _init() -> void:
	var style := UiTheme.panel_style(22, 34.0)
	style.bg_color = Color(UiTheme.PANEL_SOLID, 0.97)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.content_margin_top = awning + 34.0
	style.shadow_size = 26
	style.shadow_offset = Vector2(0.0, 10.0)
	add_theme_stylebox_override("panel", style)


func _draw() -> void:
	var left: float = -eaves
	var wide: float = size.x + eaves * 2.0
	var stripes: int = maxi(roundi(wide / 46.0) | 1, 5)
	var each: float = wide / float(stripes)
	var drop: float = awning * 0.66
	# The shade it throws on the board.
	for k in range(6):
		draw_rect(Rect2(0.0, drop, size.x, 14.0 + float(k) * 5.0), Color(0.45, 0.25, 0.2, 0.022))
	for i in range(stripes):
		var pink: bool = i % 2 == 0
		var a: float = left + each * float(i)
		# The cloth leans out: narrower at the top than at the bottom.
		var top_a: float = lerpf(a, size.x * 0.5, 0.05)
		var top_b: float = lerpf(a + each, size.x * 0.5, 0.05)
		var cloth := PackedVector2Array([Vector2(top_a, 0.0), Vector2(top_b, 0.0), Vector2(a + each, drop), Vector2(a, drop)])
		var light: Color = STRIPE if pink else PALE
		var shade: Color = STRIPE_SHADE if pink else PALE_SHADE
		draw_polygon(cloth, PackedColorArray([light.lightened(0.12), light.lightened(0.12), light, light]))
		# The scallop hangs from the fold and is a shade deeper.
		var flap := PackedVector2Array([Vector2(a, drop), Vector2(a + each, drop)])
		for k in range(13):
			var t: float = PI * float(k) / 12.0
			flap.append(Vector2(a + each * 0.5 + cos(t) * each * 0.5, drop + 5.0 + sin(t) * (awning - drop - 5.0)))
		draw_colored_polygon(flap, light.lerp(shade, 0.55))
		var edge: PackedVector2Array = flap.slice(2)
		draw_polyline(edge, Color(shade.darkened(0.06), 0.9), 2.0, true)
	draw_line(Vector2(left, drop), Vector2(left + wide, drop), Color(0.55, 0.3, 0.3, 0.16), 2.0, true)
	# The rail it is fixed to.
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0.74, 0.56, 0.42)
	rail.set_corner_radius_all(5)
	rail.shadow_color = UiTheme.SHADOW
	rail.shadow_size = 4
	draw_style_box(rail, Rect2(left + wide * 0.018, -8.0, wide * 0.964, 11.0))
