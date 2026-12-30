class_name OrderDefinition
extends Resource
## One order, as data (one .tres file per order in data/orders/): who comes in,
## what they say, the cake they ask for and what they pay. Orders are played in
## `sort_order`.

@export var id: StringName = &""
@export var sort_order: int = 0
@export var season: StringName = &"spring"
## The words are only there until the real ones are written; the game says so.
@export var placeholder: bool = false
@export var customer: StringName = &""

@export_group("Words")
## What is said, a line at a time, up to the request.
@export var hello: PackedStringArray = PackedStringArray()
## The button that takes the order.
@export var accept: String = "I'd love to!"
@export var thanks: String = ""
## One line for the order card.
@export var card: String = ""
@export var delighted: PackedStringArray = PackedStringArray()
@export var satisfied: PackedStringArray = PackedStringArray()

@export_group("Cake")
## What they ask for. Empty: "surprise me", the player picks from the book.
@export var recipe: StringName = &""
## The tin: the finished cake's radius and height, in units of 10 cm.
@export var radius: float = 1.3
@export var height: float = 1.05
@export_range(2, 4) var layers: int = 3
@export var wishes: Array[OrderWish] = []

@export_group("Pay")
@export var price: int = 40
## On top when delighted.
@export var tip: int = 15
## On top for careful baking, when everything was spot on.
@export var care_bonus: int = 10
## Sets of things (UnlockSet) that come onto the shelves after this order.
@export var unlocks: Array[StringName] = []


## Every wish came true.
func is_delighted(model: CakeModel) -> bool:
	return wishes.all(func(wish: OrderWish) -> bool: return wish.is_met(model))


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("%s: needs an id" % resource_path)
	if StoryContent.customer(customer) == null:
		problems.append("%s: no customer '%s'" % [id, customer])
	if recipe != &"" and StoryContent.recipe(recipe) == null:
		problems.append("%s: no recipe '%s'" % [id, recipe])
	if hello.is_empty() or delighted.is_empty() or satisfied.is_empty() or card.is_empty():
		problems.append("%s: some words are missing" % id)
	if radius < 0.7 or radius > 1.6 or height < 0.75 or height > 1.45:
		problems.append("%s: that tin does not fit the stand" % id)
	for set_id in unlocks:
		if StoryContent.unlock_set(set_id) == null:
			problems.append("%s: no unlock set '%s'" % [id, set_id])
	for wish in wishes:
		for problem in wish.validate():
			problems.append("%s: %s" % [id, problem])
	return problems
