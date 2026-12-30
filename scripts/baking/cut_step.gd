extends BakeStep
## Cut: lift the tin off the cooled cake, then draw the bread knife along the
## string tied round it, once for every cut. The knife keeps close to it itself.

const TIDY: bool = true
const BOARD: float = 0.16
const GAP: float = 0.014

var _tin: Node3D
var _slabs: Array[MeshInstance3D] = []
var _material: ShaderMaterial
var _knife: Node3D
var _guide: MeshInstance3D
var _lifted: bool = false
var _busy: bool = false
## Which seam is being cut, counted from the bottom: the top one first.
var _seam: int
var _across: float = 0.0
var _drift: float = 0.0
var _drift_time: float = 0.0
var _care: float = 0.0
var _saw: float = 0.0
var _thick: float


func hint() -> String:
	return "Click the tin to lift it off"


func build() -> void:
	stage.look(Vector3(0.0, 0.85, 0.0), 0.32, 8.2)
	add_child(BakeProps.board(Vector2(4.6, 3.7)))
	_material = BakeProps.sponge_material(recipe, 1.0, stage.notes)
	_thick = FillStepMaths.slab_height(order, dense())
	for i in range(order.layers):
		var slab := BakeProps.node(BakeProps.slab(order.radius, _thick * float(i), _thick * float(i + 1), i == 0, i == order.layers - 1), _material, Vector3(0.0, BOARD, 0.0))
		add_child(slab)
		_slabs.append(slab)
	_seam = order.layers - 1
	# Upside down over the cake.
	_tin = Node3D.new()
	var tin: Node3D = BakeProps.tin(order.radius + 0.02, BakeProps.tin_height(order))
	tin.rotation.x = PI
	tin.position.y = _thick * float(order.layers) + 0.05
	_tin.add_child(tin)
	_tin.position.y = BOARD
	add_child(_tin)


func _seam_y() -> float:
	return BOARD + _thick * float(_seam)


func press() -> void:
	if _busy:
		return
	if not _lifted:
		_lift_tin()
	else:
		stage.begun()


func _lift_tin() -> void:
	_lifted = true
	_busy = true
	stage.begun()
	var tween: Tween = _tin.create_tween()
	for turn: float in [0.05, -0.05, 0.03]:
		tween.tween_property(_tin, "rotation:z", turn, 0.08)
	tween.tween_callback(stage.play.bind(&"tok", -4.0, 0.9))
	tween.tween_property(_tin, "rotation:z", 0.0, 0.05)
	tween.tween_property(_tin, "position", Vector3(0.5, 5.2, -0.5), 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(_tin.queue_free)
	create_tween().tween_callback(func() -> void:
		stage.juice.puff(Vector3(0.0, 1.2, order.radius * 0.6), Color(1.0, 0.98, 0.94), 14, 0.2)
		stage.play(&"pat", -4.0)
		_start_cut()
		stage.hint_changed.emit("Hold and draw the knife along the string")).set_delay(0.62)


func _start_cut() -> void:
	_busy = false
	_across = 0.0
	_drift = 0.0
	_drift_time = 0.0
	_guide = BakeProps.node(_string(), _guide_material(), Vector3(0.0, _seam_y(), 0.0))
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_guide)
	if _knife == null:
		_knife = BakeProps.bread_knife(order.radius * 2.0 + 0.2)
		add_child(_knife)
		_knife.position = Vector3(-order.radius - 2.4, _seam_y(), order.radius + 0.3)


static func _guide_material() -> StandardMaterial3D:
	return Materials.standard(Color(0.68, 0.2, 0.16), 0.9)


## Red kitchen string round the cake, with a small knot at the front.
func _string() -> ArrayMesh:
	var out := MeshArrays.new()
	var r: float = order.radius + 0.012
	Pantry.add_ring(out, r, 0.0, 0.013, func(p: Vector3) -> Vector3: return p + Vector3(0.0, 0.006 * sin(atan2(p.z, p.x) * 7.0), 0.0), 72, 7)
	for side: float in [-1.0, 1.0]:
		Pantry.add_curve(out, [Vector3(0.5, 0.0, 0.866) * r, Vector3(0.5, 0.0, 0.866) * (r + 0.05) + Vector3(side * 0.05, -0.06, 0.0), Vector3(0.5, 0.0, 0.866) * (r + 0.03) + Vector3(side * 0.09, -0.17, 0.0)], [0.02, 0.011, 0.008], 7)
	return out.to_mesh()


func work(delta: float) -> void:
	if _knife == null or _busy:
		return
	var r: float = order.radius
	var hand: Vector3 = stage.on_wall(r)
	var off: float = hand.y - _seam_y()
	var goal := Vector3(-r - 0.28, _seam_y(), r + 0.32)
	var cutting: bool = stage.pressed and absf(off) < 0.75
	if cutting:
		# It follows the hand to the right, never faster than a knife can saw.
		var before: float = _across
		var wanted: float = clampf((hand.x + r) / (r * 2.0), 0.0, 1.06)
		_across = move_toward(_across, maxf(wanted, _across), delta * 0.95)
		if _across > before:
			_saw += delta * 13.0
			_drift += absf(off) * delta
			_drift_time += delta
			stage.audio.hold_loop(&"saw", 0.7, 0.95 + 0.1 * sin(_saw), 12.0)
	if _across > 0.0:
		goal.x = -r + _across * r * 2.0
	goal.y += clampf(off, -0.1, 0.1) * 0.35 if cutting else 0.0
	goal.z += sin(_saw) * 0.12
	_knife.position = _knife.position.lerp(goal, 1.0 - exp(-18.0 * delta))
	_knife.rotation.z = clampf(-off, -0.2, 0.2) * 0.25 if cutting else 0.0
	_material.set_shader_parameter("cut_y", _thick * float(_seam))
	_material.set_shader_parameter("cut_span", Vector2(-r - 0.1, -r + _across * r * 2.0))
	if _across >= 1.0:
		_cut_through()


func _cut_through() -> void:
	_busy = true
	_care += 1.0 - clampf((_drift / maxf(_drift_time, 0.01) - 0.05) / 0.4, 0.0, 0.8)
	_material.set_shader_parameter("cut_span", Vector2.ZERO)
	_guide.queue_free()
	stage.play(&"pat", -2.0)
	# What is above hops up a little and settles again.
	for i in range(_seam, order.layers):
		var slab: MeshInstance3D = _slabs[i]
		var rest: float = slab.position.y + GAP
		var hop: Tween = slab.create_tween()
		hop.tween_property(slab, "position:y", rest + 0.16, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(slab, "position:y", rest, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var out: Tween = _knife.create_tween()
	out.tween_property(_knife, "position:x", order.radius + 0.7, 0.16)
	_seam -= 1
	if _seam < 1:
		out.tween_property(_knife, "position:x", 8.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		create_tween().tween_callback(func() -> void: stage.finish(_care / float(order.layers - 1))).set_delay(0.4)
		return
	# Round the front and back to the start of the next line.
	out.tween_property(_knife, "position", Vector3(0.0, _seam_y() + 0.1, order.radius + 1.6), 0.16)
	out.tween_property(_knife, "position", Vector3(-order.radius - 0.5, _seam_y(), order.radius + 0.5), 0.18)
	out.tween_callback(_start_cut)
