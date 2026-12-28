class_name Favourites
extends RefCounted
## What the player likes and what they used last: piping looks and
## decorations. Kept in a small file of its own, apart from cakes and settings.

## A heart was given or taken away (not sent for "used last").
signal changed

const PATH: String = "user://favourites.cfg"
## How many of the last used are remembered.
const RECENT: int = 8

var path: String = PATH
var looks: Array[PipingLook] = []
var recent_looks: Array[PipingLook] = []
var pieces: Array[StringName] = []
var recent_pieces: Array[StringName] = []


func load_from(new_path: String = PATH) -> void:
	path = new_path
	looks.clear()
	recent_looks.clear()
	pieces.clear()
	recent_pieces.clear()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	_read_looks(file.get_value("piping", "hearts", []), looks)
	_read_looks(file.get_value("piping", "recent", []), recent_looks)
	_read_pieces(file.get_value("decorations", "hearts", []), pieces)
	_read_pieces(file.get_value("decorations", "recent", []), recent_pieces)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("piping", "hearts", looks.map(func(each: PipingLook) -> Dictionary: return each.to_data()))
	file.set_value("piping", "recent", recent_looks.map(func(each: PipingLook) -> Dictionary: return each.to_data()))
	file.set_value("decorations", "hearts", pieces.map(func(each: StringName) -> String: return String(each)))
	file.set_value("decorations", "recent", recent_pieces.map(func(each: StringName) -> String: return String(each)))
	file.save(path)


func likes_look(look: PipingLook) -> bool:
	return look != null and _find(looks, look.key()) >= 0


func likes_piece(id: StringName) -> bool:
	return pieces.has(id)


func toggle_look(look: PipingLook) -> void:
	if look == null:
		return
	var at: int = _find(looks, look.key())
	if at >= 0:
		looks.remove_at(at)
	else:
		looks.append(look)
	save()
	changed.emit()


func toggle_piece(id: StringName) -> void:
	if pieces.has(id):
		pieces.erase(id)
	else:
		pieces.append(id)
	save()
	changed.emit()


## Remembers what was just piped.
func used_look(look: PipingLook) -> void:
	if look == null or (not recent_looks.is_empty() and recent_looks[0].key() == look.key()):
		return
	var at: int = _find(recent_looks, look.key())
	if at >= 0:
		recent_looks.remove_at(at)
	recent_looks.push_front(look)
	recent_looks.resize(mini(recent_looks.size(), RECENT))
	save()


## Remembers what was just placed. (Sprinkling calls this many times a second.)
func used_piece(id: StringName) -> void:
	if not recent_pieces.is_empty() and recent_pieces[0] == id:
		return
	recent_pieces.erase(id)
	recent_pieces.push_front(id)
	recent_pieces.resize(mini(recent_pieces.size(), RECENT))
	save()


## The hearts first, then the last used that have none.
func looks_to_show() -> Array[PipingLook]:
	var out: Array[PipingLook] = looks.duplicate()
	for look in recent_looks:
		if _find(out, look.key()) < 0:
			out.append(look)
	return out


func pieces_to_show() -> Array[StringName]:
	var out: Array[StringName] = pieces.duplicate()
	for id in recent_pieces:
		if not out.has(id):
			out.append(id)
	return out


func _find(among: Array[PipingLook], key: String) -> int:
	for i in range(among.size()):
		if among[i].key() == key:
			return i
	return -1


func _read_looks(data: Variant, into: Array[PipingLook]) -> void:
	if not data is Array:
		return
	for each: Variant in data:
		var look: PipingLook = PipingLook.from_data(each) if each is Dictionary else null
		if look != null and _find(into, look.key()) < 0:
			into.append(look)


func _read_pieces(data: Variant, into: Array[StringName]) -> void:
	if not data is Array:
		return
	for each: Variant in data:
		var id := StringName(str(each))
		if Content.decoration(id) != null and not into.has(id):
			into.append(id)
