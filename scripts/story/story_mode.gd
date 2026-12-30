class_name StoryMode
extends Node3D
## The Story: takes the player through one order after another, a step at a
## time, and writes down where they are after every finished step
## (StoryProgress). It borrows the stand, the tools and the interface from
## main.gd and gives them back when it leaves.
##
##   intro > meet > choose > pantry > measure > mix > special > pour >
##   bake > cut > fill > decorate > thanks

signal menu_wanted

const INTRO: String = "res://data/story/intro.tres"

var progress := StoryProgress.new()
var ui: StoryUi
var stage: BakingStage

var _main: Node3D
var _context: EditorContext
var _active: bool = false
var _all_flavours: bool = false


func setup(main: Node3D, folder: String) -> void:
	name = "Story"
	_main = main
	_context = main.get("context")
	progress.folder = folder
	stage = BakingStage.new()
	add_child(stage)
	stage.setup(main)
	ui = StoryUi.new()
	add_child(ui)
	ui.audio = main.get("audio")
	ui.setup()
	stage.hint_changed.connect(ui.show_hint)
	stage.hint_done.connect(ui.fade_hint)
	stage.step_done.connect(_on_baked)
	ui.letter_read.connect(func() -> void: _go_on(&"intro"))
	ui.talk_done.connect(_on_talk_done)
	ui.recipe_picked.connect(_on_recipe_picked)
	ui.paid.connect(_on_paid)
	ui.menu_wanted.connect(func() -> void: menu_wanted.emit())
	ui.book.everything_wanted.connect(_open_for_testing)
	ui.again_wanted.connect(_open_for_testing)
	ui.finished_closed.connect(func() -> void: menu_wanted.emit())
	ui.card.hand_over.connect(_ask_hand_over)
	_context.commands.changed.connect(func(_c: CakeCommand, _d: int) -> void: _refresh_card())
	set_process(false)


## For the menu: "" when there is nothing to go on with.
func line() -> String:
	var saved := StoryProgress.new()
	saved.folder = progress.folder
	return saved.describe() if saved.load_saved() else ""


func has_cake() -> bool:
	return progress.step == &"decorate" or progress.step == &"thanks"


func cakes_folder() -> String:
	return progress.folder.path_join("cakes")


## Behind the closed curtain: sets everything up where the Story was left.
func enter(fresh: bool) -> void:
	_active = true
	var store: CakeStore = _main.get("store")
	if fresh or not progress.load_saved():
		store.move_to(cakes_folder())
		_put_old_story_away()
		progress.reset()
		_save()
	else:
		store.move_to(cakes_folder())
	_context.unlocks.open_sets(progress.open_sets())
	set_process(true)
	await _show_step(true)


## Back to the menu; everything is written down already.
func leave() -> void:
	_active = false
	set_process(false)
	stage.stop()
	ui.hide_all()
	_context.unlocks.open_everything()
	(_main.get("hud") as Hud).set_story(false)


## A new Story takes the place of the old one, which goes to the recycle bin.
func _put_old_story_away() -> void:
	var files := PackedStringArray()
	for each in [StoryProgress.FILE, StoryProgress.FILE + ".bak"]:
		files.append(progress.folder.path_join(each))
	for each in DirAccess.get_files_at(cakes_folder()):
		files.append(cakes_folder().path_join(each))
	var store: CakeStore = _main.get("store")
	for file in files:
		if FileAccess.file_exists(file):
			if not store.use_recycle_bin or OS.move_to_trash(ProjectSettings.globalize_path(file)) != OK:
				DirAccess.remove_absolute(file)


func _save() -> void:
	if progress.save() != OK:
		_context.toast("The Story could not be saved just now")


## This step is finished: write it down and show the next.
func _go_on(from: StringName) -> void:
	if not _active or progress.step != from:
		return
	progress.advance()
	_save()
	_show_step(false)


func _show_step(at_once: bool) -> void:
	var hud: Hud = _main.get("hud")
	ui.card.visible = false
	hud.set_interface_visible(false)
	_main.call("_rest", true)
	if progress.is_finished():
		_quiet_bakery()
		ui.show_menu_button(false)
		ui.show_end()
		return
	var order: OrderDefinition = progress.order()
	ui.show_menu_button(progress.step != &"decorate")
	stage.recipe = progress.baking()
	stage.open_recipes = StoryContent.recipes_in(progress.seasons())
	if _all_flavours:
		stage.open_recipes.assign(StoryContent.all(&"recipes"))
	match progress.step:
		&"choose":
			_quiet_bakery()
			ui.show_book(order, stage.open_recipes)
			if _all_flavours:
				ui.book.open_everything()
		&"intro":
			_quiet_bakery()
			ui.show_letter(load(INTRO) as StoryIntro)
		&"meet":
			_quiet_bakery()
			_ring_in(order, order.hello, order.accept, false)
		&"decorate":
			await _show_decorating(order)
		&"thanks":
			await _fetch_cake(order)
			_admire()
			var delighted: bool = progress.result.get("delighted", false)
			_ring_in(order, order.delighted if delighted else order.satisfied, "You're so welcome", delighted)
		_:
			ui.card.show_order(order, false, progress.baking())
			ui.card.visible = true
			stage.notes = progress.touches.duplicate()
			stage.notes["dense"] = progress.dense
			stage.mixer = progress.in_use(&"mixer")
			stage.start(progress.step, order, at_once)


## The counter with the empty stand, waiting for somebody to come in.
func _quiet_bakery() -> void:
	stage.stop()
	_context.view.visible = false
	_context.turntable.auto_spin = false
	stage.look(Vector3(1.6, 1.55, 0.0), 0.12, 10.5, -0.1)


## The finished cake turns slowly beside the customer.
func _admire() -> void:
	_context.turntable.auto_spin = true
	stage.look(Vector3(-1.7, 1.35, 0.0), 0.2, 9.6, 0.1)
	_context.camera.lift_goal = 0.13
	_context.camera.focus_point = Vector3(0.0, 1.5, 0.0)


func _ring_in(order: OrderDefinition, lines: PackedStringArray, answer: String, happy: bool) -> void:
	(_main.get("audio") as AudioManager).play(&"chime" if happy else &"bell", -3.0)
	var who: CustomerDefinition = StoryContent.customer(order.customer)
	ui.talk(who, lines, answer, happy, order.placeholder or who.placeholder)


func _on_talk_done() -> void:
	if not _active:
		return
	if progress.step == &"meet":
		_go_on(&"meet")
	elif progress.step == &"thanks":
		(_main.get("audio") as AudioManager).play(&"coins", -3.0)
		ui.show_slip(progress.result, progress.coins + progress.pay())


func _on_recipe_picked(id: StringName) -> void:
	if not _active or progress.step != &"choose":
		return
	progress.recipe = id
	_go_on(&"choose")


func _on_baked(id: StringName, care: float) -> void:
	if not _active or progress.step != id:
		return
	progress.care[id] = care
	if id == &"measure":
		progress.dense = clampf(float(stage.notes.get("dense", 0.0)), 0.0, 1.0)
	if id == &"special" or id == &"pour":
		for each: String in ["burst", "pattern"]:
			if stage.notes.has(each):
				progress.touches[each] = stage.notes[each]
	if id == &"fill" and not _make_cake(progress.order()):
		return
	_go_on(id)


## The cake just stacked becomes a real one on the decorating stand.
func _make_cake(order: OrderDefinition) -> bool:
	var store: CakeStore = _main.get("store")
	store.start_new()
	var model: CakeModel = _context.model
	model.replace_all([baked_tier(order, model.new_id(), progress.dense, progress.baking(), float(progress.touches.get("burst", 0.0)))] as Array[TierData], [] as Array[StrokeData], [] as Array[DecorationData])
	_context.commands.clear_history()
	store.current.cake_name = "%s's cake" % StoryContent.customer(order.customer).display_name
	store.touch()
	# (Decorating can go on without it; the store tries again by itself.)
	if store.save_now() != OK:
		_context.toast("The cake could not be saved just now")
	progress.cake_id = store.current.id
	return true


## The order's cake as it comes from the oven: bare layers with a scrape of cream.
static func baked_tier(order: OrderDefinition, id: int, dense: float = 0.0, recipe: RecipeDefinition = null, burst: float = 0.0) -> TierData:
	if recipe == null:
		recipe = StoryContent.recipe(order.recipe) if order.recipe != &"" else StoryContent.all(&"recipes")[0] as RecipeDefinition
	var tier := TierData.new()
	tier.id = id
	tier.radius = order.radius
	tier.height = FillStepMaths.height(order, dense)
	tier.coated = false
	tier.coat_color = recipe.filling
	tier.layers = order.layers
	tier.sponge = recipe.crumb(burst).darkened(0.05 * dense)
	tier.filling = recipe.filling
	tier.flavour = recipe.id
	return tier


## Puts this order's cake on the stand, if it is not there yet. Should its
## file be gone, a fresh one of the same kind stands in: nothing is ever lost
## that would stop the Story.
func _fetch_cake(order: OrderDefinition) -> void:
	var store: CakeStore = _main.get("store")
	if store.current.id == progress.cake_id and not progress.cake_id.is_empty():
		return
	var file: CakeFile = null
	if not progress.cake_id.is_empty():
		file = await store.open(progress.cake_id)
	if file == null or file.problem != CakeFile.Problem.NONE:
		_make_cake(order)
		_save()
		return
	await _main.call("_wait_until_built")


func _show_decorating(order: OrderDefinition) -> void:
	var fresh_from_baking: bool = stage.step != null
	await _fetch_cake(order)
	if not _active:
		return
	stage.stop()
	_context.view.visible = true
	_context.turntable.auto_spin = false
	_context.turntable.stop()
	if fresh_from_baking:
		var juice: Juice = _main.get("juice")
		for k in range(5):
			var a: float = lerpf(0.4, PI - 0.4, float(k) / 4.0)
			juice.puff(Vector3(cos(a) * order.radius, 1.4, sin(a) * order.radius), Color(1.0, 0.98, 0.95), 14, 0.14)
	var hud: Hud = _main.get("hud")
	hud.set_story(true)
	hud.set_interface_visible(true)
	_main.call("_face_cake")
	var tools: ToolController = _main.get("tools")
	tools.select_tool(&"coat")
	ui.card.show_order(order, true, progress.baking())
	ui.card.refresh(_context.model)
	UiMotion.pop_in(ui.card, Vector2(0.0, 0.0))
	if fresh_from_baking:
		_context.toast("Now make it lovely")


func _refresh_card() -> void:
	if _active and progress.step == &"decorate" and ui.card.order != null and ui.card.refresh(_context.model):
		(_main.get("audio") as AudioManager).play(&"twinkle", -5.0)


## The card goes when the interface does (photo mode).
func _process(_delta: float) -> void:
	if progress.step == &"decorate" and not progress.is_finished():
		ui.card.modulate.a = 1.0 if (_main.get("hud") as Hud).is_shown() else 0.0
	else:
		ui.card.modulate.a = 1.0


## While the seasons are not there yet: a button in the recipe book (or K)
## opens every flavour, whatever was asked for, and one after the last order
## brings that customer back. Not in a released game.
func _unhandled_key_input(event: InputEvent) -> void:
	if not _active or not OS.is_debug_build() or not event.is_pressed() or event.is_echo() or (event as InputEventKey).keycode != KEY_K:
		return
	_open_for_testing()


func _open_for_testing() -> void:
	if progress.is_finished():
		progress.order_index = StoryContent.all(&"orders").size() - 1
		progress.step = &"choose"
		_all_flavours = true
		ui.hide_all()
		_show_step(false)
	elif progress.step == &"choose":
		_all_flavours = true
		ui.book.open_everything()


func _ask_hand_over() -> void:
	if progress.step != &"decorate" or bool(_main.get("_changing")):
		return
	var hud: Hud = _main.get("hud")
	if hud.is_modal_open() or not hud.is_shown():
		return
	var order: OrderDefinition = progress.order()
	var who: String = StoryContent.customer(order.customer).display_name
	var missing: PackedStringArray = ui.card.open_wishes()
	if missing.is_empty():
		_hand_over()
		return
	hud.ask("Hand the cake over?", "%s will be happy with it as it is.\nTo delight them, there is still:  %s" % [who, ",  ".join(missing)], "Hand it over", _hand_over, "Keep decorating")


func _hand_over() -> void:
	if not _active or progress.step != &"decorate":
		return
	var tools: ToolController = _main.get("tools")
	_main.set("_changing", true)
	_main.call("_finish_tool")
	tools.set_enabled(false)
	tools.paused = true
	var error: Error = await _main.call("_put_away")
	_main.set("_changing", false)
	if error != OK:
		_context.toast("The cake could not be saved just now, please try again")
		tools.paused = false
		tools.set_enabled(true)
		return
	progress.judge(_context.model)
	_save()
	_show_step(false)


func _on_paid() -> void:
	if not _active or progress.step != &"thanks":
		return
	(_main.get("audio") as AudioManager).play(&"coins", 0.0)
	progress.close_order()
	_save()
	_context.unlocks.open_sets(progress.open_sets())
	_show_step(false)
