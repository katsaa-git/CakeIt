class_name ScoopStation
extends MeasureStation
## Flour (or cocoa): push the copper cup into the tin and it comes up heaped.
## Sweep the knife across to level it, or tip it in as it is: a heaped cup
## makes a slightly denser cake, a level one a lighter crumb. Both are good.

enum Phase { COMING, SCOOP, LEVEL, GONE }

const BINS: int = 28
const DOME: float = 0.24
const BLADE: float = 0.09

var phase: Phase = Phase.COMING
var cup: Node3D
## How much of the heap is still on it, 0 to 1.
var heaped: float = 0.0

var _size: float = 1.0
var _mouth: Vector3
var _reach: float
var _load: float = 0.0
var _heap: MeshInstance3D
var _bed: MeshInstance3D
var _kept := PackedFloat32Array()
var _knife: Node3D
var _knife_x: float = 0.0
var _side: float = 1.0
## Where the hand was, and where it wants the knife.
var _hand_x: float = 0.0
var _knife_goal: float = 0.0
var _stream: PourStream
var _press_at := Vector2.ZERO
var _clicking: bool = false
var _dip: float = 0.0
var _last := Vector3.ZERO
var _rest: float = 0.0


func hint() -> String:
	return "Push the cup into the %s" % item.ingredient.display_name.to_lower()


func build() -> void:
	_reach = item.reach * 0.92
	_size = clampf(item.reach / 0.8, 0.62, 1.0)
	_mouth = counter.top.to_local((item.node.get_node("Mouth") as Node3D).global_position)
	cup = Pantry.measuring_cup()
	cup.scale = Vector3.ONE * _size
	# (The handle to the left, out of the way of the knife.)
	cup.rotation.y = PI
	counter.top.add_child(cup)
	counter.cup = cup
	cup.position = item.place + Vector3(0.4, 0.55, 1.3)
	var stuff: StandardMaterial3D = Materials.standard(item.ingredient.color, 0.97)
	_bed = Pantry.node(Pantry.heap(Pantry.CUP_R * 0.95, 0.012, 3.0), stuff, Vector3(0.0, -0.015, 0.0))
	_bed.visible = false
	cup.add_child(_bed)
	_heap = Pantry.node(null, stuff)
	cup.add_child(_heap)
	_kept.resize(BINS)
	_kept.fill(0.0)
	_knife = KitchenProps.butter_knife()
	_knife.visible = false
	counter.top.add_child(_knife)
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(item.ingredient.color, true, 0.05)


func begin() -> void:
	stage.look(_mouth + Vector3(0.75, -0.2, 0.3), 0.58, 6.9, -0.05)
	stage.play(&"swish", -15.0, 1.2)
	var lid := item.node.get_node_or_null("Stopper") as Node3D
	if lid != null:
		stage.play(&"tok", -8.0, 1.2)
		lid.create_tween().tween_property(lid, "position", Vector3(0.75, 0.1, 0.25), 0.3).set_trans(Tween.TRANS_SINE)
	item.node.create_tween().tween_property(item.node, "position", item.place, 0.2)
	var tween: Tween = create_tween()
	tween.tween_property(cup, "position", _mouth + Vector3(0.0, 0.75, 0.0), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: phase = Phase.SCOOP)


func press() -> void:
	_press_at = pointer()
	_clicking = true


func release() -> void:
	if phase == Phase.SCOOP and _load > 0.5:
		_come_up()
	elif phase == Phase.LEVEL and _clicking and _rest > 0.3:
		_tip()


func work(delta: float) -> void:
	if stage.pressed and _press_at.distance_to(pointer()) > 0.018:
		_clicking = false
	match phase:
		Phase.SCOOP:
			_scoop(delta)
		Phase.LEVEL:
			_level(delta)


# --- Into the tin -----------------------------------------------------------------------------

func _scoop(delta: float) -> void:
	var hand: Vector3 = on_level(_mouth.y) - _mouth
	var room: float = maxf(_reach - Pantry.CUP_R * _size, 0.06)
	var flat: Vector2 = Vector2(hand.x, hand.z).limit_length(room if stage.pressed or _dip > 0.2 else room + 0.5)
	_dip = lerpf(_dip, 1.0 if stage.pressed else 0.0, 1.0 - exp(-9.0 * delta))
	# Down, along and up again: the cup digs in with its lip.
	var goal: Vector3 = _mouth + Vector3(flat.x, lerpf(0.62, -0.12, _dip), flat.y)
	cup.position = cup.position.lerp(goal, 1.0 - exp(-15.0 * delta))
	cup.rotation = Vector3(0.75 * _dip * (1.0 - 0.7 * minf(_load, 1.0)), PI, 0.0)
	var moved: float = cup.position.distance_to(_last)
	_last = cup.position
	if stage.pressed and _dip > 0.6:
		if _load == 0.0:
			stage.begun()
			stage.juice.puff(counter.top.to_global(_mouth), item.ingredient.color, 8, 0.12)
		_load += delta * 1.5 + moved * 0.7
		stage.audio.hold_loop(&"powder", 0.55, 0.62, 9.0)
		_kept.fill(clampf(_load, 0.0, 1.0))
		_draw_heap(-1.0)
		if _load >= 1.15:
			_come_up()


func _come_up() -> void:
	phase = Phase.COMING
	_load = 1.0
	_kept.fill(1.0)
	_draw_heap(-1.0)
	var at: Vector3 = _mouth + Vector3(0.05, 0.62, 0.3)
	stage.play(&"pat", -11.0, 1.1)
	stage.look(at + Vector3(0.35, -0.1, 0.0), 0.5, 6.0, -0.03)
	var tween: Tween = create_tween()
	tween.tween_property(cup, "position", at, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(cup, "rotation", Vector3(0.0, PI, 0.0), 0.3)
	tween.tween_callback(func() -> void:
		phase = Phase.LEVEL
		_rest = 0.0
		# The knife waits on whichever side the hand is.
		_side = 1.0 if on_level(at.y).x > at.x else -1.0
		_knife_x = _side * Pantry.CUP_R * _size * 1.5
		_knife_goal = _knife_x
		_hand_x = on_level(at.y).x
		_knife.visible = true
		stage.hint_changed.emit("Sweep across to level it, or click to tip it in heaped"))


# --- Level --------------------------------------------------------------------------------------

func _level(delta: float) -> void:
	_rest += delta
	var r: float = Pantry.CUP_R * _size
	var at: Vector3 = cup.position
	# It goes as far as the hand goes, wherever the hand is: so a click without
	# a sweep leaves the heap alone. (The camera moving is not a sweep.)
	var hand: float = on_level(at.y).x
	if _rest > 0.45:
		_knife_goal = clampf(_knife_goal + hand - _hand_x, -r * 1.7, r * 1.7)
	_hand_x = hand
	var before: float = _knife_x
	_knife_x = lerpf(_knife_x, _knife_goal, 1.0 - exp(-20.0 * delta))
	_knife.position = at + Vector3(_knife_x, 0.004, 0.08)
	_knife.rotation = Vector3(0.0, 0.0, clampf((before - _knife_x) * 3.0, -0.3, 0.3))
	if _rest < 0.12:
		return
	var from: float = minf(before, _knife_x) - 0.03
	var to: float = maxf(before, _knife_x) + 0.03
	var took: bool = false
	for i in range(BINS):
		var x: float = lerpf(-r, r, (float(i) + 0.5) / float(BINS))
		if _kept[i] > 0.0 and x > from and x < to:
			_kept[i] = 0.0
			took = true
	if took:
		stage.begun()
		var way: float = signf(_knife_x - before)
		# What it pushes ahead falls back into the tin.
		_draw_heap(_knife_x / _size * way if way != 0.0 else -1.0, way)
		var edge: Vector3 = counter.top.to_global(at + Vector3(way * r * 1.05, 0.0, 0.1))
		_stream.flow(edge, Vector3(edge.x, counter.top.to_global(_mouth).y - 0.2, edge.z))
		stage.audio.hold_loop(&"scrape", 0.4, 1.25, 12.0)
	var left: float = 0.0
	for each in _kept:
		left += each
	heaped = left / float(BINS)
	if heaped <= 0.02 and absf(_knife_x) > r * 1.02:
		_draw_heap(-1.0)
		_tip()


## The heap on the cup, with what the knife has not reached yet. `ridge` is
## the little wave before the blade.
func _draw_heap(ridge: float, way: float = 0.0) -> void:
	_bed.visible = _load > 0.12
	_bed.position.y = lerpf(-0.3, -0.015, clampf(_load * 1.4, 0.0, 1.0))
	var any: bool = false
	for each in _kept:
		any = any or each > 0.0
	_heap.visible = any
	if not any:
		return
	var out := MeshArrays.new()
	var r: float = Pantry.CUP_R * 0.985
	# (The cup is turned round: its own x runs the other way.)
	DecorationBuilder.add_surface(out, 12, 44, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var reach: float = (1.0 - v) * r
		var x: float = cos(a) * reach
		var spot: float = clampf((-x / r * 0.5 + 0.5) * float(BINS) - 0.5, 0.0, float(BINS - 1))
		var i: int = int(spot)
		var amount: float = lerpf(_kept[i], _kept[mini(i + 1, BINS - 1)], spot - float(i))
		var y: float = DOME * (1.0 - pow(reach / r, 2.2)) * (1.0 + 0.13 * sin(a * 3.0 + 1.0) * reach / r + 0.08 * sin(a * 7.0) * reach / r)
		var wave: float = 0.0
		if way != 0.0:
			var ahead: float = (-x - ridge * way) * way
			wave = 0.1 * exp(-pow((ahead - 0.07) / 0.06, 2.0)) * (1.0 - pow(reach / r, 4.0))
		return Vector3(x, 0.002 + y * amount + wave * minf(amount * 3.0, 1.0), sin(a) * reach),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	_heap.mesh = out.to_mesh()


# --- Into the bowl --------------------------------------------------------------------------------

func _tip() -> void:
	phase = Phase.GONE
	stage.begun()
	stage.notes["dense"] = heaped
	var away: Tween = _knife.create_tween()
	away.tween_property(_knife, "position", _knife.position + Vector3(_side * 0.6, 1.8, 0.8), 0.26).set_ease(Tween.EASE_IN)
	away.tween_callback(_knife.queue_free)
	stage.look(Vector3(-0.7, 0.95, 0.0), 0.52, 8.6)
	var pour: Callable = counter.bowl.pour_in(item.ingredient)
	pour.call(0.0)
	var from: Vector3 = cup.position
	var over := Vector3(-0.62, MixingBowl.TALL + 0.85, -0.3)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void: cup.position = from.lerp(over, t) + Vector3(0.0, sin(t * PI) * 0.35, 0.0), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE)
	tween.tween_property(cup, "rotation:x", 1.5, 0.18).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_heap.visible = false
		stage.play(&"pat", -9.0, 0.8))
	tween.tween_method(func(t: float) -> void:
		cup.rotation.x = 1.5 + 0.7 * t
		_bed.position.y = lerpf(-0.03, -0.4, t)
		pour.call(t)
		var lip: Vector3 = counter.top.to_global(cup.position + Vector3(0.0, -0.1, 0.3))
		_stream.flow(lip, Vector3(lip.x, counter.top.global_position.y + counter.bowl.level() + 0.1, lip.z))
		stage.audio.hold_loop(&"powder", 0.7, 1.0 - 0.25 * t, 9.0), 0.0, 1.0, 0.42)
	tween.tween_callback(func() -> void:
		_bed.visible = false
		stage.juice.puff(counter.bowl.global_position + Vector3(-0.4, 0.85, 0.3), item.ingredient.color, 16, 0.14)
		var lid := item.node.get_node_or_null("Stopper") as Node3D
		if lid != null:
			lid.create_tween().tween_property(lid, "position", Vector3(0.0, 0.94, 0.0), 0.3).set_trans(Tween.TRANS_SINE)
		item.taken = false
		finish(1.0 - 0.12 * heaped))
	# The empty cup lies down beside the tin.
	tween.tween_property(cup, "rotation", Vector3(0.0, PI * 0.8, 0.0), 0.2)
	tween.tween_property(cup, "position", Vector3(KitchenCounter.CUP.x, Pantry.CUP_DEEP * _size, KitchenCounter.CUP.z), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(stage.play.bind(&"tock", -12.0, 1.3))
