extends RefCounted
## Building upwards and changing piping afterwards: pieces that rest on
## others, leaning, clusters, and the sums that slide piping over a tier.

const COMMANDS := preload("res://tests/command_tests.gd")

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


static func _model() -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	return model


## A short line round the side of a tier, or across its top.
static func _line(tier: TierData, on_top: bool, from: float = -0.2, to: float = 0.2) -> StrokeData:
	var stroke := StrokeData.new()
	stroke.id = 50
	stroke.tier_id = tier.id
	stroke.radius = 0.05
	for i in range(21):
		var a: float = lerpf(from, to, float(i) / 20.0)
		var out := Vector3(cos(a), 0.0, sin(a))
		if on_top:
			stroke.add_sample(out * tier.radius * 0.6 + Vector3(0.0, tier.height, 0.0), Vector3.UP, 1.0)
		else:
			stroke.add_sample(out * tier.radius + Vector3(0.0, tier.height * 0.5, 0.0), out, 1.0)
	return stroke


static func _farthest(a: StrokeData, b: StrokeData) -> float:
	var most: float = 0.0
	for i in range(a.points.size()):
		most = maxf(most, a.points[i].distance_to(b.points[i]))
	return most


func test_chart_goes_there_and_back() -> void:
	var tier: TierData = _model().tiers[0]
	for side: bool in [false, true]:
		var chart := StrokeMoves.Chart.new(tier, side, 0.4)
		for a: float in [-0.6, 0.0, 0.5, 1.2]:
			var out := Vector3(cos(a), 0.0, sin(a))
			for p: Vector3 in [
					out * 0.5 + Vector3.UP * tier.height, out * tier.radius + Vector3.UP * 0.3,
					out * (tier.radius + 0.05) + Vector3.UP * 0.6,
					out * (tier.radius - 0.02) + Vector3.UP * (tier.height - 0.02)]:
				check(chart.from(chart.to(p)).distance_to(p) < 0.0015, "%s survives the chart (side %s)" % [p, side])
				var frame: Basis = chart.frame(chart.to(p))
				check(absf(frame.determinant() - 1.0) < 0.001, "its directions stay square")
	var plate := StrokeMoves.Chart.new(null, false)
	check(plate.from(plate.to(Vector3(1.2, 0.0, -0.7))).distance_to(Vector3(1.2, 0.0, -0.7)) < 0.001, "the plate too")


func _moved(stroke: StrokeData, tier: TierData, to: Vector3, to_top: bool, turn: float = 0.0, size: float = 1.0) -> StrokeData:
	var move := StrokeMoves.Move.new()
	var middle: Vector3 = stroke.points[10]
	move.from = StrokeMoves.Chart.new(tier, not StrokeMoves.is_on_top(stroke), atan2(middle.z, middle.x))
	move.to = StrokeMoves.Chart.new(tier, not to_top, atan2(to.z, to.x))
	var a: Vector3 = move.from.to(middle)
	var b: Vector3 = move.to.to(to)
	move.from_at = Vector2(a.x, a.y)
	move.to_at = Vector2(b.x, b.y)
	move.turn = turn
	move.size = size
	move.tier_id = tier.id
	move.settle(stroke)
	return move.apply(stroke)


func test_piping_moves_over_the_edge_and_back() -> void:
	var tier: TierData = _model().tiers[0]
	var side: StrokeData = _line(tier, false)
	check(not StrokeMoves.is_on_top(side) and not StrokeMoves.is_wide(side), "a short line on the side")
	check(_farthest(_moved(side, tier, side.points[10], false), side) < 0.001, "no move leaves it where it was")
	var on_top: StrokeData = _moved(side, tier, Vector3(0.5, tier.height, 0.1), true)
	check(StrokeMoves.is_on_top(on_top), "it goes onto the top")
	for i in range(on_top.points.size()):
		check(absf(on_top.points[i].y - tier.height) < 0.002 and on_top.normals[i].y > 0.99, "lying flat there")
	check(absf(on_top.length() - side.length()) < 0.02, "as long as before")
	var turned: StrokeData = _moved(side, tier, side.points[10], false, PI * 0.5)
	check(turned.points[10].distance_to(side.points[10]) < 0.001 and absf(turned.points[0].y - turned.points[20].y) > side.length() * 0.9, "a quarter turn stands it up")
	for p in turned.points:
		check(absf(Vector2(p.x, p.z).length() - tier.radius) < 0.002, "still on the frosting")
	var bigger: StrokeData = _moved(side, tier, side.points[10], false, 0.0, 1.5)
	check(absf(bigger.length() / side.length() - 1.5) < 0.03 and absf(bigger.radius - side.radius * 1.5) < 0.001, "half as big again, line and thickness")
	var low: StrokeData = _moved(side, tier, Vector3(tier.radius, -0.5, 0.0), false)
	check(low.points[10].y >= 0.0, "never below the base")


func test_rings_slide_as_rings() -> void:
	var tier: TierData = _model().tiers[0]
	var ring: StrokeData = _line(tier, false, 0.0, TAU)
	check(StrokeMoves.is_wide(ring), "a ring is wide")
	var up: StrokeData = StrokeMoves.slid(ring, tier, 0.3, 0.2)
	for i in range(up.points.size()):
		check(absf(up.points[i].y - ring.points[i].y - 0.2) < 0.002 and absf(Vector2(up.points[i].x, up.points[i].z).length() - tier.radius) < 0.002, "up the side, still round")
	var top_ring: StrokeData = _line(tier, true, 0.0, TAU)
	var smaller: StrokeData = StrokeMoves.slid(top_ring, tier, 0.0, -0.2)
	for p in smaller.points:
		check(absf(Vector2(p.x, p.z).length() - (tier.radius * 0.6 - 0.2)) < 0.01, "drawn in, it stays a circle")


func test_what_stands_on_what() -> void:
	var model := _model()
	for i in range(5):
		var piece := DecorationData.new()
		piece.id = model.new_id()
		piece.def_id = &"macaron"
		piece.tier_id = model.tiers[0].id
		model.add_decoration(piece)
	var ids: Array = model.decorations.map(func(piece: DecorationData) -> int: return piece.id)
	model.decorations[0].rest_id = ids[3]
	model.decorations[3].rest_id = ids[2]
	model.decorations[4].rest_id = 9999
	var dab: StrokeData = _line(model.tiers[0], true)
	dab.id = model.new_id()
	dab.rest_id = ids[0]
	model.add_stroke(dab)
	var riding: Dictionary = StrokeMoves.riding(model, {ids[2]: true})
	check(riding.size() == 3 and riding.has(ids[0]) and riding.has(ids[3]) and riding.has(dab.id), "the whole pile rides on the lowest piece")
	check(riding[dab.id] == ids[2], "and knows which one that is")
	model.decorations[2].rest_id = ids[0]
	check(StrokeMoves.riding(model, {ids[2]: true}).size() == 3, "a ring of pieces resting on each other ends too")
	var data: Dictionary = JSON.parse_string(JSON.stringify(model.decorations[0].to_dict()))
	check(DecorationData.from_dict(data).rest_id == ids[3], "what it rests on is saved")
	dab.set_id = 7
	var again: StrokeData = StrokeData.from_dict(JSON.parse_string(JSON.stringify(dab.to_dict())))
	check(again.rest_id == ids[0] and again.set_id == 7, "for piping as well")
	var plain := DecorationData.new()
	check(not plain.to_dict().has("on") and not StrokeData.new().to_dict().has("set"), "and costs nothing otherwise")


func test_mixed_changes_undo_exactly() -> void:
	var model := _model()
	var stack := CommandStack.new(model)
	var a: StrokeData = _line(model.tiers[0], true)
	a.id = model.new_id()
	stack.run(AddStrokeCommand.new(a))
	var piece := DecorationData.new()
	piece.id = model.new_id()
	piece.def_id = &"raspberry"
	piece.tier_id = model.tiers[0].id
	stack.run(AddDecorationsCommand.new([piece] as Array[DecorationData]))
	var before: String = COMMANDS.snapshot(model)
	var command := ChangeItemsCommand.new("Move")
	command.strokes_out = [a]
	command.strokes_in = [a.turned(0.5)]
	command.pieces_out = [piece]
	stack.run(command)
	var after: String = COMMANDS.snapshot(model)
	check(after != before and model.decorations.is_empty() and model.strokes.size() == 1, "piping moved and a piece gone in one step")
	stack.undo()
	check(COMMANDS.snapshot(model) == before and model.stroke_by_id(a.id) == a, "undo is exact")
	stack.redo()
	check(COMMANDS.snapshot(model) == after, "redo too")


func test_leaning_pieces_lie_on_the_surface() -> void:
	for id: StringName in [&"macaron", &"rose", &"strawberry", &"orange_slice"]:
		var definition := Content.decoration(id) as DecorationDefinition
		var basis := Basis.IDENTITY
		check(is_equal_approx(PieceMoves.depth(definition, 1, basis, Vector3.UP), PieceMoves.sink(definition, 1.0)), "%s sits as before when straight" % id)
		for i in range(30):
			basis = PieceMoves.tilted(basis, Vector3.UP, Vector3.RIGHT, 0.1)
		check(basis.y.angle_to(Vector3.UP) <= PieceMoves.MAX_TILT + 0.001 and basis.y.x > 0.9, "%s leans right, no further than lying down" % id)
		var low: float = INF
		var level: float = INF
		for p in definition.arrays(definition.variant_for(1)).verts:
			low = minf(low, (basis * p).y)
			level = minf(level, p.y)
		var under: float = low - PieceMoves.depth(definition, 1, basis, Vector3.UP)
		check(under > level - 0.045 and under < 0.03, "%s lying down neither floats nor sinks (%.3f)" % [id, under])


func test_clusters_are_well_made() -> void:
	var found: int = 0
	for definition: DecorationDefinition in Content.decorations():
		if definition.cluster == null:
			continue
		found += 1
		check(definition.validate().is_empty(), "%s: %s" % [definition.id, ", ".join(definition.validate())])
		var pieces: Array[DecorationData] = ClusterLayer.sample(definition.cluster)
		var kinds: Dictionary = {}
		var raised: int = 0
		var known: Dictionary = {}
		for piece in pieces:
			kinds[piece.def_id] = true
			known[piece.id] = true
			raised += int(piece.rest_id != 0)
			check(piece.rest_id == 0 or known.has(piece.rest_id), "%s rests on something laid before it" % piece.def_id)
			check(piece.transform.origin.is_finite() and piece.transform.origin.length() < 1.5 and absf(piece.transform.basis.determinant()) > 0.0, "%s is in a sensible place" % piece.def_id)
			var size: float = PieceMoves.size_of(piece)
			check(size > PieceMoves.MIN_SIZE - 0.001 and size < PieceMoves.MAX_SIZE + 0.001, "%s in %s is a size the arrange tool allows (%.2f)" % [piece.def_id, definition.id, size])
		check(pieces.size() >= 12 and kinds.size() >= 3, "%s: %d pieces of %d kinds" % [definition.id, pieces.size(), kinds.size()])
		check(raised > 0, "%s has height" % definition.id)
	check(found >= 6, "there are %d clusters" % found)
