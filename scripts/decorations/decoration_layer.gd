class_name DecorationLayer
extends Node3D
## Shows the decorations on one tier (or on the stand's plate).
##
## Pieces of the same kind (and shape, for mixes) share one MultiMesh, so a
## thousand sprinkles are one draw call; each piece's colour, finish and a
## random number ride along in the instance custom data (see
## decoration.gdshader). Drips, ribbons, signs, letters and pieces with a
## hand-made scene are built one by one. Candles get flames (one MultiMesh)
## and the tier gets one gently flickering warm light.
##
## Changes are collected and applied once per frame (or right away with
## `flush()`), so adding a whole sprinkle drag rebuilds each MultiMesh once.

const FLAME_SHADER: Shader = preload("res://art/shaders/candle_flame.gdshader")
## Flame quad size at decoration size 1, in game units.
const FLAME_SIZE := Vector2(0.075, 0.16)
const MAX_LIGHT_ENERGY: float = 1.6
## Finish levels packed into the custom data (see decoration.gdshader).
const SHINE_LEVELS: float = 15.0


class Group:
	var definition: DecorationDefinition
	var variant: int = 0
	var node: MultiMeshInstance3D
	## decoration id -> DecorationData
	var items: Dictionary = {}
	## decoration id -> its instance index in the MultiMesh (for pops)
	var index: Dictionary = {}
	var dirty: bool = false


var tier_id: int = 0
## Used to look up the tier's size for pieces built to fit it (drips).
var model: CakeModel
## The tier's own materials (they carry its edible glitter).
var materials: TierMaterials
## Drawn instead of the pieces' own material: the glow round chosen pieces.
var look: Material

var _groups: Dictionary = {}
var _unique: Dictionary = {}
var _flames: MultiMeshInstance3D
var _flames_dirty: bool = false
var _light: OmniLight3D
var _light_energy: float = 0.0
var _time: float = 0.0
## New pieces pop in with a little spring (set on the placing preview, so
## undo, redo and loading never pop).
var pop_new: bool = false
## decoration id -> seconds since it was placed
var _pops: Dictionary = {}

## How long a pop lasts, in seconds.
const POP_TIME: float = 0.42


func setup(new_tier_id: int, new_model: CakeModel, new_materials: TierMaterials = null) -> void:
	tier_id = new_tier_id
	model = new_model
	materials = new_materials
	name = "Decorations"


func add(decoration: DecorationData) -> void:
	var definition := Content.decoration(decoration.def_id) as DecorationDefinition
	if definition == null:
		push_warning("Unknown decoration '%s'" % decoration.def_id)
		return
	if definition.is_unique():
		_add_unique(definition, decoration)
		if pop_new and definition.builder != null and definition.placement != DecorationDefinition.Placement.BAND and definition.placement != DecorationDefinition.Placement.RIM:
			_pops[decoration.id] = 0.0
			_apply_pop(decoration.id, 0.0)
	else:
		var group: Group = _group(definition, definition.variant_for(decoration.rng_seed))
		group.items[decoration.id] = decoration
		group.dirty = true
		if pop_new and definition.placement != DecorationDefinition.Placement.SCATTER:
			_pops[decoration.id] = 0.0
			_apply_pop(decoration.id, 0.0)
	if _has_flame(definition):
		_flames_dirty = true


## Shows a piece as it is now, whether or not it was here before. A piece
## built on its own is only rebuilt when its shape really changes.
func update(decoration: DecorationData) -> void:
	var definition := Content.decoration(decoration.def_id) as DecorationDefinition
	var node: Node3D = _unique.get(decoration.id)
	if definition == null or not definition.is_unique() or node == null or definition.builder == null:
		add(decoration)
		return
	if node.get_meta("shape_key") != definition.builder.shape_key(decoration, _tier()):
		add(decoration)
		return
	node.transform = definition.builder.piece_transform(decoration)
	node.set_meta("decoration", decoration)


## The built geometry of a piece that has its own (null for shared shapes).
func mesh_of(decoration: DecorationData) -> Mesh:
	var node: Node3D = _unique.get(decoration.id)
	if node == null:
		return null
	for child in node.find_children("*", "MeshInstance3D", true, false):
		return (child as MeshInstance3D).mesh
	return null


func _tier() -> TierData:
	return model.tier_by_id(tier_id) if model != null else null


func remove(decoration: DecorationData) -> void:
	_pops.erase(decoration.id)
	var node: Node3D = _unique.get(decoration.id)
	if node != null:
		_unique.erase(decoration.id)
		node.visible = false
		node.queue_free()
	var definition := Content.decoration(decoration.def_id) as DecorationDefinition
	if definition == null or definition.is_unique():
		return
	var group: Group = _groups.get(_group_key(definition.id, definition.variant_for(decoration.rng_seed)))
	if group != null and group.items.has(decoration.id):
		group.items.erase(decoration.id)
		group.dirty = true
		if _has_flame(group.definition):
			_flames_dirty = true


func clear() -> void:
	for group: Group in _groups.values():
		group.node.queue_free()
	_groups.clear()
	for node: Node3D in _unique.values():
		node.queue_free()
	_unique.clear()
	_flames_dirty = true


func piece_count() -> int:
	var total: int = _unique.size()
	for group: Group in _groups.values():
		total += group.items.size()
	return total


## Applies all pending changes now.
func flush() -> void:
	for group: Group in _groups.values():
		if group.dirty:
			_rebuild(group)
	if _flames_dirty and look == null:
		_rebuild_flames()


func _process(delta: float) -> void:
	flush()
	if not _pops.is_empty():
		_update_pops(delta)
	if _light != null and _light.visible:
		_time += delta
		var flicker: float = 0.88 + 0.07 * sin(_time * 11.0) + 0.05 * sin(_time * 17.3 + 1.1)
		_light.light_energy = _light_energy * flicker


## How big a piece is `t` seconds after landing: from half size up past full
## and gently back, like something soft set down with a little bounce.
static func pop_scale(t: float) -> float:
	if t >= POP_TIME:
		return 1.0
	return 1.0 - 0.5 * exp(-11.0 * t) * cos(t * 19.0)


## `transform` scaled about its own origin for a pop at time `t`.
static func popped(transform: Transform3D, t: float) -> Transform3D:
	return Transform3D(transform.basis * pop_scale(t), transform.origin)


func _update_pops(delta: float) -> void:
	for id: int in _pops.keys():
		var t: float = float(_pops[id]) + delta
		if t >= POP_TIME:
			_pops.erase(id)
		else:
			_pops[id] = t
		_apply_pop(id, t)


func _apply_pop(id: int, t: float) -> void:
	var node: Node3D = _unique.get(id)
	if node != null:
		var decoration: DecorationData = node.get_meta("decoration")
		var definition := Content.decoration(decoration.def_id) as DecorationDefinition
		var rest: Transform3D = definition.builder.piece_transform(decoration) if definition.builder != null else decoration.transform
		node.transform = popped(rest, t)
		return
	for group: Group in _groups.values():
		if group.index.has(id):
			var piece: DecorationData = group.items[id]
			group.node.multimesh.set_instance_transform(group.index[id], popped(piece.transform, t))
			return


## Pops still running here (id -> seconds since landing), to hand over to
## the tier's own layer when a press ends.
func running_pops() -> Dictionary:
	return _pops.duplicate()


## Carries on pops that started in the placing preview, so a piece does not
## jump to full size when the press ends.
func continue_pops(pops: Dictionary) -> void:
	for id: int in pops:
		if _unique.has(id) or _has_item(id):
			_pops[id] = pops[id]
			_apply_pop(id, float(pops[id]))


func _has_item(id: int) -> bool:
	for group: Group in _groups.values():
		if group.items.has(id):
			return true
	return false


static func _group_key(id: StringName, variant: int) -> String:
	return "%s#%d" % [id, variant]


func _material_for(definition: DecorationDefinition) -> Material:
	if look != null:
		return look
	return materials.decoration(definition) if materials != null else definition.material()


func _group(definition: DecorationDefinition, variant: int) -> Group:
	var key: String = _group_key(definition.id, variant)
	var group: Group = _groups.get(key)
	if group == null:
		group = Group.new()
		group.definition = definition
		group.variant = variant
		group.node = MultiMeshInstance3D.new()
		group.node.name = "%s_%d" % [definition.id, variant]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = definition.mesh(variant)
		group.node.multimesh = multimesh
		group.node.material_override = _material_for(definition)
		group.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if definition.casts_shadow and look == null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group.node)
		_groups[key] = group
	return group


func _rebuild(group: Group) -> void:
	group.dirty = false
	var multimesh: MultiMesh = group.node.multimesh
	multimesh.instance_count = group.items.size()
	group.index.clear()
	var i: int = 0
	for decoration: DecorationData in group.items.values():
		multimesh.set_instance_transform(i, decoration.transform if not _pops.has(decoration.id) else popped(decoration.transform, float(_pops[decoration.id])))
		group.index[decoration.id] = i
		multimesh.set_instance_custom_data(i, Color(decoration.color.r, decoration.color.g, decoration.color.b, pack_finish(decoration)))
		i += 1


## The custom-data alpha for a piece: its finish level in the whole part and
## its own random number in the fraction (see decoration.gdshader).
static func pack_finish(decoration: DecorationData) -> float:
	return roundf(clampf(decoration.shine, 0.0, 1.0) * SHINE_LEVELS) + _random01(decoration.rng_seed) * 0.995


func _add_unique(definition: DecorationDefinition, decoration: DecorationData) -> void:
	var old: Node3D = _unique.get(decoration.id)
	if old != null:
		_unique.erase(decoration.id)
		old.visible = false
		old.queue_free()
	var node: Node3D
	if definition.scene_override != null:
		node = definition.scene_override.instantiate() as Node3D
		node.transform = decoration.transform
	else:
		node = Node3D.new()
		var tier: TierData = model.tier_by_id(tier_id) if model != null else null
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = definition.builder.build_unique(decoration, tier).to_mesh(_material_for(definition))
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if definition.casts_shadow and look == null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if decoration.shine > 0.0:
			mesh_instance.set_instance_shader_parameter("piece_shine", decoration.shine)
		node.add_child(mesh_instance)
		node.transform = definition.builder.piece_transform(decoration)
		if look == null:
			definition.builder.add_extras(node, decoration)
	node.name = "%s%d" % [definition.id, decoration.id]
	node.set_meta("decoration", decoration)
	if definition.builder != null:
		node.set_meta("shape_key", definition.builder.shape_key(decoration, _tier()))
	add_child(node)
	_unique[decoration.id] = node


static func _has_flame(definition: DecorationDefinition) -> bool:
	return definition.builder != null and definition.builder.flame_offset() != Vector3.ZERO


func _rebuild_flames() -> void:
	_flames_dirty = false
	var transforms: Array[Transform3D] = []
	var seeds: Array[float] = []
	for group: Group in _groups.values():
		if not _has_flame(group.definition):
			continue
		var offset: Vector3 = group.definition.builder.flame_offset()
		for decoration: DecorationData in group.items.values():
			var scale: float = decoration.transform.basis.get_scale().y
			var position_now: Vector3 = decoration.transform * offset
			# Flames always stand straight up, whatever the candle's lean.
			transforms.append(Transform3D(Basis.from_scale(Vector3(FLAME_SIZE.x * scale, FLAME_SIZE.y * scale, 1.0)), position_now))
			seeds.append(_random01(decoration.rng_seed))
	if transforms.is_empty():
		if _flames != null:
			_flames.visible = false
			_light.visible = false
		return
	if _flames == null:
		_build_flame_nodes()
	_flames.visible = true
	var multimesh: MultiMesh = _flames.multimesh
	multimesh.instance_count = transforms.size()
	var center := Vector3.ZERO
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, seeds[i]))
		center += transforms[i].origin
	center /= float(transforms.size())
	# One warm light for all the candles on this tier, a bit above them.
	_light.visible = true
	_light.position = center + Vector3(0.0, 0.25, 0.0)
	_light_energy = minf(0.45 * sqrt(float(transforms.size())), MAX_LIGHT_ENERGY)
	_light.light_energy = _light_energy


func _build_flame_nodes() -> void:
	_flames = MultiMeshInstance3D.new()
	_flames.name = "Flames"
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	_flames.multimesh = multimesh
	var material := ShaderMaterial.new()
	material.shader = FLAME_SHADER
	_flames.material_override = material
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The flames move in the shader; give them room so they are never culled.
	_flames.extra_cull_margin = 0.3
	add_child(_flames)
	_light = OmniLight3D.new()
	_light.name = "CandleGlow"
	_light.light_color = Color(1.0, 0.72, 0.42)
	_light.omni_range = 3.0
	_light.omni_attenuation = 1.6
	_light.light_specular = 0.4
	_light.shadow_enabled = false
	add_child(_light)


## A stable random number in 0..1 for a piece (its own sparkle or flicker).
static func _random01(seed_value: int) -> float:
	return float(absi(hash(seed_value)) % 10007) / 10007.0
