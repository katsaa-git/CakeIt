extends RefCounted
## The Story: its data is complete, every order can be made with what is on
## the shelves, nobody can fail, and the way through it survives being left.

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


static func _folder(name: String) -> String:
	return "user://test_story_" + name


func _progress(name: String) -> StoryProgress:
	var progress := StoryProgress.new()
	progress.folder = _folder(name)
	_wipe(progress)
	progress.reset()
	return progress


func _wipe(progress: StoryProgress) -> void:
	for each in ["", ".bak", ".new"]:
		if FileAccess.file_exists(progress.path() + each):
			DirAccess.remove_absolute(progress.path() + each)
	DirAccess.remove_absolute(progress.folder)


## The cake an order asks for, as it comes from baking.
func _bare_cake(order: OrderDefinition) -> CakeModel:
	var model := CakeModel.new()
	model.replace_all([StoryMode.baked_tier(order, model.new_id())] as Array[TierData], [] as Array[StrokeData], [] as Array[DecorationData])
	return model


## Makes a wish come true on this cake.
func _grant(model: CakeModel, wish: OrderWish) -> void:
	var tier: TierData = model.tiers[0]
	match wish.kind:
		OrderWish.Kind.COAT_COLOR:
			tier.coated = true
			tier.coat_color = wish.color
		OrderWish.Kind.DECORATION:
			for definition: DecorationDefinition in Content.decorations():
				if wish.fits(definition.id):
					for i in range(wish.amount):
						var piece := DecorationData.new()
						piece.id = model.new_id()
						piece.tier_id = tier.id
						piece.def_id = definition.id
						piece.transform.origin = Vector3(0.1 * float(i), tier.height, 0.0)
						model.add_decoration(piece)
					return
		OrderWish.Kind.PIPING:
			for i in range(ceili(float(wish.amount) / 10.0)):
				model.add_stroke(DemoCake.side_ring(model, tier, 0.2, &"open_star", 1, Color.WHITE))


func test_all_data_is_complete() -> void:
	for kind: StringName in StoryContent.FOLDERS:
		var seen: Dictionary = {}
		var all: Array[Resource] = StoryContent.all(kind)
		check(not all.is_empty(), "there are %s" % kind)
		for each in all:
			for problem: String in each.call("validate"):
				check(false, problem)
			check(not seen.has(each.get("id")), "%s: the id %s is used once" % [kind, each.get("id")])
			seen[each.get("id")] = true
	var intro := load(StoryMode.INTRO) as StoryIntro
	check(intro != null, "the letter is there")


## Playing in order, with only what has been unlocked by then.
func test_every_order_can_be_delighted_with_the_shelves_it_has() -> void:
	var progress: StoryProgress = _progress("shelves")
	var unlocks := Unlocks.new()
	while not progress.is_finished():
		unlocks.open_sets(progress.open_sets())
		check(not unlocks.everything, "the Story has its own shelves")
		for wish in progress.order().wishes:
			check(wish.can_be_met(unlocks), "%s: '%s' can be done with the shelves so far" % [progress.order().id, wish.text])
		progress.judge(_bare_cake(progress.order()))
		progress.close_order()
	unlocks.open_everything()
	for definition: DecorationDefinition in Content.decorations():
		check(unlocks.allows(&"decorations", definition.id), "Sandbox has %s" % definition.id)


func test_a_bare_cake_satisfies_and_all_wishes_delight() -> void:
	for order: OrderDefinition in StoryContent.all(&"orders"):
		var model: CakeModel = _bare_cake(order)
		check(not order.is_delighted(model), "%s: a bare cake leaves something to wish for" % order.id)
		for i in range(order.wishes.size()):
			check(not order.is_delighted(model), "%s: not yet with %d wishes done" % [order.id, i])
			_grant(model, order.wishes[i])
			check(order.wishes[i].is_met(model), "%s: '%s' is ticked once it is there" % [order.id, order.wishes[i].text])
		check(order.is_delighted(model), "%s: all wishes delight" % order.id)


func test_pay_is_never_less_than_the_price() -> void:
	var progress: StoryProgress = _progress("pay")
	var order: OrderDefinition = progress.order()
	for step in StoryProgress.BAKING:
		progress.care[step] = 0.0
	progress.judge(_bare_cake(order))
	check(progress.pay() == order.price and progress.step == &"thanks", "careless and undecorated still earns the full price")
	for step in StoryProgress.BAKING:
		progress.care[step] = 1.0
	var model: CakeModel = _bare_cake(order)
	for wish in order.wishes:
		_grant(model, wish)
	progress.judge(model)
	check(progress.pay() == order.price + order.tip + order.care_bonus, "care and wishes earn the rest")
	progress.close_order()
	check(progress.coins == order.price + order.tip + order.care_bonus and progress.order_index == 1 and progress.step == &"meet", "the coins are in the till and the next order may come")
	check(progress.care.is_empty() and progress.cake_id.is_empty() and progress.served.size() == 1, "the next order starts clean")


func test_progress_comes_back_at_every_step() -> void:
	var progress: StoryProgress = _progress("steps")
	for step in StoryProgress.STEPS:
		progress.step = step
		progress.care = {&"measure": 0.75}
		progress.cake_id = "cake_1"
		progress.coins = 12
		progress.result = {"delighted": true, "price": 40, "care": 3, "tip": 15} if step == &"thanks" else {}
		check(progress.save() == OK, "saved at %s" % step)
		var back := StoryProgress.new()
		back.folder = progress.folder
		check(back.load_saved(), "read back at %s" % step)
		check(back.step == step and back.coins == 12 and back.cake_id == "cake_1" and is_equal_approx(float(back.care[&"measure"]), 0.75), "the same at %s" % step)
		check(back.pay() == progress.pay() and back.sets == progress.sets, "pay and shelves are the same at %s" % step)
		check(not back.describe().is_empty(), "the menu can say where it is at %s" % step)
	_wipe(progress)


func test_a_broken_save_falls_back_to_the_one_before() -> void:
	var progress: StoryProgress = _progress("broken")
	progress.step = &"mix"
	progress.save()
	progress.step = &"pour"
	progress.save()
	var file := FileAccess.open(progress.path(), FileAccess.WRITE)
	file.store_string("{ \"version\": 1, \"ste")
	file.close()
	var back := StoryProgress.new()
	back.folder = progress.folder
	check(back.exists() and back.load_saved() and back.step == &"mix", "the step before is still there")
	for each in ["", ".bak"]:
		var bad := FileAccess.open(progress.path() + each, FileAccess.WRITE)
		bad.store_string("[]")
		bad.close()
	check(not back.load_saved(), "two bad files are no Story, and no crash")
	_wipe(progress)


## Values out of a hand-made or damaged file must not lead out of the folder
## or into a step that does not exist.
func test_strange_values_are_made_safe() -> void:
	var progress := StoryProgress.new()
	check(progress._take({"version": 1, "step": "nowhere", "cake": "../../cakes/other", "coins": -5, "order": -2, "care": {"mix": 9.0}}), "it is read")
	check(progress.step == &"meet" and progress.cake_id == "other" and progress.coins == 0 and progress.order_index == 0 and float(progress.care[&"mix"]) == 1.0, "and made safe")
	check(progress._take({"version": 1, "step": "thanks"}) and progress.step == &"decorate", "no thanks without a cake handed over")
	check(not progress._take({"version": 99}), "a newer Story is left alone")


func test_the_baked_cake_matches_the_order_and_is_saved() -> void:
	for order: OrderDefinition in StoryContent.all(&"orders"):
		var tier: TierData = StoryMode.baked_tier(order, 7)
		check((order.recipe == &"" or tier.flavour == order.recipe) and tier.layers == order.layers and is_equal_approx(tier.radius, order.radius) and is_equal_approx(tier.height, order.height), "%s: flavour, layers and size" % order.id)
		var back: TierData = TierData.from_dict(JSON.parse_string(JSON.stringify(tier.to_dict())))
		check(back.flavour == tier.flavour and back.layers == tier.layers and back.sponge.to_html() == tier.sponge.to_html() and back.filling.to_html() == tier.filling.to_html(), "%s: still so after saving" % order.id)
		var top: float = FillStepMaths.slab_y(order, order.layers - 1) + FillStepMaths.slab_height(order)
		check(is_equal_approx(top, order.height), "%s: the stacked layers come to the ordered height" % order.id)
	check(not TierData.new().to_dict().has("baked"), "a Sandbox cake is written as before")


func test_heaped_flour_makes_a_slightly_denser_cake() -> void:
	var progress: StoryProgress = _progress("dense")
	progress.dense = 1.0
	progress.save()
	var again := StoryProgress.new()
	again.folder = progress.folder
	check(again.load_saved() and again.dense == 1.0, "how the flour was measured is remembered")
	again.close_order()
	check(again.dense == 0.0, "and forgotten with the next order")
	_wipe(progress)
	for order: OrderDefinition in StoryContent.all(&"orders"):
		var light: TierData = StoryMode.baked_tier(order, 1, 0.0)
		var heavy: TierData = StoryMode.baked_tier(order, 1, 1.0)
		check(heavy.height < light.height and heavy.height > light.height * 0.9, "%s: a little lower, never a flop" % order.id)
		var top: float = FillStepMaths.slab_y(order, order.layers - 1, 1.0) + FillStepMaths.slab_height(order, 1.0)
		check(is_equal_approx(top, heavy.height), "%s: its layers come to the same height" % order.id)


func test_everything_has_its_place_on_the_counter() -> void:
	for recipe: RecipeDefinition in StoryContent.all(&"recipes"):
		# (Two things from the pantry may share a place, but never in one cake.)
		var taken: Array[Vector3] = []
		for id in recipe.everything():
			var place: Vector3 = KitchenCounter.PLACES[StoryContent.ingredient(id).vessel][0]
			for other in taken:
				check(other.distance_to(place) > 0.6, "%s: %s has its place to itself" % [recipe.id, id])
			taken.append(place)
	for each: IngredientDefinition in StoryContent.all(&"ingredients"):
		check(KitchenCounter.PLACES.has(each.vessel), "%s has a place" % each.id)
		if each.home == IngredientDefinition.Home.PANTRY:
			check((load("res://scripts/baking/pantry_step.gd").PLACES as Dictionary).has(each.vessel), "%s has a place in the pantry too" % each.id)
		var at: Vector3 = KitchenCounter.PLACES[each.vessel][0]
		check(Vector2(at.x, at.z).length() > MixingBowl.RIM + 0.7, "%s leaves the middle to the bowl" % each.id)
		var vessel: Node3D = Pantry.vessel(each)
		check(vessel != null and vessel.get_child_count() > 0, "%s has something to be kept in" % each.id)
		vessel.free()


## The same three taps with a slow and a fast mouse, and with one that reports
## eight times as often: soft, good and hard are the same for all of them.
func test_eggs_crack_alike_with_every_mouse() -> void:
	for each: Array in [["an ordinary mouse", 1.0, 125.0], ["a slow one", 0.45, 125.0], ["a quick one", 1.8, 125.0], ["a gaming mouse", 1.0, 1000.0], ["a slow computer", 1.0, 30.0]]:
		for tap: Array in [["soft", 0.4], ["good", 3.0], ["hard", 11.0]]:
			var station := EggStation.new()
			var now: float = 10.0
			var x: float = 0.0
			var step: float = 1.0 / float(each[2])
			# A few seconds of ordinary moving about first.
			while now < 14.0:
				now += step
				x += step * 0.8 * float(each[1]) * signf(sin(now * 5.0))
				station.feel(now, Vector2(x, 0.4))
			while now < 14.12:
				now += step
				x += step * float(tap[1]) * float(each[1])
				station.feel(now, Vector2(x, 0.4))
			# (What was felt earlier fades while nothing is hit.)
			station._quick = 0.0
			now += step
			station.feel(now, Vector2(x + step * float(tap[1]) * float(each[1]), 0.4))
			var force: float = station.force()
			var got: String = "soft" if force < EggStation.SOFT else ("hard" if force > EggStation.HARD else "good")
			check(got == tap[0], "%s, %s: %s (%.1f)" % [each[0], tap[0], got, force])
			station.free()


func test_batter_runs_level_and_none_is_lost() -> void:
	var field := HeightField.new(1.2)
	field.fill(0.1)
	field.add(Vector2(0.7, 0.2), 0.8, 0.3)
	var before: float = field.average()
	check(field.covered(0.2) < 0.5, "a heap covers little")
	for i in range(1500):
		field.settle(0.22)
	check(absf(field.average() - before) < before * 0.02, "all of it is still there")
	check(absf(field.at(Vector2(-0.9, 0.0)) - field.at(Vector2(0.9, 0.0))) < 0.02, "it is level")


func test_cream_reaches_the_edge() -> void:
	var field := HeightField.new(1.2)
	for i in range(900):
		var t: float = float(i) / 900.0
		var a: float = t * TAU * 9.0
		field.spread(Vector2(cos(a), sin(a)) * 1.15 * t, 0.07, 0.42, 0.5)
	check(field.covered(0.07 * 0.45) > 0.95, "a slow spiral covers the layer")
	var mesh := ArrayMesh.new()
	field.build(mesh, Color.WHITE, true)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mid: int = HeightField.SPOKES * 6 * 5
	var face: Vector3 = (points[order[mid + 2]] - points[order[mid]]).cross(points[order[mid + 1]] - points[order[mid]])
	check(face.y > 0.0, "its top faces up")


func test_the_kitchen_can_grow() -> void:
	var progress: StoryProgress = _progress("kitchen")
	progress.reset()
	check(progress.in_use(&"mixer") == &"spoon", "a new Story stirs with the spoon")
	progress.coins = 1000
	check(not progress.buy(&"stand_mixer") and progress.coins == 1000, "the stand mixer waits for the hand mixer")
	check(progress.buy(&"hand_mixer") and progress.in_use(&"mixer") == &"hand_mixer", "what is bought is used")
	check(progress.coins == 1000 - StoryContent.equipment(&"hand_mixer").price, "it costs what it says")
	check(not progress.buy(&"hand_mixer"), "nothing is bought twice")
	progress.coins = 5
	check(not progress.buy(&"stand_mixer") and progress.coins == 5, "without the coins nothing happens")
	progress.use(&"spoon")
	progress.use(&"stand_mixer")
	check(progress.in_use(&"mixer") == &"spoon", "back to the spoon, but not to what is not there")
	check(progress.save() == OK, "the kitchen is saved")
	var again := StoryProgress.new()
	again.folder = progress.folder
	check(again.load_saved(), "and read again")
	check(again.equipment.size() == 2 and again.in_use(&"mixer") == &"spoon", "just as it was")
	_wipe(progress)


func test_a_story_from_before_the_kitchen_goes_on() -> void:
	var progress: StoryProgress = _progress("old_kitchen")
	check(progress._take({"version": 1, "step": "mix", "coins": 12}), "an older save is read")
	check(progress.in_use(&"mixer") == &"spoon" and progress.coins == 12, "with the spoon in its hand")
	check(progress._take({"version": 1, "step": "mix", "equipment": ["no_such_thing", "hand_mixer"], "using": {"mixer": "no_such_thing"}}), "strange equipment is read")
	check(progress.in_use(&"mixer") == &"hand_mixer" and not progress.equipment.has(&"no_such_thing"), "and what does not exist is left out")


func test_every_mixer_and_measure_has_its_own_way() -> void:
	for id in EquipmentDefinition.MIXERS:
		check(StoryContent.equipment(id) != null, "%s is in the kitchen's data" % id)
		var tool: MixTool = MixTool.of(id)
		check((tool is HandMixer) == (id == &"hand_mixer") and (tool is StandMixer) == (id == &"stand_mixer"), "%s is mixed with itself" % id)
		tool.free()
	for value in range(100, 241, 10):
		var turn: float = BakeryOven.turn_of(float(value))
		check(absf(turn) <= BakeryOven.SWEEP + 0.001, "%d degrees is on the dial" % value)


func test_what_is_asked_for_can_be_baked_by_then() -> void:
	var progress: StoryProgress = _progress("asked")
	while not progress.is_finished():
		var open: Array[RecipeDefinition] = StoryContent.recipes_in(progress.seasons())
		check(not open.is_empty(), "%s: there is something in the book" % progress.order().id)
		if progress.order().recipe != &"":
			check(open.has(StoryContent.recipe(progress.order().recipe)), "%s: what is asked for is in the book" % progress.order().id)
		progress.judge(_bare_cake(progress.order()))
		progress.close_order()
	_wipe(progress)


## Cocoa and vanilla are always out: only a cake that needs more goes there.
func test_the_pantry_only_opens_when_something_is_needed() -> void:
	var progress: StoryProgress = _progress("pantry")
	for each: RecipeDefinition in StoryContent.all(&"recipes"):
		progress.recipe = each.id
		progress.step = &"choose"
		progress.advance()
		check(progress.step == (&"measure" if each.from_pantry().is_empty() else &"pantry"), "%s goes to %s" % [each.id, progress.step])
		progress.step = &"mix"
		progress.advance()
		check(progress.step == (&"pour" if each.signature.is_empty() else &"special"), "%s has its signature step" % each.id)
	for id: StringName in [&"flour", &"sugar", &"butter", &"eggs", &"milk", &"cocoa", &"vanilla"]:
		check(StoryContent.ingredient(id).home == IngredientDefinition.Home.COUNTER, "%s stays on the counter" % id)
	_wipe(progress)


func test_recipes_wait_for_their_season() -> void:
	var spring: Array[RecipeDefinition] = StoryContent.recipes_in([&"spring"] as Array[StringName])
	check(StoryContent.recipes_in([] as Array[StringName]).is_empty(), "without a season the book is empty")
	for each in spring:
		check(each.season == &"spring", "%s is a spring recipe" % each.id)
	check(_progress("seasons").seasons() == ([&"spring"] as Array[StringName]), "a new Story begins in spring")


func test_the_picked_recipe_is_remembered_and_baked() -> void:
	var progress: StoryProgress = _progress("picked")
	check(progress.baking().id == progress.order().recipe, "what was asked for, as long as nothing is picked")
	progress.recipe = &"chocolate"
	progress.save()
	var again := StoryProgress.new()
	again.folder = progress.folder
	check(again.load_saved() and again.baking().id == &"chocolate", "the choice is remembered")
	var tier: TierData = StoryMode.baked_tier(again.order(), 3, 0.0, again.baking())
	check(tier.flavour == &"chocolate" and tier.sponge == StoryContent.recipe(&"chocolate").sponge, "and that is what is baked")
	check(again._take({"version": 1, "step": "mix", "recipe": "no_such_cake"}) and again.recipe == &"" and again.baking() != null, "a recipe that is gone does not stop the Story")
	progress.close_order()
	check(progress.recipe == &"", "the next order chooses again")
	_wipe(progress)


func test_every_signature_step_exists() -> void:
	for kind: StringName in SignatureAct.KINDS:
		var act: SignatureAct = SignatureAct.of_kind(kind)
		check(act != null, "%s can be done" % kind)
		act.free()


func test_every_flavour_has_its_season() -> void:
	var seasons: Dictionary = {}
	for recipe: RecipeDefinition in StoryContent.all(&"recipes"):
		seasons.get_or_add(recipe.season, []).append(recipe.id)
		check(recipe.validate().is_empty(), "%s is complete: %s" % [recipe.id, recipe.validate()])
		check(recipe.batter_after(recipe.signature.size()) == recipe.batter or recipe.marbled, "%s: the signature step leads to its batter" % recipe.id)
	check(StoryContent.all(&"recipes").size() == 8, "there are eight cakes")
	for season: StringName in [&"spring", &"summer", &"autumn", &"winter"]:
		check(seasons.has(season), "%s brings a cake" % season)
	check(not StoryContent.recipe(&"gluten_free").everything().has(&"flour"), "no ordinary flour in the gluten-free sponge")


## Whole berries or ribbons: a small extra, never a reason to be less happy.
func test_berries_the_way_they_are_liked() -> void:
	var lemon: RecipeDefinition = StoryContent.recipe(&"lemon_blueberry")
	var order := OrderDefinition.new()
	check(not order.likes_berries(lemon, 0.0) and not order.likes_berries(lemon, 1.0), "nothing extra if it does not matter")
	order.berries = "ribbons"
	check(order.likes_berries(lemon, 1.0) and not order.likes_berries(lemon, 0.0), "ribbons are liked")
	check(not order.likes_berries(StoryContent.recipe(&"vanilla"), 1.0), "but only where there are berries")
	order.berries = "whole"
	check(order.likes_berries(lemon, 0.0) and not order.likes_berries(lemon, 1.0), "whole ones are liked")
	check(lemon.crumb(1.0) != lemon.crumb(0.0), "burst berries colour the crumb")
	check(lemon.final_batter(0.0) != lemon.final_batter(1.0), "and the batter")


func test_a_marble_pattern_is_drawn_and_kept() -> void:
	var pattern := MarblePattern.new()
	check(pattern.dark() == 0.0, "all pale at first")
	for k in range(12):
		pattern.pour(Vector2(-0.3, 0.0), 0.3, 0.2)
	var before: float = pattern.dark()
	check(before > 0.04, "the dark batter is in")
	var there: int = 64 * MarblePattern.SIZE + 90
	check(pattern.cells[there] < 0.1, "and has not got this far")
	for k in range(20):
		pattern.draw(Vector2(-0.3 + 0.05 * float(k + 1), 0.0), Vector2(0.05, 0.0), 0.12)
	check(pattern.cells[there] > 0.5, "the skewer draws it along")
	check(absf(pattern.dark() - before) < before * 0.5, "without making much more of it")
	var text: String = pattern.packed()
	check(text.length() < 6000, "it is small enough to save (%d)" % text.length())
	var again: MarblePattern = MarblePattern.from(text)
	var off: float = 0.0
	for i in range(pattern.cells.size()):
		off += absf(again.cells[i] - pattern.cells[i])
	check(off / float(pattern.cells.size()) < 0.03, "it comes back the same")
	for bad: String in ["", "x", "AAAA", "%%%", "A".repeat(20000)]:
		check(MarblePattern.from(bad) == MarblePattern.usual(), "a broken one becomes the usual one")


func test_what_was_done_to_a_cake_is_remembered() -> void:
	var progress: StoryProgress = _progress("touches")
	progress.touches = {"burst": 0.7, "pattern": "abc"}
	progress.save()
	var again := StoryProgress.new()
	again.folder = progress.folder
	check(again.load_saved(), "read back")
	check(is_equal_approx(float(again.touches.get("burst", 0.0)), 0.7), "how far the berries burst")
	check(str(again.touches.get("pattern", "")) == "abc", "the pattern")
	again._take({"version": 1, "touches": {"burst": "many", "pattern": [1], "other": 3}})
	check(again.touches.is_empty(), "strange values are left out")
	_wipe(progress)


func test_sandbox_changes_a_flavour_and_back() -> void:
	var model := CakeModel.new()
	var tier := TierData.new()
	tier.id = model.new_id()
	model.replace_all([tier] as Array[TierData], [] as Array[StrokeData], [] as Array[DecorationData])
	var before: String = JSON.stringify(tier.to_dict())
	for each: RecipeDefinition in StoryContent.all(&"recipes"):
		var command := TierCommands.FlavourTier.new(tier, each)
		command.execute(model)
		check(model.tiers[0].flavour == each.id and model.tiers[0].sponge == each.crumb(), "%s in Sandbox" % each.id)
		check(TierData.from_dict(tier.to_dict()).flavour == each.id, "%s is saved with the cake" % each.id)
		command.revert(model)
		check(JSON.stringify(model.tiers[0].to_dict()) == before, "undone, the cake is written as before")
