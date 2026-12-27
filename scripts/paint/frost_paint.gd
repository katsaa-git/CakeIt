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

var color: Array[Image] = []
var surface: Array[Image] = []


## A rectangle of one part: both pictures, squeezed (for undo).
class Patch:
	var part: int
	var rect: Rect2i
	var _color: PackedByteArray
	var _surface: PackedByteArray

	func _init(new_part: int, new_rect: Rect2i, color_bytes: PackedByteArray, surface_bytes: PackedByteArray) -> void:
		part = new_part
		rect = new_rect
		_color = color_bytes.compress(FileAccess.COMPRESSION_ZSTD)
		_surface = surface_bytes.compress(FileAccess.COMPRESSION_ZSTD)

	func color_bytes() -> PackedByteArray:
		return _color.decompress(rect.get_area() * 4, FileAccess.COMPRESSION_ZSTD)

	func surface_bytes() -> PackedByteArray:
		return _surface.decompress(rect.get_area() * 4, FileAccess.COMPRESSION_ZSTD)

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
