extends RefCounted
## Moving, turning and resizing placed decorations: the sums keep pieces on
## the surface and the right way up, and every change undoes exactly.

const COMMANDS := preload("res://tests/command_tests.gd")

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


static func _piece(model: CakeModel, def_id: StringName, at: Vector3, normal: Vector3, size: float = 1.0) -> DecorationData:
	var definition := Content.decoration(def_id) as DecorationDefinition
	var piece := DecorationData.new()
	piece.id = model.new_id()
	piece.def_id = def_id
	piece.tier_id = model.tiers[0].id
	piece.rng_seed = piece.id * 31
	var forward: Vector3 = Vector3.UP if absf(normal.y) < 0.5 else Vector3.BACK
	piece.transform = Transform3D(Basis(normal.cross(forward), normal, forward).orthonormalized().scaled(Vector3.ONE * size), at - normal * PieceMoves.sink(definition, size))
	return piece


static func _model() -> CakeModel:
	var model := CakeModel.new()
	model.make_default()
	return model


func test_upright_stays_upright_round_the_side() -> void:
	var basis := Basis(Vector3.UP.cross(Vector3.RIGHT), Vector3.RIGHT, Vector3.UP).orthonormalized()
	basis = Basis(Vector3.RIGHT.cross(Vector3.UP), Vector3.RIGHT, Vector3.UP)
	var normal := Vector3.RIGHT
	for i in range(1, 41):
		var a: float = TAU * float(i) / 40.0
		var next := Vector3(cos(a), 0.0, sin(a))
		basis = PieceMoves.carried(basis, normal, next)
		normal = next
	check(basis.z.normalized().dot(Vector3.UP) > 0.999, "a heart carried right round the side still points up")
	check(basis.y.normalized().dot(Vector3.RIGHT) > 0.999, "and stands out from the surface")
	check(PieceMoves.carried(Basis.IDENTITY, Vector3.UP, Vector3.DOWN).y.dot(Vector3.DOWN) > 0.999, "straight over is handled too")


func test_resize_keeps_the_foot_on_the_surface() -> void:
	var model := _model()
	for definition: DecorationDefinition in Content.decorations():
		if PieceMoves.goes_round(definition):
			continue
		var at := Vector3(0.3, 1.05, 0.2)
		var piece := _piece(model, definition.id, at, Vector3.UP)
		for factor: float in [1.5, 0.5, 100.0, 0.001]:
			PieceMoves.resize(piece, definition, factor, Vector3.UP, null)
			var size: float = PieceMoves.size_of(piece)
			var foot: Vector3 = piece.transform.origin + Vector3.UP * PieceMoves.sink(definition, size)
			check(foot.distance_to(at) < 0.001, "%s stays put at size %.2f" % [definition.id, size])
			check(size > PieceMoves.MIN_SIZE - 0.001 and size < PieceMoves.MAX_SIZE + 0.001, "%s stays a sensible size (%.2f)" % [definition.id, size])


func test_turning_stays_on_the_spot() -> void:
	var model := _model()
	var definition := Content.decoration(&"fondant_heart") as DecorationDefinition
	var piece := _piece(model, definition.id, Vector3(1.3, 0.5, 0.0), Vector3.RIGHT, 1.3)
	var before: Transform3D = piece.transform
	PieceMoves.turn(piece, definition, PI * 0.5)
	check(piece.transform.origin.is_equal_approx(before.origin), "turning does not move it")
	check(piece.transform.basis.y.normalized().dot(Vector3.RIGHT) > 0.999, "it still faces outward")
	check(absf(PieceMoves.size_of(piece) - 1.3) < 0.001, "and keeps its size")
	for i in range(3):
		PieceMoves.turn(piece, definition, PI * 0.5)
	check(piece.transform.is_equal_approx(before), "four quarter turns come back to the start")


func test_ribbon_keeps_its_edge_when_resized() -> void:
	var model := _model()
	var tier: TierData = model.tiers[0]
	var definition := Content.decoration(&"satin_ribbon") as DecorationDefinition
	var piece := DecorationData.new()
	piece.def_id = definition.id
	piece.tier_id = tier.id
	piece.path = PackedFloat32Array([0.0, TAU])
	piece.transform.origin.y = definition.radius()
	PieceMoves.resize(piece, definition, 1.5, Vector3.UP, tier)
	check(absf(piece.transform.origin.y - definition.radius() * 1.5) < 0.001, "a wider ribbon at the base still touches the base")
	piece.transform.origin.y = tier.height - definition.radius() * 1.5
	PieceMoves.resize(piece, definition, 0.6, Vector3.UP, tier)
	check(absf(piece.transform.origin.y - (tier.height - definition.radius() * 0.9)) < 0.001, "one at the top edge still touches the top")


func test_edit_and_remove_undo_exactly() -> void:
	var model := _model()
	var stack := CommandStack.new(model)
	var pieces: Array[DecorationData] = []
	for i in range(5):
		pieces.append(_piece(model, &"rose", Vector3(0.1 * float(i), 1.05, 0.0), Vector3.UP))
		pieces[i].set_id = pieces[0].id
	stack.run(AddDecorationsCommand.new(pieces))
	var placed: String = COMMANDS.snapshot(model)
	var after: Array[DecorationData] = []
	for piece: DecorationData in [pieces[1], pieces[3]]:
		var copy: DecorationData = piece.duplicate_data()
		copy.transform.origin.x += 0.4
		copy.color = Color.RED
		after.append(copy)
	stack.run(EditDecorationsCommand.new([pieces[1], pieces[3]] as Array[DecorationData], after))
	var moved: String = COMMANDS.snapshot(model)
	check(moved != placed, "an edit changes the cake")
	check(model.decorations.map(func(d: DecorationData) -> int: return d.id) == pieces.map(func(d: DecorationData) -> int: return d.id), "edited pieces keep their place in the list")
	stack.run(RemoveDecorationsCommand.new([after[0], pieces[4]] as Array[DecorationData]))
	check(model.decorations.size() == 3, "two pieces removed")
	stack.undo()
	check(COMMANDS.snapshot(model) == moved, "undo puts removed pieces back exactly")
	stack.undo()
	check(COMMANDS.snapshot(model) == placed, "undo takes the edit back exactly")
	stack.redo()
	check(COMMANDS.snapshot(model) == moved, "redo makes the edit again")
	check(model.decoration_by_id(pieces[2].id) == pieces[2] and model.decoration_by_id(99999) == null, "pieces are found by id")


func test_sets_are_saved() -> void:
	var piece := _piece(_model(), &"sugar_pearls", Vector3.UP, Vector3.UP)
	check(not piece.to_dict().has("set"), "a piece on its own saves no set")
	piece.set_id = 12
	check(DecorationData.from_dict(JSON.parse_string(JSON.stringify(piece.to_dict()))).set_id == 12, "a set survives saving")


func test_layer_update_moves_without_rebuilding() -> void:
	var model := _model()
	var layer := DecorationLayer.new()
	layer.setup(model.tiers[0].id, model)
	var word := _piece(model, &"fondant_letters", Vector3(0.0, 1.05, 0.0), Vector3.UP)
	word.text = "HI"
	layer.update(word)
	var mesh: Mesh = layer.mesh_of(word)
	word.transform.origin.x += 0.3
	layer.update(word)
	check(layer.mesh_of(word) == mesh, "sliding a word along the top keeps its shape")
	word.text = "BYE"
	layer.update(word)
	check(layer.mesh_of(word) != mesh, "new words are built again")
	var ribbon := _piece(model, &"satin_ribbon", Vector3(0.0, 0.3, 0.0), Vector3.UP)
	ribbon.path = PackedFloat32Array([0.0, TAU])
	layer.update(ribbon)
	mesh = layer.mesh_of(ribbon)
	PieceMoves.turn(ribbon, Content.decoration(&"satin_ribbon"), 0.3)
	layer.update(ribbon)
	check(layer.mesh_of(ribbon) != mesh, "a ribbon slid round is built again")
	layer.remove(ribbon)
	layer.remove(word)
	check(layer.piece_count() == 0, "nothing is left behind")
	layer.free()
