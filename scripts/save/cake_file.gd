class_name CakeFile
extends RefCounted
## One saved cake on disk, as a single ".cake" file:
##
##   "CAKE"  format version (u32)
##   card    length (u32), JSON: name, dates, how many tiers and pieces
##   picture length (u32), JPG for the gallery
##   cake    length unpacked (u32), length (u32), JSON squeezed with ZSTD
##
## The card and the picture come first, so the gallery can show a shelf full
## of cakes without unpacking any of them.
##
## Files are written next to the old one and then swapped in, and the last
## good version is kept as ".bak": a crash or a power cut never costs a cake.

const MAGIC: String = "CAKE"
## Raise this when the data changes shape, and teach `_upgrade` the old one.
const VERSION: int = 1
const MAX_BYTES: int = 512 * 1024 * 1024

enum Problem { NONE, MISSING, DAMAGED, TOO_NEW }

var id: String = ""
var cake_name: String = ""
## Seconds since 1970.
var created: int = 0
var edited: int = 0
var tier_count: int = 1
var item_count: int = 0
var picture: Image
## The picture shows the cake as it is now (older files never say so).
var picture_current: bool = false
## What went wrong while reading, and whether the backup had to help.
var problem: Problem = Problem.NONE
var from_backup: bool = false
## The cake itself (only after `read_whole`).
var stand_id: StringName = CakeModel.DEFAULT_STAND
var tiers: Array[TierData] = []
var strokes: Array[StrokeData] = []
var decorations: Array[DecorationData] = []


## Copies everything out of the model, so a worker can write it while the
## player keeps decorating.
func take(model: CakeModel) -> void:
	tiers.clear()
	strokes.clear()
	decorations.clear()
	for tier in model.tiers:
		tiers.append(tier.duplicate_data())
	for stroke in model.strokes:
		strokes.append(stroke.duplicate_data())
	for decoration in model.decorations:
		decorations.append(decoration.duplicate_data())
	stand_id = model.stand_id
	tier_count = tiers.size()
	item_count = strokes.size() + decorations.size()


func put_into(model: CakeModel) -> void:
	model.set_stand(stand_id)
	model.replace_all(tiers, strokes, decorations)


## Writes the file. Safe to call from a worker thread. OK or an error.
func write(path: String) -> Error:
	var body := {"tiers": [], "strokes": [], "decorations": []}
	if stand_id != CakeModel.DEFAULT_STAND:
		body["stand"] = String(stand_id)
	for tier in tiers:
		body["tiers"].append(tier.to_dict())
	for stroke in strokes:
		body["strokes"].append(stroke.to_dict())
	for decoration in decorations:
		body["decorations"].append(decoration.to_dict())
	var raw: PackedByteArray = JSON.stringify(body).to_utf8_buffer()
	var packed: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var card: PackedByteArray = JSON.stringify({"name": cake_name, "created": created, "edited": edited, "tiers": tier_count, "items": item_count, "pictured": picture_current}).to_utf8_buffer()
	var jpg: PackedByteArray = picture.save_jpg_to_buffer(0.88) if picture != null else PackedByteArray()
	var temporary: String = path + ".new"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_32(VERSION)
	file.store_32(card.size())
	file.store_buffer(card)
	file.store_32(jpg.size())
	file.store_buffer(jpg)
	file.store_32(raw.size())
	file.store_32(packed.size())
	file.store_buffer(packed)
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(temporary)
		return error
	if FileAccess.file_exists(path):
		# Only a file that is whole may become the backup.
		if _is_whole(path):
			DirAccess.remove_absolute(path + ".bak")
			error = DirAccess.rename_absolute(path, path + ".bak")
			if error != OK:
				return error
		else:
			DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(temporary, path)


## Just the card and the picture. Never null: look at `problem`.
static func read_card(path: String) -> CakeFile:
	return _read_or_backup(path, false)


## Everything. Safe to call from a worker thread.
static func read_whole(path: String) -> CakeFile:
	return _read_or_backup(path, true)


static func _read_or_backup(path: String, whole: bool) -> CakeFile:
	var out: CakeFile = _read(path, whole)
	if out.problem == Problem.MISSING or out.problem == Problem.DAMAGED:
		var spare: CakeFile = _read(path + ".bak", whole)
		if spare.problem == Problem.NONE:
			spare.from_backup = true
			out = spare
	out.id = path.get_file().get_basename()
	return out


static func _read(path: String, whole: bool) -> CakeFile:
	var out := CakeFile.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		out.problem = Problem.MISSING
		return out
	out.problem = Problem.DAMAGED
	if file.get_length() < 24 or file.get_length() > MAX_BYTES or file.get_buffer(4).get_string_from_ascii() != MAGIC:
		return out
	var version: int = file.get_32()
	var card: Variant = _json(_chunk(file))
	if not card is Dictionary:
		return out
	out.cake_name = String(card.get("name", ""))
	out.created = int(card.get("created", 0))
	out.edited = int(card.get("edited", 0))
	out.tier_count = int(card.get("tiers", 1))
	out.item_count = int(card.get("items", 0))
	out.picture_current = bool(card.get("pictured", false))
	var jpg: PackedByteArray = _chunk(file)
	if not jpg.is_empty():
		var image := Image.new()
		if image.load_jpg_from_buffer(jpg) == OK:
			out.picture = image
	if version > VERSION:
		out.problem = Problem.TOO_NEW
		return out
	var raw_size: int = file.get_32()
	var packed_size: int = file.get_32()
	if raw_size <= 0 or raw_size > MAX_BYTES or packed_size != file.get_length() - file.get_position():
		return out
	if whole:
		var body: Variant = _json(file.get_buffer(packed_size).decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
		if not body is Dictionary or not out._fill(_upgrade(body, version)):
			return out
	out.problem = Problem.NONE
	return out


## Older cakes, brought up to today's shape one version at a time.
static func _upgrade(body: Dictionary, _from: int) -> Dictionary:
	return body


func _fill(body: Dictionary) -> bool:
	var known: Dictionary = {CakeModel.BOARD_ID: true}
	for entry: Variant in _list(body, "tiers"):
		if entry is Dictionary and tiers.size() < CakeModel.MAX_TIERS:
			var tier: TierData = TierData.from_dict(entry)
			tier.radius = clampf(tier.radius, 0.3, 4.0)
			tier.height = clampf(tier.height, 0.2, 3.0)
			tiers.append(tier)
			known[tier.id] = true
	if tiers.is_empty():
		return false
	stand_id = Content.stand(StringName(str(body.get("stand", CakeModel.DEFAULT_STAND)))).id
	# Pieces whose tier or kind is gone are left out rather than breaking the cake.
	for entry: Variant in _list(body, "strokes"):
		if entry is Dictionary:
			var stroke: StrokeData = StrokeData.from_dict(entry)
			if known.has(stroke.tier_id) and not stroke.points.is_empty() and Content.tip(stroke.tip_id) != null:
				strokes.append(stroke)
	for entry: Variant in _list(body, "decorations"):
		if entry is Dictionary:
			var decoration: DecorationData = DecorationData.from_dict(entry)
			if known.has(decoration.tier_id) and Content.decoration(decoration.def_id) != null:
				decorations.append(decoration)
	var by_id := func(a: RefCounted, b: RefCounted) -> bool: return int(a.get("id")) < int(b.get("id"))
	strokes.sort_custom(by_id)
	decorations.sort_custom(by_id)
	return true


static func _list(body: Dictionary, key: String) -> Array:
	return body[key] if body.get(key) is Array else []


static func _is_whole(path: String) -> bool:
	return _read(path, false).problem == Problem.NONE


static func _chunk(file: FileAccess) -> PackedByteArray:
	var size: int = file.get_32()
	return file.get_buffer(size) if size > 0 and size <= file.get_length() - file.get_position() else PackedByteArray()


static func _json(bytes: PackedByteArray) -> Variant:
	if bytes.is_empty():
		return null
	var json := JSON.new()
	return json.data if json.parse(bytes.get_string_from_utf8()) == OK else null
