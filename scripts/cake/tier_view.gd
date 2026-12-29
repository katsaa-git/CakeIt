class_name TierView
extends Node3D
## The visible side of one tier: its frosted mesh, its merged piping, its
## decorations, and a matching collision body in the unrotated collision tree.
## Also used for the stand's plate ("board"), which has no mesh of its own.

const COAT_SWEEP_SECONDS: float = 1.0

var tier_id: int = 0
var is_board: bool = false
var material: ShaderMaterial
var mesh_instance: MeshInstance3D
var strokes: StrokeBatch
## The decorations on this tier.
var decorations: DecorationLayer
## Per-tier copies of the piping and decoration materials (for edible glitter).
var materials: TierMaterials
## This tier's frame in the collision tree.
var collision_frame: Node3D

var _body: StaticBody3D
var _built_radius: float = -1.0
var _built_height: float = -1.0
var _built_shape: StringName = &""
var _coat_tween: Tween
var _move_tween: Tween
var _shape_tween: Tween
var _highlight: float = 0.0
var _highlight_goal: float = 0.0
var _dust_base: float = 0.0
var _sparkles: SparkleField
## The spatula's work on the graphics card (made on first use), whose data it
## shows, and whether it shows anything.
var _canvas: PaintCanvas
var _canvas_source: FrostPaint
var _paint_shown: bool = false
## The tier's own light mesh, and whether the dense one is on.
var _plain_mesh: Mesh
var _is_fine: bool = false


func setup(id: int, collision_root: Node3D, board: bool = false, board_radius: float = 2.0) -> void:
	tier_id = id
	is_board = board
	name = "Board" if board else "Tier%d" % id
	collision_frame = Node3D.new()
	collision_frame.name = name
	collision_root.add_child(collision_frame)

	if not board:
		material = Materials.new_tier_material()
		materials = TierMaterials.new()
		materials.register(material)
		material.set_shader_parameter("seed", float(id) * 0.137)
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "Frosting"
		add_child(mesh_instance)
	else:
		materials = TierMaterials.new(true)
		_body = _new_body(&"board")
		var shape := CylinderShape3D.new()
		shape.radius = board_radius
		shape.height = 0.1
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = -0.05
		_body.add_child(collision)

	strokes = StrokeBatch.new()
	strokes.setup(id, materials.buttercream, collision_frame)
	add_child(strokes)
	decorations = DecorationLayer.new()
	decorations.setup(id, null, materials)
	add_child(decorations)


## Matches the tier data: size, coat and height on the stack.
func sync(tier: TierData, base_y: float, animate: bool) -> void:
	collision_frame.position.y = base_y
	if animate and is_inside_tree():
		if _move_tween != null:
			_move_tween.kill()
		_move_tween = create_tween()
		_move_tween.tween_property(self, "position:y", base_y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		position.y = base_y
	if is_board or tier == null:
		return
	if not is_equal_approx(tier.radius, _built_radius) or not is_equal_approx(tier.height, _built_height) or tier.shape_id != _built_shape:
		var had_shape: bool = _built_radius > 0.0
		var old_scale := Vector3(_built_radius / tier.radius, _built_height / tier.height, _built_radius / tier.radius) if had_shape else Vector3.ONE
		if tier.shape_id != _built_shape:
			# A new outline: a soft squash, like a cake turned out of its tin.
			old_scale = Vector3(1.05, 0.86, 1.05)
		_rebuild_shape(tier)
		if animate and had_shape and is_inside_tree():
			# Grow or shrink smoothly into the new size (the data has already changed).
			scale = old_scale
			if _shape_tween != null:
				_shape_tween.kill()
			_shape_tween = create_tween()
			_shape_tween.tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	material.set_shader_parameter("layers", float(tier.layers))
	material.set_shader_parameter("sponge_color", _plain(tier.sponge))
	material.set_shader_parameter("filling_color", _plain(tier.filling))
	apply_coat(tier, false)
	materials.set_frame(tier.radius, tier.height, base_y, TierOutline.of_tier(tier))
	apply_shimmer(tier)


## Tells the coat what stands around it, for the shade in the corners.
func set_neighbours(ground_radius: float, above_radius: float, above_height: float, above_outline: TierOutline = null) -> void:
	if material != null:
		material.set_shader_parameter("ground_radius", ground_radius)
		material.set_shader_parameter("above", Vector2(above_radius, above_height))
		var shaped: bool = above_outline != null and not above_outline.is_round
		material.set_shader_parameter("above_shaped", shaped)
		if shaped:
			material.set_shader_parameter("above_map", above_outline.texture())


## Shows the tier's edible glitter (`rect` is the part of the mask that changed).
func apply_shimmer(tier: TierData, rect: Rect2i = Rect2i()) -> void:
	if materials != null:
		materials.set_dust(tier.shimmer, rect)
	if _sparkles == null and tier.has_shimmer():
		_sparkles = SparkleField.new()
		add_child(_sparkles)
	if _sparkles != null:
		_sparkles.refresh(tier.shimmer, tier.radius, tier.height, rect, TierOutline.of_tier(tier))


## This tier's canvas for the spatula, showing its paint as it is now. Null
## without a graphics card.
func canvas_for(tier: TierData) -> PaintCanvas:
	if material == null or not PaintCanvas.available():
		return null
	if _canvas == null:
		_canvas = PaintCanvas.new()
		var names: Array[StringName] = [&"paint_color_side", &"paint_color_top", &"paint_surface_side", &"paint_surface_top"]
		for i in range(names.size()):
			material.set_shader_parameter(names[i], _canvas.textures[i])
	_canvas.shape = Vector3(tier.radius, tier.height, TierShape.get_shape(tier.shape_id).edge_radius(tier))
	_canvas.set_outline(tier.shape_id)
	return _canvas


## Call before painting live: ends a coat still spreading, and shows the canvas.
func begin_painting(tier: TierData) -> PaintCanvas:
	if _coat_tween != null:
		apply_coat(tier, false)
	var canvas: PaintCanvas = canvas_for(tier)
	if canvas != null:
		_show_paint(true, true)
	return canvas


## Shows changed pieces of the tier's paint.
func apply_paint(tier: TierData, patches: Array[FrostPaint.Patch]) -> void:
	var canvas: PaintCanvas = canvas_for(tier)
	if canvas == null:
		return
	if _canvas_source != null and _canvas_source != tier.paint:
		_sync_paint(tier)
		return
	_canvas_source = tier.paint
	canvas.write(patches)
	_show_paint(true, true)


## Makes the canvas match the tier's data, if it does not already.
func _sync_paint(tier: TierData) -> void:
	if tier.paint == null:
		if _canvas != null and _canvas_source != null:
			_canvas.clear()
		_canvas_source = null
		_show_paint(false, false)
		return
	var canvas: PaintCanvas = canvas_for(tier)
	if canvas == null:
		return
	if _canvas_source != tier.paint:
		canvas.write(tier.paint.all_patches())
		_canvas_source = tier.paint
	_show_paint(true, true)


## `under` is for the coat that is there, `over` for the one spreading.
func _show_paint(under: bool, over: bool) -> void:
	_paint_shown = over
	material.set_shader_parameter("paint_shown", Vector2(1.0 if under else 0.0, 1.0 if over else 0.0))
	_use_mesh(under or over)


## Worked frosting stands out from the tier, which takes the dense mesh.
func _use_mesh(fine: bool) -> void:
	_is_fine = fine
	if mesh_instance == null or _plain_mesh == null:
		return
	mesh_instance.mesh = FineTierMesh.get_mesh() if fine else _plain_mesh
	var far: float = _built_radius * TierOutline.of(_built_shape).reach
	mesh_instance.custom_aabb = AABB(Vector3(-far, 0.0, -far), Vector3(far * 2.0, _built_height, far * 2.0)).grow(FrostPaint.HEIGHT_RANGE) if fine else AABB()
	material.set_shader_parameter("fine_mesh", fine)


func _rebuild_shape(tier: TierData) -> void:
	var shape: TierShape = TierShape.get_shape(tier.shape_id)
	_plain_mesh = shape.build_mesh(tier)
	mesh_instance.material_override = material
	material.set_shader_parameter("tier_radius", tier.radius)
	material.set_shader_parameter("tier_height", tier.height)
	_built_radius = tier.radius
	_built_height = tier.height
	_built_shape = tier.shape_id
	material.set_shader_parameter("tier_edge", shape.edge_radius(tier))
	_use_mesh(_is_fine)
	if _body != null:
		_body.queue_free()
	_body = _new_body(&"tier")
	var collision := CollisionShape3D.new()
	collision.shape = shape.build_collision(tier)
	_body.add_child(collision)


## Shows the tier's coat. When animated, the new coat spreads from the top
## centre down the sides.
func apply_coat(tier: TierData, animate: bool) -> void:
	if material == null:
		return
	if _coat_tween != null:
		_coat_tween.kill()
		_coat_tween = null
	var coated_value: float = 1.0 if tier.coated else 0.0
	if animate and is_inside_tree():
		# What is showing now becomes the "previous" coat.
		var sweep: float = material.get_shader_parameter("sweep")
		if sweep >= 0.5:
			material.set_shader_parameter("prev_color", material.get_shader_parameter("coat_color"))
			material.set_shader_parameter("prev_coated", material.get_shader_parameter("coated"))
			material.set_shader_parameter("prev_smoothness", material.get_shader_parameter("smoothness"))
			material.set_shader_parameter("prev_shine", material.get_shader_parameter("coat_shine"))
			material.set_shader_parameter("prev_look", material.get_shader_parameter("coat_look"))
		material.set_shader_parameter("coat_color", _plain(tier.coat_color))
		material.set_shader_parameter("coated", coated_value)
		material.set_shader_parameter("smoothness", tier.smoothness)
		material.set_shader_parameter("coat_shine", tier.coat_shine)
		material.set_shader_parameter("coat_look", CoatStyle.of_tier(tier).look)
		material.set_shader_parameter("sweep", 0.0)
		var was_painted: bool = _paint_shown
		if tier.paint != null:
			_sync_paint(tier)
			_show_paint(was_painted, true)
		else:
			# The old work stays until the new coat has covered it.
			_show_paint(was_painted, false)
		_coat_tween = create_tween()
		_coat_tween.tween_method(func(v: float) -> void: material.set_shader_parameter("sweep", v), 0.0, 1.0, COAT_SWEEP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_coat_tween.tween_callback(func() -> void:
			_coat_tween = null
			_sync_paint(tier))
	else:
		_sync_paint(tier)
		material.set_shader_parameter("coat_color", _plain(tier.coat_color))
		material.set_shader_parameter("prev_color", _plain(tier.coat_color))
		material.set_shader_parameter("coated", coated_value)
		material.set_shader_parameter("prev_coated", coated_value)
		material.set_shader_parameter("smoothness", tier.smoothness)
		material.set_shader_parameter("coat_shine", tier.coat_shine)
		material.set_shader_parameter("prev_smoothness", tier.smoothness)
		material.set_shader_parameter("prev_shine", tier.coat_shine)
		material.set_shader_parameter("coat_look", CoatStyle.of_tier(tier).look)
		material.set_shader_parameter("prev_look", CoatStyle.of_tier(tier).look)
		material.set_shader_parameter("sweep", 1.0)


## A colour as bare numbers: the engine turns every Color into linear light by
## itself, and the shader does so too, which made coats far stronger than the
## swatch that was picked (and than piping in the same colour).
static func _plain(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## Soft glow used when the tier tool hovers or selects this tier.
func set_highlight(amount: float) -> void:
	_highlight_goal = amount


## Plays a gentle drop-and-settle when a tier is added.
func play_drop_in() -> void:
	if not is_inside_tree():
		return
	var final_y: float = position.y
	position.y = final_y + 2.2
	scale = Vector3(0.96, 1.05, 0.96)
	if _move_tween != null:
		_move_tween.kill()
	_move_tween = create_tween()
	_move_tween.tween_property(self, "position:y", final_y, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_move_tween.tween_property(self, "scale", Vector3(1.05, 0.92, 1.05), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Shrinks away and frees itself (visual only; the collision goes right away).
func play_remove_and_free() -> void:
	if collision_frame != null:
		collision_frame.queue_free()
		collision_frame = null
	if not is_inside_tree():
		queue_free()
		return
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector3(1.04, 1.04, 1.04), 0.06)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	if material == null:
		return
	# While the tier glides to a new height on the stack, its dust glides too.
	if not is_equal_approx(position.y, _dust_base) and _built_radius > 0.0:
		_dust_base = position.y
		materials.set_frame(_built_radius, _built_height, position.y)
	if not is_equal_approx(_highlight, _highlight_goal):
		_highlight = move_toward(_highlight, _highlight_goal, delta * 4.0)
		material.set_shader_parameter("highlight", _highlight)


func _new_body(kind: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = CakePicker.LAYER_CAKE
	body.collision_mask = 0
	body.set_meta("tier_id", tier_id)
	body.set_meta("kind", kind)
	collision_frame.add_child(body)
	return body
