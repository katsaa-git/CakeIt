class_name StoryRunner
extends RefCounted
## Developer pictures and mouse tests of the main menu and the Story. All with
## the mouse, the way a player would.
##   --scenario=menu --start=menu --shots=<folder>
##   --scenario=story --start=menu [--from=<step>] [--only=true] --shots=<folder>
## `from` starts at that step of the first order; `only` stops after it, and
## `--heaped=true` leaves the flour heaped, and `--mixer=hand_mixer` (or stand_mixer) mixes with that one.
## `--order=2` plays the second order, `--recipe=confetti` bakes that (from the
## book when it is a "surprise me" order).

var runner: DevRunner
var main: Node3D
var folder: String
var story: StoryMode
var stage: BakingStage
var menu: MainMenu
var _began: int = 0


func _init(dev: DevRunner) -> void:
	runner = dev
	main = dev.main
	folder = dev.args.get("shots", "")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
	story = main.get("story")
	stage = story.stage
	menu = main.get("menu")


func shot(title: String) -> void:
	if not folder.is_empty():
		runner._save_shot(folder, title)


func wait(frames: int) -> void:
	await runner._wait_frames(frames)


## Waits until `ready` says so; a miss is a failed check.
func until(what: String, ready: Callable, seconds: float = 12.0) -> bool:
	var start: int = Time.get_ticks_msec()
	while not ready.call():
		if Time.get_ticks_msec() - start > seconds * 1000.0:
			runner._expect(false, what)
			return false
		await runner.get_tree().process_frame
	return true


func screen(at: Vector3) -> Vector2:
	return runner.get_viewport().get_final_transform() * (main.get("camera") as Camera3D).unproject_position(at)


func click_on(root: Node, id: String) -> bool:
	var control := root.find_child(id, true, false) as Control
	if control == null or not control.is_visible_in_tree():
		runner._expect(false, "the button %s is there" % id)
		return false
	await runner._click(runner._spot(control))
	await wait(3)
	return true


func button(at: Vector2, down: bool) -> void:
	runner._send_motion(at, Vector2.ZERO, MOUSE_BUTTON_MASK_LEFT if down else 0)
	runner._send_button(at, down)
	await runner.get_tree().process_frame


func glide(at: Vector2, before: Vector2) -> void:
	runner._send_motion(at, at - before, MOUSE_BUTTON_MASK_LEFT)
	await runner.get_tree().process_frame


func menu_shots() -> void:
	await wait(90)
	shot("menu_1")
	await click_on(menu, "Settings")
	await wait(20)
	shot("menu_2_settings")
	await click_on(menu, "Story")
	await wait(20)
	shot("menu_3_story")


## A fresh Story folder, or one that has come as far as `step`.
func prepare(step: StringName) -> void:
	runner._empty_folder(story.progress.folder)
	for file in DirAccess.get_files_at(story.cakes_folder()):
		DirAccess.remove_absolute(story.cakes_folder().path_join(file))
	if step == &"intro":
		return
	var progress := StoryProgress.new()
	progress.folder = story.progress.folder
	progress.reset()
	progress.step = step
	progress.order_index = int(str(runner.args.get("order", "1"))) - 1
	if step != &"choose":
		progress.recipe = StringName(str(runner.args.get("recipe", "")))
	if runner.args.has("mixer"):
		progress.gain(StringName(str(runner.args["mixer"])))
	progress.save()


## Leaves for the menu and goes on again at every step; then Sandbox, which
## must be just as it was. `--steps=a,b` tries only some of them.
func resume() -> void:
	var context: EditorContext = main.get("context")
	var store: CakeStore = main.get("store")
	var idle := func() -> bool: return not bool(main.get("_changing"))
	await wait(20)
	await click_on(menu, "Sandbox")
	await until("Sandbox opens", func() -> bool: return idle.call() and (main.get("hud") as Hud).is_shown())
	context.commands.run(AddStrokeCommand.new(WindowCake._ring(context.model, context.model.tiers[0], context.model.tiers[0].height, 1.0, &"shell_border", Color.WHITE, 1)))
	var sandbox_cake: String = store.current.id
	var strokes: int = context.model.strokes.size()
	# (Developer runs do not remember the last cake by themselves.)
	Settings.last_cake = sandbox_cake
	var steps: PackedStringArray = str(runner.args.get("steps", ",".join(StoryProgress.STEPS))).split(",")
	for each in steps:
		var step := StringName(each)
		await main.call("go_to_menu")
		await until("the menu is back", idle)
		prepare(step)
		story.progress.load_saved()
		if step == &"thanks":
			story.progress.result = {"delighted": true, "price": 40, "care": 5, "tip": 15}
			story.progress.step = step
			story.progress.save()
		await wait(20)
		await click_on(menu, "Story")
		await wait(15)
		await click_on(menu, "NewStory" if step == &"intro" else "Continue")
		for round_trip in range(2):
			await until("the curtain opens at %s" % step, idle)
			await wait(12)
			runner._expect(story.progress.step == step, "the Story is at %s (it is at %s)" % [step, story.progress.step])
			runner._expect(not context.unlocks.everything, "the Story has its own shelves at %s" % step)
			runner._expect(store.folder == story.cakes_folder(), "the Story keeps to its own folder at %s" % step)
			if StoryProgress.BAKING.has(step):
				runner._expect(stage.step != null, "%s is laid out" % step)
			if step == &"decorate":
				runner._expect(context.model.tiers[0].flavour != &"" and context.view.visible, "the baked cake is on the stand")
			if round_trip == 1:
				break
			if step == &"decorate":
				await main.call("go_to_menu")
			else:
				await click_on(story.ui, "ToMenu")
			await until("the menu is back from %s" % step, func() -> bool: return idle.call() and int(main.get("mode")) == 0)
			await wait(15)
			await click_on(menu, "Story")
			await wait(15)
			await click_on(menu, "Continue")
		print("STORY left and went on at %s" % step)
	await main.call("go_to_menu")
	await until("the menu is back", idle)
	await wait(15)
	await click_on(menu, "Sandbox")
	await until("Sandbox opens again", func() -> bool: return idle.call() and (main.get("hud") as Hud).is_shown())
	runner._expect(store.current.id == sandbox_cake and context.model.strokes.size() == strokes, "the Sandbox cake is as it was left")
	runner._expect(context.unlocks.everything and context.view.visible, "everything is on the Sandbox shelves")
	# A new Story asks first, and keeps the old one if the answer is no.
	await main.call("go_to_menu")
	await until("the menu is back", idle)
	var before: String = story.line()
	await wait(15)
	await click_on(menu, "Story")
	await wait(15)
	await click_on(menu, "NewStory")
	await wait(25)
	shot("r_new_story_question")
	runner._expect(int(main.get("mode")) == 0 and story.line() == before, "a new Story asks before the old one goes")


func play() -> void:
	var from := StringName(str(runner.args.get("from", "intro")))
	var only: bool = runner.args.has("only")
	prepare(from)
	await wait(20)
	await click_on(menu, "Story")
	await wait(12)
	await click_on(menu, "NewStory" if from == &"intro" else "Continue")
	await until("the curtain opens", func() -> bool: return not bool(main.get("_changing")))
	_began = Time.get_ticks_msec()
	if runner.args.has("cost"):
		await _cost()
		return
	var steps: Array[StringName] = StoryProgress.STEPS.slice(StoryProgress.STEPS.find(from))
	for step in steps:
		if step != from and story.progress.skips(step):
			continue
		if not await until("the Story comes to %s" % step, func() -> bool: return story.progress.step == step):
			return
		var start: int = Time.get_ticks_msec()
		var drawn: int = Engine.get_frames_drawn()
		await call("_play_" + String(step))
		var seconds: float = float(Time.get_ticks_msec() - start) / 1000.0
		# (With --disable-vsync before the `--` this shows how much is to spare.)
		print("STORY %s took %.1f s, %.0f fps" % [step, seconds, float(Engine.get_frames_drawn() - drawn) / seconds])
		if only or runner._input_failures > 0:
			return
	runner._expect(story.progress.is_finished() or story.progress.order_index > int(str(runner.args.get("order", "1"))) - 1, "the order is done")
	await wait(50)
	shot("n_end")
	if runner.args.has("every") and story.progress.is_finished():
		await click_on(story.ui, "BakeAgain")
		runner._expect(await until("the last customer is back", func() -> bool: return UiMotion.is_open(story.ui.book)), "another cake can be baked after the last order")
		await wait(40)
		shot("n_again")
		runner._expect(story.ui.book.recipes.size() == StoryContent.all(&"recipes").size() and not story.ui.book._go.disabled, "and it can be any of them")


func _press_k() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_K
	key.pressed = true
	Input.parse_input_event(key)
	await wait(20)


func _play_intro() -> void:
	await wait(60)
	shot("a_letter")
	while UiMotion.is_open(story.ui.find_child("Letter", true, false)):
		await click_on(story.ui, "NextPage")
		await wait(15)


func _play_meet() -> void:
	await wait(70)
	shot("b_customer_1")
	for i in range(12):
		var accept := story.ui.find_child("Accept", true, false) as Control
		if accept.visible:
			break
		await runner._click(runner.get_viewport().get_visible_rect().size * Vector2(0.5, 0.4) * runner.get_viewport().get_final_transform().get_scale())
		await wait(3)
	await wait(60)
	shot("b_customer_2")
	await click_on(story.ui, "Accept")


func _play_choose() -> void:
	var book: RecipeBook = story.ui.book
	await until("the book is open", func() -> bool: return UiMotion.is_open(book))
	await wait(50)
	shot("b_book_1")
	var asked: StringName = story.progress.order().recipe
	if runner.args.has("every"):
		# (The button, or K.)
		if runner.args["every"] == "key":
			await _press_k()
		else:
			await click_on(book, "AllCakes")
			await wait(20)
		asked = &""
		runner._expect(book.recipes.size() == StoryContent.all(&"recipes").size(), "every recipe is there")
		shot("b_book_2_every")
	var wanted := StringName(str(runner.args.get("recipe", asked if asked != &"" else &"chocolate")))
	runner._expect(asked == &"" or book.recipes[book.shown].id == asked, "the book is open at what was asked for")
	# Every tab, and back to the one that is baked.
	for each in book.recipes.duplicate():
		await click_on(book, "Tab_%s" % each.id)
		await wait(8)
		if each == book.recipes[1]:
			shot("b_book_turning")
		await until("the page has turned", func() -> bool: return book._turning < 0.0)
		await wait(12)
		runner._expect(book.recipes[book.shown] == each, "the book is open at %s" % each.id)
		runner._expect(book._go.disabled == (asked != &"" and asked != each.id), "%s can be baked only if nobody asked for another" % each.id)
		shot("b_book_%s" % each.id)
	await click_on(book, "Tab_%s" % wanted)
	await wait(4)
	await until("the page has turned", func() -> bool: return book._turning < 0.0)
	await wait(10)
	await click_on(book, "BakeThis")
	runner._expect(story.progress.recipe == wanted, "%s is picked" % wanted)


func _play_pantry() -> void:
	await _working()
	await wait(12)
	shot("b_pantry_0")
	var step: BakeStep = stage.step
	var shelves: ItemPlace = step.get("shelves")
	await until("the doors are open", func() -> bool: return shelves.choosing)
	await wait(20)
	shot("b_pantry_1")
	for item in shelves.items:
		runner._send_motion(_middle(shelves, item), Vector2.ZERO, 0)
		await wait(8)
		runner._expect(shelves.hovered == item, "%s can be pointed at" % item.ingredient.id)
		runner._expect(item.needed == step.recipe.from_pantry().has(item.ingredient.id), "only what is needed stands forward")
	await wait(12)
	shot("b_pantry_2_hover")
	for item in shelves.items:
		if item.needed:
			await runner._click(_middle(shelves, item))
			await wait(26)
			shot("b_pantry_3_%s" % item.ingredient.id)
			await wait(30)
	shot("b_pantry_4_tray")
	await _done(&"pantry")


func _play_special() -> void:
	await _working()
	var step: BakeStep = stage.step
	for k in range(step.recipe.signature.size()):
		var kind: StringName = step.recipe.signature[k]
		await until("%s begins" % kind, func() -> bool: return int(step.get("_index")) == k)
		var act: SignatureAct = step.get("act")
		await call("_act_" + String(kind), act)
		await until("%s is done" % kind, func() -> bool: return act.item.used or not act.last_use, 6.0)
		await wait(6)
		shot("d_special_%s_9" % kind)
	await _done(&"special")


func _over_bowl(act: SignatureAct, x: float, z: float) -> Vector2:
	return screen(act.counter.top.to_global(Vector3(x, act.level(), z)))


func _act_splash(act: SignatureAct) -> void:
	await until("the bottle is in the hand", func() -> bool: return act.up >= 1.0)
	runner._send_motion(_over_bowl(act, 0.2, 0.2), Vector2.ZERO, 0)
	await wait(40)
	shot("d_special_splash_1")
	var before: Vector2 = _over_bowl(act, 0.2, 0.2)
	await button(before, true)
	var start: int = Time.get_ticks_msec()
	var taken: bool = false
	while not bool(act.get("_done")) and Time.get_ticks_msec() - start < 6000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = _over_bowl(act, cos(t * 2.0) * 0.4, sin(t * 2.0) * 0.4)
		await glide(at, before)
		before = at
		if t > 0.9 and not taken:
			taken = true
			shot("d_special_splash_2")
	await button(before, false)
	await wait(20)
	shot("d_special_splash_3")


func _act_sift(act: SignatureAct) -> void:
	var scoop: ScoopStation = act.get("_scoop")
	await until("the cup is in the hand", func() -> bool: return scoop.phase == ScoopStation.Phase.SCOOP)
	await wait(35)
	var tin: Vector2 = screen(act.counter.top.to_global(scoop.get("_mouth")))
	runner._send_motion(tin, Vector2.ZERO, 0)
	await wait(12)
	shot("d_special_sift_1")
	await button(tin, true)
	await until("it is full", func() -> bool: return int(act.get("phase")) > 0)
	await button(tin, false)
	await wait(52)
	shot("d_special_sift_2_fill")
	await until("it can be shaken", func() -> bool: return int(act.get("phase")) == 2)
	await wait(20)
	var start: int = Time.get_ticks_msec()
	var before: Vector2 = _over_bowl(act, 0.0, 0.0)
	var pictures: Array = [0.85, 0.5, 0.15]
	while int(act.get("phase")) == 2 and Time.get_ticks_msec() - start < 14000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = _over_bowl(act, sin(t * 11.0) * 0.6, 0.25 * sin(t * 1.3))
		runner._send_motion(at, at - before, 0)
		await runner.get_tree().process_frame
		before = at
		if not pictures.is_empty() and float(act.get("left")) < float(pictures[0]):
			shot("d_special_sift_3_left_%d" % int(float(pictures.pop_front()) * 100.0))
	print("STORY   shaking took %.1f s" % (float(Time.get_ticks_msec() - start) / 1000.0))
	await wait(25)
	shot("d_special_sift_4_last")


func _act_fold(act: SignatureAct) -> void:
	await until("the jar is in the hand", func() -> bool: return act.up >= 1.0)
	var before: Vector2 = _over_bowl(act, 0.3, 0.0)
	runner._send_motion(before, Vector2.ZERO, 0)
	await wait(25)
	await button(before, true)
	var start: int = Time.get_ticks_msec()
	var taken: bool = false
	while int(act.get("phase")) == 0 and Time.get_ticks_msec() - start < 6000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = _over_bowl(act, cos(t * 2.6) * 0.5, sin(t * 2.6) * 0.5)
		await glide(at, before)
		before = at
		if t > 1.0 and not taken:
			taken = true
			shot("d_special_fold_1_scatter")
	await button(before, false)
	await until("the spatula is in the hand", func() -> bool: return int(act.get("phase")) == 2)
	await wait(25)
	shot("d_special_fold_2")
	await button(before, true)
	start = Time.get_ticks_msec()
	var pictures: Array = [1, 3]
	while int(act.get("phase")) == 2 and Time.get_ticks_msec() - start < 14000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = _over_bowl(act, sin(t * 4.0) * 0.85, cos(t * 1.4) * 0.5)
		await glide(at, before)
		before = at
		if not pictures.is_empty() and int(act.get("folds")) >= int(pictures[0]):
			shot("d_special_fold_3_%d" % int(pictures.pop_front()))
	await button(before, false)
	print("STORY   folding took %.1f s" % (float(Time.get_ticks_msec() - start) / 1000.0))
	await wait(20)
	shot("d_special_fold_4")


## Holds the button and moves as `at` says, until `enough`.
func _hold_while(enough: Callable, at: Callable, most: float, pictures: Dictionary = {}, share: Callable = Callable()) -> void:
	var before: Vector2 = at.call(0.0)
	runner._send_motion(before, Vector2.ZERO, 0)
	await wait(12)
	await button(before, true)
	var start: int = Time.get_ticks_msec()
	var left: Array = pictures.keys()
	while not bool(enough.call()) and Time.get_ticks_msec() - start < int(most * 1000.0):
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var now: Vector2 = at.call(t)
		await glide(now, before)
		before = now
		if not left.is_empty() and (float(share.call()) if share.is_valid() else t) >= float(left[0]):
			shot(pictures[left.pop_front()])
	await button(before, false)
	runner._expect(bool(enough.call()), "the work gets done in time")
	print("STORY   that took %.1f s" % (float(Time.get_ticks_msec() - start) / 1000.0))


func _act_drops(act: SignatureAct) -> void:
	await until("the bottle is in the hand", func() -> bool: return act.up >= 1.0)
	await _hold_while(func() -> bool: return int(act.get("_fallen")) >= 9, func(t: float) -> Vector2: return _over_bowl(act, cos(t * 2.4) * 0.5, sin(t * 2.4) * 0.45), 6.0, {0.9: "d_special_drops_1", 1.7: "d_special_drops_2"})
	await wait(40)
	shot("d_special_drops_3")


func _act_halve(act: SignatureAct) -> void:
	await until("the bowl is in the hand", func() -> bool: return act.up >= 1.0)
	await wait(20)
	shot("d_special_halve_1")
	await _hold_while(func() -> bool: return bool(act.get("_done")), func(_t: float) -> Vector2: return screen(act.counter.top.to_global(KitchenCounter.SECOND + Vector3(0.0, 0.8, 0.0))), 5.0, {1.0: "d_special_halve_2"})


func _act_zest(act: SignatureAct) -> void:
	await until("the lemon is in the hand", func() -> bool: return bool(act.get("_ready_to_rub")))
	await _hold_while(func() -> bool: return float(act.get("left")) <= 0.0, func(t: float) -> Vector2: return screen(act.to_global(Vector3(sin(t * 8.0) * 0.9, 1.32, 0.0))), 10.0, {0.4: "d_special_zest_1", 0.85: "d_special_zest_2"}, func() -> float: return 1.0 - float(act.get("left")))
	await wait(25)
	shot("d_special_zest_3")


## `--folds=9`: until they are ribbons; otherwise they stay whole.
func _act_berries(act: SignatureAct) -> void:
	await until("the punnet is in the hand", func() -> bool: return act.up >= 1.0)
	await _hold_while(func() -> bool: return int(act.get("phase")) > 0, func(t: float) -> Vector2: return _over_bowl(act, cos(t * 2.6) * 0.5, sin(t * 2.6) * 0.5), 6.0, {1.2: "d_special_berries_1"})
	await until("the spatula is in the hand", func() -> bool: return int(act.get("phase")) == 2)
	await wait(20)
	shot("d_special_berries_2")
	var many: int = int(str(runner.args.get("folds", "3")))
	await _hold_while(func() -> bool: return int(act.get("folds")) >= many or int(act.get("phase")) > 2, func(t: float) -> Vector2: return _over_bowl(act, sin(t * 4.0) * 0.85, cos(t * 1.4) * 0.5), 14.0, {3.0: "d_special_berries_3", 6.0: "d_special_berries_4"}, func() -> float: return float(act.get("folds")))
	await wait(20)
	shot("d_special_berries_5")
	await until("letting go is enough", func() -> bool: return int(act.get("phase")) > 2, 4.0)
	runner._expect((float(act.get("burst")) >= OrderDefinition.BURST) == (many > 5), "%d folds leave them %.2f burst" % [many, float(act.get("burst"))])


func _act_grate(act: SignatureAct) -> void:
	await until("the peeler is in the hand", func() -> bool: return int(act.get("phase")) == 1)
	await wait(20)
	var along := func(t: float) -> Vector2:
		var carrot: Node3D = act.get("_carrot")
		return screen(act.to_global(Vector3(carrot.position.x + cos(t * 5.0) * 1.15, 0.5, carrot.position.z)))
	await _hold_while(func() -> bool: return int(act.get("strip")) >= 5, along, 14.0, {0.3: "d_special_grate_1", 0.5: "d_special_grate_2", 2.0: "d_special_grate_3"})
	await until("the grater stands", func() -> bool: return int(act.get("phase")) == 3)
	await wait(12)
	shot("d_special_grate_4")
	await _hold_while(func() -> bool: return float(act.get("left")) <= 0.0, func(t: float) -> Vector2: return screen(act.to_global(Vector3(0.1, 0.95 + sin(t * 9.0) * 0.6, 2.33))), 12.0, {0.4: "d_special_grate_5", 0.92: "d_special_grate_6"}, func() -> float: return 1.0 - float(act.get("left")))
	await wait(48)
	shot("d_special_grate_7")
	await wait(70)
	shot("d_special_grate_8")


func _draw_marble(step: BakeStep) -> void:
	await until("the skewer is in the hand", func() -> bool: return bool(step.get("_drawing")), 6.0)
	await wait(20)
	shot("e_pour_5_skewer")
	await _hold_while(func() -> bool: return float(step.get("_drawn")) >= 11.0, func(t: float) -> Vector2: return screen(Vector3(-1.1 + fmod(t * 0.5, 2.2), 0.6, sin(t * 5.0) * 1.15)), 12.0, {3.0: "e_pour_6_drawn"})
	await wait(20)
	shot("e_pour_7_drawn")


func _working() -> bool:
	return await until("the step is ready", func() -> bool: return stage.is_working())


func _done(step: StringName) -> void:
	await until("%s is finished" % step, func() -> bool: return story.progress.step != step or not stage.is_working())
	await wait(14)


func _play_measure() -> void:
	await _working()
	await wait(30)
	shot("c_measure_1")
	var step: BakeStep = stage.step
	var counter: KitchenCounter = step.counter
	# Everything can be pointed at, whatever stands before or behind it.
	for item in counter.items:
		runner._send_motion(_middle(counter, item), Vector2.ZERO, 0)
		await wait(8)
		runner._expect(counter.hovered == item, "%s can be pointed at (got %s)" % [item.ingredient.id, counter.hovered.ingredient.id if counter.hovered != null else &"nothing"])
	await wait(14)
	shot("c_measure_2_hover")
	for item in counter.items:
		if not item.needed:
			await runner._click(_middle(counter, item))
			await wait(12)
			runner._expect(step.get("station") == null and not item.used, "%s is not in this recipe" % item.ingredient.id)
			await wait(20)
			shot("c_measure_2_not_this")
			break
	var number: int = 3
	for id in step.recipe.ingredients:
		var item: CounterItem = counter.item_of(id)
		await until("%s can be taken" % id, func() -> bool: return step.get("station") == null and counter.choosing and stage.is_working())
		await wait(34)
		runner._send_motion(_middle(counter, item), Vector2.ZERO, 0)
		await wait(4)
		await runner._click(_middle(counter, item))
		await wait(4)
		var station: MeasureStation = step.get("station")
		runner._expect(station != null and station.item == item, "%s is in the hand" % id)
		if station == null:
			return
		var name: String = "c_measure_%d_%s" % [number, id]
		number += 1
		var start: int = Time.get_ticks_msec()
		if station is ButterStation:
			await _cut_butter(station, name)
		elif station is EggStation:
			await _crack_eggs(station, name)
		elif station is ScoopStation:
			await _scoop(station, name)
		else:
			await _pour_to_line(station, name)
		await until("%s is in the bowl" % id, func() -> bool: return item.used)
		print("STORY   %s took %.1f s" % [id, float(Time.get_ticks_msec() - start) / 1000.0])
		shot(name + "_9_in")
	runner._expect(stage.notes.get("dense", 1.0) == (1.0 if runner.args.has("heaped") else 0.0), "the flour is remembered (%s)" % stage.notes.get("dense"))
	await wait(30)
	shot("c_measure_9_done")
	await _done(&"measure")


func _middle(counter: ItemPlace, item: CounterItem) -> Vector2:
	return screen(counter.top.to_global(item.foot.lerp(item.top, 0.55)))


func _pour_to_line(station: PourStation, name: String) -> void:
	await until("it is over the jug", func() -> bool: return not bool(station.get("_busy")))
	var at: Vector2 = screen(station.jug.global_position + Vector3(0.0, 1.0, 0.0))
	await button(at, true)
	await until("half full", func() -> bool: return station.jug.level > station.jug.mark * 0.6)
	shot(name + "_1")
	await until("up to the line", func() -> bool: return station.jug.level >= station.jug.mark - 0.02)
	await button(at, false)
	await wait(70)
	shot(name + "_2")


## First too little, which must only get an answer, then at the string.
func _cut_butter(station: ButterStation, name: String) -> void:
	var dish: Node3D = station.item.node
	var spot := func(part: float) -> Vector2: return screen(dish.to_global(Vector3(float(station.call("_x", part)), 0.45, 0.28)))
	await wait(50)
	runner._send_motion(spot.call(station.item.mark * 0.4), Vector2.ZERO, 0)
	await wait(25)
	await runner._click(spot.call(station.item.mark * 0.4))
	await wait(30)
	runner._expect(not station.item.used and not bool(station.get("_cutting")), "too little butter is not cut")
	runner._send_motion(spot.call(station.item.mark), Vector2.ZERO, 0)
	await wait(30)
	shot(name + "_1")
	await runner._click(spot.call(station.item.mark))
	await wait(40)
	shot(name + "_2")


## The first egg is tapped too softly and tapped again, the second is hit so
## hard that a bit of shell falls in.
func _crack_eggs(station: EggStation, name: String) -> void:
	var counter: KitchenCounter = station.counter
	var tall: float = runner.get_viewport().get_visible_rect().size.y
	for k in range(counter.recipe.eggs):
		await until("an egg is in the hand", func() -> bool: return station.phase == EggStation.Phase.HAND)
		await wait(20)
		var rest: Vector2 = screen(counter.top.to_global(Vector3(2.35, 1.75, EggStation.HOVER.z)))
		var rim: Vector2 = screen(counter.top.to_global(Vector3(1.0, 0.9, EggStation.HOVER.z)))
		runner._send_motion(rest, Vector2.ZERO, 0)
		await wait(40)
		if k == 0:
			shot(name + "_1_hand")
		if k == 0:
			# Slowly: only a hairline.
			var start: int = Time.get_ticks_msec()
			while int(station.get("_taps")) == 0 and Time.get_ticks_msec() - start < 4000:
				runner._send_motion(rest.lerp(rim, minf(float(Time.get_ticks_msec() - start) / 1500.0, 1.0)), Vector2.ZERO, 0)
				await runner.get_tree().process_frame
			runner._expect(int(station.get("_taps")) == 1 and station.phase == EggStation.Phase.HAND, "a soft tap only makes a hairline")
			await wait(8)
			shot(name + "_2_hairline")
			runner._send_motion(rest, Vector2.ZERO, 0)
			await wait(30)
			start = Time.get_ticks_msec()
			while station.phase == EggStation.Phase.HAND and Time.get_ticks_msec() - start < 3000:
				var gone: float = float(Time.get_ticks_msec() - start) / 1000.0
				runner._send_motion(rest.lerp(rim, minf(gone * 2.2 * tall / rest.distance_to(rim), 1.0)), Vector2.ZERO, 0)
				await runner.get_tree().process_frame
		else:
			# All at once, right across: far too hard.
			runner._send_motion(rest + Vector2(tall * 0.45, -tall * 0.2), Vector2.ZERO, 0)
			await wait(12)
			runner._send_motion(rim, Vector2.ZERO, 0)
		await until("it is cracked", func() -> bool: return station.phase == EggStation.Phase.SPLIT)
		if k == 0:
			runner._expect(station.bit == null, "a gentle crack is a clean one")
		else:
			runner._expect(station.bit != null, "a hard one leaves a bit of shell")
		await wait(6)
		var from: Vector2 = screen(station.egg.global_position)
		await button(from, true)
		for i in range(18):
			await glide(from + Vector2(tall * 0.0065 * float(i), 0.0), from + Vector2(tall * 0.0065 * float(i - 1), 0.0))
			if i == 9 and k == 0:
				await wait(4)
				shot(name + "_3_apart")
		await button(from + Vector2(tall * 0.12, 0.0), false)
		await wait(10)
		if k == 0:
			shot(name + "_4_drop")
		else:
			await until("the shell can be fished out", func() -> bool: return station.phase == EggStation.Phase.FISH)
			await wait(40)
			shot(name + "_5_shell")
			from = screen(station.bit.global_position)
			var out: Vector2 = screen(counter.top.to_global(Vector3(1.9, 1.0, 0.5)))
			await button(from, true)
			for i in range(40):
				if station.phase != EggStation.Phase.FISH:
					break
				await glide(from.lerp(out, float(i + 1) / 40.0), from.lerp(out, float(i) / 40.0))
				if i == 22:
					shot(name + "_6_fish")
			await until("it is out", func() -> bool: return station.phase != EggStation.Phase.FISH)
			await button(out, false)


## `--heaped=true` tips the cup in without levelling it.
func _scoop(station: ScoopStation, name: String) -> void:
	await until("the cup is in the hand", func() -> bool: return station.phase == ScoopStation.Phase.SCOOP)
	var tin: Vector2 = screen(station.counter.top.to_global(station.get("_mouth")))
	runner._send_motion(tin + Vector2(-20.0, 0.0), Vector2.ZERO, 0)
	await wait(20)
	shot(name + "_1")
	await button(tin, true)
	for k in range(40):
		await glide(tin + Vector2(float(k), 0.0), tin + Vector2(float(k - 1), 0.0))
		if k == 24:
			shot(name + "_2_dig")
	await until("the cup comes up", func() -> bool: return station.phase != ScoopStation.Phase.SCOOP)
	await button(tin + Vector2(40.0, 0.0), false)
	await until("it can be levelled", func() -> bool: return station.phase == ScoopStation.Phase.LEVEL)
	await wait(50)
	shot(name + "_3_heaped")
	var at: Vector2 = screen(station.cup.global_position)
	if runner.args.has("heaped"):
		await runner._click(tin + Vector2(40.0, 0.0))
		await wait(50)
		shot(name + "_5_tip")
		return
	var wide: float = screen(station.cup.global_position + Vector3(1.0, 0.0, 0.0)).x - at.x
	var side: float = float(station.get("_side"))
	for k in range(40):
		if station.phase != ScoopStation.Phase.LEVEL:
			break
		runner._send_motion(at + Vector2(side * wide * lerpf(0.75, -0.75, float(k) / 39.0), 0.0), Vector2.ZERO, 0)
		await runner.get_tree().process_frame
		if k == 20:
			shot(name + "_4_level")
	await until("it is level", func() -> bool: return station.phase == ScoopStation.Phase.GONE)
	await wait(50)
	shot(name + "_5_tip")


func _play_mix() -> void:
	await _working()
	# The key that tries the mixers: all the way round, back to the first.
	var first: StringName = stage.mixer
	for k in range(EquipmentDefinition.MIXERS.size()):
		runner._send_key(KEY_K, false)
		await wait(6)
		runner._expect(stage.is_working() and (stage.mixer == first) == (k == EquipmentDefinition.MIXERS.size() - 1), "K tries the next mixer")
	var step: BakeStep = stage.step
	var tool: MixTool = step.get("tool")
	await until("it is in the hand", func() -> bool: return tool.ready_to_mix)
	await wait(24)
	shot("d_mix_1")
	if tool is StandMixer:
		await runner._click(screen(Vector3(0.0, 2.4, 0.0)))
		await wait(5)
		await until("the head is down", func() -> bool: return tool.ready_to_mix)
	var y: float = tool.level
	var a: float = 0.0
	var before: Vector2 = screen(tool.pot + Vector3(0.8, y, 0.0))
	await button(before, true)
	var pictures: Array = [0.08, 0.4, 0.75, 0.94]
	var last: int = Time.get_ticks_msec()
	var start: int = last
	while float(step.get("done")) < 1.0 and Time.get_ticks_msec() - start < 25000:
		a += float(Time.get_ticks_msec() - last) * (0.006 if not tool is HandMixer else 0.002)
		last = Time.get_ticks_msec()
		var at: Vector2 = screen(Vector3(tool.pot.x + cos(a) * 0.8, y, sin(a) * 0.8))
		await glide(at, before)
		before = at
		if not pictures.is_empty() and float(step.get("done")) > float(pictures[0]):
			shot("d_mix_stir_%d" % int(float(pictures.pop_front()) * 100.0))
	await button(before, false)
	runner._expect(float(step.get("done")) >= 1.0, "the batter gets smooth")
	print("STORY %s mixed for %.1f s, care %.2f" % [stage.mixer, float(Time.get_ticks_msec() - start) / 1000.0, tool.care()])
	await wait(34)
	shot("d_mix_done")
	await _done(&"mix")


func _play_pour() -> void:
	await _working()
	var step: BakeStep = stage.step
	await until("the bowl is picked up", func() -> bool: return float(step.get("_up")) >= 1.0)
	await wait(20)
	shot("e_pour_1")
	var before: Vector2 = screen(Vector3(-0.4, 0.5, 0.0))
	await button(before, true)
	var start: int = Time.get_ticks_msec()
	var pictures: Array = [1.4, 3.0]
	var bowls: int = 1
	while not bool(step.get("_full")) and Time.get_ticks_msec() - start < 12000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = screen(Vector3(cos(t * 1.3) * 0.6, 0.5, sin(t * 1.3) * 0.6))
		await glide(at, before)
		before = at
		if int(step.get("_round")) + 1 > bowls:
			# (The next bowl: let go and wait for it, as people do.)
			bowls += 1
			await button(before, false)
			await until("the dark bowl comes", func() -> bool: return float(step.get("_up")) >= 1.0)
			await button(before, true)
		if not pictures.is_empty() and t > float(pictures[0]):
			shot("e_pour_%d" % (4 - pictures.size()))
			pictures.pop_front()
	await button(before, false)
	await wait(50)
	shot("e_pour_4_level")
	if step.recipe.marbled:
		await _draw_marble(step)
	await _done(&"pour")


func _play_bake() -> void:
	await _working()
	await wait(20)
	shot("f_bake_0")
	await wait(90)
	shot("f_bake_1")
	var step: BakeStep = stage.step
	var oven: BakeryOven = step.get("oven")
	# First too cool: nothing happens but a friendly word.
	var spot := func(degrees: float) -> Vector2: return screen(oven.dial_point(degrees, 0.42))
	var before: Vector2 = spot.call(110.0)
	await button(before, true)
	for k in range(20):
		var at: Vector2 = spot.call(110.0 + float(k) * 2.0)
		await glide(at, before)
		before = at
	await button(before, false)
	await wait(12)
	runner._expect(not bool(step.get("_hot")), "a cool oven does not count as set")
	shot("f_bake_1_cool")
	await button(before, true)
	for k in range(40):
		var at: Vector2 = spot.call(lerpf(148.0, float(step.recipe.oven), float(k) / 39.0))
		await glide(at, before)
		before = at
	await button(before, false)
	await until("the oven is set", func() -> bool: return bool(step.get("_hot")))
	runner._expect(roundi(oven.degrees) == step.recipe.oven, "exactly what the recipe says")
	await wait(12)
	shot("f_bake_1_set")
	await until("the door opens", func() -> bool: return bool(step.get("_open")))
	await wait(70)
	shot("f_bake_2")
	before = screen((step.get("_tin") as Node3D).global_position + Vector3(0.0, 0.4, 0.0))
	await button(before, true)
	var goal: Vector2 = screen(Vector3(0.2, 1.1, 1.8))
	var from: Vector2 = before
	for k in range(45):
		if bool(step.get("_in")):
			break
		var at: Vector2 = from.lerp(goal, float(k + 1) / 45.0)
		await glide(at, before)
		before = at
		if k == 22:
			shot("f_bake_2_carry")
	await button(before, false)
	await wait(150)
	shot("f_bake_3")
	await wait(120)
	shot("f_bake_4")
	await until("it is done", func() -> bool: return bool(step.get("_golden")))
	await wait(30)
	shot("f_bake_5")
	await runner._click(screen(Vector3(0.0, 1.5, 0.0)))
	await wait(40)
	shot("f_bake_5_open")
	await until("the cake comes out", func() -> bool: return not stage.is_working())
	await wait(20)
	shot("f_bake_6")


func _play_cut() -> void:
	await _working()
	await wait(20)
	shot("g_cut_1")
	var step: BakeStep = stage.step
	await runner._click(screen(Vector3(0.0, 0.7, 1.3)))
	for cut in range(2):
		await until("the line shows", func() -> bool: return step.get("_guide") != null and is_instance_valid(step.get("_guide")) and not bool(step.get("_busy")) and float(step.get("_across")) == 0.0)
		await wait(25)
		shot("g_cut_%d_line" % (cut + 2))
		var y: float = step.call("_seam_y")
		var before: Vector2 = screen(Vector3(-1.4, y, 1.3))
		await button(before, true)
		for k in range(75):
			var at: Vector2 = screen(Vector3(-1.4 + float(k) * 0.04, y + 0.04 * sin(float(k) * 0.2), 1.3))
			await glide(at, before)
			before = at
			if k == 40:
				shot("g_cut_%d_through" % (cut + 2))
			if bool(step.get("_busy")):
				break
		await until("cut through", func() -> bool: return bool(step.get("_busy")))
		await button(before, false)
	await _done(&"cut")
	shot("g_cut_4_done")


func _play_fill() -> void:
	await _working()
	await wait(20)
	shot("h_fill_1")
	var step: BakeStep = stage.step
	for layer in range(2):
		await until("cream to spread", func() -> bool: return int(step.get("_layer")) == layer and not bool(step.get("_busy")))
		var y: float = step.call("_top")
		var before: Vector2 = screen(Vector3(0.0, y, 0.0))
		await button(before, true)
		var start: int = Time.get_ticks_msec()
		var taken: bool = false
		while float(step.get("_levelling")) < 0.0 and Time.get_ticks_msec() - start < 9000:
			var t: float = float(Time.get_ticks_msec() - start) / 1000.0
			var r: float = 1.15 * (0.5 - 0.5 * cos(t * 0.95))
			var at: Vector2 = screen(Vector3(cos(t * 6.0) * r, y, sin(t * 6.0) * r))
			await glide(at, before)
			before = at
			if t > 1.3 and not taken:
				taken = true
				shot("h_fill_%d_spread" % (layer * 3 + 2))
		await button(before, false)
		await until("the next layer hovers", func() -> bool: return step.get("_hovering") != null)
		await wait(25)
		shot("h_fill_%d_hover" % (layer * 3 + 3))
		await runner._click(screen(Vector3(0.0, y + 0.6, 0.0)))
		await wait(45)
		shot("h_fill_%d_set" % (layer * 3 + 4))
	await _done(&"fill")


func _play_decorate() -> void:
	var context: EditorContext = main.get("context")
	await until("decorating starts", func() -> bool: return (main.get("hud") as Hud).is_shown())
	await wait(60)
	shot("i_decorate_1")
	var order: OrderDefinition = story.progress.order()
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	runner._expect(tier.flavour == story.progress.baking().id and tier.layers == order.layers and is_equal_approx(tier.radius, order.radius), "the cake is the one that was baked")
	if runner.args.has("plain"):
		await click_on(story.ui, "HandOver")
		await wait(20)
		shot("i_decorate_ask")
		await click_on(main.get("hud"), "Yes")
		return
	# What was wished for, with the starter shelf.
	var coat := Color("f7b6c4")
	var berry := Content.decoration(&"strawberry") as DecorationDefinition
	for wish in order.wishes:
		if wish.kind == OrderWish.Kind.COAT_COLOR:
			coat = wish.color
		elif wish.kind == OrderWish.Kind.DECORATION:
			berry = Content.decoration(wish.id) as DecorationDefinition
	context.set_color(coat)
	(main.get("tools") as ToolController).select_tool(&"coat")
	await wait(10)
	await runner._click(runner._front_of(context, tier, 0.5))
	await wait(40)
	(main.get("tools") as ToolController).select_tool(&"pipe")
	await wait(30)
	shot("i_decorate_2_pipe")
	Content.look(&"shell_border").apply(context)
	context.set_color(Color("fff6e9"))
	context.commands.run(AddStrokeCommand.new(WindowCake._ring(model, tier, tier.height, tier.radius - 0.1, &"shell_border", Color("fff6e9"), 1)))
	(main.get("tools") as ToolController).select_tool(&"decorate")
	for k in range(5):
		var a: float = TAU * float(k) / 5.0
		((main.get("tools") as ToolController).tools[&"decorate"] as DecorationTool).place_one(berry, tier.id, Vector3(cos(a) * 0.6, tier.height, sin(a) * 0.6), Vector3.UP)
	await wait(60)
	shot("i_decorate_3_done")
	runner._expect(story.ui.card.open_wishes().is_empty(), "every wish is ticked (%s left)" % ", ".join(story.ui.card.open_wishes()))
	await click_on(story.ui, "HandOver")


func _play_thanks() -> void:
	await wait(90)
	shot("k_thanks_1")
	for i in range(12):
		if (story.ui.find_child("Accept", true, false) as Control).visible:
			break
		await runner._click(runner.get_viewport().get_visible_rect().size * Vector2(0.5, 0.4) * runner.get_viewport().get_final_transform().get_scale())
		await wait(3)
	await wait(30)
	await click_on(story.ui, "Accept")
	await wait(40)
	shot("k_thanks_2_pay")
	print("STORY care %.2f, %s" % [story.progress.total_care(), story.progress.result])
	await click_on(story.ui, "TakePay")
	await wait(20)


## `--cost=true` with `--only=true`: what the pieces of the step's picture cost
## the graphics card, each left out in turn. (Turns, because a warm laptop
## slows down while it is measured.)
func _cost() -> void:
	await _working()
	await wait(90)
	var view: RID = runner.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var parts: Dictionary = {}
	for each: Node in stage.step.find_children("*", "GeometryInstance3D", true, false):
		var node := each as GeometryInstance3D
		var material: Material = node.material_override
		var kind: String = node.get_class()
		if material is ShaderMaterial:
			kind = (material as ShaderMaterial).shader.resource_path.get_file()
		elif material is StandardMaterial3D and (material as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			kind = "see-through"
		if not parts.has(kind):
			parts[kind] = []
		(parts[kind] as Array).append(node)
	print("COST %d draws, %d triangles, %d objects" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	var sums: Dictionary = {"everything": 0.0}
	for turn in range(3):
		for kind: String in ["everything"] + parts.keys():
			for node: GeometryInstance3D in parts.get(kind, []):
				node.visible = false
			await wait(8)
			var sum: float = 0.0
			for k in range(12):
				await runner.get_tree().process_frame
				sum += RenderingServer.viewport_get_measured_render_time_gpu(view)
			sums[kind] = float(sums.get(kind, 0.0)) + sum / 36.0
			for node: GeometryInstance3D in parts.get(kind, []):
				node.visible = true
	for kind: String in sums:
		var triangles: int = 0
		for node: GeometryInstance3D in parts.get(kind, []):
			if node is MeshInstance3D and (node as MeshInstance3D).mesh is ArrayMesh:
				for i in range((node as MeshInstance3D).mesh.get_surface_count()):
					triangles += ((node as MeshInstance3D).mesh as ArrayMesh).surface_get_array_index_len(i) / 3
		print("COST %-28s %6.2f ms  %4d things %7d triangles" % ["everything" if kind == "everything" else "without " + kind, float(sums[kind]), (parts.get(kind, []) as Array).size(), triangles])
