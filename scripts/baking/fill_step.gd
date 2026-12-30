extends BakeStep
## Fill and stack: spread the filling over the layer with the palette knife,
## then click to set the next layer on top, which lands with a soft squish.

const TIDY: bool = true
const SIDE := Vector3(-3.75, 0.16, 0.5)
const REACH: float = 0.42
## This much covered is good; the rest smooths out by itself.
const ENOUGH: float = 0.76

var _slabs: Array[Node3D] = []
var _fields: Array[HeightField] = []
var _creams: Array[MeshInstance3D] = []
var _knife: Node3D
var _layer: int = 0
var _spot := Vector2.ZERO
var _turn: float = 0.0
var _levelling: float = -1.0
var _hovering: Node3D
var _sway: float = 0.0
var _busy: bool = false
var _care: float = 0.0
var _table: float
var _told: bool = false


func hint() -> String:
	return "Hold and spread the %s to the edges" % recipe.filling_name


func needs_stand() -> bool:
	return true


func build() -> void:
	_table = stage.context.turntable.top_height()
	stage.look(Vector3(-0.65, _table + 0.45, 0.0), 0.6, 10.0)
	var tray: Node3D = BakeProps.board(Vector2(3.1, 3.1))
	tray.position = Vector3(SIDE.x, 0.0, SIDE.z)
	add_child(tray)
	var material: ShaderMaterial = BakeProps.sponge_material(recipe, 1.0, stage.notes)
	var thick: float = FillStepMaths.slab_height(order, dense())
	for i in range(order.layers):
		var slab := Node3D.new()
		slab.add_child(BakeProps.node(BakeProps.slab(order.radius, 0.0, thick, i == 0, i == order.layers - 1), material))
		add_child(slab)
		# The bottom one is on the stand; the others wait on the board.
		slab.position = Vector3(0.0, _table, 0.0) if i == 0 else SIDE + Vector3(0.05 * float(i % 2), float(order.layers - 1 - i) * (thick + 0.015), 0.0)
		slab.rotation.y = 1.3 * float(i)
		_slabs.append(slab)
	_knife = BakeProps.palette_knife()
	add_child(_knife)
	_knife.position = Vector3(1.6, _top() + 0.7, 1.0)
	_dollop()


## The top of the layer being filled.
func _top() -> float:
	return _table + FillStepMaths.slab_y(order, _layer, dense()) + FillStepMaths.slab_height(order, dense())


## A generous spoonful lands in the middle.
func _dollop() -> void:
	var field := HeightField.new(order.radius * 0.975)
	field.fill(0.0)
	field.add(Vector2(0.05, 0.0), 0.34, 0.36)
	field.add(Vector2(-0.22, 0.12), 0.12, 0.24)
	_fields.append(field)
	var cream := MeshInstance3D.new()
	cream.mesh = ArrayMesh.new()
	cream.material_override = Materials.standard(recipe.filling, 0.42)
	add_child(cream)
	cream.position.y = _top() + 0.001
	field.build(cream.mesh, Color.WHITE, true)
	cream.scale = Vector3(0.6, 0.1, 0.6)
	cream.create_tween().tween_property(cream, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_creams.append(cream)
	stage.play(&"squish", -4.0)


func press() -> void:
	if _busy:
		return
	if _hovering != null:
		_drop()
	else:
		stage.begun()


func work(delta: float) -> void:
	if _busy:
		return
	if _hovering != null:
		_sway = lerpf(_sway, clampf(stage.on_level(_top() + 0.6).x, -0.5, 0.5), 1.0 - exp(-8.0 * delta))
		_hovering.position.x = _sway
		_hovering.rotation.z = -_sway * 0.12
		return
	if _layer >= order.layers - 1:
		return
	var field: HeightField = _fields[_layer]
	if _levelling >= 0.0:
		_smooth_out(field, delta)
		return
	var goal: Vector3 = stage.on_level(_top() + FillStepMaths.FILLING)
	var flat := Vector2(goal.x, goal.z)
	var hand: Vector2 = flat.limit_length(order.radius * 1.02) if stage.pressed else flat.limit_length(order.radius * 1.8)
	var before: Vector2 = _spot
	_spot = _spot.lerp(hand, 1.0 - exp(-20.0 * delta))
	var moved: Vector2 = _spot - before
	if moved.length() > 0.004:
		# The blade lies across the way it moves, with the handle to the front.
		var across: float = clampf(atan2(moved.x, absf(moved.y) + 0.02) * 0.5, -0.8, 0.8)
		_turn = lerpf(_turn, across, 1.0 - exp(-7.0 * delta))
	var lift: float = 0.012 if stage.pressed else 0.28
	_knife.position = _knife.position.lerp(Vector3(_spot.x, _top() + FillStepMaths.FILLING + lift, _spot.y), 1.0 - exp(-22.0 * delta))
	_knife.rotation.y = 0.5 + _turn
	if not stage.pressed:
		return
	var steps: int = clampi(ceili(moved.length() / 0.12), 1, 8)
	for k in range(steps):
		field.spread(before.lerp(_spot, float(k + 1) / float(steps)), FillStepMaths.FILLING, REACH, 0.55)
	field.build(_creams[_layer].mesh, Color.WHITE, true)
	if moved.length() > 0.003:
		stage.audio.hold_loop(&"scrape", clampf(moved.length() / delta * 0.16, 0.0, 0.5), 0.9, 8.0)
	if field.covered(FillStepMaths.FILLING * 0.45) > ENOUGH:
		_levelling = 0.0
		stage.play(&"swish", -14.0, 1.4)


## The last bare patches fill in, and the top goes even.
func _smooth_out(field: HeightField, delta: float) -> void:
	_levelling += delta
	var k: float = 1.0 - exp(-9.0 * delta)
	for i in range(field.heights.size()):
		field.heights[i] = lerpf(field.heights[i], FillStepMaths.FILLING, k)
	field.build(_creams[_layer].mesh, Color.WHITE, true)
	_knife.position = _knife.position.lerp(Vector3(3.4, _top() + 1.1, 1.4), k * 0.7)
	if _levelling > 0.45:
		_levelling = -1.0
		_fetch()


## The next layer comes over from the board and waits above the cake.
func _fetch() -> void:
	_busy = true
	var slab: Node3D = _slabs[_layer + 1]
	var tween: Tween = slab.create_tween()
	stage.play(&"swish", -9.0, 1.1)
	tween.tween_property(slab, "position:y", _top() + 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(slab, "position", Vector3(0.0, _top() + 0.72, 0.0), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_hovering = slab
		_sway = 0.0
		_busy = false
		if not _told:
			_told = true
			stage.hint_changed.emit("Click to set the next layer on top"))


func _drop() -> void:
	stage.begun()
	_busy = true
	_care += 1.0 - clampf((absf(_sway) - 0.12) / 0.4, 0.0, 0.6)
	var slab: Node3D = _hovering
	_hovering = null
	var rest: float = _table + FillStepMaths.slab_y(order, _layer + 1, dense())
	var cream: MeshInstance3D = _creams[_layer]
	var tween: Tween = slab.create_tween()
	tween.tween_property(slab, "position", Vector3(0.0, rest, 0.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(slab, "rotation:z", 0.0, 0.18)
	tween.tween_callback(func() -> void:
		stage.play(&"squish", 0.0, 0.85)
		stage.context.camera.nudge(Vector3.DOWN, 0.05)
		stage.juice.puff(Vector3(0.0, rest, order.radius), recipe.sponge.lightened(0.4), 10, 0.04)
		# The filling peeps out all round.
		var bulge: Tween = cream.create_tween()
		bulge.tween_property(cream, "scale", Vector3(1.035, 0.8, 1.035), 0.09)
		bulge.tween_property(cream, "scale", Vector3(1.012, 1.0, 1.012), 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	tween.tween_property(slab, "scale", Vector3(1.045, 0.84, 1.045), 0.08).set_ease(Tween.EASE_OUT)
	tween.tween_property(slab, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	create_tween().tween_callback(_after_drop).set_delay(0.62)


func _after_drop() -> void:
	_busy = false
	_layer += 1
	if _layer < order.layers - 1:
		_dollop()
		return
	var away: Tween = _knife.create_tween()
	away.tween_property(_knife, "position", Vector3(7.0, 3.5, 1.0), 0.5)
	stage.finish(_care / float(order.layers - 1))
