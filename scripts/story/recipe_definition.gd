class_name RecipeDefinition
extends Resource
## A cake to bake, as data (one .tres file per recipe in data/recipes/): what
## is measured, up to which line, and what it looks like on the way.

@export var id: StringName = &""
@export var display_name: String = ""
## Ids of IngredientDefinition, three to six of them, in the order they are measured.
@export var ingredients: Array[StringName] = []
## Where the line on each measuring glass is (0.35 to 0.85 of its height). For
## butter: how much of the block (0.3 to 0.7). For eggs it is not used.
@export var marks := PackedFloat32Array()
@export_range(1, 3) var eggs: int = 2
## What the oven is set to, in degrees Celsius (in tens, 140 to 220).
@export var oven: int = 180
@export var batter := Color("fbe3b4")
@export var sponge := Color("edc487")
@export var filling_name: String = "vanilla buttercream"
@export var filling := Color("fdf0dc")


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty():
		problems.append("%s: needs an id and a name" % resource_path)
	if ingredients.size() < 3 or ingredients.size() > 6:
		problems.append("%s: three to six ingredients fit on the counter" % id)
	if marks.size() != ingredients.size():
		problems.append("%s: every ingredient needs its line" % id)
	if oven < 140 or oven > 220 or oven % 10 != 0:
		problems.append("%s: the oven goes from 140 to 220 in tens" % id)
	for i in range(mini(marks.size(), ingredients.size())):
		var mark: float = marks[i]
		var each: IngredientDefinition = StoryContent.ingredient(ingredients[i])
		if each == null or each.kind == IngredientDefinition.Kind.EGG:
			continue
		var butter: bool = each.kind == IngredientDefinition.Kind.BUTTER
		if mark < (0.3 if butter else 0.35) or mark > (0.7 if butter else 0.85):
			problems.append("%s: a line at %.2f is too low or too high to pour to" % [id, mark])
	for each in ingredients:
		if StoryContent.ingredient(each) == null:
			problems.append("%s: no ingredient '%s'" % [id, each])
	return problems
