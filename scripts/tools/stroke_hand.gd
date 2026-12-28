class_name StrokeHand
extends RefCounted
## The piping half of the arrange tool: choose lines, shells and roses that
## are already on the cake, then move, turn, resize, recolour, copy or remove
## them. A small stroke goes anywhere (over the edge, onto another tier); a
## ring or a long border, or several strokes together, slide round the cake
## and up and down (or in and out). Decorations sitting on the piping go along.
##
## Like the decorations, chosen strokes are taken off the cake while they
## change and shown "in the hand"; the cake's data changes once, at the end.

const BUILD_BUDGET_USEC: int = 6000
## A stroke quicker to build than this is rebuilt while it moves, so it bends
## with the cake; bigger ones move stiffly and settle at the end.
const LIVE_BUILD_USEC: int = 5000


class Held:
	var before: StrokeData
	var now: StrokeData
	var pieces: Array[MeshArrays] = []
	var faces := PackedVector3Array()
	var before_pieces: Array[MeshArrays] = []
	var before_faces := PackedVector3Array()
	var node: Node3D
	## The data `pieces` was built from.
	var built: StrokeData
	var cost: int = 0
	## Piping on a decoration that sits on this held stroke goes with it.
	var root: Held


var tool: ArrangeTool
var context: EditorContext

var _selected: Dictionary = {}
var _hover: int = 0
var _hover_node: Node3D
var _chosen_nodes: Array[Node3D] = []
var _hover_look: Material
var _chosen_look: Material
var _held: Array[Held] = []
## Decorations riding on held strokes: before -> now, in the same order.
var _riders: Array[DecorationData] = []
var _riders_now: Array[DecorationData] = []
var _rider_of: Array[Held] = []
var _rider_hand: PieceLayers
var _label: String = ""
## Everything is worked out from how it was, so nothing drifts.
var _turn: float = 0.0
var _size: float = 1.0
var _around: float = 0.0
var _across: float = 0.0
## A single small stroke: where it was taken and where that spot is now.
var _grab: CakePicker.Hit
var _grab_on_top: bool = true
var _target: CakePicker.Hit
var _target_on_top: bool = true
var _flip: float = 0.0
var _pointer_from := Vector3.ZERO
var _committing: bool = false
var _dirty: bool = true


func _init(new_tool: ArrangeTool, hover_look: Material, chosen_look: Material) -> void:
	tool = new_tool
	context = tool.context
	_hover_look = hover_look
	_chosen_look = chosen_look
	_rider_hand = PieceLayers.new(context)


# --- Choosing ----------------------------------------------------------------------

func has_selection() -> bool:
	return not _selected.is_empty()


func has(id: int) -> bool:
	return _selected.has(id)


func ids() -> Array:
	return _selected.keys()


func selection() -> Array[StrokeData]:
	var out: Array[StrokeData] = []
	if not _held.is_empty():
		for held in _held:
			if held.root == null:
				out.append(held.now)
		return out
	for id: int in _selected:
		var stroke: StrokeData = context.model.stroke_by_id(id)
		if stroke != null:
			out.append(stroke)
	return out


func select(new_ids: Array) -> void:
	finish()
	_selected.clear()
	for id: int in new_ids:
		if context.model.stroke_by_id(id) != null:
			_selected[id] = true
	_dirty = true


## Everything piped in the same go as the chosen strokes.
func set_ids() -> Array:
	var sets: Dictionary = {}
	for stroke in selection():
		if stroke.set_id != 0:
			sets[stroke.set_id] = true
	var out: Array = _selected.keys()
	if not sets.is_empty():
		for stroke in context.model.strokes:
			if sets.has(stroke.set_id) and not _selected.has(stroke.id):
				out.append(stroke.id)
	return out


## Undo and redo can take chosen strokes away. True if any went.
func prune() -> bool:
	var gone: bool = false
	for id: int in _selected.keys():
		if context.model.stroke_by_id(id) == null:
			_selected.erase(id)
			gone = true
	_dirty = true
	return gone


func forget() -> void:
	_free_held()
	_selected.clear()
	_hover = 0
	_dirty = true


func hover(id: int) -> void:
	if id == _hover:
		return
	_hover = id
	if is_instance_valid(_hover_node):
		_hover_node.free()
	_hover_node = null
	if id != 0 and not _selected.has(id):
		_hover_node = _glow_node(context.model.stroke_by_id(id), _hover_look)


func hovered() -> int:
	return _hover


## Call every frame. Shows the glow, and carries on with unfinished building.
func update() -> void:
	if _committing:
		_build_on(BUILD_BUDGET_USEC)
	if _dirty and _held.is_empty():
		_dirty = false
		_clear_chosen()
		for stroke in selection():
			var node: Node3D = _glow_node(stroke, _chosen_look)
			if node != null:
				_chosen_nodes.append(node)
			else:
				# Still being merged into the cake: look again next frame.
				_dirty = true


func clear_glow() -> void:
	hover(0)
	_clear_chosen()
	_dirty = true


func _clear_chosen() -> void:
	for node in _chosen_nodes:
		if is_instance_valid(node):
			node.free()
	_chosen_nodes.clear()


func _glow_node(stroke: StrokeData, look: Material) -> Node3D:
	if stroke == null:
		return null
	var view: TierView = context.view.view_for(stroke.tier_id)
	var geometry: Array = view.strokes.geometry(stroke.id) if view != null else []
	if geometry.is_empty():
		return null
	var node: Node3D = _mesh_node(geometry[0], [look])
	view.add_child(node)
	return node


static func _mesh_node(pieces: Array[MeshArrays], looks: Array) -> Node3D:
	var node := Node3D.new()
	node.name = "HeldPiping"
	for piece in pieces:
		if piece.is_empty():
			continue
		var mesh: ArrayMesh = piece.to_mesh()
		for look: Material in looks:
			var instance := MeshInstance3D.new()
			instance.mesh = mesh
			instance.material_override = look
			node.add_child(instance)
	return node


# --- In the hand ---------------------------------------------------------------------

func is_held() -> bool:
	return not _held.is_empty()


func hold(label: String) -> bool:
	if _committing:
		finish()
	_label = label
	if not _held.is_empty():
		return true
	for stroke in selection():
		_take(stroke, null)
	if _held.is_empty():
		return false
	hover(0)
	_clear_chosen()
	_turn = 0.0
	_size = 1.0
	_around = 0.0
	_across = 0.0
	_flip = 0.0
	_grab = null
	_target = null
	var on: Dictionary = {}
	for held in _held:
		on[held.before.id] = held
	var riding: Dictionary = StrokeMoves.riding(context.model, on)
	for id: int in riding:
		var piece: DecorationData = context.model.decoration_by_id(id)
		if piece == null:
			_take(context.model.stroke_by_id(id), on[riding[id]])
			continue
		_riders.append(piece)
		_riders_now.append(piece.duplicate_data())
		_rider_of.append(on[riding[id]])
		context.view.view_for(piece.tier_id).decorations.remove(piece)
	context.view.flush_decorations()
	for held in _held:
		_show(held)
	_rider_hand.show(_riders_now)
	return true


func _take(stroke: StrokeData, root: Held) -> void:
	var view: TierView = context.view.view_for(stroke.tier_id)
	if view == null or not view.strokes.has_stroke(stroke.id):
		# The cake is still being put together after loading.
		return
	var held := Held.new()
	held.root = root
	held.before = stroke
	held.now = stroke.duplicate_data()
	held.built = held.now
	var geometry: Array = view.strokes.remove(stroke.id)
	held.before_pieces.assign(geometry[0])
	held.before_faces = geometry[1]
	held.pieces = held.before_pieces
	held.faces = held.before_faces
	_held.append(held)


func _show(held: Held) -> void:
	if is_instance_valid(held.node):
		held.node.free()
	var view: TierView = context.view.view_for(held.now.tier_id)
	held.node = _mesh_node(held.pieces, [view.strokes.material, _chosen_look] if held.root == null else [view.strokes.material])
	view.add_child(held.node)


## One small stroke may go anywhere; everything else slides round.
func _is_free() -> bool:
	return selection().size() == 1 and not StrokeMoves.is_wide(_held[0].before)


## Works out how everything looks now.
func _apply() -> void:
	var free: bool = _is_free()
	var moves: Dictionary = {}
	for held in _held:
		var tier: TierData = context.model.tier_by_id(held.before.tier_id)
		var lead: Held = held.root if held.root != null else held
		if not moves.has(lead):
			moves[lead] = _move_for(lead, tier, free)
			(moves[lead] as StrokeMoves.Move).settle(lead.before)
		var next: StrokeData = (moves[lead] as StrokeMoves.Move).apply(held.before)
		if _around != 0.0 or _across != 0.0:
			next = StrokeMoves.slid(next, tier, _around, _across, lead.before)
		if held.root == null:
			if StrokeMoves.is_wide(held.before):
				# Too long to stretch: the piping gets thicker or thinner.
				next.radius = clampf(held.before.radius * _size, StrokeMoves.MIN_RADIUS, StrokeMoves.MAX_RADIUS)
			if _grab != null:
				next.rest_id = 0
		next.color = held.now.color
		next.stripe = held.now.stripe
		next.stripe2 = held.now.stripe2
		next.shine = held.now.shine
		held.now = next
		for i in range(_riders.size()):
			if _rider_of[i] == held:
				var ridden: DecorationData = (moves[held] as StrokeMoves.Move).apply_piece(_riders[i])
				if _around != 0.0 or _across != 0.0:
					ridden.transform = _slide_rider(ridden.transform, held.before, tier)
				_riders_now[i] = ridden
		var live: bool = held.cost < LIVE_BUILD_USEC and _held.size() <= 4
		if not live and _held.size() == 1 and StrokeMoves.is_wide(held.before) and not TierOutline.of_tier(tier).is_round:
			# A ring round a heart or a square cannot be shown by just turning it.
			live = held.cost < LIVE_BUILD_USEC * 3
		if live or (_held.size() == 1 and held.built.radius != next.radius):
			_build(held)
			_show(held)
		else:
			_show_stiff(held)
	_rider_hand.show(_riders_now)
	tool.edited.emit()


func _move_for(held: Held, tier: TierData, free: bool) -> StrokeMoves.Move:
	var move := StrokeMoves.Move.new()
	var on_top: bool = StrokeMoves.is_on_top(held.before)
	var wide: bool = StrokeMoves.is_wide(held.before)
	var middle: Vector3 = StrokeMoves.middle_of(held.before)
	move.tier_id = held.before.tier_id
	move.from = StrokeMoves.Chart.new(tier, not on_top, TierOutline.of_tier(tier).turn_at(middle))
	move.to = move.from
	var c: Vector3 = move.from.to(middle)
	move.from_at = Vector2(c.x, c.y)
	move.to_at = move.from_at
	if wide:
		return move
	move.turn = _turn
	move.size = _size
	if free and _grab != null and _target != null:
		# The grabbed spot goes to the pointer; the middle keeps its place
		# beside it.
		var goal: TierData = context.model.tier_by_id(_target.tier_id)
		var at: Vector3 = _target.local_position
		move.to = StrokeMoves.Chart.new(goal, not _target_on_top, TierOutline.of_tier(goal).turn_at(at))
		move.tier_id = _target.tier_id
		if held.before.rest_id != 0:
			# Off the piece it was piped on, down onto the cake.
			move.drop = INF
			for p in held.before.points:
				move.drop = minf(move.drop, move.from.to(p).z)
		move.turn = _turn + _flip
		var grabbed: Vector3 = move.from.to(_grab.local_position)
		var to_grab: Vector3 = move.to.to(at)
		var offset: Vector2 = (move.from_at - Vector2(grabbed.x, grabbed.y)).rotated(move.turn) * _size
		move.to_at = Vector2(to_grab.x, to_grab.y) + offset
	return move


func _slide_rider(xform: Transform3D, under: StrokeData, tier: TierData) -> Transform3D:
	var spot := StrokeData.new()
	spot.points = PackedVector3Array([xform.origin])
	spot.normals = PackedVector3Array([Vector3.UP])
	var moved: StrokeData = StrokeMoves.slid(spot, tier, _around, _across, under)
	var outline := TierOutline.of_tier(tier)
	if outline.is_round:
		return Transform3D(Basis(Vector3.UP, _around) * xform.basis, moved.points[0])
	return Transform3D(outline.carried(xform, _around, tier.radius).basis, moved.points[0])


static func _same_shape(a: StrokeData, b: StrokeData) -> bool:
	return a.tier_id == b.tier_id and a.radius == b.radius and a.points == b.points and a.normals == b.normals and a.forward == b.forward and _same_look(a, b)


static func _same_look(a: StrokeData, b: StrokeData) -> bool:
	return a.color == b.color and a.stripe == b.stripe and a.stripe2 == b.stripe2 and a.shine == b.shine


func _build(held: Held) -> void:
	if held.built == held.now:
		return
	if _same_shape(held.now, held.before):
		held.pieces = held.before_pieces
		held.faces = held.before_faces
		held.built = held.now
		return
	var started: int = Time.get_ticks_usec()
	var stroke: StrokeData = held.now
	var builder := StrokeBuilder.for_stroke(stroke, Content.recipe(stroke.tip_id, stroke.technique_id))
	for i in range(stroke.points.size()):
		builder.add_sample(stroke.points[i], stroke.normals[i], stroke.pressures[i])
	builder.finish()
	held.pieces = builder.pieces
	held.faces = builder.collision_faces
	held.built = stroke
	held.cost = Time.get_ticks_usec() - started


## Moves what is shown without building it again: close enough until it lands.
func _show_stiff(held: Held) -> void:
	if not is_instance_valid(held.node):
		return
	var a: StrokeData = held.built
	var b: StrokeData = held.now
	if a.points.is_empty():
		return
	var turn: float = 0.0
	var i: int = a.points.size() / 2
	var p: Vector3 = a.points[i]
	var q: Vector3 = b.points[i]
	if Vector2(p.x, p.z).length() > 0.05 and Vector2(q.x, q.z).length() > 0.05:
		turn = wrapf(atan2(p.z, p.x) - atan2(q.z, q.x), -PI, PI)
	var tier: TierData = context.model.tier_by_id(b.tier_id)
	var outline := TierOutline.of_tier(tier)
	if not outline.is_round and not StrokeMoves.is_on_top(b):
		var n: Vector3 = outline.outward(atan2(p.z, p.x))
		var m: Vector3 = outline.outward(atan2(q.z, q.x))
		turn = wrapf(atan2(n.z, n.x) - atan2(m.z, m.x), -PI, PI)
	var grow: float = 1.0
	if StrokeMoves.is_on_top(a) and StrokeMoves.is_wide(a):
		grow = Vector2(q.x, q.z).length() / maxf(Vector2(p.x, p.z).length(), 0.01)
	var basis: Basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(grow, 1.0, grow))
	held.node.transform = Transform3D(basis, q - basis * p)


## Makes the change real. Building goes on over a few frames if it must; the
## hand shows the stroke meanwhile.
func commit() -> void:
	if _held.is_empty() or _committing:
		return
	_committing = true
	_build_on(BUILD_BUDGET_USEC)


## Commits and completes right now.
func finish() -> void:
	commit()
	if _committing:
		_build_on(1 << 30)


func _build_on(budget: int) -> void:
	var started: int = Time.get_ticks_usec()
	for held in _held:
		if held.built != held.now:
			_build(held)
			if Time.get_ticks_usec() - started > budget:
				return
	_committing = false
	_land()


func _land() -> void:
	var command := ChangeItemsCommand.new(_label)
	for held in _held:
		if context.model.stroke_by_id(held.before.id) == null:
			continue
		if _same_shape(held.before, held.now):
			var view: TierView = context.view.view_for(held.before.tier_id)
			view.strokes.add(held.before.id, held.before_pieces, held.before_faces)
			continue
		context.view.keep_geometry(held.before, held.before_pieces, held.before_faces)
		context.view.offer_geometry(held.now.id, held.pieces, held.faces)
		command.strokes_out.append(held.before)
		command.strokes_in.append(held.now)
	for i in range(_riders.size()):
		if ArrangeTool.same_piece(_riders[i], _riders_now[i]):
			context.view.view_for(_riders[i].tier_id).decorations.add(_riders[i])
			continue
		command.pieces_out.append(_riders[i])
		command.pieces_in.append(_riders_now[i])
	_free_held()
	if not command.is_empty():
		context.commands.run(command)
	context.view.flush_decorations()
	_dirty = true


func _free_held() -> void:
	for held in _held:
		if is_instance_valid(held.node):
			held.node.free()
	_held.clear()
	_riders.clear()
	_riders_now.clear()
	_rider_of.clear()
	_rider_hand.clear()
	_grab = null
	_target = null
	_committing = false


func cancel() -> void:
	for held in _held:
		held.now = held.before
		held.built = held.before
		held.pieces = held.before_pieces
	for i in range(_riders.size()):
		_riders_now[i] = _riders[i]
	finish()


# --- Changing ------------------------------------------------------------------------------

func begin_drag(hit: CakePicker.Hit) -> bool:
	if hit == null or not hold("Move piping"):
		return false
	_grab = hit
	_target = hit
	_grab_on_top = StrokeMoves.is_on_top(_grabbed().before)
	_target_on_top = _grab_on_top
	_pointer_from = hit.local_position
	return true


func _grabbed() -> Held:
	for held in _held:
		if _grab != null and held.root == null and held.before.id == _grab.item_id:
			return held
	return _held[0]


func drag_to(screen_position: Vector2) -> void:
	var hit: CakePicker.Hit = context.picker.pick(screen_position)
	if hit == null or _grab == null:
		return
	var on_top: bool = PieceMoves.calm_normal(hit, context.model).y > 0.6 or hit.tier_id == CakeModel.BOARD_ID
	if _is_free():
		_target = hit
		if on_top != _target_on_top:
			# What pointed up the screen still does, on top or on the side.
			_target_on_top = on_top
			_flip = 0.0
			if on_top != _grab_on_top:
				var up: Vector3 = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis.y
				var lean: float = PI * 0.5 - atan2(-up.z, up.x)
				_flip = -lean if on_top else lean
		_apply()
		return
	if hit.tier_id != _grab.tier_id:
		return
	var held: Held = _grabbed()
	var tier: TierData = context.model.tier_by_id(held.before.tier_id)
	var from: Vector3 = _grab.local_position
	var to: Vector3 = hit.local_position
	if Vector2(to.x, to.z).length() > 0.06:
		var outline := TierOutline.of_tier(tier)
		_around = wrapf(outline.turn_at(from) - outline.turn_at(to), -PI, PI)
	var chart := StrokeMoves.Chart.new(tier, not _grab_on_top, TierOutline.of_tier(tier).turn_at(from))
	var a: Vector3 = chart.to(from)
	var b: Vector3 = chart.to(to)
	_across = _limit(b.y - a.y if not _grab_on_top else Vector2(b.x, b.y).length() - Vector2(a.x, a.y).length())
	_apply()


## Keeps every held stroke on its own surface.
func _limit(across: float) -> float:
	for held in _held:
		if held.root != null:
			continue
		var tier: TierData = context.model.tier_by_id(held.before.tier_id)
		var span: Vector2 = StrokeMoves.span(held.before, tier)
		if StrokeMoves.is_on_top(held.before):
			var most: float = (tier.radius if tier != null else context.view.board_radius) - 0.02
			across = minf(across, maxf(most - span.y, 0.0))
		else:
			across = clampf(across, minf(-span.x, 0.0), maxf(tier.height - span.y, 0.0))
	return across


func turn_by(angle: float) -> void:
	if not hold("Turn piping"):
		return
	if selection().size() == 1 and StrokeMoves.is_wide(_held[0].before):
		_around += angle
	else:
		_turn += angle
	_apply()


func resize_by(factor: float) -> void:
	if not hold("Resize piping"):
		return
	var first: float = _held[0].before.radius
	_size = clampf(_size * factor, StrokeMoves.MIN_RADIUS / first, StrokeMoves.MAX_RADIUS / first)
	_size = clampf(_size, PieceMoves.MIN_SIZE, PieceMoves.MAX_SIZE)
	_apply()


## Compared with how it was when picked up.
func shown_size() -> float:
	return _size if not _held.is_empty() else 1.0


func nudge(step: Vector2) -> void:
	if not hold("Nudge piping"):
		return
	if _is_free():
		var middle: Vector3 = StrokeMoves.middle_of(_held[0].now)
		var base := Vector3(0.0, context.model.tier_base_y(_held[0].now.tier_id), 0.0)
		if _grab == null:
			var on_top: bool = StrokeMoves.is_on_top(_held[0].before)
			_grab = CakePicker.Hit.new()
			_grab.item_id = _held[0].before.id
			_grab.tier_id = _held[0].before.tier_id
			_grab.local_position = middle
			_grab_on_top = on_top
			_target_on_top = on_top
			_target = _grab
		var screen: Vector2 = context.camera.unproject_position(context.picker.to_world(middle + base))
		drag_to(screen + step)
		return
	_around += step.x * 0.004
	_across = _limit(_across - step.y * 0.004)
	_apply()


## The chosen piping takes the picked colour (and the bag's other colours).
func recolor() -> void:
	if not hold("Colour"):
		return
	for held in _held:
		if held.root != null:
			continue
		var next: StrokeData = held.now.duplicate_data()
		next.color = context.color
		next.shine = context.shine
		if next.stripe.a > 0.0 and context.stripe().a > 0.0:
			next.stripe = context.stripe()
			next.stripe2 = context.stripe2()
		held.now = next
		if _held.size() <= 4 and held.cost < LIVE_BUILD_USEC * 4:
			_build(held)
			_show(held)
	tool.edited.emit()


## Takes the chosen strokes off the cake. Returns where they were (world).
func remove() -> PackedVector3Array:
	finish()
	var places := PackedVector3Array()
	var command := ChangeItemsCommand.new("Remove piping")
	var gone: Dictionary = {}
	for stroke in selection():
		command.strokes_out.append(stroke)
		gone[stroke.id] = true
		if places.size() < 6 and not stroke.points.is_empty():
			places.append(context.picker.to_world(stroke.points[stroke.points.size() / 2] + Vector3(0.0, context.model.tier_base_y(stroke.tier_id), 0.0)))
	if command.is_empty():
		return places
	tool.drop_what_rested_on(gone, command)
	context.commands.run(command)
	context.view.flush_decorations()
	return places


## A copy of each, further round the cake; returns the new ids.
func duplicate() -> Array:
	finish()
	var command := ChangeItemsCommand.new("Copy piping")
	var chosen: Array[StrokeData] = selection()
	var out: Array = []
	var set_id: int = 0
	var right: Vector3 = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis.x
	# The widest one decides how far, so a group keeps its shape.
	var step: float = 0.0
	for stroke in chosen:
		var tier: TierData = context.model.tier_by_id(stroke.tier_id)
		var middle: Vector3 = StrokeMoves.middle_of(stroke)
		var reach: float = 0.0
		for p in stroke.points:
			reach = maxf(reach, p.distance_to(middle))
		var from_axis: float = maxf(Vector2(middle.x, middle.z).length(), 0.25)
		step = maxf(step, (reach * 2.0 + stroke.radius * 3.4) / from_axis)
		if tier == null:
			step = minf(step, PI)
	for stroke in chosen:
		var tier: TierData = context.model.tier_by_id(stroke.tier_id)
		var copy: StrokeData
		if StrokeMoves.is_wide(stroke):
			# A second ring beside the first.
			var span: Vector2 = StrokeMoves.span(stroke, tier)
			var gap: float = stroke.radius * 2.4
			var on_top: bool = StrokeMoves.is_on_top(stroke)
			var room: bool = not on_top and tier != null and span.y + gap < tier.height
			copy = StrokeMoves.slid(stroke, tier, 0.0, gap if room else -gap)
		else:
			var middle: Vector3 = StrokeMoves.middle_of(stroke)
			var way: float = -1.0 if Vector3(-middle.z, 0.0, middle.x).dot(right) > 0.0 else 1.0
			copy = StrokeMoves.slid(stroke, tier, way * minf(step, PI), 0.0)
		copy.id = context.model.new_id()
		copy.rest_id = 0
		if chosen.size() > 1:
			set_id = copy.id if set_id == 0 else set_id
		copy.set_id = set_id
		command.strokes_in.append(copy)
		out.append(copy.id)
	if not command.is_empty():
		context.commands.run(command)
	return out


# --- For the handles -------------------------------------------------------------------------

func screen_bounds() -> Dictionary:
	var camera: Camera3D = context.camera
	var strokes: Array[StrokeData] = selection()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var near := Vector3.ZERO
	var nearest: float = INF
	var wide: bool = false
	for stroke in strokes:
		wide = wide or StrokeMoves.is_wide(stroke)
		var base := Vector3(0.0, context.model.tier_base_y(stroke.tier_id), 0.0)
		var stride: int = maxi(stroke.points.size() / 24, 1)
		for i in range(0, stroke.points.size(), stride):
			var world: Vector3 = context.picker.to_world(stroke.points[i] + base)
			var out: Vector3 = context.picker.spin_root.global_basis * stroke.normals[i]
			if out.dot(camera.global_position - world) < 0.0 and out.y < 0.5:
				continue
			var far: float = camera.global_position.distance_to(world)
			if far < nearest:
				nearest = far
				near = world
			var middle: Vector2 = camera.unproject_position(world)
			var reach: float = camera.unproject_position(world + camera.global_basis.x * stroke.radius * 1.5).distance_to(middle)
			low = low.min(middle - Vector2(reach, reach))
			high = high.max(middle + Vector2(reach, reach))
	if nearest == INF:
		return {}
	if wide or strokes.size() > 1:
		return {"center": camera.unproject_position(near), "radius": 46.0, "ring": false}
	return {"center": (low + high) * 0.5, "radius": (high - low).length() * 0.3536 + 10.0, "ring": true}
