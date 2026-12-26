class_name PiecePicker
extends RefCounted
## Finds the decoration under the mouse. Every piece has a rough ball for a
## quick first look; those the pointer may touch are then tested against
## their real shape, so clicking between two petals reaches what is behind.
## Tiny pieces also answer when the pointer is only close to them.

## How near counts as "on" a tiny piece, in pixels on a 1080-line screen.
const REACH: float = 13.0

var context: EditorContext

var _dirty: bool = true
var _pieces: Array[DecorationData] = []
var _centers := PackedVector3Array()
var _radii := PackedFloat32Array()
## Mesh -> TriangleMesh for shared shapes; decoration id -> for one-offs.
var _shapes: Dictionary = {}
var _own_shapes: Dictionary = {}


func _init(new_context: EditorContext) -> void:
	context = new_context
	var model: CakeModel = context.model
	model.decoration_added.connect(_on_changed)
	model.decoration_removed.connect(_on_changed)
	# Methods, not lambdas: a lambda here would keep this object alive forever.
	model.tiers_changed.connect(_forget)
	model.reset.connect(_forget)


func _forget() -> void:
	_dirty = true
	_own_shapes.clear()


func _on_changed(piece: DecorationData) -> void:
	_dirty = true
	_own_shapes.erase(piece.id)


## The piece at a screen position, or null. `cake` is what the pointer hits
## on the cake itself: pieces behind it are out of reach.
func pick(screen_position: Vector2, cake: CakePicker.Hit) -> DecorationData:
	if _dirty:
		_refresh()
	var ray: Array = context.picker.ray_in_cake_frame(screen_position)
	var origin: Vector3 = ray[0]
	var direction: Vector3 = ray[1]
	var limit: float = INF
	if cake != null:
		limit = (cake.cake_position - origin).dot(direction) + 0.03
	var view_height: float = maxf(context.camera.get_viewport().get_visible_rect().size.y, 1.0)
	var per_pixel: float = 2.0 * tan(deg_to_rad(context.camera.fov) * 0.5) / view_height
	var reach: float = REACH * view_height / 1080.0 * per_pixel
	var best: DecorationData = null
	var best_depth: float = limit
	var near: DecorationData = null
	var nearest: float = INF
	for i in range(_centers.size()):
		var to_center: Vector3 = _centers[i] - origin
		var depth: float = to_center.dot(direction)
		var radius: float = _radii[i]
		var wide: float = radius + reach * depth
		if depth < 0.0 or depth - radius > limit or to_center.length_squared() - depth * depth > wide * wide:
			continue
		var away: float = sqrt(maxf(to_center.length_squared() - depth * depth, 0.0))
		var touched: float = _touch(_pieces[i], origin, direction)
		if touched < best_depth:
			best_depth = touched
			best = _pieces[i]
		elif away < reach * depth and away < nearest and depth - radius < limit:
			nearest = away
			near = _pieces[i]
	return best if best != null else near


## How far along the ray it meets the piece's real shape (INF: it misses).
func _touch(piece: DecorationData, origin: Vector3, direction: Vector3) -> float:
	var definition := Content.decoration(piece.def_id) as DecorationDefinition
	var shape: TriangleMesh = _shape(piece, definition)
	if shape == null:
		return INF
	var to_cake: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, context.model.tier_base_y(piece.tier_id), 0.0)) * _rest(piece, definition)
	var inverse: Transform3D = to_cake.affine_inverse()
	var hit: Dictionary = shape.intersect_ray(inverse * origin, (inverse.basis * direction).normalized())
	if hit.is_empty():
		return INF
	return (to_cake * (hit["position"] as Vector3) - origin).dot(direction)


func _shape(piece: DecorationData, definition: DecorationDefinition) -> TriangleMesh:
	if definition == null:
		return null
	if definition.is_unique():
		if not _own_shapes.has(piece.id):
			var view: TierView = context.view.view_for(piece.tier_id)
			var own: Mesh = view.decorations.mesh_of(piece) if view != null else null
			_own_shapes[piece.id] = own.generate_triangle_mesh() if own != null else null
		return _own_shapes[piece.id]
	var mesh: Mesh = definition.mesh(definition.variant_for(piece.rng_seed))
	if not _shapes.has(mesh):
		_shapes[mesh] = mesh.generate_triangle_mesh()
	return _shapes[mesh]


static func _rest(piece: DecorationData, definition: DecorationDefinition) -> Transform3D:
	return definition.builder.piece_transform(piece) if definition.is_unique() and definition.builder != null else piece.transform


## The middle and rough radius of a piece in its tier's frame.
static func bounds(piece: DecorationData, model: CakeModel) -> Array:
	var definition := Content.decoration(piece.def_id) as DecorationDefinition
	if definition == null:
		return [piece.transform.origin, 0.05]
	if PieceMoves.goes_round(definition):
		# Rings: a ball round the whole tier.
		var tier: TierData = model.tier_by_id(piece.tier_id)
		if tier == null:
			return [piece.transform.origin, 0.05]
		return [Vector3(0.0, tier.height * 0.5, 0.0), Vector2(tier.radius, tier.height * 0.5).length() + 0.3]
	var box: AABB = definition.mesh(definition.variant_for(piece.rng_seed)).get_aabb()
	return [piece.transform * box.get_center(), box.size.length() * 0.5 * piece.transform.basis.get_scale().y]


func _refresh() -> void:
	_dirty = false
	_pieces = context.model.decorations.duplicate()
	_centers.resize(_pieces.size())
	_radii.resize(_pieces.size())
	var bases: Dictionary = {}
	for i in range(_pieces.size()):
		var piece: DecorationData = _pieces[i]
		if not bases.has(piece.tier_id):
			bases[piece.tier_id] = Vector3(0.0, context.model.tier_base_y(piece.tier_id), 0.0)
		var ball: Array = bounds(piece, context.model)
		_centers[i] = (ball[0] as Vector3) + (bases[piece.tier_id] as Vector3)
		_radii[i] = ball[1]
