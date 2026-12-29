class_name EquipmentDefinition
extends Resource
## Something the kitchen can be given, as data (one .tres file per thing in
## data/kitchen/). Things for the same `slot` take each other's place: only one
## mixer is used at a time. What the Story starts with is marked `from_start`;
## the rest is bought (StoryProgress.buy) or comes with an UnlockSet.

## The mixers the mixing step knows (see MixTool.of).
const MIXERS: Array[StringName] = [&"spoon", &"hand_mixer", &"stand_mixer"]

@export var id: StringName = &""
@export var display_name: String = ""
## One line for the shop: what is nicer about it.
@export var blurb: String = ""
@export var slot: StringName = &"mixer"
@export var sort_order: int = 0
@export var from_start: bool = false
@export var price: int = 0
## Has to be there first ("" for nothing).
@export var needs: StringName = &""


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"" or display_name.is_empty() or blurb.is_empty():
		problems.append("%s: needs an id, a name and a line for the shop" % resource_path)
	if slot == &"mixer" and not MIXERS.has(id):
		problems.append("%s: the mixing step does not know this mixer" % id)
	if not from_start and price <= 0:
		problems.append("%s: needs a price" % id)
	if needs != &"" and StoryContent.equipment(needs) == null:
		problems.append("%s: nothing called '%s' to need" % [id, needs])
	return problems
