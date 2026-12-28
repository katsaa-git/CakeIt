extends RefCounted
## Heart and square tiers, coats and stands: "round space" goes there and back,
## everything keeps to the outline, and it can all be undone and saved.

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


static func _cake(shape_id: StringName) -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	model.tiers[0].shape_id = shape_id
	return model


func test_round_space() -> void:
	for id in TierOutline.SHAPES:
		var outline := TierOutline.of(id)
		var worst: float = 0.0
		var worst_turn: float = 0.0
		var worst_normal: float = 0.0
		var longest: float = 0.0
		var shortest: float = 1e6
		for i in range(720):
			var angle: float = TAU * float(i) / 720.0 - PI
			for r: float in [0.05, 0.5, 1.0, 1.28, 1.3, 1.42]:
				var p: Vector3 = outline.point(r, angle, 0.4, 1.3)
				worst = maxf(worst, absf(outline.round_radius(p, 1.3) - r))
			worst_turn = maxf(worst_turn, absf(wrapf(outline.angle_of(outline.turn_of(angle)) - angle, -PI, PI)))
			var here: Vector3 = outline.point(1.3, angle - 0.004, 0.0, 1.3)
			var there: Vector3 = outline.point(1.3, angle + 0.004, 0.0, 1.3)
			worst_normal = maxf(worst_normal, absf(outline.outward(angle).dot((there - here).normalized())))
			var turn: float = TAU * float(i) / 720.0
			var step: float = outline.point(1.3, outline.angle_of(turn), 0.0, 1.3).distance_to(outline.point(1.3, outline.angle_of(turn + 0.05), 0.0, 1.3))
			longest = maxf(longest, step)
			shortest = minf(shortest, step)
		check(worst < 0.002, "%s: into round space and back (%.4f off)" % [id, worst])
		check(worst_turn < 0.01, "%s: turns and angles agree (%.4f off)" % [id, worst_turn])
		check(worst_normal < 0.12, "%s: outward is square to the edge (%.3f off)" % [id, worst_normal])
		check(longest < 1.3 * outline.girth * 0.05 * 1.03 and shortest > longest * 0.8, "%s: equal turns are equally long (%.4f to %.4f)" % [id, shortest, longest])
		check(1.6 * outline.reach < Turntable.PLATE_RADIUS - 0.2, "%s: the widest tier fits the stand" % id)
		check(absf(wrapf(outline.turn_of(PI * 0.5) - PI * 0.5, -PI, PI)) < 0.01, "%s: turns start at the front" % id)


func test_decorated_cake_changes_shape() -> void:
	for id: StringName in [&"square", &"heart"]:
		var model: CakeModel = _cake(&"round")
		var stack := CommandStack.new(model)
		var tier: TierData = model.tiers[0]
		stack.run(AddStrokeCommand.new(DemoCake.side_ring(model, tier, 0.5, &"round", 1, Color.PINK)))
		stack.run(AddStrokeCommand.new(DemoCake.top_ring(model, tier, tier.radius - 0.12, &"open_star", 1, Color.PINK)))
		var before: String = CommandTests.snapshot(model)
		stack.run(TierCommands.ResizeTier.new(model, tier.id, tier.radius, tier.height, id))
		tier = model.tiers[0]
		var outline := TierOutline.of(id)
		check(tier.shape_id == id, "the tier is a %s" % id)
		var off: float = 0.0
		var lean: float = 0.0
		var uneven := Vector2(1e6, 0.0)
		var ring: StrokeData = model.strokes[0]
		for i in range(ring.points.size()):
			var p: Vector3 = ring.points[i]
			off = maxf(off, absf(outline.round_radius(p, tier.radius) - tier.radius))
			lean = maxf(lean, 1.0 - ring.normals[i].dot(outline.outward(atan2(p.z, p.x))))
			if i > 0:
				var step: float = p.distance_to(ring.points[i - 1])
				uneven = Vector2(minf(uneven.x, step), maxf(uneven.y, step))
		check(off < 0.004, "%s: the border still lies on the side (%.4f off)" % [id, off])
		check(lean < 0.03, "%s: and faces out (%.3f)" % [id, lean])
		check(uneven.x > uneven.y * 0.7, "%s: its shells stay evenly spaced (%.4f to %.4f)" % [id, uneven.x, uneven.y])
		off = 0.0
		for p in model.strokes[1].points:
			off = maxf(off, absf(outline.round_radius(p, tier.radius) - (tier.radius - 0.12)))
		check(off < 0.004, "%s: the ring on top keeps its distance from the edge (%.4f off)" % [id, off])
		var after: String = CommandTests.snapshot(model)
		stack.undo()
		check(CommandTests.snapshot(model) == before, "undo brings the round cake back exactly")
		stack.redo()
		check(CommandTests.snapshot(model) == after, "redo makes it a %s again" % id)


func test_charts_go_there_and_back() -> void:
	for id in TierOutline.SHAPES:
		var tier: TierData = _cake(id).tiers[0]
		var outline := TierOutline.of(id)
		for on_side: bool in [true, false]:
			var worst: float = 0.0
			for i in range(60):
				var angle: float = TAU * float(i) / 60.0 + 0.03
				var chart := StrokeMoves.Chart.new(tier, on_side, outline.turn_of(angle))
				for k in range(4):
					var p: Vector3 = outline.point(tier.radius + 0.02, angle, 0.2 + 0.2 * float(k), tier.radius) if on_side \
						else outline.point(tier.radius * (0.2 + 0.2 * float(k)), angle, tier.height + 0.02, tier.radius)
					worst = maxf(worst, chart.from(chart.to(p)).distance_to(p))
			check(worst < 0.005, "%s, %s: unrolled and back (%.4f off)" % [id, "side" if on_side else "top", worst])


func test_copies_follow_the_outline() -> void:
	for id: StringName in [&"square", &"heart"]:
		var model: CakeModel = _cake(id)
		var tier: TierData = model.tiers[0]
		var outline := TierOutline.of(id)
		var stroke := StrokeData.new()
		stroke.tier_id = tier.id
		stroke.tip_id = &"round"
		stroke.radius = 0.04
		for i in range(30):
			var turn: float = PI * 0.5 + (float(i) - 15.0) * 0.01
			stroke.add_sample(outline.point(tier.radius, outline.angle_of(turn), 0.5, tier.radius), outline.outward(outline.angle_of(turn)), 1.0)
		var off: float = 0.0
		for k in range(1, 8):
			for p in StrokeMoves.repeated(stroke, tier, TAU * float(k) / 8.0).points:
				off = maxf(off, absf(outline.round_radius(p, tier.radius) - tier.radius))
		check(off < 0.006, "%s: copies round the cake lie on its side (%.4f off)" % [id, off])


func test_drips_and_ribbons() -> void:
	for id in TierOutline.SHAPES:
		var tier: TierData = _cake(id).tiers[0]
		var outline := TierOutline.of(id)
		for name: StringName in [&"ganache_drip", &"satin_ribbon_bow"]:
			var definition: DecorationDefinition = Content.decoration(name)
			var piece := DecorationData.new()
			piece.id = 5
			piece.def_id = name
			piece.tier_id = tier.id
			piece.path = PackedFloat32Array([0.0, TAU]) if name == &"ganache_drip" else PackedFloat32Array([0.0, TAU, 0.3])
			var built: MeshArrays = definition.builder_for(0).build_unique(piece, tier)
			check(built != null and not built.is_empty(), "%s: %s has a mesh" % [id, name])
			var off: float = 0.0
			for v in built.verts:
				if v.y < tier.height - 0.1:
					off = maxf(off, tier.radius - outline.round_radius(v, tier.radius))
			check(off < 0.02, "%s: %s never cuts into the cake (%.4f)" % [id, name, off])


func test_paint_and_glitter_find_the_surface() -> void:
	for id: StringName in [&"square", &"heart"]:
		var tier: TierData = _cake(id).tiers[0]
		var outline := TierOutline.of(id)
		var worst: float = 0.0
		var worst_uv: float = 0.0
		for i in range(48):
			var angle: float = TAU * float(i) / 48.0 + 0.01
			var side: Vector3 = outline.point(tier.radius + 0.03, angle, 0.5, tier.radius)
			var on: Vector3 = SpatulaTool.snap_to(side, tier.radius, tier.height, 0.085, outline)
			worst = maxf(worst, absf(outline.round_radius(on, tier.radius) - tier.radius))
			var uv: Vector2 = ShimmerMask.uv_of(on, tier.radius, tier.height, outline)
			worst_uv = maxf(worst_uv, ShimmerMask.surface_point(uv, tier.radius, tier.height, outline).distance_to(on))
		check(worst < 0.003, "%s: the spatula finds the side (%.4f off)" % [id, worst])
		check(worst_uv < 0.02, "%s: glitter lands where it is brushed (%.4f off)" % [id, worst_uv])


func test_coats_and_stands() -> void:
	var model: CakeModel = _cake(&"heart")
	var stack := CommandStack.new(model)
	var id: int = model.tiers[0].id
	for style in CoatStyle.all():
		check(style.title != "" and style.hint != "", "%s has words" % style.id)
		stack.run(TierCommands.CoatTier.new(model, id, Color.SKY_BLUE, style.id != CoatStyle.NAKED, style.smoothness, true, 0.0, style.id if style.id != CoatStyle.NAKED else CoatStyle.DEFAULT))
		check(CoatStyle.of_tier(model.tiers[0]) == style, "the tier wears %s" % style.id)
		var back: TierData = TierData.from_dict(JSON.parse_string(JSON.stringify(model.tiers[0].to_dict())))
		check(CoatStyle.of_tier(back) == style and back.shape_id == &"heart", "%s is saved" % style.id)
	stack.undo()
	check(CoatStyle.of_tier(model.tiers[0]).id == &"glaze", "undo brings the coat before back")
	check(TierData.from_dict({"coat": "moss", "shape": "star"}).coat_style == CoatStyle.DEFAULT, "an unknown coat is plain buttercream")
	check(TierData.from_dict({"coat": "moss", "shape": "star"}).shape_id == &"round", "an unknown shape is round")
	check(Content.stands().size() >= 6 and Content.stands()[0].id == CakeModel.DEFAULT_STAND, "there are stands to choose from")
	for stand in Content.stands():
		check(stand.validate().is_empty(), "%s: %s" % [stand.id, ", ".join(stand.validate())])
		var plate: ArrayMesh = StandBuilder.plate(stand)
		check(absf(plate.get_aabb().end.y) < 0.03, "%s: its plate is level with the others" % stand.id)
		check(StandBuilder.pedestal(stand).get_aabb().end.y < Turntable.STAND_HEIGHT + 0.001, "%s: its foot reaches the plate" % stand.id)


func test_stand_is_saved() -> void:
	var path: String = "user://shape_test_%d.cake" % OS.get_process_id()
	var model: CakeModel = _cake(&"square")
	var stack := CommandStack.new(model)
	stack.run(TierCommands.ChangeStand.new(model, &"walnut"))
	var file := CakeFile.new()
	file.take(model)
	check(file.write(path) == OK, "saved")
	stack.undo()
	check(model.stand_id == CakeModel.DEFAULT_STAND, "undo puts the first stand back")
	CakeFile.read_whole(path).put_into(model)
	check(model.stand_id == &"walnut" and model.tiers[0].shape_id == &"square", "the stand and the shape come back")
	DirAccess.remove_absolute(path)
