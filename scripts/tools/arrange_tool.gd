class_name ArrangeTool
extends DecoratingTool
## Rearranges what is already on the cake. Pieces glow under the pointer;
## click one to choose it (Shift adds more, a double click takes the whole
## string or spray it was placed with), then
##   drag it          it slides over the cake, up the sides and across tiers;
##   turn, resize     with the knobs round it, the shelf, or the keys;
##   recolour         by picking a colour; copy, straighten or remove.
## A ribbon slides up, down and round its tier; a drip slides round the rim.
##
## While a piece is being changed it is taken out of the cake's own layer and
## shown "in the hand". The cake's data only changes when the change is done,
## as one undo step. Small changes in a row (a few turns of the wheel) are
## gathered into one step too.

signal selection_changed
## The chosen pieces look different now (turned, resized, being moved).
signal edited
signal picked_up(world_position: Vector3)
signal set_down(world_position: Vector3)
## Every 15 degrees while turning, and every few percent while resizing.
signal clicked_round
signal removed(world_positions: PackedVector3Array, colors: PackedColorArray)
signal copied

const DRAG_START: float = 6.0
## Changes in a row become one undo step until this long after the last.
const SETTLE: float = 0.45
const LIFT: float = 0.05
const TURN_STEP: float = PI / 12.0
const SIZE_STEP: float = 1.06
const HOVER_GLOW := Color(1.0, 0.985, 0.95, 0.95)
## Bigger groups move as one stiff piece and settle onto the surface at the
## end, so a thousand sprinkles never slow the drag down.
const EXACT_LIMIT: int = 60


## One piece in the hand.
class Held:
	var before: DecorationData
	## The piece as it will be when let go.
	var now: DecorationData
	var definition: DecorationDefinition
	## The surface it sits on: point (tier frame, without the sink) and normal.
	var normal := Vector3.UP
	## Where it is seen from the piece being dragged.
	var offset := Transform3D.IDENTITY


var picker: PiecePicker
## A knob is being held: the change stays open however long the hand rests.
var adjusting: bool = false

var _hand: PieceLayers
var _hover_glow: PieceLayers
var _chosen_glow: PieceLayers
var _selected: Dictionary = {}
var _hover: DecorationData
var _hover_state: Array = []
var _held: Array[Held] = []
var _label: String = ""
var _settle: float = 0.0

var _press_piece: DecorationData
var _press_at := Vector2.ZERO
## Clicking a piece of a chosen group picks just that one, unless it drags.
var _narrow_on_release: bool = false
var _dragging: bool = false
## From the pointer to the dragged piece's foot, in pixels.
var _grab_offset := Vector2.ZERO
var _anchor: Held
var _anchor_frame := Basis.IDENTITY
var _anchor_start := Transform3D.IDENTITY
var _band_grab := Vector2.ZERO
## A big group is moved as one: how far it has gone (cake frame).
var _stiff := Transform3D.IDENTITY
var _lift: float = 0.0
var _last_click: int = -10000
var _last_click_id: int = 0
var _warned: bool = false
var _glow_dirty: bool = true
var _turned: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	tool_id = &"arrange"


func setup(new_context: EditorContext) -> void:
	super.setup(new_context)
	picker = PiecePicker.new(context)
	_hand = PieceLayers.new(context)
	_hover_glow = PieceLayers.new(context, _glow(HOVER_GLOW, 3.0, Color(0.36, 0.2, 0.15, 0.35), 4.5))
	_chosen_glow = PieceLayers.new(context, _glow(HOVER_GLOW, 3.5, UiTheme.ACCENT.darkened(0.12), 7.0))
	var model: CakeModel = context.model
	model.decoration_added.connect(func(_d: DecorationData) -> void: _glow_dirty = true)
	model.decoration_removed.connect(func(_d: DecorationData) -> void: _glow_dirty = true)
	model.reset.connect(_on_reset)
	context.color_changed.connect(func(_c: Color) -> void: _recolor())
	context.mix_changed.connect(func(mix: PackedColorArray) -> void:
		if not mix.is_empty():
			_recolor())


## A pale line with a darker one outside it: it shows on any colour of cake.
static func _glow(color: Color, width: float, edge: Color, edge_width: float) -> ShaderMaterial:
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://art/shaders/piece_mask.gdshader")
	mask.render_priority = 10
	var last: ShaderMaterial = mask
	for part: Array in [[edge, edge_width], [color, width]]:
		var line := ShaderMaterial.new()
		line.shader = preload("res://art/shaders/piece_glow.gdshader")
		line.set_shader_parameter("glow_color", part[0])
		line.set_shader_parameter("width", part[1])
		line.render_priority = last.render_priority + 1
		last.next_pass = line
		last = line
	return mask


func activate() -> void:
	_glow_dirty = true


func deactivate() -> void:
	finish_now()
	_hover = null
	_hover_glow.clear()
	_chosen_glow.clear()
	select([])


func _on_reset() -> void:
	# Everything was replaced: what was in the hand is gone.
	_held.clear()
	_hand.clear()
	_dragging = false
	_press_piece = null
	_hover = null
	_glow_dirty = true


# --- Choosing -------------------------------------------------------------------

func has_selection() -> bool:
	return not _selected.is_empty()


## The chosen pieces as they look right now (mid-change too).
func selection() -> Array[DecorationData]:
	var out: Array[DecorationData] = []
	if not _held.is_empty():
		for held in _held:
			out.append(held.now)
		return out
	for id: int in _selected:
		var piece: DecorationData = context.model.decoration_by_id(id)
		if piece != null:
			out.append(piece)
	return out


func select(ids: Array) -> void:
	_commit()
	if ids.is_empty() and _selected.is_empty():
		return
	_selected.clear()
	for id: int in ids:
		if context.model.decoration_by_id(id) != null:
			_selected[id] = true
	_glow_dirty = true
	selection_changed.emit()


func select_all() -> void:
	select(context.model.decorations.map(func(piece: DecorationData) -> int: return piece.id))


## Takes everything that was placed together with the chosen pieces.
func select_set() -> void:
	var sets: Dictionary = {}
	for piece in selection():
		if piece.set_id != 0:
			sets[piece.set_id] = true
	if sets.is_empty():
		return
	var ids: Array = _selected.keys()
	for piece in context.model.decorations:
		if sets.has(piece.set_id) and not _selected.has(piece.id):
			ids.append(piece.id)
	select(ids)


## True if more pieces were placed along with the chosen ones.
func has_more_in_set() -> bool:
	var sets: Dictionary = {}
	for piece in selection():
		if piece.set_id != 0:
			sets[piece.set_id] = true
	if sets.is_empty():
		return false
	for piece in context.model.decorations:
		if sets.has(piece.set_id) and not _selected.has(piece.id):
			return true
	return false


## Undo and redo can take chosen pieces away.
func _prune() -> void:
	var gone: bool = false
	for id: int in _selected.keys():
		if context.model.decoration_by_id(id) == null:
			_selected.erase(id)
			gone = true
	if gone:
		selection_changed.emit()
	else:
		edited.emit()


# --- Pointer --------------------------------------------------------------------

func press(hit: CakePicker.Hit, screen_position: Vector2) -> bool:
	_commit()
	_warned = false
	_narrow_on_release = false
	var piece: DecorationData = picker.pick(screen_position, hit)
	var now: int = Time.get_ticks_msec()
	var again: bool = piece != null and piece.id == _last_click_id and now - _last_click < 380
	_last_click = now
	_last_click_id = piece.id if piece != null else 0
	var add: bool = Input.is_key_pressed(KEY_SHIFT)
	if piece == null:
		if not add:
			select([])
		return false
	_press_piece = piece
	_press_at = screen_position
	if again:
		select([piece.id])
		select_set()
	elif add:
		var ids: Array = _selected.keys()
		if _selected.has(piece.id):
			ids.erase(piece.id)
			_press_piece = null
		else:
			ids.append(piece.id)
		select(ids)
	elif not _selected.has(piece.id):
		select([piece.id])
	else:
		_narrow_on_release = _selected.size() > 1
	return true


func release() -> void:
	if _dragging:
		_drop()
	elif _narrow_on_release and _press_piece != null:
		select([_press_piece.id])
	_press_piece = null
	_narrow_on_release = false


func finish_now() -> void:
	release()
	_commit()


func is_busy() -> bool:
	return _press_piece != null or not _held.is_empty()


func is_dragging() -> bool:
	return _dragging


## A piece near the rim of the stand can be picked up instead of spinning it.
func claims_pointer(hit: CakePicker.Hit, screen_position: Vector2) -> bool:
	return picker.pick(screen_position, hit) != null


func cursor_shape() -> Input.CursorShape:
	if _dragging:
		return Input.CURSOR_MOVE
	return Input.CURSOR_POINTING_HAND if _hover != null else Input.CURSOR_ARROW


func update(delta: float, hit: CakePicker.Hit, screen_position: Vector2) -> void:
	if _press_piece != null and not _dragging and screen_position.distance_to(_press_at) > DRAG_START:
		_begin_drag()
	if _dragging:
		_drag_to(screen_position)
		_lift = minf(_lift + delta * 9.0, 1.0)
		_show_held()
	elif not _held.is_empty() and not adjusting:
		_settle -= delta
		if _settle <= 0.0:
			_commit()
	_update_hover(hit, screen_position)
	if _glow_dirty:
		_glow_dirty = false
		_prune()
		_chosen_glow.show(selection())


func _update_hover(hit: CakePicker.Hit, screen_position: Vector2) -> void:
	var over: DecorationData = null
	if not is_busy() and not context.pointer_over_ui:
		# Only look again when something moved.
		var state: Array = [screen_position, context.camera.global_transform, context.turntable.angle, _glow_dirty]
		if state == _hover_state:
			return
		_hover_state = state
		over = picker.pick(screen_position, hit)
	else:
		_hover_state = []
	if over == _hover:
		return
	_hover = over
	var shown: Array[DecorationData] = []
	if _hover != null and not _selected.has(_hover.id):
		shown.append(_hover)
	_hover_glow.show(shown)


# --- In the hand ------------------------------------------------------------------

## Takes the chosen pieces off the cake (only on screen) to change them.
func _hold(label: String) -> bool:
	if not _held.is_empty():
		_label = label
		return true
	for piece in selection():
		var held := Held.new()
		held.before = piece
		held.now = piece.duplicate_data()
		held.definition = Content.decoration(piece.def_id) as DecorationDefinition
		if held.definition == null:
			continue
		held.normal = _normal_under(piece, held.definition)
		_held.append(held)
	if _held.is_empty():
		return false
	_label = label
	_lift = 0.0
	for held in _held:
		var view: TierView = context.view.view_for(held.before.tier_id)
		if view != null:
			view.decorations.remove(held.before)
	context.view.flush_decorations()
	_hover = null
	_hover_glow.show([] as Array[DecorationData])
	return true


## The surface a piece sits on. Its own up direction may be tilted, so this
## asks the cake.
func _normal_under(piece: DecorationData, definition: DecorationDefinition) -> Vector3:
	if PieceMoves.goes_round(definition):
		return Vector3.UP
	var up: Vector3 = piece.transform.basis.y.normalized()
	var at: Vector3 = piece.transform.origin + _base(piece.tier_id)
	var hit: CakePicker.Hit = context.picker.pick_ray(at + up * 0.25, -up)
	if hit == null or hit.cake_position.distance_to(at) > 0.2:
		return up
	return PieceMoves.calm_normal(hit, context.model)


func _base(tier_id: int) -> Vector3:
	return Vector3(0.0, context.model.tier_base_y(tier_id), 0.0)


func _moves_stiff() -> bool:
	return _dragging and _held.size() > EXACT_LIMIT and not PieceMoves.goes_round(_anchor.definition)


func _show_held() -> void:
	if _moves_stiff():
		var motion := Transform3D(_stiff.basis, _stiff.origin + _anchor.normal * LIFT * _lift)
		_hand.shift(motion)
		_chosen_glow.shift(motion)
		return
	var shown: Array[DecorationData] = []
	for held in _held:
		var piece: DecorationData = held.now
		if _lift > 0.0 and not PieceMoves.goes_round(held.definition):
			piece = piece.duplicate_data()
			piece.transform.origin += held.normal * LIFT * _lift
		shown.append(piece)
	_hand.show(shown)
	_chosen_glow.show(shown)
	edited.emit()


## Makes the change real: one undo step, unless nothing changed after all.
func _commit() -> void:
	if _held.is_empty():
		return
	var before: Array[DecorationData] = []
	var after: Array[DecorationData] = []
	var changed: bool = false
	for held in _held:
		if context.model.decoration_by_id(held.before.id) == null:
			continue
		before.append(held.before)
		after.append(held.now)
		changed = changed or not _same(held.before, held.now)
	_held.clear()
	if changed:
		context.commands.run(EditDecorationsCommand.new(before, after, _label))
	else:
		for piece in before:
			var view: TierView = context.view.view_for(piece.tier_id)
			if view != null:
				view.decorations.add(piece)
	context.view.flush_decorations()
	_hand.clear()
	_glow_dirty = true


static func _same(a: DecorationData, b: DecorationData) -> bool:
	return a.tier_id == b.tier_id and a.transform.is_equal_approx(b.transform) and a.path == b.path and a.color == b.color and a.shine == b.shine and a.text == b.text


## Puts everything back as it was before this change.
func cancel() -> void:
	for held in _held:
		held.now = held.before
	_dragging = false
	_press_piece = null
	_commit()
	edited.emit()


func _touch_up() -> void:
	_settle = SETTLE
	_show_held()


# --- Dragging ---------------------------------------------------------------------

func _begin_drag() -> void:
	if not _selected.has(_press_piece.id) or not _hold("Move"):
		_press_piece = null
		return
	_dragging = true
	_narrow_on_release = false
	_anchor = _held[0]
	for held in _held:
		if held.now.id == _press_piece.id:
			_anchor = held
	if not PieceMoves.goes_round(_anchor.definition):
		_leave_rings()
	_stiff = Transform3D.IDENTITY
	if _held.size() > EXACT_LIMIT:
		# Shown once; from here on the whole group is moved as one.
		var shown: Array[DecorationData] = []
		for held in _held:
			shown.append(held.now)
		_hand.show(shown)
		_chosen_glow.show(shown)
	_start_from(_anchor)
	var screen: Vector2 = _screen(_anchor.now.transform.origin + _base(_anchor.now.tier_id))
	_grab_offset = screen - _press_at
	if PieceMoves.goes_round(_anchor.definition):
		_grab_offset = Vector2.ZERO
		_band_grab = Vector2(NAN, NAN)
	picked_up.emit(context.picker.to_world(_anchor.now.transform.origin + _base(_anchor.now.tier_id)))


## Ribbons and drips stay where they are when other pieces are dragged.
func _leave_rings() -> void:
	var moving: Array[Held] = []
	for held in _held:
		if not PieceMoves.goes_round(held.definition):
			moving.append(held)
			continue
		var view: TierView = context.view.view_for(held.before.tier_id)
		if view != null:
			view.decorations.add(held.before)
	_held = moving
	context.view.flush_decorations()


## Remembers where every held piece is, seen from the one being dragged.
func _start_from(anchor: Held) -> void:
	_anchor_frame = anchor.now.transform.basis.orthonormalized()
	_anchor_start = Transform3D(_anchor_frame, _foot(anchor) + _base(anchor.now.tier_id))
	var inverse: Transform3D = _anchor_start.affine_inverse()
	for held in _held:
		held.offset = inverse * Transform3D(held.now.transform.basis, _foot(held) + _base(held.now.tier_id))


## Where a piece touches the surface (its own origin is a little under it).
func _foot(held: Held) -> Vector3:
	return held.now.transform.origin + held.normal * PieceMoves.sink(held.definition, PieceMoves.size_of(held.now))


func _screen(cake_point: Vector3) -> Vector2:
	return context.camera.unproject_position(context.picker.to_world(cake_point))


func _drag_to(screen_position: Vector2) -> void:
	if PieceMoves.goes_round(_anchor.definition):
		_slide_round(_anchor, screen_position)
		return
	var hit: CakePicker.Hit = context.picker.pick(screen_position + _grab_offset)
	if hit == null:
		# Off the cake: it waits at the last good spot.
		return
	_move_anchor(hit)


## Moves the dragged piece to `hit` and everything else along with it.
func _move_anchor(hit: CakePicker.Hit) -> void:
	var normal: Vector3 = PieceMoves.calm_normal(hit, context.model)
	if _anchor.definition.top_only and normal.y <= 0.6:
		if not _warned:
			_warned = true
			context.toast("%s stays on top of a tier" % _anchor.definition.display_name)
		return
	var to_side: bool = (normal.y > 0.6) != (_anchor.normal.y > 0.6)
	if (to_side or hit.tier_id != _anchor.now.tier_id) and _is_wide():
		if not _warned:
			_warned = true
			context.toast("This group is too wide to leave its place")
		return
	var facing: bool = _anchor.definition.facing == DecorationDefinition.Facing.VIEWER
	if _anchor.definition.align == DecorationDefinition.Align.SURFACE:
		var turn: float = 0.0
		if to_side and facing:
			turn = _turn_from_view(_anchor_frame, _anchor.normal)
		_anchor_frame = PieceMoves.carried(_anchor_frame, _anchor.normal, normal)
		if to_side and facing:
			# Words and hearts keep the right way up when they change from the
			# top to the side.
			_anchor_frame = _facing_view(_anchor_frame.y.normalized()) * Basis(Vector3.UP, turn)
	_anchor.normal = normal
	_settle_piece(_anchor, _anchor_frame, hit.tier_id, hit.local_position)
	if _held.size() == 1:
		return
	var frame := Transform3D(_anchor_frame, hit.cake_position)
	if _moves_stiff():
		_stiff = frame * _anchor_start.affine_inverse()
		return
	for held in _held:
		if held == _anchor or PieceMoves.goes_round(held.definition):
			continue
		_follow(held, frame * held.offset)


## Lands one piece of a group near where it would be if the group were stiff.
func _follow(held: Held, wanted: Transform3D) -> void:
	var basis: Basis = wanted.basis if held.definition.align == DecorationDefinition.Align.SURFACE else held.now.transform.basis
	var up: Vector3 = wanted.basis.y.normalized()
	var hit: CakePicker.Hit = context.picker.pick_ray(wanted.origin + up * 0.3, -up)
	if hit == null or hit.cake_position.distance_to(wanted.origin) > 0.6 or (held.definition.top_only and hit.cake_normal.y <= 0.6):
		# Over the edge: it drops onto whatever is below.
		hit = context.picker.pick_ray(wanted.origin + Vector3.UP * 0.3, Vector3.DOWN)
	if hit == null or (held.definition.top_only and hit.cake_normal.y <= 0.6):
		return
	var normal: Vector3 = PieceMoves.calm_normal(hit, context.model)
	held.normal = normal
	if held.definition.align == DecorationDefinition.Align.SURFACE:
		basis = PieceMoves.carried(basis, up, normal)
	_settle_piece(held, basis.orthonormalized(), hit.tier_id, hit.local_position)


func _settle_piece(held: Held, turned: Basis, tier_id: int, foot: Vector3) -> void:
	var size: float = PieceMoves.size_of(held.now)
	held.now.tier_id = tier_id
	held.now.transform = Transform3D(turned.scaled(Vector3.ONE * size), foot - held.normal * PieceMoves.sink(held.definition, size))


## True if the held group reaches too far round to leave the surface it is on.
func _is_wide() -> bool:
	if _held.size() == 1:
		return false
	var tier: TierData = context.model.tier_by_id(_anchor.now.tier_id)
	var reach: float = tier.radius if tier != null else 1.0
	for held in _held:
		if held.offset.origin.length() > reach:
			return true
	return false


## The turn that puts a piece's top up the screen, on a surface facing `up`.
func _facing_view(up: Vector3) -> Basis:
	var view: Basis = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis
	var forward: Vector3 = view.y - up * view.y.dot(up)
	if forward.length_squared() < 1e-6:
		forward = TubeBuilder.any_perpendicular(up)
	forward = forward.normalized()
	return Basis(up.cross(forward).normalized(), up, forward)


func _turn_from_view(frame: Basis, _normal: Vector3) -> float:
	var up: Vector3 = frame.y.normalized()
	return _facing_view(up).z.signed_angle_to(frame.z, up)


## A ribbon follows the pointer up, down and round; a drip only round.
func _slide_round(held: Held, screen_position: Vector2) -> void:
	var tier: TierData = context.model.tier_by_id(held.now.tier_id)
	var hit: CakePicker.Hit = context.picker.pick(screen_position)
	if hit == null or tier == null:
		return
	if hit.tier_id != held.now.tier_id:
		if hit.tier_id == CakeModel.BOARD_ID or hit.cake_normal.y > 0.6:
			return
		# Onto another tier.
		tier = context.model.tier_by_id(hit.tier_id)
		held.now.tier_id = hit.tier_id
		_band_grab.y = 0.0
	var angle: float = atan2(hit.local_position.z, hit.local_position.x)
	if is_nan(_band_grab.x):
		_band_grab = Vector2(angle, held.now.transform.origin.y - hit.local_position.y)
	var step: float = wrapf(angle - _band_grab.x, -PI, PI)
	_band_grab.x = angle
	for i in range(held.now.path.size()):
		held.now.path[i] += step
	if held.definition.placement == DecorationDefinition.Placement.BAND and hit.cake_normal.y < 0.6:
		held.now.transform.origin.y = PieceMoves.band_height(held.definition, tier, hit.local_position.y + _band_grab.y, PieceMoves.size_of(held.now))


func _drop() -> void:
	var stiff: bool = _moves_stiff()
	_dragging = false
	if stiff:
		var frame := Transform3D(_anchor_frame, _foot(_anchor) + _base(_anchor.now.tier_id))
		for held in _held:
			if held != _anchor and not PieceMoves.goes_round(held.definition):
				_follow(held, frame * held.offset)
	var pops: Dictionary = {}
	for held in _held:
		if not PieceMoves.goes_round(held.definition):
			# A small bounce as it lands, not the full pop of a new piece.
			pops[held.now.id] = 0.07
	var at: Vector3 = context.picker.to_world(_anchor.now.transform.origin + _base(_anchor.now.tier_id))
	_anchor = null
	_commit()
	context.view.continue_pops(pops)
	set_down.emit(at)


# --- Turning, resizing and the rest --------------------------------------------------

func turn_by(angle: float) -> void:
	if _moves_stiff() or not _hold("Turn"):
		return
	for held in _held:
		PieceMoves.turn(held.now, held.definition, angle)
	if _dragging:
		_start_from(_anchor)
	_turned += angle
	if absf(_turned) >= TURN_STEP - 0.001:
		_turned = 0.0
		clicked_round.emit()
	_touch_up()


func resize_by(factor: float) -> void:
	if _moves_stiff() or not can_resize() or not _hold("Resize"):
		return
	var old: float = shown_size()
	for held in _held:
		PieceMoves.resize(held.now, held.definition, factor, held.normal, context.model.tier_by_id(held.now.tier_id))
	if _dragging:
		_start_from(_anchor)
	if roundi(old * 20.0) != roundi(shown_size() * 20.0):
		clicked_round.emit()
	_touch_up()


func can_resize() -> bool:
	for piece in selection():
		if PieceMoves.can_resize(Content.decoration(piece.def_id) as DecorationDefinition):
			return true
	return false


## Size of the first chosen piece (1 = its normal size).
func shown_size() -> float:
	var pieces: Array[DecorationData] = selection()
	return PieceMoves.size_of(pieces[0]) if not pieces.is_empty() else 1.0


## Upright, level and facing the viewer again.
func straighten() -> void:
	if not _hold("Straighten"):
		return
	for held in _held:
		if PieceMoves.goes_round(held.definition):
			continue
		var up: Vector3 = Vector3.UP if held.definition.align == DecorationDefinition.Align.UPRIGHT else held.normal
		var basis: Basis = _facing_view(up)
		if held.definition.align == DecorationDefinition.Align.UPRIGHT:
			var view: Basis = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis
			var forward := Vector3(view.z.x, 0.0, view.z.z).normalized()
			if forward != Vector3.ZERO:
				basis = Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
		held.now.transform.basis = basis.scaled(Vector3.ONE * PieceMoves.size_of(held.now))
	clicked_round.emit()
	_touch_up()


func set_text(text: String) -> void:
	if not _hold("Words"):
		return
	for held in _held:
		if held.definition.uses_text():
			held.now.text = text
	_touch_up()


## The chosen pieces take the colour (or colour mix) just picked.
func _recolor() -> void:
	if context.tool_id != tool_id or _selected.is_empty() or _dragging:
		return
	var some: bool = false
	for piece in selection():
		some = some or PieceMoves.can_recolor(Content.decoration(piece.def_id) as DecorationDefinition)
	if not some:
		context.toast("That one keeps its own colours")
		return
	if not _hold("Colour"):
		return
	for held in _held:
		if not PieceMoves.can_recolor(held.definition):
			continue
		if context.mix.is_empty():
			held.now.color = context.color
			held.now.shine = context.shine
		else:
			held.now.color = context.mix[_rng.randi() % context.mix.size()]
			held.now.shine = 0.0
	_touch_up()


func remove_selected() -> void:
	finish_now()
	var pieces: Array[DecorationData] = selection()
	if pieces.is_empty():
		return
	var places := PackedVector3Array()
	var colors := PackedColorArray()
	for piece in pieces:
		if places.size() < 6:
			places.append(context.picker.to_world(piece.transform.origin + _base(piece.tier_id)))
			colors.append(piece.color)
	var title: String = "Remove"
	context.commands.run(RemoveDecorationsCommand.new(pieces, title))
	context.view.flush_decorations()
	select([])
	removed.emit(places, colors)


## Puts a copy beside each chosen piece and chooses the copies.
func duplicate_selected() -> void:
	finish_now()
	var copies: Array[DecorationData] = []
	var reach: float = 0.0
	for piece in selection():
		var definition := Content.decoration(piece.def_id) as DecorationDefinition
		reach = maxf(reach, definition.radius() * PieceMoves.size_of(piece))
	_dragging = false
	if not _hold("Copy"):
		return
	# Beside it on the screen: that is where the player looks for it.
	var anchor: Held = _held[0]
	var source: Array[DecorationData] = []
	for held in _held:
		source.append(held.before)
	if PieceMoves.goes_round(anchor.definition):
		_copy_round(anchor, reach)
	else:
		_anchor = anchor
		_start_from(anchor)
		var at: Vector3 = _foot(anchor) + _base(anchor.now.tier_id)
		var right: Vector3 = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis.x
		for way: float in [1.0, -1.0]:
			var beside: Vector3 = at + right * way * maxf(reach * 2.1, 0.08)
			var hit: CakePicker.Hit = context.picker.pick_ray(beside + anchor.normal * 0.4, -anchor.normal)
			if hit != null and hit.tier_id == anchor.now.tier_id and hit.cake_position.distance_to(beside) < 0.5:
				_move_anchor(hit)
				break
		_anchor = null
	var new_set: int = 0
	for held in _held:
		var copy: DecorationData = held.now.duplicate_data()
		copy.id = context.model.new_id()
		copy.rng_seed = held.before.rng_seed
		if _held.size() > 1:
			new_set = copy.id if new_set == 0 else new_set
		copy.set_id = new_set
		copies.append(copy)
		held.now = held.before
	_commit()
	context.commands.run(AddDecorationsCommand.new(copies, "Copy"))
	context.view.flush_decorations()
	var pops: Dictionary = {}
	for copy in copies:
		pops[copy.id] = 0.0
	context.view.continue_pops(pops)
	select(copies.map(func(copy: DecorationData) -> int: return copy.id))
	copied.emit()


## A second ribbon goes above (or below) the first, a drip further round.
func _copy_round(held: Held, reach: float) -> void:
	var tier: TierData = context.model.tier_by_id(held.now.tier_id)
	if held.definition.placement == DecorationDefinition.Placement.BAND and tier != null:
		var y: float = held.now.transform.origin.y
		var step: float = reach * 2.3
		held.now.transform.origin.y = y + step if y + step + reach <= tier.height else maxf(y - step, reach)
	else:
		var span: Vector2 = DripBuilder.span(held.now.path)
		for i in range(held.now.path.size()):
			held.now.path[i] += minf(span.y - span.x, PI)


## Moves the chosen pieces a little across the screen.
func nudge(step: Vector2) -> void:
	if _dragging or not _hold("Nudge"):
		return
	_anchor = _held[0]
	_start_from(_anchor)
	if PieceMoves.goes_round(_anchor.definition):
		PieceMoves.turn(_anchor.now, _anchor.definition, step.x * 0.004)
		if _anchor.definition.placement == DecorationDefinition.Placement.BAND:
			var tier: TierData = context.model.tier_by_id(_anchor.now.tier_id)
			var half: float = _anchor.definition.radius() * PieceMoves.size_of(_anchor.now)
			_anchor.now.transform.origin.y = clampf(_anchor.now.transform.origin.y - step.y * 0.004, half, maxf(tier.height - half, half))
	else:
		var hit: CakePicker.Hit = context.picker.pick(_screen(_foot(_anchor) + _base(_anchor.now.tier_id)) + step)
		if hit != null:
			_warned = false
			_move_anchor(hit)
	_anchor = null
	_touch_up()


# --- Keys and wheel -------------------------------------------------------------------

func handle_key(key: InputEventKey) -> bool:
	var ctrl: bool = key.ctrl_pressed or key.meta_pressed
	if ctrl:
		if key.echo:
			return false
		match key.keycode:
			KEY_D:
				duplicate_selected()
				return true
			KEY_A:
				select_all()
				return true
		return false
	var fine: float = 1.0 if key.shift_pressed else 4.0
	match key.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			remove_selected()
		KEY_ESCAPE:
			if not _held.is_empty():
				cancel()
			elif has_selection():
				select([])
			else:
				return false
		KEY_COMMA:
			turn_by(TURN_STEP)
		KEY_PERIOD:
			turn_by(-TURN_STEP)
		KEY_BRACKETLEFT:
			resize_by(1.0 / SIZE_STEP)
		KEY_BRACKETRIGHT:
			resize_by(SIZE_STEP)
		KEY_LEFT:
			nudge(Vector2(-fine, 0.0))
		KEY_RIGHT:
			nudge(Vector2(fine, 0.0))
		KEY_UP:
			nudge(Vector2(0.0, -fine))
		KEY_DOWN:
			nudge(Vector2(0.0, fine))
		KEY_1, KEY_2, KEY_3:
			# The number keys size the brush in other tools: here, the piece.
			for piece in selection():
				var definition := Content.decoration(piece.def_id) as DecorationDefinition
				resize_by(definition.preset_size(key.keycode - KEY_1) / maxf(shown_size(), 0.001))
				break
		_:
			return false
	return true


func handle_wheel(direction: float, ctrl: bool, shift: bool) -> bool:
	if not has_selection():
		return false
	if ctrl:
		resize_by(SIZE_STEP if direction > 0.0 else 1.0 / SIZE_STEP)
	elif shift:
		turn_by(TURN_STEP * direction)
	else:
		return false
	return true


# --- For the handles on the screen ----------------------------------------------------

## Where the chosen pieces are on the screen: {center, radius, rings}, or an
## empty dictionary when they are out of sight (round the back).
func screen_bounds() -> Dictionary:
	var pieces: Array[DecorationData] = selection()
	if pieces.is_empty():
		return {}
	var camera: Camera3D = context.camera
	var first := Content.decoration(pieces[0].def_id) as DecorationDefinition
	if pieces.size() == 1 and PieceMoves.goes_round(first):
		var tier: TierData = context.model.tier_by_id(pieces[0].tier_id)
		if tier == null:
			return {}
		var to_camera: Vector3 = context.picker.spin_root.global_transform.affine_inverse() * camera.global_position
		var angle: float = atan2(to_camera.z, to_camera.x)
		var y: float = pieces[0].transform.origin.y if first.placement == DecorationDefinition.Placement.BAND else tier.height
		return {"center": _screen(Vector3(cos(angle) * tier.radius, y, sin(angle) * tier.radius) + _base(tier.id)), "radius": 46.0, "ring": false}
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var seen: bool = false
	# A big group only needs a rough outline.
	var stride: int = maxi(pieces.size() / 40, 1)
	for i in range(0, pieces.size(), stride):
		var piece: DecorationData = pieces[i]
		var definition := Content.decoration(piece.def_id) as DecorationDefinition
		if PieceMoves.goes_round(definition):
			continue
		var ball: Array = PiecePicker.bounds(piece, context.model)
		var world: Vector3 = context.picker.to_world((ball[0] as Vector3) + _base(piece.tier_id))
		var up: Vector3 = context.picker.spin_root.global_basis * piece.transform.basis.y.normalized()
		seen = seen or up.y > 0.5 or up.dot(camera.global_position - world) > 0.0
		var middle: Vector2 = camera.unproject_position(world)
		var reach: float = camera.unproject_position(world + camera.global_basis.x * float(ball[1])).distance_to(middle)
		low = low.min(middle - Vector2(reach, reach))
		high = high.max(middle + Vector2(reach, reach))
	if not seen:
		return {}
	return {"center": (low + high) * 0.5, "radius": (high - low).length() * 0.3536 + 10.0, "ring": true}
