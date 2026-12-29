extends Node3D
## The bakery, built entirely from code: the set and lighting, the turntable
## stand, the cake (data model + view), the camera, the tools and the
## interface. There is one of each; the main menu, Sandbox and Story take turns
## with them (see "Menu, Sandbox and Story" below).
##
## Scale: 1 unit = 10 cm.

enum Mode { MENU, SANDBOX, STORY }

const SANDBOX_CAKES: String = "user://cakes"
const STORY_FOLDER: String = "user://story"

var context: EditorContext
var model: CakeModel
var commands: CommandStack
var turntable: Turntable
var cake_view: CakeView
var camera: OrbitCamera
var tools: ToolController
var hud: Hud
var lighting: StudioLighting
var audio: AudioManager
var juice: Juice
var store: CakeStore
var cake_camera: CakeCamera
var photo_mode: PhotoMode
var curtain: Curtain
var bakery: BakerySet
var menu: MainMenu
var story: StoryMode
var mode: Mode = Mode.SANDBOX

## Whose cake is on the stand (MENU: nobody's, only the one for the window).
var _stand_mode: Mode = Mode.SANDBOX
var _sandbox_cakes: String = SANDBOX_CAKES

## A cake is on its way to the stand.
var _changing: bool = false
var _quitting: bool = false
## Started by a developer tool: hands off the player's cakes and settings.
var _automated: bool = false


func _ready() -> void:
	_automated = not OS.get_cmdline_user_args().is_empty()
	# The start screen first, so there is something to look at while the rest
	# is made (not in automated runs, which take their own pictures and timings).
	var fade: FadeIn = null
	if not _automated:
		Settings.apply_window(get_window())
		fade = FadeIn.new()
		add_child(fade)
		fade.cover()
	await _show_start_screen()
	lighting = StudioLighting.new()
	add_child(lighting)
	await _show_start_screen()
	bakery = BakerySet.new()
	add_child(bakery)
	await _show_start_screen()

	turntable = Turntable.new()
	add_child(turntable)

	# Collision shapes live in an unrotated twin of the turntable's spinning part.
	var collision_root := Node3D.new()
	collision_root.name = "CakeCollision"
	collision_root.position = Vector3(0.0, turntable.top_height(), 0.0)
	add_child(collision_root)

	model = CakeModel.new()
	commands = CommandStack.new(model)
	cake_view = CakeView.new()
	turntable.spin_root.add_child(cake_view)
	model.stand_changed.connect(func() -> void: turntable.set_stand(Content.stand(model.stand_id), not _changing))
	model.make_default()
	cake_view.setup(model, collision_root, Turntable.PLATE_RADIUS - 0.05)

	camera = OrbitCamera.new()
	camera.name = "Camera"
	add_child(camera)
	camera.yaw_goal = 0.35
	camera.yaw = 0.35
	camera.target = Vector3(0.0, turntable.top_height() + model.total_height() * 0.5, 0.0)
	camera.target_goal = camera.target
	await _show_start_screen()

	context = EditorContext.new()
	Settings.hands_off = _automated
	Settings.ensure_loaded()
	context.favourites.load_from("user://dev_favourites%s.cfg" % _slot() if _automated else Favourites.PATH)
	context.model = model
	context.commands = commands
	context.view = cake_view
	context.camera = camera
	context.turntable = turntable
	context.picker = CakePicker.new(camera, turntable.spin_root, collision_root, model)
	context.tip = Content.tips()[0]
	context.technique = Content.technique(context.tip.default_technique)
	context.set_size_index(1)

	tools = ToolController.new()
	tools.setup(context)
	add_child(tools)
	var piping := PipingTool.new()
	tools.add_tool(piping)
	tools.add_tool(CoatTool.new())
	tools.add_tool(SpatulaTool.new())
	tools.add_tool(DecorationTool.new())
	tools.add_tool(ArrangeTool.new())
	tools.add_tool(DustTool.new())
	tools.add_tool(TierTool.new())
	context.set_color((Content.palette(&"frosting") as SwatchPalette).colors[0])

	hud = Hud.new()
	add_child(hud)
	hud.setup(context, tools)
	hud.clear_confirmed.connect(func() -> void: commands.run(TierCommands.ClearAll.new(model)))
	tools.help_requested.connect(hud.toggle_help)
	piping.stroke_finished.connect(func(_s: StrokeData) -> void:
		hud.hide_first_hint()
		if mode == Mode.SANDBOX:
			context.favourites.used_look(PipingLook.of(context)))
	(tools.tools[&"decorate"] as DecorationTool).piece_placed.connect(func(definition: DecorationDefinition, _at: Vector3) -> void:
		if mode == Mode.SANDBOX:
			context.favourites.used_piece(definition.id))
	# Developer runs know the full shelf, unless they ask for the simple one.
	hud.show_all_tips(Settings.all_tips if not _automated else not OS.get_cmdline_user_args().has("--simple=true"))
	if not _automated:
		Content.look(&"shell_border").apply(context)

	_setup_keeping()
	await _show_start_screen()

	# Juice and sound (milestone F).
	juice = Juice.new()
	add_child(juice)
	juice.attach(self)
	audio = AudioManager.new()
	add_child(audio)
	_setup_modes()
	audio.attach(self)
	if fade != null:
		# It also hides the first second of shader warm-up.
		fade.wait_for = func() -> bool: return _changing
		fade.start(self)
		_fetch_last_cake()
		_show_menu()
	elif OS.get_cmdline_user_args().has("--start=menu"):
		_show_menu()

	DevRunner.attach_if_requested(self)
	print("CakeGame decorating scene ready")


## Lets the start screen draw between two heavy steps.
func _show_start_screen() -> void:
	if not _automated:
		await get_tree().process_frame
		await get_tree().process_frame


func _exit_tree() -> void:
	FrostPaint.Patch.finish_jobs()
	FineTierMesh.shut_down()
	PaintCanvas.shut_down()
	TierOutline.shut_down()


func add_tier() -> void:
	(tools.tools[&"tiers"] as TierTool).add_tier()


# --- Keeping cakes and taking photos ---------------------------------------------------

func _setup_keeping() -> void:
	store = CakeStore.new()
	if _automated:
		# Its own folder for each run, so several can go side by side.
		_sandbox_cakes = "user://dev_cakes" + _slot()
		store.use_recycle_bin = false
	store.folder = _sandbox_cakes
	add_child(store)
	if _automated:
		# No saving by itself. (Only now: a node starts processing when it is added.)
		store.set_process(false)
	store.setup(model, commands)
	store.is_busy = func() -> bool: return _changing or (tools.active != null and tools.active.is_busy())
	cake_camera = CakeCamera.new()
	add_child(cake_camera)
	cake_camera.setup(context, tools)
	store.take_picture = cake_camera.take_card
	photo_mode = PhotoMode.new()
	if _automated:
		photo_mode.folder = ProjectSettings.globalize_path("user://dev_photos" + _slot())
	add_child(photo_mode)
	photo_mode.setup(context, tools, lighting, cake_camera)
	photo_mode.cake_name = func() -> String: return store.current.cake_name
	photo_mode.closed.connect(func() -> void: hud.set_interface_visible(true))
	curtain = Curtain.new()
	add_child(curtain)
	hud.attach_store(store, photo_mode.folder)
	hud.photo_requested.connect(open_photo_mode)
	hud.gallery_requested.connect(open_gallery)
	hud.quit_requested.connect(quit_game)
	hud.menu_requested.connect(go_to_menu)
	hud.first_cake_wanted.connect(start_first_cake)
	hud.first_cake.watch(self)
	hud.gallery.cake_chosen.connect(open_cake)
	hud.gallery.new_cake_wanted.connect(new_cake)
	hud.gallery.closed.connect(_resume)
	tools.photo_requested.connect(open_photo_mode)
	tools.gallery_requested.connect(open_gallery)
	tools.fullscreen_requested.connect(hud.toggle_fullscreen)
	tools.save_requested.connect(func() -> void:
		if tools.active != null and tools.active.is_busy():
			return
		if store.save_now() == OK:
			context.toast("Saved  ·  it also saves by itself"))
	store.opened.connect(func(file: CakeFile) -> void:
		_remember_cake()
		if file.from_backup:
			context.toast("That cake was damaged, so here is the version before"))
	# The very first cake is never "opened": it counts once it is saved.
	store.saved.connect(func(error: Error) -> void:
		if error == OK:
			_remember_cake())
	# The game asks before it closes, so the cake can be put away first.
	if not _automated:
		get_tree().auto_accept_quit = false


## This is the cake to bring back at the next launch.
func _remember_cake() -> void:
	if _automated or store.folder != _sandbox_cakes or Settings.last_cake == store.current.id:
		return
	Settings.last_cake = store.current.id
	Settings.save_settings()


## --slot=2 for developer runs that go side by side.
func _slot() -> String:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--slot="):
			return "_" + word.trim_prefix("--slot=")
	return ""


func _notification(what: int) -> void:
	# (While it is still starting, the window just closes.)
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _automated and store != null:
		quit_game()


## Puts the cake from last time back on the stand (behind the first fade, or
## the curtain). Without one the stand keeps what is on it.
func _fetch_last_cake() -> void:
	if Settings.last_cake.is_empty() or not FileAccess.file_exists(store.path_of(Settings.last_cake)):
		return
	_changing = true
	_stand_mode = Mode.SANDBOX
	var file: CakeFile = await store.open(Settings.last_cake)
	if file.problem == CakeFile.Problem.NONE:
		await _wait_until_built()
	_changing = false


func open_photo_mode() -> void:
	if mode == Mode.MENU or _changing or hud.is_modal_open() or photo_mode.is_open():
		return
	_finish_tool()
	hud.set_interface_visible(false)
	photo_mode.open()


func open_gallery() -> void:
	if mode != Mode.SANDBOX or _changing or hud.is_modal_open() or photo_mode.is_open():
		return
	_changing = true
	_finish_tool()
	tools.set_enabled(false)
	tools.paused = true
	await _put_away()
	_changing = false
	hud.gallery.open()


func _finish_tool() -> void:
	if tools.active != null and tools.active.is_busy():
		tools.active.finish_now()


## Saves the cake on the stand, with a fresh picture for its card.
func _put_away() -> Error:
	if store.needs_picture():
		# (Before taking it: a change meanwhile makes it an old picture again.)
		store.current.picture_current = true
		var picture: Image = await cake_camera.take_card()
		if picture == null:
			store.current.picture_current = false
		store.put_picture(picture)
	return store.save_now() if store.is_dirty() else OK


func _resume() -> void:
	tools.paused = false
	tools.set_enabled(true)


func open_cake(id: String) -> void:
	if _changing:
		return
	if id == store.current.id:
		hud.gallery.close()
		return
	_changing = true
	await curtain.close("Fetching your cake…")
	hud.gallery.close()
	context.turntable.stop()
	var file: CakeFile = await store.open(id)
	if file.problem == CakeFile.Problem.NONE:
		await _wait_until_built()
	else:
		context.toast("That cake could not be opened")
	curtain.open()
	_changing = false


func new_cake() -> void:
	if _changing:
		return
	hud.gallery.close()
	store.start_new()
	# The bare cake lands on the stand like any new tier.
	var view: TierView = cake_view.view_for(model.tiers[0].id)
	view.play_drop_in()
	cake_view.tier_added_visual.emit(view)


## A walk through a first cake, on a fresh one; what is on the stand is kept.
func start_first_cake() -> void:
	if mode != Mode.SANDBOX or _changing or photo_mode.is_open():
		return
	_finish_tool()
	if not model.is_bare() or store.is_kept():
		_changing = true
		var error: Error = await _put_away()
		_changing = false
		if error != OK:
			context.toast("Your cake could not be saved just now, so it stays on the stand")
			return
		new_cake()
	hud.first_cake.start()


# --- Menu, Sandbox and Story -------------------------------------------------------------

func _setup_modes() -> void:
	menu = MainMenu.new()
	add_child(menu)
	menu.setup(context)
	menu.sandbox_wanted.connect(enter_sandbox)
	menu.story_started.connect(enter_story.bind(true))
	menu.story_continued.connect(enter_story.bind(false))
	menu.quit_wanted.connect(quit_game)
	story = StoryMode.new()
	add_child(story)
	story.setup(self, "user://dev_story" + _slot() if _automated else STORY_FOLDER)
	story.menu_wanted.connect(go_to_menu)
	menu.story_line = story.line


## The menu comes up in front of the stand; whatever is on it stays, or the
## window cake if there is nothing to look at.
func _show_menu() -> void:
	mode = Mode.MENU
	_rest(true)
	hud.set_interface_visible(false)
	turntable.auto_spin = true
	if _stand_mode == Mode.MENU or (model.is_bare() and not store.is_kept() and not _changing):
		_stand_mode = Mode.MENU
		WindowCake.put_on(model)
	menu.open()


## Hands off the cake (menu, baking), or back on it. The camera is then
## somebody else's too.
func _rest(on: bool) -> void:
	tools.paused = on
	tools.set_enabled(not on)
	tools.aims_camera = not on
	turntable.key_direction = 0.0


## Back to decorating, with everything as it was at the start of the game.
func _face_cake() -> void:
	_rest(false)
	turntable.auto_spin = false
	turntable.stop()
	camera.yaw_goal = 0.35
	camera.pitch_goal = 0.42
	camera.distance_goal = 7.0
	camera.pan_goal = 0.0


func enter_sandbox() -> void:
	if _changing or mode != Mode.MENU:
		return
	if _stand_mode != Mode.SANDBOX or store.folder != _sandbox_cakes:
		_changing = true
		await curtain.close("Fetching your cake…")
		if store.folder != _sandbox_cakes:
			store.move_to(_sandbox_cakes)
		_stand_mode = Mode.MENU
		await _fetch_last_cake()
		if _stand_mode == Mode.MENU:
			store.start_new()
			_stand_mode = Mode.SANDBOX
		_changing = false
		curtain.open()
	mode = Mode.SANDBOX
	menu.close()
	context.unlocks.open_everything()
	hud.set_story(false)
	hud.set_interface_visible(true)
	_face_cake()
	if not _automated and not Settings.first_cake_done and store.list().is_empty():
		hud.first_cake.start()


func enter_story(fresh: bool) -> void:
	if _changing or mode != Mode.MENU:
		return
	_changing = true
	await curtain.close("Opening the bakery…")
	mode = Mode.STORY
	_stand_mode = Mode.STORY
	menu.close()
	turntable.auto_spin = false
	turntable.stop()
	await story.enter(fresh)
	_changing = false
	curtain.open()


## From either mode back to the menu. The cake is saved first.
func go_to_menu() -> void:
	if _changing or _quitting or mode == Mode.MENU:
		return
	_changing = true
	if photo_mode.is_open():
		photo_mode.close()
	_finish_tool()
	var error: Error = await _put_away()
	if error == OK:
		await _leave_for_menu()
	_changing = false
	if error != OK:
		hud.ask("Leave without saving?", "The cake could not be saved. Is the disk full?\nChanges since the last save would be lost.", "Leave anyway", _leave_for_menu)


func _leave_for_menu() -> void:
	await curtain.close("")
	hud.first_cake.put_away()
	hud.close_panels()
	if mode == Mode.STORY:
		story.leave()
		if not story.has_cake():
			_stand_mode = Mode.MENU
	_show_menu()
	curtain.open()


func _wait_until_built() -> void:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 15000:
		await get_tree().process_frame
		if not cake_view.is_building():
			break
	await get_tree().process_frame


func quit_game() -> void:
	if _quitting or _changing:
		return
	_quitting = true
	if photo_mode.is_open():
		photo_mode.close()
	_finish_tool()
	if await _put_away() == OK or _automated:
		get_tree().quit()
		return
	_quitting = false
	hud.ask("Close without saving?", "The cake could not be saved. Is the disk full?\nChanges since the last save would be lost.", "Close anyway", func() -> void: get_tree().quit())
