class_name MarblePattern
extends RefCounted
## Two batters lying in one tin, seen from above: 0 the pale one, 1 the dark
## one. The skewer drags them along. The sponge's shader shows it wet, baked
## and cut.

const SIZE: int = 128
## What is kept in the save file is smaller.
const KEPT: int = 96

var cells := PackedFloat32Array()

## The two batters as they were poured, and where each spot of the picture has
## been drawn from since. (Drawing the places along, not the colours, keeps
## even fine lines crisp.)
var _poured := PackedFloat32Array()
var _origin := PackedVector2Array()
var _bytes := PackedByteArray()
var _picture: ImageTexture


func _init() -> void:
	cells.resize(SIZE * SIZE)
	_poured.resize(SIZE * SIZE)
	_origin.resize(SIZE * SIZE)
	for i in range(SIZE * SIZE):
		_origin[i] = Vector2(i % SIZE, i / SIZE)
	_bytes.resize(SIZE * SIZE)


## The pattern as it was saved, or a pretty one if there is none.
static func from(text: String) -> MarblePattern:
	var out := MarblePattern.new()
	if text.is_empty() or not out._unpack(text):
		return usual()
	return out


## The one in the recipe book. (Never drawn on.)
static func usual() -> MarblePattern:
	return Pantry.kept("marble", func() -> MarblePattern:
		var out := MarblePattern.new()
		for each: Array in [[Vector2(-0.45, -0.35), 0.36], [Vector2(0.4, -0.45), 0.3], [Vector2(0.45, 0.35), 0.36], [Vector2(-0.35, 0.45), 0.32], [Vector2(0.0, 0.0), 0.24]]:
			for k in range(8):
				out.pour(each[0], each[1], 0.2)
		for k in range(7):
			var x: float = -0.84 + 0.28 * float(k)
			var way: float = 1.0 if k % 2 == 0 else -1.0
			for j in range(34):
				out.draw(Vector2(x, way * (-0.98 + 0.058 * float(j))), Vector2(0.0, way * 0.058), 0.13)
		return out)


# (All places from here on are in parts of the tin's radius.)

func _box(at: Vector2, reach: float) -> Rect2i:
	var low := Vector2i((((at - Vector2.ONE * reach) * 0.5 + Vector2(0.5, 0.5)) * float(SIZE)).floor()).clampi(0, SIZE)
	var high := Vector2i((((at + Vector2.ONE * reach) * 0.5 + Vector2(0.5, 0.5)) * float(SIZE)).ceil()).clampi(0, SIZE)
	return Rect2i(low, high - low)


static func _place(x: int, y: int) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) / float(SIZE) * 2.0 - Vector2.ONE


## Dark batter runs in at `at`.
func pour(at: Vector2, reach: float, amount: float) -> void:
	var box: Rect2i = _box(at, reach * 1.2)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var off: float = _place(x, y).distance_to(at) / reach
			if off < 1.2:
				var i: int = y * SIZE + x
				_poured[i] = minf(_poured[i] + amount * (1.2 - off), 1.0)
				_put(i, _poured[i])


## The skewer comes to `at`, having `moved`: what lies there is drawn along.
func draw(at: Vector2, moved: Vector2, wide: float) -> void:
	var box: Rect2i = _box(at, wide * 2.0)
	if box.size.x <= 0 or box.size.y <= 0:
		return
	var before := PackedVector2Array()
	var margin: Rect2i = box.grow(6).intersection(Rect2i(0, 0, SIZE, SIZE))
	before.resize(margin.size.x * margin.size.y)
	for y in range(margin.size.y):
		for x in range(margin.size.x):
			before[y * margin.size.x + x] = _origin[(y + margin.position.y) * SIZE + x + margin.position.x]
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var p: Vector2 = _place(x, y)
			var d: float = p.distance_squared_to(at) / (wide * wide)
			if d > 4.0:
				continue
			var hold: float = exp(-d)
			var from_x: float = float(x) - moved.x * hold * float(SIZE) * 0.5
			var from_y: float = float(y) - moved.y * hold * float(SIZE) * 0.5
			var fx: float = clampf(from_x - float(margin.position.x), 0.0, float(margin.size.x) - 1.001)
			var fy: float = clampf(from_y - float(margin.position.y), 0.0, float(margin.size.y) - 1.001)
			var i: int = int(fy) * margin.size.x + int(fx)
			var tx: float = fx - floorf(fx)
			var ty: float = fy - floorf(fy)
			var from: Vector2 = before[i].lerp(before[i + 1], tx).lerp(before[i + margin.size.x].lerp(before[i + margin.size.x + 1], tx), ty)
			_origin[y * SIZE + x] = from
			_put(y * SIZE + x, _was(from))


## The batter that was poured there.
func _was(from: Vector2) -> float:
	var x: float = clampf(from.x, 0.0, float(SIZE) - 1.001)
	var y: float = clampf(from.y, 0.0, float(SIZE) - 1.001)
	var i: int = int(y) * SIZE + int(x)
	var tx: float = x - floorf(x)
	return lerpf(lerpf(_poured[i], _poured[i + 1], tx), lerpf(_poured[i + SIZE], _poured[i + SIZE + 1], tx), y - floorf(y))


func _put(index: int, value: float) -> void:
	cells[index] = clampf(value, 0.0, 1.0)
	_bytes[index] = int(cells[index] * 255.0)


## How much of it is dark, 0 to 1.
func dark() -> float:
	var sum: float = 0.0
	for each in cells:
		sum += each
	return sum / (float(cells.size()) * PI / 4.0)


## The same picture every time; it changes along with the pattern.
func picture() -> ImageTexture:
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, _bytes)
	if _picture == null:
		_picture = ImageTexture.create_from_image(image)
	else:
		_picture.update(image)
	return _picture


## Small enough for the save file.
func packed() -> String:
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, _bytes)
	image.resize(KEPT, KEPT, Image.INTERPOLATE_BILINEAR)
	# (Few shades take far less room.)
	var data: PackedByteArray = image.get_data()
	for i in range(data.size()):
		data[i] = roundi(float(data[i]) / 51.0) * 51
	return Marshalls.raw_to_base64(data.compress(FileAccess.COMPRESSION_DEFLATE))


func _unpack(text: String) -> bool:
	if text.length() > 16000:
		return false
	var data: PackedByteArray = Marshalls.base64_to_raw(text).decompress(KEPT * KEPT, FileAccess.COMPRESSION_DEFLATE)
	if data.size() != KEPT * KEPT:
		return false
	var image := Image.create_from_data(KEPT, KEPT, false, Image.FORMAT_R8, data)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	_bytes = image.get_data()
	for i in range(cells.size()):
		cells[i] = float(_bytes[i]) / 255.0
		_poured[i] = cells[i]
	return true
