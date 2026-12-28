class_name FrostPaint
extends RefCounted
## What the spatula did to one tier, as plain pictures: a colour and a surface
## picture for the side (wrapped round like a label) and for the top (seen
## from above). This is the saved, undoable side; PaintCanvas holds the same
## thing on the graphics card, where the painting happens.
##
## Everything is stretched over the tier, so it stays put when the tier is
## resized. All zero means untouched.
##   colour   rgb premultiplied by coverage, a coverage
##   surface  r, g height (16 bits), b shine, a how far the coat was worked

enum Part { SIDE, TOP }

const SIZES: Array[Vector2i] = [Vector2i(2048, 256), Vector2i(512, 512)]

## The furthest the frosting can stand out (or be cut in): 8 mm. The twin of
## HEIGHT_RANGE in the paint program.
const HEIGHT_RANGE: float = 0.08

var color: Array[Image] = []
var surface: Array[Image] = []


## A rectangle of one part: both pictures (for undo). They are squeezed on a
## worker thread, so letting go of the spatula never waits for it.
class Patch:
	var part: int
	var rect: Rect2i
	var _color: PackedByteArray
	var _surface: PackedByteArray
	var _squeezed: bool = false
	static var _jobs: Array[int] = []

	func _init(new_part: int, new_rect: Rect2i, color_bytes: PackedByteArray, surface_bytes: PackedByteArray) -> void:
		part = new_part
		rect = new_rect
		_color = color_bytes
		_surface = surface_bytes
		# The worker only gets the plain bytes, never the patch: it hands the
		# small copies back to the main thread, which alone touches patches.
		_collect_jobs(false)
		_jobs.append(WorkerThreadPool.add_task(_squeeze.bind(get_instance_id(), color_bytes, surface_bytes), false, "squeeze spatula undo"))

	static func _squeeze(patch_id: int, colors: PackedByteArray, heights: PackedByteArray) -> void:
		_keep.call_deferred(patch_id, colors.compress(FileAccess.COMPRESSION_ZSTD), heights.compress(FileAccess.COMPRESSION_ZSTD))

	static func _keep(patch_id: int, colors: PackedByteArray, heights: PackedByteArray) -> void:
		var piece := instance_from_id(patch_id) as Patch
		if piece != null:
			piece._color = colors
			piece._surface = heights
			piece._squeezed = true

	## Finished jobs have to be collected at some point.
	static func _collect_jobs(wait: bool) -> void:
		for i in range(_jobs.size() - 1, -1, -1):
			if wait or WorkerThreadPool.is_task_completed(_jobs[i]):
				WorkerThreadPool.wait_for_task_completion(_jobs[i])
				_jobs.remove_at(i)

	## Waits for every squeeze still going (when the game closes).
	static func finish_jobs() -> void:
		_collect_jobs(true)

	## Always a copy. Handing out the patch's own array would let the caller
	## change it while the worker still reads it, which crashes the game.
	func color_bytes() -> PackedByteArray:
		return _color.decompress(rect.get_area() * 4, FileAccess.COMPRESSION_ZSTD) if _squeezed else _color.duplicate()

	func surface_bytes() -> PackedByteArray:
		return _surface.decompress(rect.get_area() * 4, FileAccess.COMPRESSION_ZSTD) if _squeezed else _surface.duplicate()

	## How much memory it keeps.
	func stored_bytes() -> int:
		return _color.size() + _surface.size()


func _init() -> void:
	for size in SIZES:
		color.append(Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8))
		surface.append(Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8))


func duplicate_paint() -> FrostPaint:
	var copy := FrostPaint.new()
	for i in range(SIZES.size()):
		copy.color[i].copy_from(color[i])
		copy.surface[i].copy_from(surface[i])
	return copy


func is_empty() -> bool:
	for i in range(SIZES.size()):
		if not color[i].is_invisible() or not surface[i].is_invisible():
			return false
	return true


## How far the frosting stands out at a point of the tier (tier space).
func height_at(p: Vector3, tier_radius: float, tier_height: float, edge: float, outline: TierOutline = TierOutline.of(&"round")) -> float:
	var r: float = outline.round_radius(p, tier_radius)
	var part: int = Part.TOP if p.y - tier_height + edge > r - tier_radius + edge else Part.SIDE
	var size: Vector2i = SIZES[part]
	var uv: Vector2 = Vector2(p.x, p.z) / (tier_radius * outline.reach) * 0.5 + Vector2(0.5, 0.5) if part == Part.TOP else Vector2(atan2(p.z, p.x) / TAU + 0.5, p.y / tier_height)
	var at := Vector2i(uv * Vector2(size))
	var sum: float = 0.0
	# A few pixels round it, so one drag line does not make a piece jump.
	for step: Vector2i in [Vector2i.ZERO, Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5)]:
		var q: Vector2i = at + step
		q.x = posmod(q.x, size.x) if part == Part.SIDE else clampi(q.x, 0, size.x - 1)
		q.y = clampi(q.y, 0, size.y - 1)
		var pixel: Color = surface[part].get_pixelv(q)
		if pixel.a8 > 0:
			sum += (float(((pixel.r8 << 8 | pixel.g8) ^ 0x8000) >> 4) - 2048.0) / 2047.0 * HEIGHT_RANGE
	return sum / 5.0


func patch(part: int, rect: Rect2i) -> Patch:
	return Patch.new(part, rect, color[part].get_region(rect).get_data(), surface[part].get_region(rect).get_data())


## The whole thing as patches.
func all_patches() -> Array[Patch]:
	var out: Array[Patch] = []
	for i in range(SIZES.size()):
		out.append(patch(i, Rect2i(Vector2i.ZERO, SIZES[i])))
	return out


func put(piece: Patch) -> void:
	var size: Vector2i = piece.rect.size
	var whole := Rect2i(Vector2i.ZERO, size)
	color[piece.part].blit_rect(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, piece.color_bytes()), whole, piece.rect.position)
	surface[piece.part].blit_rect(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, piece.surface_bytes()), whole, piece.rect.position)


## Four small PNGs.
func to_array() -> Array:
	var out: Array = []
	for image: Image in color + surface:
		out.append(Marshalls.raw_to_base64(image.save_png_to_buffer()) if not image.is_invisible() else "")
	return out


## Reads them back; null if they cannot be read.
static func from_array(data: Array) -> FrostPaint:
	if data.size() != SIZES.size() * 2:
		return null
	var out := FrostPaint.new()
	for i in range(data.size()):
		var text := String(data[i])
		if text.is_empty():
			continue
		var image := Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(text)) != OK or image.get_size() != SIZES[i % SIZES.size()]:
			return null
		image.convert(Image.FORMAT_RGBA8)
		if i < SIZES.size():
			out.color[i] = image
		else:
			out.surface[i - SIZES.size()] = image
	return out
