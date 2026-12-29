class_name FadeIn
extends CanvasLayer
## The start screen: a little cake being piped and the game's name, there from
## the first frame while the bakery is put together. Behind it, a few warm-up pieces (sprinkles,
## sugar lace, fondant letters, a candle, a dot of piping, a puff of sugar)
## are drawn right in front of the camera, so the GPU prepares their shaders
## now instead of stuttering the first time you use them. The fade lifts
## once frames come steadily (or after a few seconds at most).

## Shortest and longest time the cream screen stays up, in seconds.
const MIN_HOLD: float = 0.6
const MAX_HOLD: float = 4.0
## Frames in a row that must be quicker than this (ms) before fading.
const STEADY_FRAMES: int = 6
const STEADY_MS: float = 34.0
const FADE_TIME: float = 0.7

## While this says true the screen stays covered (a cake is being fetched).
var wait_for: Callable

var _rect: ColorRect
var _picture: StartPicture
var _title: Label
## The game is built; from now on only the frames have to settle.
var _started: bool = false
var _warm: Node3D
var _held: float = 0.0
var _steady: int = 0
var _fading: bool = false


## Covers the screen straight away, before anything else is made.
func cover() -> void:
	name = "FadeIn"
	layer = 100
	_rect = ColorRect.new()
	_rect.color = UiTheme.PANEL_SOLID
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Clicks wait until the cake is showing.
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rect)
	_picture = StartPicture.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.add_child(_picture)
	_title = Label.new()
	_title.text = String(ProjectSettings.get_setting("application/config/name", ""))
	_title.add_theme_font_override("font", UiTheme.font(true))
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_color_override("font_color", UiTheme.TEXT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.offset_top = 178.0
	_rect.add_child(_title)


## Everything is made: lift the cover as soon as it runs smoothly.
func start(main: Node3D) -> void:
	_warm = _build_warmup(main)
	_started = true


func _process(delta: float) -> void:
	if _fading or not _started:
		return
	_held += delta
	_steady = _steady + 1 if delta * 1000.0 < STEADY_MS else 0
	if wait_for.is_valid() and wait_for.call():
		_steady = 0
		return
	if (_held >= MIN_HOLD and _steady >= STEADY_FRAMES) or _held >= MAX_HOLD:
		_fading = true
		if is_instance_valid(_warm):
			_warm.queue_free()
		# (Clicks count again once the cake can be seen through it.)
		get_tree().create_timer(FADE_TIME * 0.5).timeout.connect(func() -> void: _rect.mouse_filter = Control.MOUSE_FILTER_IGNORE)
		# The drawing goes first, so it never hangs over the real cake.
		for part: Control in [_picture, _title]:
			create_tween().tween_property(part, "modulate:a", 0.0, FADE_TIME * 0.35)
		var tween: Tween = create_tween()
		tween.tween_property(_rect, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(queue_free)


## A little cluster of the game's materials just in front of the camera.
func _build_warmup(main: Node3D) -> Node3D:
	var camera: Camera3D = main.get("camera")
	var root := Node3D.new()
	root.name = "ShaderWarmup"
	main.add_child(root)
	root.global_transform = camera.global_transform.translated_local(Vector3(0.0, 0.0, -1.5))
	var model := CakeModel.new()
	model.make_default()
	var layer := DecorationLayer.new()
	layer.setup(model.tiers[0].id, model)
	root.add_child(layer)
	var picks: Array[StringName] = [&"rainbow_sprinkles", &"lace_trim", &"fondant_letters", &"candle", &"gold_dragees"]
	for i in range(picks.size()):
		var definition := Content.decoration(picks[i]) as DecorationDefinition
		if definition == null:
			continue
		var piece := DecorationData.new()
		piece.id = i + 1
		piece.def_id = definition.id
		piece.color = Color.WHITE
		piece.shine = 1.0 if i % 2 == 0 else 0.0
		piece.text = "A"
		piece.path = PackedFloat32Array([0.0, 1.0])
		piece.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3.ONE * 0.4), Vector3((float(i) - 2.0) * 0.12, 0.0, 0.0))
		layer.add(piece)
	layer.flush()
	# A dot of piping in its own material, and a puff of sugar.
	var dot := StrokeBuilder.new(Content.tips()[0], 0.05, Color.WHITE, 1)
	dot.add_sample(Vector3.ZERO, Vector3.BACK, 1.0)
	dot.finish()
	var mesh := MeshInstance3D.new()
	var all := MeshArrays.new()
	for piece in dot.pieces:
		all.append(piece)
	mesh.mesh = all.to_mesh(Materials.buttercream())
	mesh.position = Vector3(0.0, -0.12, 0.0)
	root.add_child(mesh)
	var juice := main.get_node_or_null("Juice") as Juice
	if juice != null:
		juice.puff(root.global_position + Vector3(0.0, 0.1, 0.0), Color.WHITE, 4)
	return root
