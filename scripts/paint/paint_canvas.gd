class_name PaintCanvas
extends RefCounted
## One tier's paint on the graphics card. The spatula paints here with a small
## compute program (art/compute/frost_paint.glsl); the coat's shader shows the
## same pictures directly, so nothing travels back until a stroke is done.
##
## Without a graphics card (headless tests) there are no canvases: cakes still
## load, save and undo their paint, they just do not show it.

enum Mode { DAB, BLEND, TEXTURE, FLATTEN, PACK, UNPACK }

const LEVELS: int = 6
const PAINT_SHADER: RDShaderFile = preload("res://art/compute/frost_paint.glsl")
const HALF_SHADER: RDShaderFile = preload("res://art/compute/half_size.glsl")

## What every canvas shares: the programs and the pictures a stroke starts from.
static var _device: RenderingDevice
static var _paint_shader: RID
static var _paint_pipeline: RID
static var _half_shader: RID
static var _half_pipeline: RID
static var _sampler: RID
static var _buffer: RID
static var _base: Array[RID] = []
static var _mask: Array[RID] = []
static var _failed: bool = false
static var _canvases: Array[WeakRef] = []

## The pictures for the coat's shader: colour side, colour top, surface side, surface top.
var textures: Array[Texture2DRD] = []
## Tier size: radius, height, edge radius.
var shape := Vector3(1.0, 1.0, 0.05)

## Shared outline pictures: shape -> RID.
static var _outline_maps: Dictionary = {}
var outline: TierOutline = TierOutline.of(&"round")

var _pictures: Array[RID] = []
var _shape_id: StringName = &""
var _paint_sets: Array[RID] = []
var _half_sets: Array = []
## What the current stroke changed, per part. The side's columns may run past
## the picture's ends, where it wraps round.
var _touched: Array[Rect2i] = [Rect2i(), Rect2i()]


## A step of the knife.
class Dab:
	var mode: int = Mode.DAB
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var direction := Vector3.RIGHT
	var along_from: float = 0.0
	var along_to: float = 0.0
	var radius: float = 0.1
	var color := Color.WHITE
	var shine: float = 0.0
	var strength: float = 0.5
	var seed_value: float = 0.0
	var height: float = 0.012
	var spacing: float = 0.1
	var pattern: int = 0
	var turns: float = 1.0
	var oval: bool = false


static func available() -> bool:
	return _ready_device()


static func _ready_device() -> bool:
	if _device != null:
		return true
	if _failed:
		return false
	_device = RenderingServer.get_rendering_device()
	if _device == null:
		_failed = true
		return false
	_paint_shader = _device.shader_create_from_spirv(PAINT_SHADER.get_spirv())
	_half_shader = _device.shader_create_from_spirv(HALF_SHADER.get_spirv())
	if not _paint_shader.is_valid() or not _half_shader.is_valid():
		push_error("The spatula's paint program could not be built: " + PAINT_SHADER.get_spirv().compile_error_compute)
		_device = null
		_failed = true
		return false
	_paint_pipeline = _device.compute_pipeline_create(_paint_shader)
	_half_pipeline = _device.compute_pipeline_create(_half_shader)
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	state.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _device.sampler_create(state)
	var most: int = 0
	for size in FrostPaint.SIZES:
		most = maxi(most, size.x * size.y)
	_buffer = _device.storage_buffer_create(most * 8)
	for kind in range(2):
		for size in FrostPaint.SIZES:
			_base.append(_new_picture(size, 1))
	for size in FrostPaint.SIZES:
		_mask.append(_new_picture(size, 1))
	return true


## Gives everything shared back (the game is closing).
static func shut_down() -> void:
	if _device == null:
		return
	for each in _canvases:
		var canvas := each.get_ref() as PaintCanvas
		if canvas != null:
			_free_pictures(canvas.textures, canvas._pictures)
	_canvases.clear()
	for rid: RID in _outline_maps.values() + _base + _mask + [_sampler, _buffer, _paint_shader, _half_shader]:
		if rid.is_valid():
			_device.free_rid(rid)
	_outline_maps.clear()
	_base.clear()
	_mask.clear()
	_device = null


static func _new_picture(size: Vector2i, levels: int) -> RID:
	var format := RDTextureFormat.new()
	format.width = size.x
	format.height = size.y
	format.mipmaps = levels
	format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var picture: RID = _device.texture_create(format, RDTextureView.new())
	_device.texture_clear(picture, Color(0.0, 0.0, 0.0, 0.0), 0, levels, 0, 1)
	return picture


func _init() -> void:
	if not _ready_device():
		return
	_canvases.append(weakref(self))
	for kind in range(2):
		for size in FrostPaint.SIZES:
			_pictures.append(_new_picture(size, LEVELS))
	for picture in _pictures:
		var slices: Array[RID] = []
		for level in range(LEVELS):
			slices.append(_device.texture_create_shared_from_slice(RDTextureView.new(), picture, 0, level))
		var sets: Array[RID] = []
		for level in range(LEVELS - 1):
			sets.append(_device.uniform_set_create([_sampled(0, slices[level]), _stored(1, slices[level + 1])], _half_shader, 0))
		_half_sets.append([slices, sets])
		var texture := Texture2DRD.new()
		texture.texture_rd_rid = picture
		textures.append(texture)
	set_outline(&"round")


## Which outline the tier has.
func set_outline(shape_id: StringName) -> void:
	if shape_id == _shape_id or _device == null:
		return
	_shape_id = shape_id
	outline = TierOutline.of(shape_id)
	for old in _paint_sets:
		_device.free_rid(old)
	_paint_sets.clear()
	for part in range(2):
		var numbers := RDUniform.new()
		numbers.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		numbers.binding = 7
		numbers.add_id(_buffer)
		_paint_sets.append(_device.uniform_set_create([
			_sampled(0, _base[0]), _sampled(1, _base[1]), _sampled(2, _base[2]), _sampled(3, _base[3]),
			_stored(4, _half_sets[part][0][0]), _stored(5, _half_sets[part + 2][0][0]), _stored(6, _mask[part]), numbers, _sampled(8, _outline_map(shape_id))], _paint_shader, 0))


static func _outline_map(shape_id: StringName) -> RID:
	if not _outline_maps.has(shape_id):
		var format := RDTextureFormat.new()
		format.width = TierOutline.STEPS
		format.height = 1
		format.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		_outline_maps[shape_id] = _device.texture_create(format, RDTextureView.new(), [TierOutline.of(shape_id).image().get_data()])
	return _outline_maps[shape_id]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _device != null:
		# Its own methods cannot be called any more here, so this one is static.
		_free_pictures(textures, _pictures)


static func _free_pictures(shown: Array[Texture2DRD], pictures: Array[RID]) -> void:
	for texture in shown:
		texture.texture_rd_rid = RID()
	# Slices and uniform sets go with the picture they belong to.
	for picture in pictures:
		_device.free_rid(picture)
	pictures.clear()


func _sampled(binding: int, picture: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	uniform.binding = binding
	uniform.add_id(_sampler)
	uniform.add_id(picture)
	return uniform


func _stored(binding: int, picture: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform.binding = binding
	uniform.add_id(picture)
	return uniform


# --- Painting ------------------------------------------------------------------

## Remembers the cake as it is now; the stroke is painted over that.
func begin_stroke() -> void:
	_touched = [Rect2i(), Rect2i()]
	for i in range(4):
		var size: Vector2i = FrostPaint.SIZES[i % 2]
		_device.texture_copy(_pictures[i], _base[i], Vector3.ZERO, Vector3.ZERO, Vector3(size.x, size.y, 1.0), 0, 0, 0, 0)
	for mask in _mask:
		_device.texture_clear(mask, Color(9.0, 0.0, -1000.0, 0.0), 0, 1, 0, 1)


## Takes back everything since begin_stroke (the stroke itself goes on).
func rewind() -> void:
	for i in range(4):
		var size: Vector2i = FrostPaint.SIZES[i % 2]
		_device.texture_copy(_base[i], _pictures[i], Vector3.ZERO, Vector3.ZERO, Vector3(size.x, size.y, 1.0), 0, 0, 0, 0)
	for mask in _mask:
		_device.texture_clear(mask, Color(9.0, 0.0, -1000.0, 0.0), 0, 1, 0, 1)


func paint(dabs: Array[Dab]) -> void:
	for dab in dabs:
		var areas: Array[Rect2i] = [_side_area(dab), _top_area(dab)]
		if dab.mode == Mode.BLEND:
			# Blending reads the cake as the last step left it.
			for part in range(2):
				if areas[part].has_area():
					for piece in _unwrapped(part, areas[part].grow(4 + int(dab.radius * 60.0))):
						var at := Vector3(piece.position.x, piece.position.y, 0.0)
						var size := Vector3(piece.size.x, piece.size.y, 1.0)
						_device.texture_copy(_pictures[part], _base[part], at, at, size, 0, 0, 0, 0)
						_device.texture_copy(_pictures[part + 2], _base[part + 2], at, at, size, 0, 0, 0, 0)
		for part in range(2):
			if areas[part].has_area():
				_run(part, areas[part], dab)
				_touched[part] = areas[part] if not _touched[part].has_area() else _touched[part].merge(areas[part])


## Call once a frame after painting: refreshes the small copies.
func refresh_levels() -> void:
	for i in range(4):
		var size: Vector2i = FrostPaint.SIZES[i % 2]
		var list: int = _device.compute_list_begin()
		_device.compute_list_bind_compute_pipeline(list, _half_pipeline)
		for level in range(LEVELS - 1):
			size /= 2
			_device.compute_list_bind_uniform_set(list, _half_sets[i][1][level], 0)
			_device.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
			_device.compute_list_add_barrier(list)
		_device.compute_list_end()


## What the stroke changed, as rectangles inside the pictures.
func touched() -> Array:
	var out: Array = []
	for part in range(2):
		for piece in _unwrapped(part, _touched[part]):
			out.append([part, piece])
	return out


func read(part: int, rect: Rect2i) -> FrostPaint.Patch:
	_run(part, rect, _simple(Mode.PACK))
	var bytes: int = rect.get_area() * 4
	var data: PackedByteArray = _device.buffer_get_data(_buffer, 0, bytes * 2)
	return FrostPaint.Patch.new(part, rect, data.slice(0, bytes), data.slice(bytes))


func write(patches: Array) -> void:
	for patch: FrostPaint.Patch in patches:
		var data: PackedByteArray = patch.color_bytes()
		data.append_array(patch.surface_bytes())
		_device.buffer_update(_buffer, 0, data.size(), data)
		_run(patch.part, patch.rect, _simple(Mode.UNPACK))
	refresh_levels()


func clear() -> void:
	for picture in _pictures:
		_device.texture_clear(picture, Color(0.0, 0.0, 0.0, 0.0), 0, LEVELS, 0, 1)


func _simple(mode: int) -> Dab:
	var dab := Dab.new()
	dab.mode = mode
	return dab


func _run(part: int, rect: Rect2i, dab: Dab) -> void:
	var numbers := PackedFloat32Array([
		dab.from.x, dab.from.y, dab.from.z, dab.radius,
		dab.to.x, dab.to.y, dab.to.z, dab.along_to,
		dab.direction.x, dab.direction.y, dab.direction.z, dab.along_from,
		dab.color.r, dab.color.g, dab.color.b, dab.shine,
		shape.x, shape.y, shape.z, float(part),
		dab.strength, dab.seed_value, float(dab.mode), dab.spacing])
	var data: PackedByteArray = numbers.to_byte_array()
	data.append_array(PackedInt32Array([rect.position.x, rect.position.y, rect.size.x, rect.size.y]).to_byte_array())
	data.append_array(PackedFloat32Array([dab.height, float(dab.pattern), 1.0 if dab.oval else 0.0, dab.turns]).to_byte_array())
	var list: int = _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list, _paint_pipeline)
	_device.compute_list_bind_uniform_set(list, _paint_sets[part], 0)
	_device.compute_list_set_push_constant(list, data, data.size())
	_device.compute_list_dispatch(list, ceili(rect.size.x / 8.0), ceili(rect.size.y / 8.0), 1)
	_device.compute_list_end()


# --- Which pixels a step can reach ----------------------------------------------

func _reach(dab: Dab) -> float:
	return dab.radius * (1.75 if dab.oval else 1.12) + 0.01


func _side_area(dab: Dab) -> Rect2i:
	var size: Vector2i = FrostPaint.SIZES[FrostPaint.Part.SIDE]
	var reach: float = _reach(dab)
	if maxf(outline.round_radius(dab.from, shape.x), outline.round_radius(dab.to, shape.x)) + reach < shape.x - shape.z:
		return Rect2i()
	var inner: float = minf(Vector2(dab.from.x, dab.from.z).length(), Vector2(dab.to.x, dab.to.z).length())
	var low: int = clampi(floori((minf(dab.from.y, dab.to.y) - reach) / shape.y * size.y), 0, size.y)
	var high: int = clampi(ceili((maxf(dab.from.y, dab.to.y) + reach) / shape.y * size.y), 0, size.y)
	var angle: float = atan2(dab.to.z, dab.to.x)
	var swing: float = wrapf(atan2(dab.from.z, dab.from.x) - angle, -PI, PI)
	var spread: float = 2.0 * asin(clampf(reach / (2.0 * maxf(inner, 0.05)), 0.0, 1.0)) * 1.25
	# Next to what the stroke already touched, even across the seam.
	var column: float = (angle / TAU + 0.5) * size.x
	if _touched[0].has_area():
		var middle: float = _touched[0].get_center().x
		column += roundf((middle - column) / size.x) * size.x
	var left: int = floori(column + (minf(swing, 0.0) - spread) / TAU * size.x)
	var right: int = ceili(column + (maxf(swing, 0.0) + spread) / TAU * size.x)
	if right - left >= size.x:
		left = 0
		right = size.x
	return Rect2i(left, low, right - left, high - low)


func _top_area(dab: Dab) -> Rect2i:
	var size: Vector2i = FrostPaint.SIZES[FrostPaint.Part.TOP]
	var reach: float = _reach(dab)
	if maxf(dab.from.y, dab.to.y) + reach < shape.y - shape.z:
		return Rect2i()
	var a := Vector2(dab.from.x, dab.from.z)
	var b := Vector2(dab.to.x, dab.to.z)
	var low: Vector2 = ((a.min(b) - Vector2(reach, reach)) / (shape.x * outline.reach) * 0.5 + Vector2(0.5, 0.5)) * Vector2(size)
	var high: Vector2 = ((a.max(b) + Vector2(reach, reach)) / (shape.x * outline.reach) * 0.5 + Vector2(0.5, 0.5)) * Vector2(size)
	var whole := Rect2i(Vector2i.ZERO, size)
	return Rect2i(Vector2i(low.floor()), Vector2i(high.ceil()) - Vector2i(low.floor())).intersection(whole)


## An area as rectangles that lie inside the picture (the side wraps round).
func _unwrapped(part: int, area: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if not area.has_area():
		return out
	var size: Vector2i = FrostPaint.SIZES[part]
	var whole := Rect2i(Vector2i.ZERO, size)
	if part == FrostPaint.Part.TOP:
		return [area.intersection(whole)]
	if area.size.x >= size.x:
		return [Rect2i(0, area.position.y, size.x, area.size.y).intersection(whole)]
	for shift in range(-2, 3):
		var piece: Rect2i = Rect2i(area.position + Vector2i(size.x * shift, 0), area.size).intersection(whole)
		if piece.has_area():
			out.append(piece)
	return out
