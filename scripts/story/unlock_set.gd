class_name UnlockSet
extends Resource
## A handful of things that come onto the shelves together, as data (one .tres
## file per set in data/unlocks/). The Story starts with the sets marked
## `from_start`; an order can bring more (OrderDefinition.unlocks), and later
## a season or the shop can do the same.

@export var id: StringName = &""
@export var display_name: String = ""
@export var sort_order: int = 0
## There when a new Story begins.
@export var from_start: bool = false
@export var tools: Array[StringName] = []
@export var looks: Array[StringName] = []
@export var decorations: Array[StringName] = []
@export var coats: Array[StringName] = []
@export var palettes: Array[StringName] = []
## Things for the kitchen (EquipmentDefinition) that come as a present.
@export var equipment: Array[StringName] = []
## Seasons that begin: their recipes come into the book, and what those need
## into the pantry.
@export var seasons: Array[StringName] = []


func ids(kind: StringName) -> Array[StringName]:
	return get(kind)


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty():
		problems.append("%s: needs an id and a name" % resource_path)
	for tool_id in tools:
		if not ToolController.TOOL_KEYS.values().has(tool_id):
			problems.append("%s: no tool '%s'" % [id, tool_id])
	for look in looks:
		if Content.look(look) == null:
			problems.append("%s: nothing to pipe called '%s'" % [id, look])
	for piece in decorations:
		if Content.decoration(piece) == null:
			problems.append("%s: no decoration '%s'" % [id, piece])
	for coat in coats:
		if CoatStyle.of(coat).id != coat:
			problems.append("%s: no coat '%s'" % [id, coat])
	for palette in palettes:
		if Content.palette(palette) == null:
			problems.append("%s: no palette '%s'" % [id, palette])
	for thing in equipment:
		if StoryContent.equipment(thing) == null:
			problems.append("%s: no equipment '%s'" % [id, thing])
	return problems
