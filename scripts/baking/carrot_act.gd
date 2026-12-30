extends SignatureAct
## Peel and grate: a carrot on a small board in front of the bowl. Hold and
## pull the peeler along it, and long strips curl off; then rub it up and down
## the box grater until there is a heap of orange shreds for the batter.

enum Phase { COMING, PEEL, TURN, GRATE, IN, DONE }

const BOARD := Vector3(0.0, 0.0, 2.12)
const TOP: float = 0.16
const COUNT: int = 210
## How far it is rubbed until it is all shreds, and what is brisk.
const FAR: float = 13.0
const BRISK: float = 7.0
const GRATER_AT := Vector3(-0.35, 0.16, 1.98)

var phase: Phase = Phase.COMING
var strip: int = 0
var left: float = 1.0

var _board: Node3D
var _carrot: Node3D
var _skin: ShaderMaterial
var _peeled := PackedVector2Array()
var _peeler: Node3D
var _along: float = 0.9
var _goal: float = 0.9
var _touch: float = 0.0
## Where this pull began, and the strip that hangs on the blade.
var _from: float = -1.0
var _ribbon: MeshInstance3D
var _ribbon_way: float = 0.0
var _grater: Node3D
var _y: float = 0.5
var _before: float = 0.0
var _way: float = 0.0
var _shreds: MultiMeshInstance3D
var _start := PackedVector3Array()
var _pile := PackedVector3Array()
var _fall := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _bowl_at := PackedVector2Array()
var _in: float = 0.0
var _hum: float = 0.0


func hint() -> String:
	return "Hold and pull the peeler along the carrot"


func build() -> void:
	_board = Node3D.new()
	_board.position = BOARD + Vector3(0.0, 0.0, 3.4)
	add_child(_board)
	_board.add_child(BakeProps.board(Vector2(3.5, 1.55)))
	_peeled.resize(6)
	_peeler = MarketThings.peeler()
	_peeler.position = Vector3(2.4, 2.2, 3.4)
	add_child(_peeler)
	_shreds = MarketThings.shred_field(COUNT)
	add_child(_shreds)


func begin() -> void:
	stage.look(Vector3(0.0, 0.25, 1.75), 0.82, 5.9)
	_carrot = item.node.get_node("Carrot0") as Node3D
	_carrot.reparent(self)
	_skin = (_carrot.get_node("Skin") as MeshInstance3D).material_override as ShaderMaterial
	stage.play(&"swish", -13.0, 0.9)
	_board.create_tween().tween_property(_board, "position", BOARD, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var from: Transform3D = _carrot.transform
	var goal: Vector3 = _lying()
	var tween: Tween = create_tween()
	tween.tween_interval(0.2)
	tween.tween_method(func(t: float) -> void:
		_carrot.position = from.origin.lerp(goal, t) + Vector3(0.0, 0.6 * sin(t * PI), 0.0)
		_carrot.quaternion = from.basis.get_rotation_quaternion().slerp(_facing(0), t), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(stage.play.bind(&"tock", -9.0, 1.1))
	tween.tween_callback(func() -> void: phase = Phase.PEEL)


func _lying() -> Vector3:
	return BOARD + Vector3(-0.1, TOP + MarketThings.CARROT_THICK * 0.95, 0.0)


## Turned so that this strip is on top, a little towards the viewer.
func _facing(k: int) -> Quaternion:
	return Quaternion(Vector3.RIGHT, 0.45 - TAU * float(k) / float(MarketThings.STRIPS))


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	match phase:
		Phase.PEEL, Phase.TURN:
			_peel(delta)
		Phase.GRATE:
			_grate(delta)
		Phase.IN:
			_go_in(delta)
	_draw_shreds(delta)


# --- Peel ----------------------------------------------------------------------------------------

func _peel(delta: float) -> void:
	var mouse: Vector3 = on_level(TOP + 0.4) - _carrot.position
	_goal = clampf(mouse.x / MarketThings.CARROT_LONG + 0.5, 0.0, 1.0)
	var before: float = _along
	_along = lerpf(_along, _goal, 1.0 - exp(-22.0 * delta))
	var on: bool = stage.pressed and phase == Phase.PEEL
	_touch = move_toward(_touch, 1.0 if on else 0.0, delta * 8.0)
	var r: float = MarketThings.carrot_r(clampf(_along, 0.02, 0.97))
	var out := Vector3(0.0, cos(0.45), sin(0.45))
	var blade: Vector3 = _carrot.position + Vector3((_along - 0.5) * MarketThings.CARROT_LONG, 0.0, 0.0) + out * (r + 0.015 + 0.32 * (1.0 - _touch))
	_peeler.position = _peeler.position.lerp(blade, 1.0 - exp(-26.0 * delta))
	_peeler.rotation = Vector3(0.32, 0.0, clampf((before - _along) * 5.0, -0.35, 0.35))
	if on and _touch >= 0.75:
		if _from < 0.0:
			_from = _along
			_ribbon_way = 0.0
		_pull(before, delta)
	elif _from >= 0.0:
		_let_fall()


func _pull(before: float, _delta: float) -> void:
	var now: Vector2 = _peeled[strip]
	var low: float = minf(_along, before)
	var high: float = maxf(_along, before)
	if now.y - now.x < 0.001:
		now = Vector2(minf(_from, low), maxf(_from, high))
	now = Vector2(minf(now.x, low), maxf(now.y, high))
	# The very ends come along by themselves.
	if now.x < 0.07:
		now.x = -0.05
	if now.y > 0.93:
		now.y = 1.05
	_peeled[strip] = now
	_skin.set_shader_parameter("peeled", _peeled)
	var moved: float = _along - before
	if absf(moved) > 0.0008:
		var way: float = signf(moved)
		if _ribbon_way != 0.0 and way != _ribbon_way and absf(_along - _from) > 0.12:
			_let_fall()
			_from = _along
		_ribbon_way = way if absf(_along - _from) > 0.03 or _ribbon_way == 0.0 else _ribbon_way
		stage.audio.hold_loop(&"scrape", clampf(absf(moved) * 14.0, 0.1, 0.45), 1.35, 14.0)
		var along: float = absf(_along - _from) * MarketThings.CARROT_LONG
		if along > 0.05:
			if _ribbon == null:
				_ribbon = Pantry.node(null, MarketThings.peel_material())
				add_child(_ribbon)
			_ribbon.mesh = MarketThings.peel(along, -signf(_along - _from))
	if _ribbon != null:
		_ribbon.position = _peeler.position + Vector3(0.0, 0.03, -0.03)
	if now.x <= 0.0 and now.y >= 1.0:
		_strip_done()


## The strip drops onto the board, behind or before the carrot.
func _let_fall() -> void:
	_from = -1.0
	if _ribbon == null:
		return
	var each: MeshInstance3D = _ribbon
	_ribbon = null
	var k: int = strip
	var goal := BOARD + Vector3(lerpf(-1.1, 1.2, fmod(float(k) * 0.618 + 0.2, 1.0)), TOP + 0.13, 0.5 if k % 2 == 0 else -0.5)
	var tween: Tween = each.create_tween()
	tween.tween_property(each, "position", goal, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(each, "rotation", Vector3(1.35, 0.5 * sin(float(k) * 2.0), 0.2), 0.34)
	tween.tween_callback(func() -> void:
		each.reparent(_board)
		stage.audio.play_limited(&"pat", 0.05, -17.0, 1.5))


func _strip_done() -> void:
	_let_fall()
	strip += 1
	stage.play(&"tok", -13.0, 1.4 + 0.06 * float(strip))
	if strip >= MarketThings.STRIPS:
		_to_the_grater()
		return
	phase = Phase.TURN
	var from: Quaternion = _carrot.quaternion
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void: _carrot.quaternion = from.slerp(_facing(strip), t), 0.0, 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: phase = Phase.PEEL)


# --- Grate ----------------------------------------------------------------------------------------

func _to_the_grater() -> void:
	phase = Phase.COMING
	_peeler.create_tween().tween_property(_peeler, "position", Vector3(3.6, 2.6, 3.4), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_grater = MarketThings.box_grater()
	_grater.position = GRATER_AT + Vector3(-2.6, 2.6, 0.4)
	add_child(_grater)
	stage.look(Vector3(0.1, 0.75, 1.9), 0.42, 6.0)
	var from: Transform3D = _carrot.transform
	var goal: Transform3D = _at_grater(0.5, 0.5)
	var tween: Tween = create_tween()
	tween.tween_property(_grater, "position", GRATER_AT, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.25)
	tween.parallel().tween_method(func(t: float) -> void: _carrot.transform = from.interpolate_with(goal, t), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		stage.play(&"tock", -9.0, 1.3)
		_y = 0.5
		_before = _hand_y()
		_touch = 0.0
		phase = Phase.GRATE
		stage.hint_changed.emit("Now hold and rub it up and down"))


## The mouse up and down the grater, 0 at its foot.
func _hand_y() -> float:
	return (on_wall(to_global(GRATER_AT).z + 0.35).y - GRATER_AT.y) / MarketThings.GRATER.y


## The carrot held against the teeth `y` up, `off` away from them. Its tip
## gets shorter as it goes.
func _at_grater(y: float, off: float) -> Transform3D:
	var face: float = MarketThings.GRATER.z * 0.5 * (1.0 - 0.2 * y)
	var touch: Vector3 = GRATER_AT + Vector3(0.04, y * MarketThings.GRATER.y, face + off)
	var way := Vector3(0.74, 0.3, 0.62).normalized()
	var turn := Basis(way, Vector3.UP.cross(way).cross(way).normalized() * -1.0, Vector3.ZERO)
	turn.z = turn.x.cross(turn.y).normalized()
	# What is left of it reaches from the teeth into the hand.
	var gone: float = (1.0 - left) * 0.72
	return Transform3D(turn, touch + way * MarketThings.CARROT_LONG * (0.5 - gone - 0.04))


func _grate(delta: float) -> void:
	var hand_y: float = _hand_y()
	var rubbed: float = absf(clampf(hand_y, 0.12, 0.98) - clampf(_before, 0.12, 0.98)) * MarketThings.GRATER.y
	var way: float = signf(hand_y - _before)
	_before = hand_y
	_y = lerpf(_y, clampf(hand_y, 0.2, 0.9), 1.0 - exp(-24.0 * delta))
	_touch = move_toward(_touch, 1.0 if stage.pressed else 0.0, delta * 7.0)
	if _touch > 0.8 and rubbed > 0.002:
		var pace: float = minf(rubbed, BRISK * 1.6 * delta)
		left = maxf(left - pace / FAR, 0.0)
		stage.audio.hold_loop(&"scrape", clampf(pace / maxf(delta, 0.001) / BRISK, 0.0, 1.0) * 0.6, 0.85, 14.0)
		if way != _way:
			_way = way
			stage.audio.play_limited(&"tok", 0.12, -17.0, 0.9)
		_shed(int((1.0 - left) * float(COUNT)))
	_carrot.transform = _at_grater(_y, 0.3 * (1.0 - _touch))
	_skin.set_shader_parameter("gone", MarketThings.CARROT_LONG * ((1.0 - left) * 0.72 - 0.5) if left < 0.99 else -10.0)
	if left <= 0.0:
		_put_away()


## More shreds fall: into a heap before the grater's foot.
func _shed(until: int) -> void:
	while _start.size() < until:
		var i: int = _start.size()
		_start.append(GRATER_AT + Vector3(randf_range(-0.22, 0.26), _y * MarketThings.GRATER.y, 0.36))
		var a: float = randf() * TAU
		var r: float = sqrt(randf())
		var high: float = 0.42 * float(i) / float(COUNT) * (1.0 - r) * 1.3
		_pile.append(Vector3(-0.32 + cos(a) * r * 0.62, TOP + 0.02 + high, BOARD.z + 0.42 + sin(a) * r * 0.3))
		_fall.append(0.0)
		_turn.append(randf() * TAU)
		_bowl_at.append(Vector2.from_angle(randf() * TAU) * sqrt(randf()) * counter.bowl.wide() * 0.8)


func _put_away() -> void:
	phase = Phase.IN
	_in = -0.45
	stage.play(&"tok", -8.0, 1.0)
	for each: Array in [[_grater, Vector3(-3.6, 3.2, 1.0)], [_carrot, Vector3(3.6, 3.0, 1.5)]]:
		var node: Node3D = each[0]
		node.create_tween().tween_property(node, "position", node.position + (each[1] as Vector3), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	create_tween().tween_callback(look_at_bowl.bind(7.4)).set_delay(0.25)
	_board.create_tween().tween_property(_board, "position", BOARD + Vector3(0.0, -0.2, 3.6), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(1.35)


# --- Into the batter ---------------------------------------------------------------------------------

func _go_in(delta: float) -> void:
	_in += delta
	if _in > 0.0 and _in < 1.0:
		stage.audio.hold_loop(&"powder", 0.4, 0.8, 9.0)
	var under: float = clampf((_in - 1.15) / 1.1, 0.0, 1.0)
	_hum = 1.9 * smoothstep(0.0, 0.3, under) * (1.0 - 0.5 * under)
	counter.bowl.flavour(smoothstep(0.0, 1.0, under))
	counter.bowl.show_bits(smoothstep(0.0, 1.0, under))
	counter.bowl.stir(1.0, _hum, delta)
	for i in range(_bowl_at.size()):
		_bowl_at[i] = _bowl_at[i].rotated(_hum * delta * 0.72)
	if under > 0.0:
		stage.audio.hold_loop(&"trickle", 0.35, 0.6, 6.0)
	if _in > 2.6:
		phase = Phase.DONE
		_shreds.visible = false
		finish(1.0)


func _draw_shreds(delta: float) -> void:
	var many: MultiMesh = _shreds.multimesh
	many.visible_instance_count = _start.size()
	for i in range(_start.size()):
		_fall[i] = minf(_fall[i] + delta * 2.6, 1.0)
		var t: float = _fall[i]
		var at := Vector3(lerpf(_start[i].x, _pile[i].x, t), lerpf(_start[i].y, _pile[i].y, t * t), lerpf(_start[i].z, _pile[i].z, sqrt(t)))
		var small: float = 1.0
		if phase == Phase.IN and _in > 0.0:
			# Pushed off the board, one after another, in a low arc.
			var fly: float = clampf(_in * 2.4 - float(i) / float(COUNT) * 1.3, 0.0, 1.0)
			var goal := Vector3(_bowl_at[i].x, level() + 0.03, _bowl_at[i].y)
			at = at.lerp(goal, fly) + Vector3(0.0, 1.25 * sin(fly * PI), 0.0)
			small = 1.0 - smoothstep(0.0, 1.0, clampf((_in - 1.15) / 1.0 * 1.4 - 0.4 * fmod(float(i) * 0.618, 1.0), 0.0, 1.0))
			at.y -= 0.05 * (1.0 - small)
		var lie := Basis(Vector3.UP, _turn[i]) * Basis(Vector3.RIGHT, PI * 0.5 + 0.35 * sin(_turn[i] * 3.0) + 2.5 * (1.0 - t))
		many.set_instance_transform(i, Transform3D(lie.scaled(Vector3.ONE * maxf(small, 0.001)), at))
