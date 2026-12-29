class_name CustomerDefinition
extends Resource
## Somebody who comes into the bakery, as data (one .tres file per customer in
## data/customers/). What they look like is put together from these choices by
## CustomerFigure, so a new face needs no new code.

@export var id: StringName = &""
@export var display_name: String = ""
## A few words under the name: "from the flower stall".
@export var about: String = ""
## The words are only there until the real ones are written; the game says so.
@export var placeholder: bool = false

@export_group("Looks")
@export var skin := Color("f1c7a8")
@export_enum("bun", "bob", "short", "curly", "bald") var hair_style: String = "bun"
@export var hair := Color("7a4b33")
@export var clothes := Color("8fb3a5")
@export var collar := Color("fff3e2")
@export var glasses: bool = false
@export_enum("none", "scarf", "flower", "cap") var extra: String = "none"
@export var extra_color := Color("e58aa0")


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty():
		problems.append("%s: needs an id and a name" % resource_path)
	return problems
