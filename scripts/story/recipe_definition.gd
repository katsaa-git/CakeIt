class_name RecipeDefinition
extends Resource
## A cake to bake, as data (one .tres file per recipe in data/recipes/): what
## goes in, the step that is only its own, when it opens, and what it looks
## like on the way. A new cake is a new file, as long as its signature step is
## one of SignatureAct.KINDS.

@export var id: StringName = &""
@export var display_name: String = ""
## On the book's tabs and in Sandbox: "Chocolate".
@export var short_name: String = ""
@export var sort_order: int = 0
## The season (OrderDefinition.season) that brings it into the recipe book.
@export var season: StringName = &"spring"
## A line about it in the book.
@export var about: String = ""

@export_group("Measured")
## Ids of IngredientDefinition, three to six of them, in the order they are measured.
@export var ingredients: Array[StringName] = []
## Where the line on each measuring glass is (0.35 to 0.85 of its height). For
## butter: how much of the block (0.3 to 0.7). For eggs it is not used.
@export var marks := PackedFloat32Array()
@export_range(1, 3) var eggs: int = 2
## What the oven is set to, in degrees Celsius (in tens, 140 to 220).
@export var oven: int = 180

@export_group("Signature step")
## What is done after mixing (SignatureAct.KINDS), one thing after another,
## and the ingredient each of them needs.
@export var signature: Array[StringName] = []
@export var specials: Array[StringName] = []

@export_group("Style")
## Style stats, name -> value. Not used yet: they are still to be decided.
@export var stats: Dictionary = {}

@export_group("Looks")
## The batter when it has just been mixed, and after the signature step.
@export var plain_batter := Color("fbe3b4")
@export var batter := Color("fbe3b4")
## The crumb.
@export var sponge := Color("edc487")
## Little pieces baked in (sprinkles): how many, 0 to 1, and their colours.
@export_range(0.0, 1.0) var bits: float = 0.0
@export var bit_colors := PackedColorArray()
@export var filling_name: String = "vanilla buttercream"
@export var filling := Color("fdf0dc")


## Everything that goes in, the measured things first.
func everything() -> Array[StringName]:
	var out: Array[StringName] = ingredients.duplicate()
	for each in specials:
		if not out.has(each):
			out.append(each)
	return out


## What has to be fetched from the pantry; everything else is on the counter.
func from_pantry() -> Array[StringName]:
	return everything().filter(func(each: StringName) -> bool:
		var one: IngredientDefinition = StoryContent.ingredient(each)
		return one != null and one.home == IngredientDefinition.Home.PANTRY)


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty() or short_name.is_empty() or about.is_empty():
		problems.append("%s: needs an id, both names and a line about it" % resource_path)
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
		if each.kind == IngredientDefinition.Kind.SPECIAL:
			problems.append("%s: %s cannot be measured, it belongs to a signature step" % [id, each.id])
		var butter: bool = each.kind == IngredientDefinition.Kind.BUTTER
		if mark < (0.3 if butter else 0.35) or mark > (0.7 if butter else 0.85):
			problems.append("%s: a line at %.2f is too low or too high to pour to" % [id, mark])
	for each in everything():
		if StoryContent.ingredient(each) == null:
			problems.append("%s: no ingredient '%s'" % [id, each])
	if signature.size() != specials.size():
		problems.append("%s: every signature step needs its ingredient" % id)
	for each in signature:
		if not SignatureAct.KINDS.has(each):
			problems.append("%s: no signature step '%s'" % [id, each])
	if bits > 0.0 and bit_colors.is_empty():
		problems.append("%s: its little pieces have no colour" % id)
	return problems
