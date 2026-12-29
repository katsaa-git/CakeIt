class_name WindowCake
extends RefCounted
## The cake in the bakery window: what stands behind the main menu while there
## is no cake of the player's own to show. It is only for looking at: it goes
## straight into the model (no undo, no saving) and is replaced by the
## player's cake as soon as a mode is chosen.

const PINK := Color("f3b6c1")
const CREAM := Color("fff6e9")


static func put_on(model: CakeModel) -> void:
	model.make_default()
	var bottom: TierData = model.tiers[0]
	bottom.radius = 1.3
	bottom.coat_color = PINK
	bottom.smoothness = 0.85
	var top := TierData.new()
	top.id = model.new_id()
	top.radius = 0.85
	top.height = 0.85
	top.coat_color = CREAM
	top.smoothness = 0.85
	var tiers: Array[TierData] = [bottom, top]
	var strokes: Array[StrokeData] = [
		_ring(model, bottom, 0.05, bottom.radius, &"shell_border", CREAM, 1),
		_ring(model, bottom, bottom.height, bottom.radius - 0.1, &"beads", CREAM, 0),
		_ring(model, top, 0.05, top.radius, &"shell_border", PINK, 0),
		_ring(model, top, top.height, top.radius - 0.13, &"rosette_border", PINK, 1),
	]
	var pieces: Array[DecorationData] = []
	for i in range(5):
		var a: float = TAU * float(i) / 5.0 + 0.3
		pieces.append(_piece(model, top, &"strawberry", Vector3(cos(a) * 0.33, top.height - 0.02, sin(a) * 0.33), a, 1.15))
	for i in range(4):
		var a: float = TAU * float(i) / 4.0 + 0.75
		for k: float in [-1.0, 0.0, 1.0]:
			var b: float = a + k * 0.21
			var out: float = 1.075
			pieces.append(_piece(model, bottom, &"strawberry" if k == 0.0 else &"daisy", Vector3(cos(b) * out, bottom.height - 0.02, sin(b) * out), b, 1.0))
	model.replace_all(tiers, strokes, pieces)


static func _ring(model: CakeModel, tier: TierData, y: float, r: float, look_id: StringName, color: Color, size: int) -> StrokeData:
	var look: PipingLook = Content.look(look_id)
	var stroke := StrokeData.new()
	stroke.id = model.new_id()
	stroke.tier_id = tier.id
	stroke.tip_id = look.tip
	stroke.technique_id = look.technique
	stroke.size_index = size
	stroke.radius = Content.tip(look.tip).preset_size(size)
	stroke.color = color
	stroke.rng_seed = stroke.id * 7919
	var on_top: bool = y > tier.height - 0.01
	var steps: int = int(TAU * r / (stroke.radius * 0.3))
	for i in range(steps + 1):
		var a: float = TAU * float(i) / float(steps)
		stroke.add_sample(Vector3(cos(a) * r, y, sin(a) * r), Vector3.UP if on_top else Vector3(cos(a), 0.0, sin(a)), 1.0)
	return stroke


static func _piece(model: CakeModel, tier: TierData, id: StringName, at: Vector3, turn: float, size: float) -> DecorationData:
	var piece := DecorationData.new()
	piece.id = model.new_id()
	piece.def_id = id
	var colors: PackedColorArray = (Content.decoration(id) as DecorationDefinition).colors
	piece.color = colors[0] if not colors.is_empty() else Color.WHITE
	piece.tier_id = tier.id
	piece.rng_seed = piece.id * 31
	piece.transform = Transform3D(Basis(Vector3.UP, turn * 2.3).scaled(Vector3.ONE * size), at)
	return piece
