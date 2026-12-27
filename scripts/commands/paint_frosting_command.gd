class_name PaintFrostingCommand
extends CakeCommand
## One stroke of the spatula on one tier: the changed parts of its paint,
## before and after, and (for the scraper) how smooth the whole coat became.

var tier_id: int
var before: Array[FrostPaint.Patch] = []
var after: Array[FrostPaint.Patch] = []
var old_smoothness: float
var new_smoothness: float


func _init(tier: TierData, old_patches: Array[FrostPaint.Patch], new_patches: Array[FrostPaint.Patch], title: String, smoothness: float = -1.0) -> void:
	tier_id = tier.id
	before = old_patches
	after = new_patches
	old_smoothness = tier.smoothness
	new_smoothness = smoothness if smoothness >= 0.0 else tier.smoothness
	label = title


func execute(model: CakeModel) -> void:
	_apply(model, after, new_smoothness)


func revert(model: CakeModel) -> void:
	_apply(model, before, old_smoothness)


func _apply(model: CakeModel, patches: Array[FrostPaint.Patch], smoothness: float) -> void:
	if not patches.is_empty():
		model.put_paint(tier_id, patches)
	var tier: TierData = model.tier_by_id(tier_id)
	if tier != null and not is_equal_approx(tier.smoothness, smoothness):
		model.set_coat(tier_id, tier.coat_color, tier.coated, smoothness, false, tier.coat_shine)
