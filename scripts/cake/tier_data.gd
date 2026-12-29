class_name TierData
extends RefCounted
## One tier of the cake as plain data (no meshes). Tiers are stacked bottom to
## top in CakeModel.tiers and centred automatically. Piping and decorations
## refer to their tier by `id`, so tiers can be resized or removed safely.
##
## Scale: 1 unit = 10 cm.

const PLAIN_SPONGE := Color(0.93, 0.77, 0.53)
const PLAIN_FILLING := Color(0.99, 0.94, 0.85)

var id: int = 0
## Which TierShape builds this tier. "round", "square" or "heart" (see TierOutline).
var shape_id: StringName = &"round"
var radius: float = 1.4
var height: float = 1.1
var coat_color: Color = Color(1.0, 0.96, 0.89)
## False shows the "semi-naked" sponge look; true is a full smooth coat.
var coated: bool = true
## What covers the tier: see CoatStyle. (Not looked at while `coated` is false.)
var coat_style: StringName = CoatStyle.DEFAULT
## 0 = rustic spatula marks, 1 = glass smooth.
var smoothness: float = 0.45
## Finish of the coat: 0 = buttercream, 1 = metallic paint (see Finish).
var coat_shine: float = 0.0
## Edible glitter brushed onto this tier (and everything on it), or null.
var shimmer: ShimmerMask
## What it is made of: how many sponge layers, their colour and the filling's
## (seen on a semi-naked cake), and the recipe it was baked from ("" = none).
var layers: int = 3
var sponge: Color = PLAIN_SPONGE
var filling: Color = PLAIN_FILLING
var flavour: StringName = &""
## What the spatula did to this tier's frosting, or null.
var paint: FrostPaint


func duplicate_data() -> TierData:
	var copy := TierData.new()
	copy.id = id
	copy.shape_id = shape_id
	copy.radius = radius
	copy.height = height
	copy.coat_color = coat_color
	copy.coated = coated
	copy.coat_style = coat_style
	copy.smoothness = smoothness
	copy.coat_shine = coat_shine
	copy.layers = layers
	copy.sponge = sponge
	copy.filling = filling
	copy.flavour = flavour
	copy.shimmer = shimmer.duplicate_mask() if shimmer != null else null
	copy.paint = paint.duplicate_paint() if paint != null else null
	return copy


## The dust mask, made empty on first use.
func ensure_shimmer() -> ShimmerMask:
	if shimmer == null:
		shimmer = ShimmerMask.new()
	return shimmer


func has_shimmer() -> bool:
	return shimmer != null and not shimmer.is_empty()


func has_paint() -> bool:
	return paint != null and not paint.is_empty()


func to_dict() -> Dictionary:
	var data := {
		"id": id,
		"shape": String(shape_id),
		"radius": snappedf(radius, 0.0001),
		"height": snappedf(height, 0.0001),
		"coat_color": coat_color.to_html(false),
		"coated": coated,
		"smoothness": snappedf(smoothness, 0.001),
	}
	if coat_style != CoatStyle.DEFAULT:
		data["coat"] = String(coat_style)
	if coat_shine > 0.0:
		data["coat_shine"] = snappedf(coat_shine, 0.01)
	if flavour != &"":
		data["baked"] = {"recipe": String(flavour), "layers": layers, "sponge": sponge.to_html(false), "filling": filling.to_html(false)}
	if has_shimmer():
		data["shimmer"] = shimmer.to_base64()
		data["shimmer_kinds"] = shimmer.kinds_to_base64()
	if has_paint():
		data["paint"] = paint.to_array()
	return data


static func from_dict(data: Dictionary) -> TierData:
	var tier := TierData.new()
	tier.id = int(data.get("id", 0))
	tier.shape_id = StringName(data.get("shape", "round"))
	if not tier.shape_id in TierOutline.SHAPES:
		tier.shape_id = &"round"
	tier.radius = float(data.get("radius", 1.4))
	tier.height = float(data.get("height", 1.1))
	tier.coat_color = Color.from_string(String(data.get("coat_color", "fff5e3")), Color(1.0, 0.96, 0.89))
	tier.coated = bool(data.get("coated", true))
	tier.coat_style = CoatStyle.of(StringName(data.get("coat", CoatStyle.DEFAULT))).id
	tier.smoothness = float(data.get("smoothness", 0.45))
	tier.coat_shine = clampf(float(data.get("coat_shine", 0.0)), 0.0, 1.0)
	if data.get("baked") is Dictionary:
		var baked: Dictionary = data["baked"]
		tier.flavour = StringName(str(baked.get("recipe", "")))
		tier.layers = clampi(int(baked.get("layers", 3)), 1, 6)
		tier.sponge = Color.from_string(str(baked.get("sponge", "")), PLAIN_SPONGE)
		tier.filling = Color.from_string(str(baked.get("filling", "")), PLAIN_FILLING)
	if data.has("shimmer"):
		tier.shimmer = ShimmerMask.from_base64(String(data["shimmer"]), String(data.get("shimmer_kinds", "")))
	if data.get("paint") is Array:
		tier.paint = FrostPaint.from_array(data["paint"])
	return tier
