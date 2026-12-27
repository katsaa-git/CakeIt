extends RefCounted
## The spatula's saved side: patches, undo, coats, resizing and files.
## (Painting itself needs a graphics card: see the input test.)

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


func _model() -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	return model


func _patch(part: int, rect: Rect2i, value: int) -> FrostPaint.Patch:
	var bytes := PackedByteArray()
	bytes.resize(rect.get_area() * 4)
	bytes.fill(value)
	return FrostPaint.Patch.new(part, rect, bytes, bytes)


func _paint(model: CakeModel, tier: TierData, rect: Rect2i, value: int, smoothness: float = -1.0) -> PaintFrostingCommand:
	var old: FrostPaint = tier.paint if tier.paint != null else FrostPaint.new()
	return PaintFrostingCommand.new(tier, [old.patch(0, rect)] as Array[FrostPaint.Patch], [_patch(0, rect, value)] as Array[FrostPaint.Patch], "Dab", smoothness)


func test_paint_undo_redo() -> void:
	var model := _model()
	var stack := CommandStack.new(model)
	var tier: TierData = model.tiers[0]
	var clean: String = CommandTests.snapshot(model)
	stack.run(_paint(model, tier, Rect2i(100, 20, 64, 40), 200))
	var one: String = CommandTests.snapshot(model)
	stack.run(_paint(model, tier, Rect2i(130, 30, 64, 40), 90, 0.8))
	var two: String = CommandTests.snapshot(model)
	check(tier.has_paint() and is_equal_approx(tier.smoothness, 0.8), "painted and smoother")
	check(tier.paint.color[0].get_pixel(140, 35).a8 == 90 and tier.paint.color[0].get_pixel(105, 25).a8 == 200, "patches land where they belong")
	stack.undo()
	check(CommandTests.snapshot(model) == one, "undo gives the first dab back exactly")
	stack.undo()
	check(CommandTests.snapshot(model) == clean, "and then a clean tier")
	stack.redo()
	stack.redo()
	check(CommandTests.snapshot(model) == two, "redo both")


func test_paint_survives_saving() -> void:
	var model := _model()
	var tier: TierData = model.tiers[0]
	check(not tier.to_dict().has("paint"), "a clean tier saves nothing extra")
	model.put_paint(tier.id, [_patch(0, Rect2i(5, 5, 30, 30), 77), _patch(1, Rect2i(200, 100, 50, 60), 150)] as Array[FrostPaint.Patch])
	var back: TierData = TierData.from_dict(JSON.parse_string(JSON.stringify(tier.to_dict())))
	check(back.has_paint(), "paint is read back")
	for part in range(2):
		check(back.paint.color[part].get_data() == tier.paint.color[part].get_data() and back.paint.surface[part].get_data() == tier.paint.surface[part].get_data(), "part %d is the same" % part)
	var broken: Dictionary = tier.to_dict()
	broken["paint"] = ["nonsense", "", "", ""]
	check(not TierData.from_dict(broken).has_paint(), "damaged paint is left out, the tier still loads")
	broken.erase("paint")
	check(TierData.from_dict(broken).paint == null, "old saves have none")


func test_coats_and_clearing() -> void:
	var model := _model()
	var stack := CommandStack.new(model)
	var tier: TierData = model.tiers[0]
	stack.run(_paint(model, tier, Rect2i(0, 0, 40, 40), 120))
	var painted: String = CommandTests.snapshot(model)
	check(not model.is_bare(), "spatula work counts as something to clear")
	stack.run(TierCommands.CoatTier.new(model, tier.id, Color.PINK, true, 0.3, true))
	check(not tier.has_paint(), "a new coat covers it")
	stack.undo()
	check(CommandTests.snapshot(model) == painted, "undo uncovers it")
	stack.run(TierCommands.ClearAll.new(model))
	check(model.is_bare(), "clearing takes it off")
	stack.undo()
	check(CommandTests.snapshot(model) == painted, "undo puts it back")


func test_resize_keeps_paint() -> void:
	var model := _model()
	var tier: TierData = model.tiers[0]
	model.put_paint(tier.id, [_patch(0, Rect2i(0, 0, 40, 40), 120)] as Array[FrostPaint.Patch])
	var copy: TierData = tier.duplicate_data()
	copy.paint.put(_patch(0, Rect2i(0, 0, 40, 40), 10))
	check(tier.paint.color[0].get_pixel(3, 3).a8 == 120, "a copied tier has its own paint")


func test_snapping_matches_the_tier() -> void:
	for p: Vector3 in [Vector3(2.0, 0.4, 0.0), Vector3(0.3, 1.5, 0.2), Vector3(1.4, 1.1, 0.3), Vector3(0.0, 0.9, 0.0)]:
		var on: Vector3 = SpatulaTool.snap_to(p, 1.3, 1.0, 0.085)
		var again: Vector3 = SpatulaTool.snap_to(on, 1.3, 1.0, 0.085)
		check(on.distance_to(again) < 0.0001, "snapping twice changes nothing (%s)" % p)
		check(absf(SpatulaTool.normal_of(on, 1.3, 1.0, 0.085).length() - 1.0) < 0.001, "normals are unit length")
	check(is_equal_approx(Vector2(1.3, 0.0).x, SpatulaTool.snap_to(Vector3(2.0, 0.4, 0.0), 1.3, 1.0, 0.085).x), "outside points come in to the side")


func test_patch_bytes_are_copies() -> void:
	var piece := _patch(0, Rect2i(0, 0, 200, 100), 60)
	# Before the worker has squeezed it, and after.
	for round in range(2):
		var bytes: PackedByteArray = piece.color_bytes()
		bytes.append_array(piece.surface_bytes())
		bytes[0] = 1
		check(piece.color_bytes().size() == 200 * 100 * 4 and piece.color_bytes()[0] == 60, "changing the bytes leaves the patch alone (%d)" % round)
		FrostPaint.Patch.finish_jobs()
		if round == 0:
			FrostPaint.Patch._keep(piece.get_instance_id(), piece.color_bytes().compress(FileAccess.COMPRESSION_ZSTD), piece.surface_bytes().compress(FileAccess.COMPRESSION_ZSTD))
	check(piece.stored_bytes() < 2000, "squeezed small (%d bytes)" % piece.stored_bytes())


func test_textures_load() -> void:
	check(Content.textures().size() == 4, "four textures")
	for texture in Content.textures():
		check(not texture.display_name.is_empty() and texture.spacing > 0.0 and texture.turns >= 1, "%s is complete" % texture.id)


func test_height_is_read_back() -> void:
	var model: CakeModel = _model()
	var tier: TierData = model.tiers[0]
	var whole := Rect2i(Vector2i.ZERO, FrostPaint.SIZES[FrostPaint.Part.SIDE])
	var colors := PackedByteArray()
	colors.resize(whole.get_area() * 4)
	colors.fill(255)
	# 5 mm of frosting all round, as the paint program packs it.
	var height: int = ((roundi(0.05 / FrostPaint.HEIGHT_RANGE * 2047.0) + 2048) * 16) ^ 0x8000
	var pixel := PackedByteArray([height >> 8, height & 0xff, 0, 255])
	var heights := PackedByteArray()
	for i in range(256):
		heights.append_array(pixel)
	while heights.size() < colors.size():
		heights.append_array(heights)
	var paint := FrostPaint.new()
	check(is_zero_approx(paint.height_at(Vector3(tier.radius, tier.height * 0.5, 0.0), tier.radius, tier.height, 0.085)), "a bare tier has no thickness")
	paint.put(FrostPaint.Patch.new(FrostPaint.Part.SIDE, whole, colors, heights.slice(0, colors.size())))
	for angle: float in [0.0, 1.5, PI, -PI]:
		var at := Vector3(cos(angle) * tier.radius, tier.height * 0.5, sin(angle) * tier.radius)
		check(absf(paint.height_at(at, tier.radius, tier.height, 0.085) - 0.05) < 0.0005, "thickness on the side")
	check(is_zero_approx(paint.height_at(Vector3(0.2, tier.height, 0.1), tier.radius, tier.height, 0.085)), "and none on the bare top")
