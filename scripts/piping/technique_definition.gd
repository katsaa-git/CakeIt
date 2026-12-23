@tool
class_name TechniqueDefinition
extends Resource
## One piping technique as data (one .tres file per technique in
## data/techniques/): what the hand does with the bag. The tip decides the
## shape of the opening, the technique what is made with it, and any tip of a
## fitting family can be used, so a shell can be piped with a round tip, an
## open star, a French star...
##
## `recipe()` puts the two together into an ordinary TipDefinition, which is
## all the stroke builder ever sees.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Position on the shelf (lower comes first).
@export var sort_order: int = 0
## Free-form tags for future scoring and filtering, e.g. "border", "floral".
@export var tags: PackedStringArray = PackedStringArray()
## Tip families this works with (see TipDefinition.family).
@export var families: PackedStringArray = PackedStringArray()

@export_group("What it makes")
## True when this is simply what the tip does by itself (a line from a round
## tip, a leaf from a leaf tip): the tip is used unchanged.
@export var native: bool = false
## Repeated shapes along the drag...
@export var stamp: StampShape
## Distance between them, in tip radii, at normal spacing.
@export_range(0.3, 12.0) var stamp_spacing: float = 1.8
## ...or a line that wanders from side to side as the bag moves.
@export var pattern: PathPattern
## TipDefinition settings this technique changes, by name, for example
## {"smoothing": 8, "speed_thinning": 0.0}.
@export var overrides: Dictionary = {}


func suits(tip: TipDefinition) -> bool:
	return tip != null and families.has(String(tip.family))


## True if the player can spread this out or pack it tighter.
func has_spacing(tip: TipDefinition) -> bool:
	return pattern != null or stamp != null or (native and tip != null and tip.stamp != null)


## The tip as this technique uses it. Use `Content.recipe`, which keeps them.
func recipe(tip: TipDefinition) -> TipDefinition:
	if native:
		return tip
	var out: TipDefinition = tip.duplicate()
	out.id = StringName("%s/%s" % [tip.id, id])
	out.display_name = "%s, %s" % [display_name, tip.display_name]
	out.share_shape(tip)
	if stamp != null:
		out.behavior = TipDefinition.Behavior.STAMP
		out.stamp = stamp
		out.stamp_spacing = stamp_spacing
		out.speed_thinning = 0.0
	else:
		out.behavior = TipDefinition.Behavior.CONTINUOUS
		out.stamp = null
	out.pattern = pattern
	for key: String in overrides:
		out.set(key, overrides[key])
	return out


## Problems with this definition, for the content check in the tests.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if display_name.is_empty() or description.is_empty():
		problems.append("%s: missing name or description" % id)
	if families.is_empty():
		problems.append("%s: no tip can use it" % id)
	if stamp != null and pattern != null:
		problems.append("%s: has both a stamp and a pattern" % id)
	if native and (stamp != null or pattern != null or not overrides.is_empty()):
		problems.append("%s: a native technique changes nothing" % id)
	var known := TipDefinition.new()
	for key: String in overrides:
		if not key in known:
			problems.append("%s: tips have no setting called %s" % [id, key])
	return problems
