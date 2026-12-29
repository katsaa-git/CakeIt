class_name IngredientDefinition
extends Resource
## Something that goes into a batter (one .tres file each in data/ingredients/).

## POWDER and LIQUID are poured to a line, BUTTER is cut to a mark, an EGG is
## cracked (RecipeDefinition.eggs says how many), SCOOP is dipped out of its
## tin with the measuring cup and levelled.
enum Kind { POWDER, LIQUID, BUTTER, EGG, SCOOP }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.POWDER
@export var color := Color("fff8ec")
## What it is kept in (Pantry.vessel); where that stands: KitchenCounter.PLACES.
@export_enum("flour_tin", "sugar_jar", "cocoa_tin", "milk_bottle", "vanilla_bottle", "egg_bowl", "butter_dish") var vessel: String = "sugar_jar"


func validate() -> PackedStringArray:
	return PackedStringArray(["%s: needs an id and a name" % resource_path]) if id == &"" or display_name.is_empty() else PackedStringArray()
