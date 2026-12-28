@tool
class_name PipingLook
extends Resource
## One ready-made thing to pipe, as data (one .tres file per look in
## data/looks/): "Shell border", "Rope swags", "Rosette". It sets the tip, the
## technique and the rest in one go, so nobody has to know that a shell border
## is an open star tip with the shell technique. The colours stay the player's.
##
## The player's own favourites are looks too (see Favourites).

## The tabs on the shelf, in order.
const CATEGORIES: Array = [
	[&"borders", "Borders"],
	[&"swags", "Swags & frills"],
	[&"flowers", "Flowers & leaves"],
	[&"lines", "Lines & writing"],
]

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: StringName = &"borders"
## Position on its tab (lower comes first).
@export var sort_order: int = 0

@export_group("What it sets")
@export var tip: StringName = &"round"
@export var technique: StringName = &"line"
## Size preset (0..2) of the tip...
@export_range(0, 2) var size_index: int = 1
## ...or an exact size (0 = the preset).
@export var size: float = 0.0
## PipingGuides.Mode and Course.
@export_range(0, 2) var guide: int = 1
@export_range(0, 2) var course: int = 0
@export var count: int = 8
@export var depth: float = 0.3
@export var repeat: bool = false
@export var spacing: float = 1.0


## What makes two looks the same thing to pipe (sizes do not).
func key() -> String:
	return "%s/%s/%d/%s" % [tip, technique, course, repeat]


## The tip and technique put together, as the stroke builder and the pictures
## on the shelf know it.
func recipe() -> TipDefinition:
	return Content.recipe(tip, technique)


## Borders and swags usually go all the way round, so choosing another one
## leaves "Full ring" as it was. A flower should land where it is clicked.
func keeps_ring() -> bool:
	return category == &"borders" or category == &"swags"


## Puts the look in the player's hand.
func apply(context: EditorContext) -> void:
	var ring: bool = context.guide == PipingGuides.Mode.RING and keeps_ring()
	context.set_tip(Content.tip(tip))
	context.set_technique(Content.technique(technique))
	if size > 0.0:
		context.set_size_index(size_index)
		context.adjust_size(size / context.size)
	else:
		context.set_size_index(size_index)
	context.set_spacing(spacing)
	context.set_guide(PipingGuides.Mode.RING if ring else guide)
	context.route.count = clampi(count, PipingGuides.MIN_COUNT, PipingGuides.MAX_COUNT)
	context.route.depth = clampf(depth, 0.1, 0.6)
	context.repeat_around = repeat
	context.set_course(course)


## What is in the player's hand now, as a look (null for retired tips).
static func of(context: EditorContext) -> PipingLook:
	if context.tip == null or context.technique == null:
		return null
	var look := PipingLook.new()
	look.tip = context.tip.id
	look.technique = context.technique.id
	look.size_index = maxi(context.size_index, 0)
	look.size = context.size if context.size_index < 0 else 0.0
	look.guide = context.guide
	look.course = context.route.course
	look.count = context.route.count
	look.depth = context.route.depth
	look.repeat = context.repeat_around
	look.spacing = context.spacing
	var known: PipingLook = Content.look_like(look.key())
	if known != null:
		look.display_name = known.display_name
		look.description = known.description
		look.category = known.category
	else:
		var way: String = ["", " swags", " waves"][look.course]
		look.display_name = context.technique.display_name + way
		look.description = "%s tip, %s" % [context.tip.display_name, context.technique.display_name.to_lower() + way]
		look.category = &"mine"
	return look


func to_data() -> Dictionary:
	return {"tip": String(tip), "technique": String(technique), "size_index": size_index, "size": size, "guide": guide, "course": course, "count": count, "depth": depth, "repeat": repeat, "spacing": spacing, "name": display_name, "about": description, "category": String(category)}


## A saved look, or null when its tip or technique is no longer in the game.
static func from_data(data: Dictionary) -> PipingLook:
	var look := PipingLook.new()
	look.tip = StringName(str(data.get("tip", "")))
	look.technique = StringName(str(data.get("technique", "")))
	look.size_index = clampi(int(data.get("size_index", 1)), 0, 2)
	look.size = maxf(float(data.get("size", 0.0)), 0.0)
	look.guide = clampi(int(data.get("guide", 1)), 0, 2)
	look.course = clampi(int(data.get("course", 0)), 0, 2)
	look.count = int(data.get("count", 8))
	look.depth = float(data.get("depth", 0.3))
	look.repeat = bool(data.get("repeat", false))
	look.spacing = float(data.get("spacing", 1.0))
	look.display_name = str(data.get("name", ""))
	look.description = str(data.get("about", ""))
	look.category = StringName(str(data.get("category", "mine")))
	return look if look.validate().is_empty() else null


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if display_name.is_empty():
		problems.append("%s: no name" % id)
	var tips: Array = Content.shelf_tips().filter(func(each: TipDefinition) -> bool: return each.id == tip)
	var how: TechniqueDefinition = Content.technique(technique)
	if tips.is_empty():
		problems.append("%s: no tip '%s' on the shelf" % [id, tip])
	elif how == null or not how.suits(tips[0]):
		problems.append("%s: '%s' does not go with '%s'" % [id, technique, tip])
	return problems
