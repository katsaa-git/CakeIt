class_name OrderWish
extends Resource
## One thing a customer hopes to see on the cake. All of them there: delighted.
## Some missing: still happy with a lovely cake. Wishes are never a test to
## fail, so they are easy to see and generous.

enum Kind {
	## A coat or colour near `color` on a tier.
	COAT_COLOR,
	## At least `amount` pieces of decoration `id`, or of any with the tag `tag`.
	DECORATION,
	## Piping: at least `amount` tenths of the way round the cake in all.
	PIPING,
}

@export var kind: Kind = Kind.DECORATION
## As it stands on the order card: "Strawberries on top".
@export var text: String = ""
@export var id: StringName = &""
@export var tag: String = ""
@export var amount: int = 1
@export var color := Color.WHITE


func is_met(model: CakeModel) -> bool:
	match kind:
		Kind.COAT_COLOR:
			return model.tiers.any(func(tier: TierData) -> bool: return tier.coated and is_near(tier.coat_color, color))
		Kind.DECORATION:
			var found: int = 0
			for piece in model.decorations:
				if fits(piece.def_id):
					found += 1
			return found >= amount
		Kind.PIPING:
			if model.tiers.is_empty():
				return false
			var length: float = 0.0
			for stroke in model.strokes:
				# (A single dot or rosette counts for its own width.)
				length += maxf(stroke.length(), stroke.radius * 2.0)
			return length >= TAU * model.tiers[0].radius * float(amount) * 0.1
	return false


func fits(decoration: StringName) -> bool:
	# (Halved strawberries are strawberries too: a longer id is a kind of it.)
	if id != &"" and String(decoration).begins_with(String(id)):
		return true
	if tag.is_empty():
		return false
	var definition := Content.decoration(decoration) as DecorationDefinition
	return definition != null and definition.tags.has(tag)


## The same sort of colour: any pink for pink, any pale cream for cream.
static func is_near(a: Color, b: Color) -> bool:
	if b.s < 0.14:
		return a.s < 0.2 and absf(a.v - b.v) < 0.22
	var turn: float = absf(a.h - b.h)
	return minf(turn, 1.0 - turn) < 0.075 and a.s > 0.08 and absf(a.v - b.v) < 0.35


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if text.is_empty():
		problems.append("a wish has no words")
	if kind == Kind.DECORATION and (id == &"" and tag.is_empty() or id != &"" and Content.decoration(id) == null):
		problems.append("'%s': no such decoration" % text)
	return problems


## Whether the player can make it come true with what is on the shelves.
func can_be_met(unlocks: Unlocks) -> bool:
	match kind:
		Kind.COAT_COLOR:
			if not unlocks.allows(&"tools", &"coat"):
				return false
			for palette: SwatchPalette in Content.palettes():
				if unlocks.allows(&"palettes", palette.id) and Array(palette.colors).any(func(each: Color) -> bool: return is_near(each, color)):
					return true
			return false
		Kind.DECORATION:
			return unlocks.allows(&"tools", &"decorate") and Content.decorations().any(func(each: DecorationDefinition) -> bool: return fits(each.id) and unlocks.allows(&"decorations", each.id))
		Kind.PIPING:
			return unlocks.allows(&"tools", &"pipe") and Content.looks().any(func(each: PipingLook) -> bool: return unlocks.allows(&"looks", each.id))
	return false
