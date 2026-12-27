class_name Gallery
extends Control
## The player's cakes and photos on one big card: pick a cake up again,
## start a new one, give it a name, copy it, or throw it away.

signal cake_chosen(id: String)
signal new_cake_wanted
signal closed

const CARD := Vector2(292.0, 219.0)

var store: CakeStore
var photo_folder: String = ""
## Asks "are you sure": title, text, button, what to do.
var ask: Callable
var toast: Callable

var _panel: PanelContainer
var _grid: HFlowContainer
var _scroll: ScrollContainer
var _tabs: Array[Button] = []
var _empty: Label
var _showing: int = 0
## Counts up with every refill, so a slow one that was overtaken stops.
var _round: int = 0


func setup(new_store: CakeStore) -> void:
	name = "Gallery"
	store = new_store
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.3, 0.2, 0.15, 0.32)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	var style := UiTheme.panel_style(30, 26.0)
	style.bg_color = UiTheme.PANEL_SOLID
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var group := ButtonGroup.new()
	for title: String in ["My cakes", "Photos"]:
		var tab := Shelves.pill(title, "", group)
		tab.name = title.replace(" ", "")
		tab.add_theme_font_size_override("font_size", 22)
		tab.custom_minimum_size.y = 48.0
		var index: int = _tabs.size()
		tab.pressed.connect(func() -> void: show_tab(index))
		top.add_child(tab)
		_tabs.append(tab)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(space)
	var folder := IconButton.make(&"folder", "Open the photo folder", "", "", 48.0)
	folder.name = "OpenFolder"
	folder.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(photo_folder)
		OS.shell_open(photo_folder))
	top.add_child(folder)
	var close_button := IconButton.make(&"close", "Back to decorating  (Esc)", "", "", 48.0)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	top.add_child(close_button)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_grid = HFlowContainer.new()
	_grid.name = "Grid"
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	_scroll.add_child(_grid)
	_empty = UiTheme.caption("", true, 20)
	_empty.set_anchors_preset(Control.PRESET_CENTER)
	_empty.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_empty)
	_empty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_empty.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	# As many whole cards across as fit, up to five.
	var room: float = size.x - 160.0
	var across: int = clampi(int((room - 70.0 + 18.0) / (CARD.x + 20.0 + 18.0)), 2, 5)
	var wide: float = float(across) * (CARD.x + 20.0 + 18.0) - 18.0 + 52.0 + 14.0
	_panel.offset_left = (size.x - wide) * 0.5
	_panel.offset_right = -_panel.offset_left
	_panel.offset_top = 60.0
	_panel.offset_bottom = -60.0


func open() -> void:
	_tabs[0].button_pressed = true
	_clear()
	UiMotion.fade_in(self)
	UiMotion.pop_in(_panel)
	show_tab(0)


func close() -> void:
	if not UiMotion.is_open(self):
		return
	_round += 1
	get_viewport().gui_release_focus()
	UiMotion.fade_out(self)
	closed.emit()


func show_tab(index: int) -> void:
	_showing = index
	_tabs[index].button_pressed = true
	(find_child("OpenFolder", true, false) as Control).visible = index == 1
	if index == 0:
		_fill_cakes()
	else:
		_fill_photos()


func _clear() -> void:
	_round += 1
	_empty.text = ""
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()


# --- Cakes -------------------------------------------------------------------------

func _fill_cakes() -> void:
	_clear()
	var now: int = _round
	var fresh := GalleryCard.new()
	fresh.setup_plus("New cake", "Start with a bare cake")
	fresh.name = "NewCake"
	fresh.chosen.connect(func() -> void: new_cake_wanted.emit())
	_grid.add_child(fresh)
	var cakes: Array[CakeFile] = await store.list_soon()
	if now != _round:
		return
	# A few cards a frame, so a full shelf opens as smoothly as an empty one.
	var began: int = Time.get_ticks_usec()
	for i in range(cakes.size()):
		var card: GalleryCard = _cake_card(cakes[i])
		_grid.add_child(card)
		_arrive(card, 0)
		if Time.get_ticks_usec() - began > 5000:
			await get_tree().process_frame
			if now != _round:
				return
			began = Time.get_ticks_usec()


func _cake_card(file: CakeFile) -> GalleryCard:
	var id: String = file.id
	var here: bool = id == store.current.id
	var card := GalleryCard.new()
	var words: String = "%d %s  ·  %s" % [file.tier_count, "tier" if file.tier_count == 1 else "tiers", when(file.edited)]
	match file.problem:
		CakeFile.Problem.TOO_NEW:
			words = "Made with a newer version of the game"
		CakeFile.Problem.DAMAGED, CakeFile.Problem.MISSING:
			words = "This file is damaged"
	var usable: bool = file.problem == CakeFile.Problem.NONE
	card.setup_picture(file.picture, "On the stand" if here else words, here)
	card.name = id
	if usable:
		card.add_name(file.cake_name, func(text: String) -> void: store.rename(id, text))
		card.chosen.connect(func() -> void: cake_chosen.emit(id))
		card.add_action(&"copy", "Make a copy to try something out", func() -> void:
			if store.duplicate_cake(id).is_empty():
				toast.call("That cake could not be copied")
			_fill_cakes())
	if not here:
		card.add_action(&"bin", "Throw away", func() -> void:
			ask.call("Throw this cake away?", "“%s” goes to the recycle bin of your computer." % CakeStore.title_of(file), "Throw away", func() -> void:
				if store.remove(id) != OK:
					toast.call("That cake could not be thrown away")
				_fill_cakes()))
	return card


# --- Photos ------------------------------------------------------------------------

func _fill_photos() -> void:
	_clear()
	var now: int = _round
	var names: Array = Array(DirAccess.get_files_at(photo_folder)).filter(func(file: String) -> bool: return file.get_extension().to_lower() == "jpg") if DirAccess.dir_exists_absolute(photo_folder) else []
	names.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(photo_folder.path_join(a)) > FileAccess.get_modified_time(photo_folder.path_join(b)))
	if names.is_empty():
		_empty.text = "No photos yet.\nPress P while decorating to take one."
		return
	for i in range(names.size()):
		var path: String = photo_folder.path_join(names[i])
		var box: Array = [null]
		var job: int = WorkerThreadPool.add_task(func() -> void: box[0] = _small_photo(path), false, "read photo")
		while not WorkerThreadPool.is_task_completed(job):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(job)
		if now != _round:
			return
		if box[0] == null:
			continue
		var card := GalleryCard.new()
		card.setup_picture(box[0], when(FileAccess.get_modified_time(path)), false)
		card.show_whole()
		card.chosen.connect(func() -> void: OS.shell_open(path))
		card.tooltip_text = "Open this photo"
		_grid.add_child(card)
		_arrive(card, 0)


static func _small_photo(path: String) -> Image:
	var image := Image.new()
	if image.load(path) != OK:
		return null
	var shrink: float = maxf(CARD.x * 1.5 / image.get_width(), CARD.y * 1.5 / image.get_height())
	if shrink < 1.0:
		image.resize(maxi(int(image.get_width() * shrink), 1), maxi(int(image.get_height() * shrink), 1), Image.INTERPOLATE_BILINEAR)
	return image


## Cards turn up one after the other.
func _arrive(card: Control, index: int) -> void:
	card.modulate.a = 0.0
	var tween: Tween = card.create_tween()
	tween.tween_interval(minf(float(index) * 0.03, 0.4))
	tween.tween_property(card, "modulate:a", 1.0, 0.18)


## "Just now", "Today", "Yesterday" or a date.
static func when(seconds: int) -> String:
	var now: int = int(Time.get_unix_time_from_system())
	if now - seconds < 120:
		return "Just now"
	var shift: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var days: int = (now + shift) / 86400 - (seconds + shift) / 86400
	if days <= 0:
		return "Today"
	if days == 1:
		return "Yesterday"
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(seconds + shift)
	const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [date["day"], MONTHS[int(date["month"]) - 1], date["year"]]
