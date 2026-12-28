class_name CoatStyle
extends RefCounted
## The ways to cover a cake. A coat is a colour, a style and a finish; the
## styles themselves are drawn by art/shaders/tier_frosting.gdshader, where
## `look` picks one.

const DEFAULT: StringName = &"buttercream"
const NAKED: StringName = &"naked"

var id: StringName
var title: String
var hint: String
var look: int
## Soft enough for the spatula to comb and scrape.
var takes_combing: bool
## How smooth a fresh coat is (0 rustic, 1 silky).
var smoothness: float

static var _all: Array[CoatStyle] = []


func _init(new_id: StringName, new_title: String, new_hint: String, new_look: int, soft: bool, smooth: float) -> void:
	id = new_id
	title = new_title
	hint = new_hint
	look = new_look
	takes_combing = soft
	smoothness = smooth


static func all() -> Array[CoatStyle]:
	if _all.is_empty():
		_all = [
			CoatStyle.new(DEFAULT, "Buttercream", "A full, even coat of frosting", 0, true, 0.45),
			CoatStyle.new(&"ombre", "Ombré", "Buttercream that fades from your colour at the bottom to cream at the top", 5, true, 0.6),
			CoatStyle.new(NAKED, "Semi-naked", "A thin scraped coat with the sponge layers peeking through", 0, false, 0.45),
			CoatStyle.new(&"fondant", "Fondant", "Rolled icing: smooth and softly matte, for neat, elegant cakes", 1, false, 1.0),
			CoatStyle.new(&"marble", "Marble", "White fondant with veins of your colour and a thread of gold", 4, false, 1.0),
			CoatStyle.new(&"glaze", "Mirror glaze", "Poured and shiny, with soft swirls in your colour", 2, false, 1.0),
			CoatStyle.new(&"velvet", "Velvet", "A fine cocoa-butter spray, soft as velvet", 3, false, 1.0),
		] as Array[CoatStyle]
	return _all


static func of(id: StringName) -> CoatStyle:
	for style in all():
		if style.id == id:
			return style
	return all()[0]


## The style a tier wears.
static func of_tier(tier: TierData) -> CoatStyle:
	return of(tier.coat_style if tier.coated else NAKED)
