class_name PieceLayers
extends RefCounted
## Shows a handful of decorations outside the cake's own layers: pieces held
## in the hand, and the glow round hovered and chosen ones. Pieces can hop
## between tiers; each tier gets a DecorationLayer when it is first needed.

var context: EditorContext
## Drawn instead of the pieces' own material (a glow), or null.
var look: Material

var _layers: Dictionary = {}
## decoration id -> the DecorationData shown for it
var _shown: Dictionary = {}


func _init(new_context: EditorContext, new_look: Material = null) -> void:
	context = new_context
	look = new_look


## Shows exactly these pieces, as they are now.
func show(pieces: Array[DecorationData]) -> void:
	var keep: Dictionary = {}
	for piece in pieces:
		keep[piece.id] = true
	for id: int in _shown.keys():
		if not keep.has(id):
			_drop(id)
	for piece in pieces:
		var old: DecorationData = _shown.get(piece.id)
		if old != null and old.tier_id != piece.tier_id:
			_drop(piece.id)
		var layer: DecorationLayer = _layer(piece.tier_id)
		if layer == null:
			continue
		layer.update(piece)
		# A copy: the caller may move the same object to another tier.
		_shown[piece.id] = piece.duplicate_data()
	for layer: Variant in _layers.values():
		if is_instance_valid(layer):
			(layer as DecorationLayer).flush()


## Moves everything shown as one stiff piece (`motion` in the cake's frame):
## costs the same for three pieces or three thousand.
func shift(motion: Transform3D) -> void:
	for tier_id: int in _layers:
		var layer: Variant = _layers[tier_id]
		if is_instance_valid(layer):
			var base := Transform3D(Basis.IDENTITY, Vector3(0.0, context.model.tier_base_y(tier_id), 0.0))
			(layer as DecorationLayer).transform = base.affine_inverse() * motion * base


func clear() -> void:
	for layer: Variant in _layers.values():
		if is_instance_valid(layer):
			(layer as DecorationLayer).free()
	_layers.clear()
	_shown.clear()


func _drop(id: int) -> void:
	var old: DecorationData = _shown[id]
	_shown.erase(id)
	var layer: Variant = _layers.get(old.tier_id)
	if is_instance_valid(layer):
		(layer as DecorationLayer).remove(old)


func _layer(tier_id: int) -> DecorationLayer:
	var known: Variant = _layers.get(tier_id)
	if is_instance_valid(known):
		return known
	var view: TierView = context.view.view_for(tier_id)
	if view == null:
		return null
	var layer := DecorationLayer.new()
	layer.setup(tier_id, context.model, view.materials)
	layer.look = look
	view.add_child(layer)
	layer.name = "HeldPieces" if look == null else "Glow"
	_layers[tier_id] = layer
	return layer
