class_name StoryProgress
extends RefCounted
## How far the Story is: which order, which step of it, how carefully it was
## baked, the coins and what is unlocked. Written after every finished step, so
## the game can be left at any moment. The cake itself is an ordinary `.cake`
## file in the Story's own folder.

const VERSION: int = 1
const FILE: String = "story.json"
## The way through an order. The first is only for the first morning.
const STEPS: Array[StringName] = [&"intro", &"meet", &"choose", &"pantry", &"measure", &"mix", &"special", &"pour", &"bake", &"cut", &"fill", &"decorate", &"thanks"]
const BAKING: Array[StringName] = [&"measure", &"mix", &"special", &"pour", &"bake", &"cut", &"fill"]
## In words, for the menu.
const STEP_NAMES: Dictionary = {&"intro": "the first morning", &"meet": "a customer at the door", &"choose": "choosing a recipe", &"pantry": "at the pantry", &"measure": "measuring", &"mix": "mixing", &"special": "the special touch", &"pour": "filling the tin", &"bake": "baking", &"cut": "slicing", &"fill": "filling and stacking", &"decorate": "decorating", &"thanks": "handing over the cake"}

var folder: String = "user://story"
var order_index: int = 0
var step: StringName = &"intro"
## Baking step -> how careful it was, 0 to 1.
var care: Dictionary = {}
## How heaped the flour was: 0 a light cake, 1 a slightly denser one.
var dense: float = 0.0
## The recipe picked from the book ("" before that).
var recipe: StringName = &""
## What the signature step left for later: "burst" (how far the berries were
## folded, 0 to 1) and "pattern" (MarblePattern.packed).
var touches: Dictionary = {}
## The cake file of this order ("" before it is baked).
var cake_id: String = ""
var coins: int = 0
var sets: Array[StringName] = []
## What the kitchen has (EquipmentDefinition), and what is used in each slot.
var equipment: Array[StringName] = []
var using: Dictionary = {}
## What the customer said and paid, once the cake is handed over.
var result: Dictionary = {}
## Orders done: [{"order": id, "delighted": bool}].
var served: Array = []


func path() -> String:
	return folder.path_join(FILE)


func exists() -> bool:
	return FileAccess.file_exists(path()) or FileAccess.file_exists(path() + ".bak")


## A new Story, from the first morning.
func reset() -> void:
	order_index = 0
	step = STEPS[0]
	care.clear()
	dense = 0.0
	recipe = &""
	touches.clear()
	cake_id = ""
	coins = 0
	result.clear()
	served.clear()
	sets.clear()
	for each: UnlockSet in StoryContent.all(&"unlocks"):
		if each.from_start:
			sets.append(each.id)
	equipment.clear()
	using.clear()
	for each: EquipmentDefinition in StoryContent.all(&"kitchen"):
		if each.from_start:
			gain(each.id)


# --- The kitchen -------------------------------------------------------------------

## The thing in use in this slot (&"mixer").
func in_use(slot: StringName) -> StringName:
	return using.get(slot, &"")


## It comes into the kitchen, and is used from now on.
func gain(id: StringName) -> void:
	var thing: EquipmentDefinition = StoryContent.equipment(id)
	if thing == null:
		return
	if not equipment.has(id):
		equipment.append(id)
	using[thing.slot] = id


## Back to something the kitchen already has.
func use(id: StringName) -> void:
	if equipment.has(id):
		using[StoryContent.equipment(id).slot] = id


func can_buy(id: StringName) -> bool:
	var thing: EquipmentDefinition = StoryContent.equipment(id)
	return thing != null and not equipment.has(id) and coins >= thing.price and (thing.needs == &"" or equipment.has(thing.needs))


## False when it cannot be had yet; nothing is paid then.
func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	coins -= StoryContent.equipment(id).price
	gain(id)
	return true


func order() -> OrderDefinition:
	return StoryContent.order(order_index)


func is_finished() -> bool:
	return order() == null


## The seasons that have begun.
func seasons() -> Array[StringName]:
	var out: Array[StringName] = []
	for each in open_sets():
		for season in each.seasons:
			if not out.has(season):
				out.append(season)
	return out


## What is being baked: picked from the book, or else what was asked for.
## (Stories from before the book have picked nothing.)
func baking() -> RecipeDefinition:
	for id: StringName in [recipe, order().recipe if order() != null else &""]:
		var found: RecipeDefinition = StoryContent.recipe(id) if id != &"" else null
		if found != null:
			return found
	var open: Array[RecipeDefinition] = StoryContent.recipes_in(seasons())
	return open[0] if not open.is_empty() else StoryContent.all(&"recipes")[0] as RecipeDefinition


## Nothing to do there for this recipe: the pantry stays shut when everything
## is on the counter already.
func skips(which: StringName) -> bool:
	match which:
		&"pantry":
			return baking().from_pantry().is_empty()
		&"special":
			return baking().signature.is_empty()
	return false


## On to the next step of this order.
func advance() -> void:
	var at: int = STEPS.find(step) + 1
	while at < STEPS.size() - 1 and skips(STEPS[at]):
		at += 1
	step = STEPS[mini(at, STEPS.size() - 1)]


## How careful the baking was as a whole, 0 to 1.
func total_care() -> float:
	var sum: float = 0.0
	var count: int = 0
	for each in BAKING:
		if not skips(each):
			sum += float(care.get(each, 0.6))
			count += 1
	return sum / float(count)


## The cake is handed over: works out what the customer makes of it.
func judge(model: CakeModel) -> void:
	var now: OrderDefinition = order()
	var happy: bool = now.is_delighted(model)
	var bonus: int = roundi(float(now.care_bonus) * clampf((total_care() - 0.5) / 0.4, 0.0, 1.0))
	result = {"delighted": happy, "price": now.price, "care": bonus, "tip": now.tip if happy else 0, "berries": now.berry_bonus if now.likes_berries(baking(), float(touches.get("burst", 0.0))) else 0}
	step = &"thanks"


func pay() -> int:
	return int(result.get("price", 0)) + int(result.get("care", 0)) + int(result.get("tip", 0)) + int(result.get("berries", 0))


## Paid and waved goodbye: the next order may come in.
func close_order() -> void:
	var done: OrderDefinition = order()
	coins += pay()
	served.append({"order": String(done.id), "delighted": bool(result.get("delighted", false))})
	for each in done.unlocks:
		if not sets.has(each):
			sets.append(each)
			for thing in StoryContent.unlock_set(each).equipment:
				gain(thing)
	order_index += 1
	step = &"meet"
	care.clear()
	dense = 0.0
	recipe = &""
	touches.clear()
	cake_id = ""
	result.clear()


func open_sets() -> Array[UnlockSet]:
	var out: Array[UnlockSet] = []
	for id in sets:
		var each: UnlockSet = StoryContent.unlock_set(id)
		if each != null:
			out.append(each)
	return out


## For the line under Continue.
func describe() -> String:
	if is_finished():
		return "every order so far is done"
	var customer: CustomerDefinition = StoryContent.customer(order().customer)
	if step == &"intro" or step == &"meet":
		return STEP_NAMES[step]
	return "%s's cake: %s" % [customer.display_name, STEP_NAMES[step]]


# --- Saving ----------------------------------------------------------------------

func save() -> Error:
	DirAccess.make_dir_recursive_absolute(folder)
	var care_data: Dictionary = {}
	for key: StringName in care:
		care_data[String(key)] = snappedf(float(care[key]), 0.001)
	var data := {"version": VERSION, "order": order_index, "order_id": String(order().id) if order() != null else "", "step": String(step), "care": care_data, "dense": snappedf(dense, 0.001), "recipe": String(recipe), "touches": touches, "cake": cake_id, "coins": coins, "sets": sets.map(func(id: StringName) -> String: return String(id)), "result": result, "served": served, "equipment": equipment.map(func(id: StringName) -> String: return String(id)), "using": using}
	# The new file is whole before the old one makes way.
	var file := FileAccess.open(path() + ".new", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		return error
	if FileAccess.file_exists(path()):
		DirAccess.rename_absolute(path(), path() + ".bak")
	return DirAccess.rename_absolute(path() + ".new", path())


## False if there is no Story, or none that can be read.
func load_saved() -> bool:
	for each: String in [path(), path() + ".bak"]:
		if not FileAccess.file_exists(each):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(each)) == OK and parser.data is Dictionary and _take(parser.data):
			return true
	return false


func _take(data: Dictionary) -> bool:
	if int(data.get("version", 0)) < 1 or int(data["version"]) > VERSION:
		return false
	reset()
	order_index = maxi(int(data.get("order", 0)), 0)
	# Orders may be added in between later: the name counts, not the number.
	var named: String = str(data.get("order_id", ""))
	var orders: Array[Resource] = StoryContent.all(&"orders")
	for i in range(orders.size()):
		if String(orders[i].get("id")) == named:
			order_index = i
	step = StringName(str(data.get("step", "meet")))
	if not STEPS.has(step):
		step = &"meet"
	if data.get("care") is Dictionary:
		for key: String in data["care"]:
			care[StringName(key)] = clampf(float(data["care"][key]), 0.0, 1.0)
	dense = clampf(float(data.get("dense", 0.0)), 0.0, 1.0)
	recipe = StringName(str(data.get("recipe", "")))
	if recipe != &"" and StoryContent.recipe(recipe) == null:
		recipe = &""
	if data.get("touches") is Dictionary:
		if data["touches"].get("burst") is float:
			touches["burst"] = clampf(float(data["touches"]["burst"]), 0.0, 1.0)
		if data["touches"].get("pattern") is String:
			touches["pattern"] = data["touches"]["pattern"]
	cake_id = str(data.get("cake", "")).get_file()
	coins = maxi(int(data.get("coins", 0)), 0)
	if data.get("sets") is Array:
		for id: Variant in data["sets"]:
			if not sets.has(StringName(str(id))):
				sets.append(StringName(str(id)))
	# (Stories from before the kitchen could grow keep what `reset` gave them.)
	if data.get("equipment") is Array:
		for id: Variant in data["equipment"]:
			gain(StringName(str(id)))
	if data.get("using") is Dictionary:
		for slot: String in data["using"]:
			use(StringName(str(data["using"][slot])))
	result = data["result"] if data.get("result") is Dictionary else {}
	served = data["served"] if data.get("served") is Array else []
	if step == &"thanks" and result.is_empty():
		step = &"decorate"
	return true
