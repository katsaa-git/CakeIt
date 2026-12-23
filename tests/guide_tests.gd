extends RefCounted
## Guided piping: border lines sit on the cake, near pointers are pulled in and
## far ones left alone, and full rings close with evenly spaced shapes.

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


static func _hit(model: CakeModel, tier_id: int, local: Vector3, normal: Vector3, kind: StringName = &"tier") -> CakePicker.Hit:
	var hit := CakePicker.Hit.new()
	hit.tier_id = tier_id
	hit.kind = kind
	hit.local_position = local
	hit.cake_position = local + Vector3(0.0, model.tier_base_y(tier_id), 0.0)
	hit.cake_normal = normal
	return hit


static func _model() -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	return model


func test_lines_are_on_the_tier() -> void:
	var tier: TierData = _model().tiers[0]
	for pair: Array in load("res://tests/technique_tests.gd").pairs():
		var recipe: TipDefinition = Content.recipe(pair[0].id, pair[1].id)
		for line in PipingGuides.lines_for(tier, recipe, pair[0].preset_size(1), 1.0):
			var fits: bool = line.radius <= tier.radius + 0.001 and line.radius > 0.0 and line.height > 0.0 and line.height <= tier.height + 0.001
			check(fits, "%s with %s: border line on the tier (radius %.2f, height %.2f)" % [pair[1].id, pair[0].id, line.radius, line.height])


func test_pulls_only_when_near() -> void:
	var model: CakeModel = _model()
	var tier: TierData = model.tiers[0]
	var recipe: TipDefinition = Content.recipe(&"open_star", &"shell")
	var near: CakePicker.Hit = _hit(model, tier.id, Vector3(tier.radius, 0.03, 0.0), Vector3.RIGHT)
	var line: PipingGuides.Line = PipingGuides.find(near, model, recipe, 0.085, 1.0)
	check(line != null and not line.on_top and line.height < 0.2, "near the base it is pulled to the base line")
	var middle: CakePicker.Hit = _hit(model, tier.id, Vector3(tier.radius, tier.height * 0.5, 0.0), Vector3.RIGHT)
	check(PipingGuides.find(middle, model, recipe, 0.085, 1.0) == null, "half way up the side the hand is free")
	check(PipingGuides.find(_hit(model, tier.id, Vector3(0.1, tier.height, 0.0), Vector3.UP), model, recipe, 0.085, 1.0) == null, "so it is in the middle of the top")
	var plate: CakePicker.Hit = _hit(model, CakeModel.BOARD_ID, Vector3(tier.radius + 0.05, 0.0, 0.0), Vector3.UP, &"board")
	var from_plate: PipingGuides.Line = PipingGuides.find(plate, model, recipe, 0.085, 1.0)
	check(from_plate != null and from_plate.tier_id == tier.id, "the plate right beside a tier counts as its base")
	var piped: CakePicker.Hit = _hit(model, tier.id, Vector3(tier.radius, 0.03, 0.0), Vector3.RIGHT, &"stroke")
	check(PipingGuides.find(piped, model, recipe, 0.085, 1.0) == null, "piping on top of piping is left alone")
	check(PipingGuides.find(piped, model, recipe, 0.085, 1.0, line) == line, "a line being piped is held on to")


func test_rings_close() -> void:
	var model: CakeModel = _model()
	var tier: TierData = model.tiers[0]
	for pair: Array in load("res://tests/technique_tests.gd").pairs():
		var recipe: TipDefinition = Content.recipe(pair[0].id, pair[1].id)
		var size: float = pair[0].preset_size(1)
		var line: PipingGuides.Line = PipingGuides.lines_for(tier, recipe, size, 1.1)[0]
		var ring: Dictionary = PipingGuides.ring(line, 0.4, 1.0, recipe, size, 1.1)
		var label: String = "%s with %s" % [pair[1].id, pair[0].id]
		check(absf(float(ring["spacing"]) / 1.1 - 1.0) < 0.35, "%s: spacing only nudged (%.2f)" % [label, ring["spacing"]])
		if recipe.behavior != TipDefinition.Behavior.STAMP:
			var points: PackedVector3Array = ring["points"]
			check(points[0].distance_to(points[points.size() - 1]) < 0.001, "%s: the ring ends where it began" % label)
			continue
		var stroke := StrokeData.new()
		stroke.tip_id = pair[0].id
		stroke.technique_id = pair[1].id
		stroke.radius = size
		stroke.spacing = ring["spacing"]
		for i in range(ring["points"].size()):
			stroke.add_sample(ring["points"][i], ring["normals"][i], 1.0)
		var step: float = recipe.stamp_spacing * size * stroke.spacing
		var expected: int = roundi(TAU * line.radius / step)
		# Saving rounds the points a little; the ring must survive that.
		for each: StrokeData in [stroke, StrokeData.from_dict(JSON.parse_string(JSON.stringify(stroke.to_dict())))]:
			var stamps: int = floori(each.length() / (recipe.stamp_spacing * each.radius * each.spacing) + 0.0001) + 1
			check(stamps == expected, "%s: %d shapes fill the ring (%d)" % [label, expected, stamps])
		check(expected % recipe.stamp.repeats_every() == 0, "%s: mirrored shapes pair up" % label)
