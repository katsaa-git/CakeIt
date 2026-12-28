class_name CakeView
extends Node3D
## Shows a CakeModel: one TierView per tier plus one for the stand's plate.
## It only ever reacts to the model's signals, so undo, redo, loading and
## tools all go through the same path.
##
## Stroke meshes come from three places, cheapest first:
##  1. the piping tool hands over the builder it already used while piping;
##  2. a small cache of recently removed strokes (so redo is instant);
##  3. otherwise the stroke is rebuilt from its data, a few per frame.

signal stroke_removed_visual(tier_view: TierView, pieces: Array[MeshArrays])
signal tier_added_visual(tier_view: TierView)
## Emitted once all queued strokes are built (after loading a cake).
signal build_queue_empty

const BUILD_BUDGET_USEC: int = 5000
const REMOVED_CACHE_SIZE: int = 96

var model: CakeModel
var collision_root: Node3D
var board_radius: float = 2.0

var _views: Dictionary = {}
var _board: TierView
## The soft shade of the cake on its plate.
var _contact: MeshInstance3D
var _build_queue: Array[StrokeData] = []
var _prebuilt: Dictionary = {}
var _removed_cache: Dictionary = {}
var _removed_order: Array[int] = []
var _was_building: bool = false
# The stroke currently being rebuilt from data, possibly across several frames.
var _job_stroke: StrokeData
var _job_builder: StrokeBuilder
var _job_index: int = 0


func setup(cake_model: CakeModel, new_collision_root: Node3D, plate_radius: float) -> void:
	model = cake_model
	collision_root = new_collision_root
	board_radius = plate_radius
	name = "CakeView"
	model.reset.connect(_on_reset)
	model.tiers_changed.connect(_on_tiers_changed)
	model.tier_coat_changed.connect(_on_coat_changed)
	model.tier_shimmer_changed.connect(_on_shimmer_changed)
	model.tier_paint_changed.connect(_on_paint_changed)
	model.stroke_added.connect(_on_stroke_added)
	model.stroke_removed.connect(_on_stroke_removed)
	model.decoration_added.connect(_on_decoration_added)
	model.decoration_removed.connect(_on_decoration_removed)
	_board = TierView.new()
	_board.setup(CakeModel.BOARD_ID, collision_root, true, board_radius)
	_board.decorations.model = model
	add_child(_board)
	_contact = MeshInstance3D.new()
	_contact.name = "ContactShade"
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * board_radius * 2.0
	_contact.mesh = disc
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://art/shaders/contact_shade.gdshader")
	shade.set_shader_parameter("plate_radius", board_radius)
	_contact.material_override = shade
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact.position.y = 0.003
	add_child(_contact)
	_on_reset()


func view_for(tier_id: int) -> TierView:
	if tier_id == CakeModel.BOARD_ID:
		return _board
	return _views.get(tier_id)


func tier_views() -> Array[TierView]:
	var out: Array[TierView] = []
	for tier in model.tiers:
		var view: TierView = _views.get(tier.id)
		if view != null:
			out.append(view)
	return out


## The piping tool calls this just before adding its stroke, so the stroke
## appears with the exact geometry (and the very meshes) the player watched
## being piped. `display` is the node showing it; the batch adopts it.
func offer_prebuilt(stroke_id: int, builder: StrokeBuilder, display: Node3D = null) -> void:
	offer_geometry(stroke_id, builder.pieces, builder.collision_faces, display)


func offer_geometry(stroke_id: int, pieces: Array[MeshArrays], faces: PackedVector3Array, display: Node3D = null) -> void:
	_prebuilt[stroke_id] = [pieces, faces, display]


## Keeps the geometry of a stroke a tool has taken off the cake, so undo can
## put it back at once.
func keep_geometry(stroke: StrokeData, pieces: Array[MeshArrays], faces: PackedVector3Array) -> void:
	var key: int = stroke.get_instance_id()
	_removed_order.erase(key)
	_removed_cache[key] = [pieces, faces, stroke]
	_removed_order.append(key)
	while _removed_order.size() > REMOVED_CACHE_SIZE:
		_removed_cache.erase(_removed_order.pop_front())


func is_building() -> bool:
	return not _build_queue.is_empty()


## Builds every queued stroke now (tests and benchmarks).
func flush() -> void:
	while not _build_queue.is_empty():
		_build_step(1 << 30)
	for view in _all_views():
		view.strokes.flush()
		view.decorations.flush()


## Shows decoration changes right away instead of at the end of the frame
## (so a tool can swap its live preview for the real thing without a gap).
## Lets decorations that started popping while being placed finish their
## little bounce on their tier.
func continue_pops(pops: Dictionary) -> void:
	if pops.is_empty():
		return
	for view in _all_views():
		view.decorations.continue_pops(pops)


func flush_decorations() -> void:
	for view in _all_views():
		view.decorations.flush()


func stats() -> Dictionary:
	var chunks: int = 0
	var strokes: int = 0
	var pending: int = 0
	for view in _all_views():
		chunks += view.strokes.chunk_count()
		strokes += view.strokes.stroke_count()
		pending += view.strokes.pending_count()
	return {"chunks": chunks, "strokes": strokes, "pending_merge": pending, "queued_builds": _build_queue.size()}


func _all_views() -> Array[TierView]:
	var out: Array[TierView] = [_board]
	out.append_array(tier_views())
	return out


func _process(_delta: float) -> void:
	# Lets the decoration shaders find where each piece sits on its tier
	# (for edible glitter), however the turntable has turned.
	RenderingServer.global_shader_parameter_set(&"cake_from_world", Projection(get_parent_node_3d().global_transform.affine_inverse() if get_parent_node_3d() != null else Transform3D.IDENTITY))
	if _build_queue.is_empty():
		if _was_building:
			_was_building = false
			build_queue_empty.emit()
		return
	_was_building = true
	_build_step(BUILD_BUDGET_USEC)


## Builds queued strokes for up to `budget_usec`. A long stroke can be paused
## halfway and continued next frame, so loading never causes a spike.
func _build_step(budget_usec: int) -> void:
	var started: int = Time.get_ticks_usec()
	while not _build_queue.is_empty() and Time.get_ticks_usec() - started < budget_usec:
		var stroke: StrokeData = _build_queue[0]
		if _job_builder == null or _job_stroke != stroke:
			_job_stroke = stroke
			_job_builder = StrokeBuilder.for_stroke(stroke, Content.recipe(stroke.tip_id, stroke.technique_id))
			_job_index = 0
		var count: int = stroke.points.size()
		while _job_index < count and Time.get_ticks_usec() - started < budget_usec:
			var end: int = mini(_job_index + 16, count)
			for i in range(_job_index, end):
				_job_builder.add_sample(stroke.points[i], stroke.normals[i], stroke.pressures[i])
			_job_index = end
		if _job_index < count:
			return
		_job_builder.finish()
		_build_queue.pop_front()
		var view: TierView = view_for(stroke.tier_id)
		if view != null:
			view.strokes.add(stroke.id, _job_builder.pieces, _job_builder.collision_faces)
		_job_builder = null
		_job_stroke = null


# --- Model signals -------------------------------------------------------------------

func _on_reset() -> void:
	for view: TierView in _views.values():
		view.collision_frame.queue_free()
		view.queue_free()
	_views.clear()
	_board.strokes.clear_all()
	_board.decorations.clear()
	_build_queue.clear()
	_job_builder = null
	_job_stroke = null
	_prebuilt.clear()
	_sync_tiers(false)
	for stroke in model.strokes:
		_build_queue.append(stroke)
	for decoration in model.decorations:
		_on_decoration_added(decoration)


func _on_tiers_changed() -> void:
	_sync_tiers(true)


func _sync_tiers(animate: bool) -> void:
	var alive: Dictionary = {}
	var y: float = 0.0
	for tier in model.tiers:
		alive[tier.id] = true
		var view: TierView = _views.get(tier.id)
		var is_new: bool = view == null
		if is_new:
			view = TierView.new()
			view.setup(tier.id, collision_root)
			view.decorations.model = model
			add_child(view)
			_views[tier.id] = view
		view.sync(tier, y, animate and not is_new)
		var place: int = model.tiers.find(tier)
		var on_top: TierData = model.tiers[place + 1] if place + 1 < model.tiers.size() else null
		view.set_neighbours(model.tiers[place - 1].radius if place > 0 else board_radius, on_top.radius if on_top != null else 0.0, on_top.height if on_top != null else 0.0, TierOutline.of_tier(on_top) if on_top != null else null)
		if is_new and animate:
			view.play_drop_in()
			tier_added_visual.emit(view)
		y += tier.height
	_contact.visible = not model.tiers.is_empty()
	if _contact.visible:
		(_contact.material_override as ShaderMaterial).set_shader_parameter("cake_radius", model.tiers[0].radius)
		var outline := TierOutline.of_tier(model.tiers[0])
		(_contact.material_override as ShaderMaterial).set_shader_parameter("outline_map", outline.texture())
		(_contact.material_override as ShaderMaterial).set_shader_parameter("outline_reach", 0.0 if outline.is_round else outline.reach)
		(_contact.material_override as ShaderMaterial).set_shader_parameter("cake_height", y)
	for id: int in _views.keys():
		if not alive.has(id):
			var view: TierView = _views[id]
			_views.erase(id)
			view.play_remove_and_free()


func _on_coat_changed(tier: TierData, animate: bool) -> void:
	var view: TierView = _views.get(tier.id)
	if view != null:
		view.apply_coat(tier, animate)


func _on_shimmer_changed(tier: TierData, rect: Rect2i) -> void:
	var view: TierView = _views.get(tier.id)
	if view != null:
		view.apply_shimmer(tier, rect)


func _on_paint_changed(tier: TierData, patches: Array[FrostPaint.Patch]) -> void:
	var view: TierView = _views.get(tier.id)
	if view != null:
		view.apply_paint(tier, patches)


func _on_stroke_added(stroke: StrokeData) -> void:
	var view: TierView = view_for(stroke.tier_id)
	if view == null:
		return
	var offered: Array = _prebuilt.get(stroke.id, [])
	if not offered.is_empty():
		_prebuilt.erase(stroke.id)
		view.strokes.add(stroke.id, offered[0], offered[1], offered[2])
		return
	# (By object, not id: a stroke that was moved or recoloured is another
	# object with the same id, and undo wants the old one back.)
	var cached: Array = _removed_cache.get(stroke.get_instance_id(), [])
	if not cached.is_empty():
		_removed_cache.erase(stroke.get_instance_id())
		_removed_order.erase(stroke.get_instance_id())
		view.strokes.add(stroke.id, cached[0], cached[1])
		return
	_build_queue.append(stroke)


func _on_stroke_removed(stroke: StrokeData) -> void:
	_build_queue.erase(stroke)
	var view: TierView = view_for(stroke.tier_id)
	if view == null:
		return
	var removed: Array = view.strokes.remove(stroke.id)
	if removed.is_empty():
		return
	var body_pieces: Array[MeshArrays] = removed[0]
	# Keep the geometry for a quick redo.
	keep_geometry(stroke, body_pieces, removed[1])
	stroke_removed_visual.emit(view, body_pieces)


func _on_decoration_added(decoration: DecorationData) -> void:
	var view: TierView = view_for(decoration.tier_id)
	if view != null:
		view.decorations.add(decoration)


func _on_decoration_removed(decoration: DecorationData) -> void:
	var view: TierView = view_for(decoration.tier_id)
	if view != null:
		view.decorations.remove(decoration)
