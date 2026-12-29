class_name IngredientDefinition
extends Resource
## Something that goes into a batter (one .tres file each in data/ingredients/).

## POWDER and LIQUID are poured to a line, BUTTER is cut to a mark, an EGG is
## cracked (RecipeDefinition.eggs says how many).
enum Kind { POWDER, LIQUID, BUTTER, EGG }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.POWDER
@export var color := Color("fff8ec")
## What it is kept in and poured from.
@export_enum("sack", "canister", "bottle", "small_bottle") var vessel: String = "canister"


func validate() -> PackedStringArray:
	return PackedStringArray(["%s: needs an id and a name" % resource_path]) if id == &"" or display_name.is_empty() else PackedStringArray()
