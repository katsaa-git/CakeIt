class_name RecipeDefinition
extends Resource
## A cake to bake, as data (one .tres file per recipe in data/recipes/): what
## is measured, up to which line, and what it looks like on the way.

@export var id: StringName = &""
@export var display_name: String = ""
## Ids of IngredientDefinition, three to five of them, in the order they are measured.
@export var ingredients: Array[StringName] = []
## Where the line on each measuring glass is (0.35 to 0.85 of its height).
@export var marks := PackedFloat32Array()
@export var batter := Color("fbe3b4")
@export var sponge := Color("edc487")
@export var filling_name: String = "vanilla buttercream"
@export var filling := Color("fdf0dc")


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty():
		problems.append("%s: needs an id and a name" % resource_path)
	if ingredients.size() < 3 or ingredients.size() > 5:
		problems.append("%s: three to five ingredients fit on the counter" % id)
	if marks.size() != ingredients.size():
		problems.append("%s: every ingredient needs its line" % id)
	for mark in marks:
		if mark < 0.35 or mark > 0.85:
			problems.append("%s: a line at %.2f is too low or too high to pour to" % [id, mark])
	for each in ingredients:
		if StoryContent.ingredient(each) == null:
			problems.append("%s: no ingredient '%s'" % [id, each])
	return problems
