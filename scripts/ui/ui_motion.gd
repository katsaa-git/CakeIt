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
	panel.scale = Vector2.ONE * smallest
	panel.pivot_offset_ratio = from
	var tween: Tween = panel.create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, OPEN * 0.6)
	tween.tween_property(panel, "scale", Vector2.ONE, OPEN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	panel.set_meta("motion", tween)


static func pop_out(panel: Control) -> void:
	if not panel.visible:
		return
	_stop(panel)
	var tween: Tween = panel.create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 0.0, CLOSE)
	tween.tween_property(panel, "scale", Vector2.ONE * 0.97, CLOSE)
	tween.chain().tween_callback(func() -> void:
		panel.visible = false
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE)
	panel.set_meta("motion", tween)


static func fade_in(panel: Control, time: float = OPEN) -> void:
	_stop(panel)
	panel.visible = true
	panel.modulate.a = 0.0
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, time)
	panel.set_meta("motion", tween)


static func fade_out(panel: Control, time: float = CLOSE) -> void:
	if not panel.visible:
		return
	_stop(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 0.0, time)
	tween.tween_callback(func() -> void:
		panel.visible = false
		panel.modulate.a = 1.0)
	panel.set_meta("motion", tween)


static func _stop(panel: Control) -> void:
	if not panel.has_meta("motion"):
		return
	var running := panel.get_meta("motion") as Tween
	if running != null and running.is_valid():
		running.kill()
