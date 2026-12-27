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


static func _swags(course: int = PipingGuides.Course.SWAGS, count: int = 8, depth: float = 0.35) -> PipingGuides.Route:
	var route := PipingGuides.Route.new()
	route.course = course
	route.count = count
	route.depth = depth
	return route


func test_swags_stay_on_the_tier() -> void:
	var tier: TierData = _model().tiers[0]
	for pair: Array in load("res://tests/technique_tests.gd").pairs():
		var recipe: TipDefinition = Content.recipe(pair[0].id, pair[1].id)
		for course: int in [PipingGuides.Course.SWAGS, PipingGuides.Course.WAVES]:
			var fits: bool = true
			for line in PipingGuides.lines_for(tier, recipe, pair[0].preset_size(1), 1.0, _swags(course, 5, 0.6)):
				for i in range(60):
					var p: Vector3 = line.point(TAU * float(i) / 60.0)
					var r: float = Vector2(p.x, p.z).length()
					fits = fits and p.y > 0.0 and p.y <= tier.height + 0.001 and r > 0.0 and r <= tier.radius + 0.001
			check(fits, "%s with %s: %s stay on the tier" % [pair[1].id, pair[0].id, PipingGuides.COURSE_NAMES[course]])


func test_every_swag_is_the_same() -> void:
	var tier: TierData = _model().tiers[0]
	var route := _swags()
	var recipe: TipDefinition = Content.recipe(&"open_star", &"shell")
	var line: PipingGuides.Line = PipingGuides.lines_for(tier, recipe, 0.05, 1.0, route)[1]
	check(line.is_curved() and line.drop > 0.05, "there is room to hang (%.2f)" % line.drop)
	var ring: Dictionary = PipingGuides.ring(line, 1.0, 1.0, recipe, 0.05, 1.0)
	var points: PackedVector3Array = ring["points"]
	check(absf(points[0].y - line.height) < 0.001, "the ring starts at a swag's point")
	var length: float = 0.0
	for i in range(1, points.size()):
		length += points[i].distance_to(points[i - 1])
	var step: float = recipe.stamp_spacing * 0.05 * float(ring["spacing"])
	check((floori(length / step + 0.0001) + 1) % route.count == 0, "every swag has the same number of shells")
	var pressures: PackedFloat32Array = ring["pressures"]
	check(pressures[0] < 0.8 and Array(pressures).max() > 1.1, "swags are thin at the points and full in the middle")
	var plain: Dictionary = PipingGuides.ring(PipingGuides.lines_for(tier, recipe, 0.05, 1.0)[1], 1.0, 1.0, recipe, 0.05, 1.0)
	check(Array(plain["pressures"]).min() == 1.0, "a straight ring is even all round")


func test_hand_follows_a_swag() -> void:
	var model: CakeModel = _model()
	var tier: TierData = model.tiers[0]
	var route := _swags()
	var recipe: TipDefinition = Content.recipe(&"round", &"line")
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var angle: float = PipingGuides.FIRST_POINT + 0.03
	var hit: CakePicker.Hit = _hit(model, tier.id, Vector3(cos(angle) * tier.radius, tier.height * 0.7, sin(angle) * tier.radius), Vector3(cos(angle), 0.0, sin(angle)))
	var line: PipingGuides.Line = PipingGuides.line_through(hit, model, 0.05, route)
	check(line != null and line.is_curved(), "a swag can hang from anywhere on the side")
	var moved: CakePicker.Hit = PipingGuides.moved_to(hit, line, model, root)
	check(moved.local_position.distance_to(hit.local_position) < 0.002, "and goes through the pointer")
	var snapped_hit: CakePicker.Hit = PipingGuides.moved_to(hit, line, model, root, 0.1)
	check(absf(snapped_hit.local_position.x) < 0.001, "close to a point it lands right on it")
	var below: CakePicker.Hit = _hit(model, tier.id, Vector3(tier.radius, tier.height * 0.6, 0.0), Vector3.RIGHT)
	check(PipingGuides.find(below, model, recipe, 0.05, 1.0, line, route) == line, "a swag being piped is held on to")
	root.free()


func test_repeats_are_one_step() -> void:
	var model: CakeModel = _model()
	var stack := CommandStack.new(model)
	var stroke := StrokeData.new()
	stroke.id = model.new_id()
	stroke.tier_id = model.tiers[0].id
	stroke.tip_id = &"open_star"
	stroke.technique_id = &"shell"
	stroke.radius = 0.06
	stroke.rng_seed = 5
	for i in range(12):
		var angle: float = float(i) * 0.03
		stroke.add_sample(Vector3(cos(angle), 0.4, sin(angle)), Vector3(cos(angle), 0.0, sin(angle)), 1.0)
	var copies: Array[StrokeData] = []
	for i in range(1, 6):
		var copy: StrokeData = stroke.turned(TAU * float(i) / 6.0)
		copy.id = model.new_id()
		copies.append(copy)
	stack.run(AddStrokeCommand.new(stroke, copies))
	check(model.strokes.size() == 6, "six times round the cake")
	stack.undo()
	check(model.strokes.is_empty(), "one undo takes them all off")
	stack.redo()
	check(model.strokes.size() == 6, "one redo brings them back")
	# What is shown while piping (the same geometry, turned) is what a load builds.
	var recipe: TipDefinition = Content.recipe(stroke.tip_id, stroke.technique_id)
	var shown: MeshArrays = StrokeBuilder.build_stroke(stroke, recipe).pieces[0].turned(TAU / 6.0)
	var built: MeshArrays = StrokeBuilder.build_stroke(copies[0], recipe).pieces[0]
	var furthest: float = 0.0
	for i in range(mini(shown.vertex_count(), built.vertex_count())):
		furthest = maxf(furthest, shown.verts[i].distance_to(built.verts[i]))
	check(shown.vertex_count() == built.vertex_count() and furthest < 0.001, "a copy is the same turned (%.5f)" % furthest)


func test_motifs_stand_upright() -> void:
	for id: StringName in [&"bow", &"heart", &"fleur_de_lis"]:
		var recipe: TipDefinition = Content.recipe(&"round", id)
		var heights: Array[float] = []
		for forward: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
			var stroke := StrokeData.new()
			stroke.tip_id = &"round"
			stroke.technique_id = id
			stroke.radius = 0.05
			stroke.forward = forward
			stroke.add_sample(Vector3(1.0, 0.5, 0.0), Vector3.RIGHT, 1.0)
			heights.append(StrokeBuilder.build_stroke(stroke, recipe).pieces[0].bounds().get_center().y)
		check(absf(heights[0] - heights[1]) < 0.002 and absf(heights[0] - heights[2]) < 0.002, "%s stands upright whichever way the bag moves" % id)
