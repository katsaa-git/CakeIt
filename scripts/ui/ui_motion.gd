class_name UiMotion
extends RefCounted
## The interface's few movements, so everything opens and closes alike:
## quick, soft, and never in the way.

const OPEN: float = 0.24
const CLOSE: float = 0.14


## Shows a panel with a small spring out of `from` (0..1 across the panel;
## the middle if left out).
static func pop_in(panel: Control, from: Vector2 = Vector2(0.5, 0.5), smallest: float = 0.94) -> void:
	_stop(panel)
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2.ONE * smallest * _fit(panel)
	panel.pivot_offset_ratio = from
	var tween: Tween = panel.create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, OPEN * 0.6)
	tween.tween_property(panel, "scale", Vector2.ONE * _fit(panel), OPEN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	panel.set_meta("motion", tween)


## Open, and not already on its way out.
static func is_open(panel: Control) -> bool:
	return panel.visible and not panel.has_meta("closing")


static func pop_out(panel: Control) -> void:
	if not is_open(panel):
		return
	_stop(panel)
	_let_go(panel)
	var tween: Tween = panel.create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 0.0, CLOSE)
	tween.tween_property(panel, "scale", Vector2.ONE * 0.97 * _fit(panel), CLOSE)
	tween.chain().tween_callback(func() -> void:
		panel.visible = false
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE * _fit(panel))
	panel.set_meta("motion", tween)


static func fade_in(panel: Control, time: float = OPEN) -> void:
	_stop(panel)
	panel.visible = true
	panel.modulate.a = 0.0
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, time)
	panel.set_meta("motion", tween)


static func fade_out(panel: Control, time: float = CLOSE) -> void:
	if not is_open(panel):
		return
	_stop(panel)
	_let_go(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 0.0, time)
	tween.tween_callback(func() -> void:
		panel.visible = false
		panel.modulate.a = 1.0)
	panel.set_meta("motion", tween)


## Shrinks a wide panel when the window has less than `room` for it. It keeps
## hanging from `from` (0..1 across the panel).
static func fit_width(panel: Control, room: float, from: Vector2) -> void:
	var fit: float = minf(room / maxf(panel.get_combined_minimum_size().x, 1.0), 1.0)
	panel.set_meta("fit", fit)
	panel.pivot_offset_ratio = from
	var running: Tween = panel.get_meta("motion") as Tween if panel.has_meta("motion") else null
	if running == null or not running.is_running():
		panel.scale = Vector2.ONE * fit


static func _fit(panel: Control) -> float:
	return float(panel.get_meta("fit")) if panel.has_meta("fit") else 1.0


## A panel on its way out is only a picture: clicks go to what is behind it.
static func _let_go(panel: Control) -> void:
	panel.set_meta("closing", true)
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


static func _stop(panel: Control) -> void:
	if panel.has_meta("closing"):
		panel.remove_meta("closing")
		panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if not panel.has_meta("motion"):
		return
	var running := panel.get_meta("motion") as Tween
	if running != null and running.is_valid():
		running.kill()
