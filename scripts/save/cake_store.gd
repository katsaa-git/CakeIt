class_name CakeStore
extends Node
## Keeps the player's cakes. The one on the stand saves itself: a moment
## after the last change, before another cake comes out, and when the game
## closes. There is nothing to remember and nothing to lose.
##
## Writing and reading happen on a worker thread.

## The cake on the stand was saved (or could not be: `error`).
signal saved(error: Error)
## The gallery has something new to show.
signal cakes_changed
## Another cake is on the stand now.
signal opened(file: CakeFile)

const EXTENSION: String = ".cake"
## Quiet seconds after a change before it is saved, and the longest wait
## while changes keep coming.
const QUIET: float = 2.0
const LONGEST: float = 20.0

var folder: String = "user://cakes"
var model: CakeModel
var commands: CommandStack
## The cake on the stand.
var current := CakeFile.new()
## Removed cakes go to the recycle bin (tests just delete theirs).
var use_recycle_bin: bool = true
## Asked before saving; true while a tool is in the middle of something.
var is_busy: Callable
## Makes the picture for the card of a cake that has none yet (awaited).
var take_picture: Callable

var _dirty: bool = false
## Only the picture is new: the cake keeps its place in the gallery.
var _only_picture: bool = false
var _picturing: bool = false
var _quiet: float = 0.0
var _waited: float = 0.0
var _job: int = -1
var _job_error: Error = OK


func setup(new_model: CakeModel, new_commands: CommandStack) -> void:
	name = "CakeStore"
	model = new_model
	commands = new_commands
	commands.changed.connect(_on_changed)
	DirAccess.make_dir_recursive_absolute(folder)
	_start_fresh("")


func path_of(id: String) -> String:
	return folder.path_join(id + EXTENSION)


func is_dirty() -> bool:
	return _dirty


## A cake nobody has touched is not worth a place in the gallery.
func is_kept() -> bool:
	return FileAccess.file_exists(path_of(current.id))


func _on_changed(_command: CakeCommand, direction: int) -> void:
	if direction != 0:
		touch()


## Something about the cake on the stand changed.
func touch() -> void:
	if not _dirty:
		_waited = 0.0
	_dirty = true
	_only_picture = false
	current.picture_current = false
	_quiet = 0.0


## The cake no longer looks like the picture on its card. (An untouched bare
## cake has no card.)
func needs_picture() -> bool:
	return not current.picture_current and (_dirty or is_kept())


## Puts a new picture on the card; it is written with the next save. `picture`
## may be null (no graphics card): the old one stays, and stays due.
func put_picture(picture: Image) -> void:
	if picture == null:
		return
	current.picture = picture
	if not _dirty:
		_dirty = true
		_only_picture = true


func _process(delta: float) -> void:
	_collect_job(false)
	if not _dirty:
		return
	_quiet += delta
	_waited += delta
	if _picturing or _job >= 0 or (_quiet <= QUIET and _waited <= LONGEST) or (is_busy.is_valid() and is_busy.call()):
		return
	if current.picture == null and take_picture.is_valid():
		_picturing = true
		var whose: CakeFile = current
		# (Before taking it: a change meanwhile makes it an old picture again.)
		whose.picture_current = true
		whose.picture = await take_picture.call()
		if whose.picture == null:
			whose.picture_current = false
		_picturing = false
		if whose != current or not _dirty:
			return
	save_soon()


# --- Saving ----------------------------------------------------------------------

## Copies the cake and writes it on a worker.
func save_soon() -> void:
	_collect_job(true)
	_dirty = false
	var copy: CakeFile = _snapshot()
	_job = WorkerThreadPool.add_task(_write_job.bind(copy, path_of(current.id)), false, "save cake")


## Saves right now and waits for it (closing the game, changing cakes).
func save_now() -> Error:
	_collect_job(true)
	if not _dirty and is_kept():
		return OK
	_dirty = false
	_job_error = _snapshot().write(path_of(current.id))
	_report()
	return _job_error


func _snapshot() -> CakeFile:
	if not _only_picture:
		current.edited = int(Time.get_unix_time_from_system())
	_only_picture = false
	current.take(model)
	var copy := CakeFile.new()
	for property: StringName in [&"id", &"cake_name", &"created", &"edited", &"tier_count", &"item_count", &"picture", &"picture_current"]:
		copy.set(property, current.get(property))
	# The lists move over: `current` only keeps the card.
	copy.stand_id = current.stand_id
	copy.tiers = current.tiers
	copy.strokes = current.strokes
	copy.decorations = current.decorations
	current.tiers = []
	current.strokes = []
	current.decorations = []
	return copy


func _write_job(copy: CakeFile, path: String) -> void:
	_job_error = copy.write(path)


func _collect_job(wait: bool) -> void:
	if _job < 0 or not (wait or WorkerThreadPool.is_task_completed(_job)):
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_report()


func _report() -> void:
	if _job_error != OK:
		# Try again later; the cake is still on the stand.
		_dirty = true
		_quiet = -20.0
		_waited = -20.0
	saved.emit(_job_error)
	cakes_changed.emit()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


# --- The shelf of cakes ------------------------------------------------------------

## The same as `list`, read on a worker so a big shelf never stutters. Await it.
func list_soon() -> Array[CakeFile]:
	_collect_job(true)
	var box: Array = [[] as Array[CakeFile]]
	var job: int = WorkerThreadPool.add_task(func() -> void: box[0] = list(), false, "read cake shelf")
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	return box[0]


## Every saved cake (cards only), the last edited first.
func list() -> Array[CakeFile]:
	var out: Array[CakeFile] = []
	var seen: Dictionary = {}
	for file_name in DirAccess.get_files_at(folder):
		var cake: String = file_name.trim_suffix(".bak")
		if not cake.ends_with(EXTENSION) or seen.has(cake):
			continue
		seen[cake] = true
		var card: CakeFile = CakeFile.read_card(folder.path_join(cake))
		if card.id == current.id:
			card.cake_name = current.cake_name
		out.append(card)
	out.sort_custom(func(a: CakeFile, b: CakeFile) -> bool: return a.edited > b.edited)
	return out


## Puts a new, bare cake on the stand (the old one is saved first).
func start_new() -> void:
	if _dirty:
		save_now()
	_start_fresh("")
	model.make_default()
	commands.clear_history()
	_dirty = false
	opened.emit(current)


## Another shelf of cakes: Story and Sandbox each have their own. What was on
## the stand is saved on the old one first; the stand itself is left alone
## until `open` or `start_new`.
func move_to(new_folder: String) -> void:
	if _dirty:
		save_now()
	_collect_job(true)
	folder = new_folder
	DirAccess.make_dir_recursive_absolute(folder)
	_start_fresh("")
	_dirty = false


func _start_fresh(cake_name: String) -> void:
	current = CakeFile.new()
	current.id = new_id()
	current.cake_name = cake_name
	current.created = int(Time.get_unix_time_from_system())


## Reads a cake on a worker, then puts it on the stand. Await it.
func open(id: String) -> CakeFile:
	if _dirty:
		save_now()
	_collect_job(true)
	var box: Array = [null]
	var job: int = WorkerThreadPool.add_task(func() -> void: box[0] = CakeFile.read_whole(path_of(id)), false, "open cake")
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	var file: CakeFile = box[0]
	if file.problem != CakeFile.Problem.NONE:
		return file
	# Anything done while it was being read belongs to the old cake.
	if _dirty:
		save_now()
	file.put_into(model)
	commands.clear_history()
	current = CakeFile.new()
	for property: StringName in [&"id", &"cake_name", &"created", &"edited", &"tier_count", &"item_count", &"picture", &"picture_current"]:
		current.set(property, file.get(property))
	_dirty = false
	opened.emit(file)
	return file


func rename(id: String, new_name: String) -> void:
	new_name = new_name.strip_edges().left(40)
	if id == current.id:
		if current.cake_name != new_name:
			current.cake_name = new_name
			if is_kept():
				_dirty = true
				_only_picture = false
				save_now()
		return
	var file: CakeFile = CakeFile.read_whole(path_of(id))
	if file.problem == CakeFile.Problem.NONE and file.cake_name != new_name:
		file.cake_name = new_name
		file.write(path_of(id))
		cakes_changed.emit()


## Another copy of a cake, to try something out. Returns its id ("" if not).
func duplicate_cake(id: String) -> String:
	if id == current.id and _dirty:
		save_now()
	_collect_job(true)
	var file: CakeFile = CakeFile.read_whole(path_of(id))
	if file.problem != CakeFile.Problem.NONE:
		return ""
	file.id = new_id()
	file.cake_name = ("%s (copy)" % file.cake_name).left(40) if not file.cake_name.is_empty() else ""
	file.created = int(Time.get_unix_time_from_system())
	file.edited = file.created
	if file.write(path_of(file.id)) != OK:
		return ""
	cakes_changed.emit()
	return file.id


## Moves a cake to the computer's recycle bin.
func remove(id: String) -> Error:
	_collect_job(true)
	var path: String = path_of(id)
	var error: Error = OK
	if FileAccess.file_exists(path):
		error = _throw_away(path)
	if error == OK and FileAccess.file_exists(path + ".bak"):
		error = _throw_away(path + ".bak")
	cakes_changed.emit()
	return error


func _throw_away(path: String) -> Error:
	return OS.move_to_trash(ProjectSettings.globalize_path(path)) if use_recycle_bin else DirAccess.remove_absolute(path)


static func new_id() -> String:
	var now: String = Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	return "cake_%s_%04x" % [now, randi() % 65536]


## What to call a cake without a name.
static func title_of(file: CakeFile) -> String:
	return file.cake_name if not file.cake_name.is_empty() else "Unnamed cake"
