extends RefCounted
## Saved cakes: nothing lost on the way, and nothing broken by a bad file.

## Its own folder for each share of the tests: they run side by side.
static var FOLDER: String = "user://test_cakes" + _share()


static func _share() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--share="):
			return "_" + argument.trim_prefix("--share=").replace("/", "_")
	return ""

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


## A bit of everything: two tiers, piping, pieces, dust and spatula work.
func _full_cake() -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	var top := TierData.new()
	top.id = model.new_id()
	top.radius = 0.9
	top.coat_color = Color("f7c6d0")
	model.insert_tier(1, top)
	for i in range(3):
		var stroke: StrokeData = DemoCake.side_ring(model, model.tiers[i % 2], 0.2 + 0.1 * float(i), &"open_star", 1, Color("ec8fa4"))
		stroke.stripe = Color("ffffff")
		model.add_stroke(stroke)
	for i in range(5):
		var piece := DecorationData.new()
		piece.id = model.new_id()
		piece.tier_id = top.id
		piece.def_id = (Content.decorations()[i] as DecorationDefinition).id
		piece.transform.origin = Vector3(0.1 * float(i), top.height, 0.2)
		piece.set_id = 3
		model.add_decoration(piece)
	top.ensure_shimmer().image.fill_rect(Rect2i(10, 10, 40, 30), Color(0.3, 0.2, 0.1, 0.5))
	var bytes := PackedByteArray()
	bytes.resize(50 * 40 * 4)
	bytes.fill(130)
	model.put_paint(top.id, [FrostPaint.Patch.new(0, Rect2i(300, 60, 50, 40), bytes, bytes)] as Array[FrostPaint.Patch])
	return model


func _file(model: CakeModel, cake_name: String) -> CakeFile:
	var file := CakeFile.new()
	file.cake_name = cake_name
	file.created = 1700000000
	file.edited = 1700000500
	file.picture = Image.create_empty(64, 48, false, Image.FORMAT_RGB8)
	file.take(model)
	return file


func _clean() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for each in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(each))


func test_round_trip() -> void:
	_clean()
	var model := _full_cake()
	var path: String = FOLDER.path_join("a.cake")
	check(_file(model, "Überraschung 🎂 für Oma").write(path) == OK, "written")
	var card: CakeFile = CakeFile.read_card(path)
	check(card.problem == CakeFile.Problem.NONE and card.cake_name == "Überraschung 🎂 für Oma", "the name comes back, accents and all")
	check(card.created == 1700000000 and card.edited == 1700000500 and card.tier_count == 2 and card.item_count == 8, "dates and counts too")
	check(card.picture != null and card.picture.get_width() == 64 and card.tiers.is_empty(), "the card has the picture but not the cake")
	var back := CakeModel.new()
	CakeFile.read_whole(path).put_into(back)
	check(CommandTests.snapshot(back) == CommandTests.snapshot(model), "the whole cake is the same")
	check(back.new_id() > model.decorations[4].id, "new pieces get new ids")


func test_bad_files() -> void:
	_clean()
	var path: String = FOLDER.path_join("b.cake")
	check(CakeFile.read_whole(path).problem == CakeFile.Problem.MISSING, "missing")
	var model := _full_cake()
	_file(model, "Good").write(path)
	var good: PackedByteArray = FileAccess.get_file_as_bytes(path)
	# Cut short anywhere, or with rubbish in the middle: never a crash, never half a cake.
	var wrong: int = 0
	for i in range(24):
		_put(path, good.slice(0, good.size() * i / 24))
		var cut: CakeFile = CakeFile.read_whole(path)
		wrong += 0 if cut.problem == CakeFile.Problem.DAMAGED else 1
	check(wrong == 0, "a file cut short is called damaged (%d were not)" % wrong)
	_put(path, "Not a cake at all, just some words in a file.".to_utf8_buffer())
	check(CakeFile.read_whole(path).problem == CakeFile.Problem.DAMAGED, "so is something else entirely")
	var newer: PackedByteArray = good.duplicate()
	newer.encode_u32(4, CakeFile.VERSION + 1)
	_put(path, newer)
	var file: CakeFile = CakeFile.read_whole(path)
	check(file.problem == CakeFile.Problem.TOO_NEW and file.cake_name == "Good" and file.tiers.is_empty(), "a cake from a newer game is recognised, not opened")


func test_backup() -> void:
	_clean()
	var path: String = FOLDER.path_join("c.cake")
	var model := _full_cake()
	_file(model, "First").write(path)
	_file(model, "Second").write(path)
	check(CakeFile.read_card(path).cake_name == "Second", "the newest is read")
	_put(path, PackedByteArray([1, 2, 3]))
	var file: CakeFile = CakeFile.read_whole(path)
	check(file.problem == CakeFile.Problem.NONE and file.from_backup and file.cake_name == "First" and file.tiers.size() == 2, "a damaged cake comes back from its backup")
	_file(model, "Third").write(path)
	_put(path, PackedByteArray())
	check(CakeFile.read_card(path).cake_name == "First", "a damaged file never replaces the backup")


func test_pieces_from_nowhere() -> void:
	var model := _full_cake()
	model.decorations[0].def_id = &"no_such_thing"
	model.decorations[1].tier_id = 99
	var path: String = FOLDER.path_join("d.cake")
	_file(model, "Odd").write(path)
	var file: CakeFile = CakeFile.read_whole(path)
	check(file.problem == CakeFile.Problem.NONE and file.decorations.size() == 3 and file.strokes.size() == 3, "unknown pieces are left out, the rest stays")


func test_store_keeps_cakes() -> void:
	_clean()
	var model := CakeModel.new()
	model.make_default()
	var commands := CommandStack.new(model)
	var store := CakeStore.new()
	store.folder = FOLDER
	store.use_recycle_bin = false
	store.setup(model, commands)
	store._process(5.0)
	check(store.list().is_empty(), "an untouched cake is not kept")
	commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("a0c4e8"), true, 0.4))
	store._process(1.0)
	store._collect_job(true)
	check(store.list().is_empty(), "it waits for a quiet moment")
	store._process(1.5)
	store._collect_job(true)
	check(store.list().size() == 1 and not store.is_dirty(), "then saves by itself")
	var first: String = store.current.id
	var look: String = CommandTests.snapshot(model)
	store.rename(first, "  Blue  ")
	check(store.list()[0].cake_name == "Blue", "renamed")
	# Busy: never in the middle of a stroke.
	store.is_busy = func() -> bool: return true
	commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("ffffff"), true, 0.4))
	store._process(30.0)
	check(store.is_dirty(), "not while a tool is busy")
	store.is_busy = Callable()
	commands.undo()
	store.start_new()
	check(store.current.id != first and not commands.can_undo(), "a new cake starts with a clean history")
	var copy: String = store.duplicate_cake(first)
	check(store.list().size() == 2 and CakeFile.read_card(store.path_of(copy)).cake_name == "Blue (copy)", "a copy joins the shelf")
	var back := CakeModel.new()
	CakeFile.read_whole(store.path_of(first)).put_into(back)
	check(CommandTests.snapshot(back) == look, "the first cake was saved with its undo before the new one came")
	store.remove(copy)
	check(store.list().size() == 1, "and one can go")
	store.free()
	_clean()


## The card's picture goes out of date with every change, and says so.
func test_pictures_keep_up() -> void:
	_clean()
	var model := CakeModel.new()
	model.make_default()
	var commands := CommandStack.new(model)
	var store := CakeStore.new()
	store.folder = FOLDER
	store.use_recycle_bin = false
	store.setup(model, commands)
	var picture := Image.create_empty(8, 6, false, Image.FORMAT_RGB8)
	check(not store.needs_picture(), "an untouched cake needs no picture")
	commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("a0c4e8"), true, 0.4))
	store.save_now()
	check(not store.is_dirty() and store.needs_picture(), "a saved change still needs a new picture")
	store.current.edited = 1700000000
	store.current.picture_current = true
	store.put_picture(picture)
	check(store.is_dirty() and store.save_now() == OK and not store.needs_picture(), "until there is one")
	var card: CakeFile = CakeFile.read_card(store.path_of(store.current.id))
	check(card.picture != null and card.picture_current and card.edited == 1700000000, "a new picture alone does not count as an edit")
	commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("ffffff"), true, 0.4))
	check(store.needs_picture(), "the next change makes it old again")
	store.save_now()
	card = CakeFile.read_card(store.path_of(store.current.id))
	check(not card.picture_current and card.edited > 1700000000, "and the file knows")
	store.put_picture(null)
	check(not store.is_dirty() and store.needs_picture(), "no picture taken: still due")
	store.free()
	_clean()


func _put(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
