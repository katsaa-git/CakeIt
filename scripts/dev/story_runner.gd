class_name StoryRunner
extends RefCounted
## Developer pictures and mouse tests of the main menu and the Story. All with
## the mouse, the way a player would.
##   --scenario=menu --start=menu --shots=<folder>
##   --scenario=story --start=menu [--from=<step>] [--only=true] --shots=<folder>
## `from` starts at that step of the first order; `only` stops after it, and
## `--mixer=hand_mixer` (or stand_mixer) mixes with that one.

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
	var steps: Array[StringName] = StoryProgress.STEPS.slice(StoryProgress.STEPS.find(from))
	for step in steps:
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
	runner._expect(story.progress.is_finished(), "the order is done")
	await wait(50)
	shot("n_end")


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


func _working() -> bool:
	return await until("the step is ready", func() -> bool: return stage.is_working())


func _done(step: StringName) -> void:
	await until("%s is finished" % step, func() -> bool: return story.progress.step != step or not stage.is_working())
	await wait(14)


func _play_measure() -> void:
	await _working()
	await wait(20)
	shot("c_measure_1")
	var step: BakeStep = stage.step
	var stations: Array[MeasureStation] = step.get("stations")
	for i in range(stations.size()):
		await until("the next thing comes", func() -> bool: return int(step.get("current")) == i and stations[i].active)
		await wait(38)
		if stations[i] is ButterStation:
			await _cut_butter(stations[i])
		elif stations[i] is EggStation:
			for k in range(stations[i].glass.eggs):
				await until("an egg is ready", func() -> bool: return not bool(stations[i].get("_busy")))
				await runner._click(screen(stations[i].global_position + Vector3(0.0, 0.4, -0.8)))
				if k == 0:
					await wait(38)
					shot("c_measure_%d_crack" % i)
					await wait(12)
					shot("c_measure_%d_open" % i)
		else:
			var glass: MeasureGlass = stations[i].glass
			var at: Vector2 = screen(glass.global_position + Vector3(0.0, 1.0, 0.0))
			await button(at, true)
			await until("half full", func() -> bool: return glass.level > glass.mark * 0.6)
			shot("c_measure_%d_pour" % i)
			await until("up to the line", func() -> bool: return glass.level >= glass.mark - 0.02)
			await button(at, false)
	await _done(&"measure")
	shot("c_measure_5_done")


## First too little, which must only get an answer, then at the heart.
func _cut_butter(station: MeasureStation) -> void:
	var spot := func(part: float) -> Vector2:
		return screen(station.global_position + Vector3(KitchenProps.BLOCK.x * (0.5 - part), 0.45, 0.78))
	runner._send_motion(spot.call(station.glass.mark * 0.4), Vector2.ZERO, 0)
	await wait(25)
	await runner._click(spot.call(station.glass.mark * 0.4))
	await wait(25)
	runner._expect(station.active and not bool(station.get("_cutting")), "too little butter is not cut")
	runner._send_motion(spot.call(station.glass.mark), Vector2.ZERO, 0)
	await wait(30)
	shot("c_measure_butter_1")
	await runner._click(spot.call(station.glass.mark))
	await wait(26)
	shot("c_measure_butter_2")
	await wait(28)
	shot("c_measure_butter_3")


func _play_mix() -> void:
	await _working()
	# The key that tries the mixers: all the way round, back to the first.
	var first: StringName = stage.mixer
	for k in range(EquipmentDefinition.MIXERS.size()):
		runner._send_key(KEY_K, false)
		await wait(6)
		runner._expect(stage.is_working() and (stage.mixer == first) == (k == EquipmentDefinition.MIXERS.size() - 1), "K tries the next mixer")
	await wait(20)
	shot("d_mix_1")
	var step: BakeStep = stage.step
	var tool: MixTool = step.get("tool")
	var homes: Array = step.get("_homes")
	for i in range(homes.size()):
		await until("ready to tip", func() -> bool: return not bool(step.get("_busy")))
		await runner._click(screen((homes[i] as Vector3) + Vector3(0.0, 0.3, 0.0)))
		if i == 0 or i == 2 or i == 3:
			await wait(44)
			shot("d_mix_tip_%d" % i)
	await until("the last one is in", func() -> bool: return tool.ready_to_mix)
	await wait(20)
	if tool is StandMixer:
		shot("d_mix_stir_0")
		await runner._click(screen(Vector3(0.0, 2.6, 0.0)))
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
	await wait(50)
	shot("d_mix_done")
	await _done(&"mix")


func _play_pour() -> void:
	await _working()
	await wait(20)
	shot("e_pour_1")
	var step: BakeStep = stage.step
	var before: Vector2 = screen(Vector3(-0.4, 0.5, 0.0))
	await button(before, true)
	var start: int = Time.get_ticks_msec()
	var pictures: Array = [1.4, 3.0]
	while not bool(step.get("_full")) and Time.get_ticks_msec() - start < 12000:
		var t: float = float(Time.get_ticks_msec() - start) / 1000.0
		var at: Vector2 = screen(Vector3(cos(t * 1.3) * 0.6, 0.5, sin(t * 1.3) * 0.6))
		await glide(at, before)
		before = at
		if not pictures.is_empty() and t > float(pictures[0]):
			shot("e_pour_%d" % (4 - pictures.size()))
			pictures.pop_front()
	await button(before, false)
	await wait(50)
	shot("e_pour_4_level")
	await _done(&"pour")


func _play_bake() -> void:
	await _working()
	await wait(28)
	shot("f_bake_0")
	await wait(100)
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
	runner._expect(tier.flavour == order.recipe and tier.layers == order.layers and is_equal_approx(tier.radius, order.radius), "the cake is the one that was baked")
	if runner.args.has("plain"):
		await click_on(story.ui, "HandOver")
		await wait(20)
		shot("i_decorate_ask")
		await click_on(main.get("hud"), "Yes")
		return
	# Pink coat, a border, strawberries: with the starter shelf.
	context.set_color(Color("f7b6c4"))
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
	var berry := Content.decoration(&"strawberry") as DecorationDefinition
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
