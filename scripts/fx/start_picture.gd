class_name StartPicture
extends Control
## The drawing on the start screen: a little cake on its stand. Dots of
## frosting are piped along its foot, one after another, while the game gets
## ready. Everything is drawn, so there is nothing to load first.
##
## `art/ui/start.png` is the same drawing before the first dot; the engine
## shows it while it starts, so nothing jumps when this takes over. Draw it
## again after changing this: `--scenario=start_picture`.

const DOTS: int = 11
## Seconds from one dot to the next, and how long a full row stays.
const PACE: float = 0.16
const REST: float = 5.0

const FROSTING := Color(0.96, 0.72, 0.77)
const FROSTING_SHADE := Color(0.9, 0.6, 0.67)
const FROSTING_LIGHT := Color(1.0, 0.84, 0.87)
const CREAM := Color(1.0, 0.95, 0.88)
const STAND := Color(0.93, 0.83, 0.76)
const STAND_SHADE := Color(0.86, 0.73, 0.65)

## Still, without dots: for the engine's picture.
var still: bool = false

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	# (Never a jump, however long the frame before took.)
	_time += minf(delta, 0.05)
	queue_redraw()


## The middle of the control is the middle of the cake.
func _draw() -> void:
	var c: Vector2 = size * 0.5
	# The stand: foot, stem and plate.
	_oval(c + Vector2(0.0, 142.0), Vector2(62.0, 11.0), STAND_SHADE)
	draw_rect(Rect2(c + Vector2(-13.0, 84.0), Vector2(26.0, 56.0)), STAND_SHADE)
	_oval(c + Vector2(0.0, 84.0), Vector2(150.0, 25.0), STAND_SHADE)
	_oval(c + Vector2(0.0, 76.0), Vector2(150.0, 25.0), STAND)
	# The cake.
	_oval(c + Vector2(0.0, 66.0), Vector2(105.0, 19.0), FROSTING_SHADE)
	draw_rect(Rect2(c + Vector2(-105.0, -36.0), Vector2(210.0, 102.0)), FROSTING)
	_oval(c + Vector2(0.0, 65.0), Vector2(105.0, 19.0), FROSTING)
	_oval(c + Vector2(0.0, -36.0), Vector2(105.0, 19.0), FROSTING_LIGHT)
	# A candle, with a flame that breathes.
	draw_rect(Rect2(c + Vector2(-5.0, -92.0), Vector2(10.0, 58.0)), FROSTING_LIGHT)
	for i in range(3):
		draw_line(c + Vector2(-5.0, -48.0 - 15.0 * i), c + Vector2(5.0, -55.0 - 15.0 * i), FROSTING_SHADE, 4.0, true)
	var breath: float = 0.0 if still else sin(_time * 5.0) * 0.08
	_oval(c + Vector2(0.0, -106.0), Vector2(6.5, 13.0 * (1.0 + breath)), Color(1.0, 0.78, 0.4))
	_oval(c + Vector2(0.0, -102.0), Vector2(3.2, 7.0 * (1.0 + breath)), Color(1.0, 0.94, 0.72))
	if still:
		return
	# The border, one dot at a time, then again from the start.
	var at: float = fposmod(_time / PACE, float(DOTS) + REST)
	var fade: float = 1.0 - smoothstep(float(DOTS) + REST - 1.5, float(DOTS) + REST, at)
	for i in range(DOTS):
		var grown: float = clampf(at - float(i), 0.0, 1.0)
		if grown <= 0.0:
			break
		var x: float = (float(i) / float(DOTS - 1) * 2.0 - 1.0)
		var spot: Vector2 = c + Vector2(x * 101.0, 65.0 + 17.0 * sqrt(maxf(1.0 - x * x, 0.0)))
		var reach: float = 12.5 * (1.0 - pow(1.0 - grown, 3.0))
		draw_circle(spot + Vector2(0.0, 1.5), reach, Color(STAND_SHADE, 0.5 * fade), true, -1.0, true)
		draw_circle(spot, reach, Color(CREAM, fade), true, -1.0, true)
		draw_circle(spot + Vector2(-0.25, -0.3) * reach, reach * 0.4, Color(1.0, 1.0, 1.0, 0.8 * fade), true, -1.0, true)


func _oval(middle: Vector2, reach: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(64):
		points.append(middle + Vector2(cos(TAU * i / 64.0), sin(TAU * i / 64.0)) * reach)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.2, true)
