class_name IngredientDefinition
extends Resource
## Something that goes into a batter (one .tres file each in data/ingredients/).

enum Kind { POWDER, LIQUID }

@export var id: StringName = &""
@export var display_name: String = ""
## Powder is scooped and heaps up; liquid is poured and lies flat.
@export var kind: Kind = Kind.POWDER
@export var color := Color("fff8ec")


func validate() -> PackedStringArray:
	return PackedStringArray(["%s: needs an id and a name" % resource_path]) if id == &"" or display_name.is_empty() else PackedStringArray()
