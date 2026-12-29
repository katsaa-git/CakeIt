class_name ButterStation
extends MeasureStation
## Butter: somebody has tied a red string round it where to cut. Move the
## knife there and click. Close to the string the knife is drawn to it; further
## off it only presses a dent and says which way to go.

const ZONE: float = 0.075
const PULL: float = 0.05

var _knife: Node3D
var _left: MeshInstance3D
var _slice: MeshInstance3D
var _whole: MeshInstance3D
var _string: Node3D
## Where the knife is, as the part of the block to its right (the slice).
var _part: float = 0.12
var _down: float = 0.0
var _lift: float = 1.6
var _cutting: bool = false
var _tries: int = 0


## (The dish's own space: the butter lies along its x.)
func build() -> void:
	var dish: Node3D = item.node
	var size: Vector3 = KitchenProps.BLOCK
	var butter: StandardMaterial3D = KitchenProps.butter_material()
	_whole = dish.get_node("Butter")
	_left = Pantry.node(KitchenProps.butter_piece(1.0 - item.mark), butter, _middle(item.mark, 1.0))
	_slice = Pantry.node(KitchenProps.butter_piece(item.mark), butter, _middle(0.0, item.mark))
	for piece in [_left, _slice]:
		piece.visible = false
		dish.add_child(piece)
	_string = Node3D.new()
	_string.position = Vector3(_x(item.mark), Pantry.BUTTER_AT.y, 0.0)
	dish.add_child(_string)
	var out := MeshArrays.new()
	var half: float = size.z * 0.5 + 0.012
	var high: float = size.y + 0.012
	Pantry.add_curve(out, [Vector3(0.0, 0.0, half), Vector3(0.006, high * 0.5, half), Vector3(0.0, high - 0.03, half), Vector3(0.0, high, half - 0.03), Vector3(-0.004, high, 0.0), Vector3(0.0, high, -half + 0.03), Vector3(0.0, high - 0.03, -half), Vector3(0.0, 0.0, -half)], [0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014], 7)
	# A bow on top.
	for side: float in [-1.0, 1.0]:
		Pantry.add_curve(out, [Vector3(0.0, high, 0.12), Vector3(side * 0.12, high + 0.07, 0.07), Vector3(side * 0.2, high + 0.05, 0.13), Vector3(side * 0.13, high + 0.015, 0.18), Vector3(0.0, high + 0.01, 0.12)], [0.011, 0.012, 0.012, 0.012, 0.011], 6)
		Pantry.add_curve(out, [Vector3(0.0, high + 0.01, 0.12), Vector3(side * 0.07, high + 0.012, 0.22), Vector3(side * 0.1, high - 0.03, half + 0.01), Vector3(side * 0.12, high - 0.13, half + 0.012)], [0.011, 0.011, 0.011, 0.008], 6)
	_string.add_child(Pantry.node(out.to_mesh(), Materials.standard(Color(0.68, 0.2, 0.16), 0.9)))
	_string.scale = Vector3(1.0, 1.0, 1.0)
	_knife = KitchenProps.butter_knife()
	dish.add_child(_knife)
	_place_knife()


## The x of a cut that leaves `part` of the block to its right.
func _x(part: float) -> float:
	return Pantry.BUTTER_AT.x + KitchenProps.BLOCK.x * (0.5 - part)


## The middle of the piece between two cuts.
func _middle(from: float, to: float) -> Vector3:
	return Vector3(_x((from + to) * 0.5), Pantry.BUTTER_AT.y + KitchenProps.BLOCK.y * 0.5, 0.0)


func hint() -> String:
	return "Bring the knife to the string and click"


func begin() -> void:
	stage.look(Vector3(2.4, 0.8, 0.4), 0.5, 7.0, 0.05)
	stage.play(&"swish", -16.0, 1.3)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(item.node, "position", item.place, 0.3)
	tween.tween_property(item.node, "rotation", Vector3.ZERO, 0.3)
	tween.tween_property(self, "_lift", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func work(delta: float) -> void:
	if _cutting:
		return
	var at: float = item.node.to_local(stage.on_wall(item.place.z + 0.28)).x - Pantry.BUTTER_AT.x
	var goal: float = clampf(0.5 - at / KitchenProps.BLOCK.x, 0.04, 0.96)
	# Close to the string it is drawn in.
	if absf(goal - item.mark) < PULL:
		goal = lerpf(goal, item.mark, 0.65)
	_part = lerpf(_part, goal, 1.0 - exp(-14.0 * delta))
	_place_knife()


func _place_knife() -> void:
	var over: float = Pantry.BUTTER_AT.y + KitchenProps.BLOCK.y + 0.14 + _lift
	_knife.position = Vector3(_x(_part), lerpf(over, Pantry.BUTTER_AT.y, _down), 0.04)
	_knife.rotation = Vector3(-0.12 * (1.0 - _down), 0.0, 0.0)


func press() -> void:
	if _cutting or _lift > 0.4:
		return
	stage.begun()
	var off: float = _part - item.mark
	if absf(off) <= ZONE:
		_cut(1.0 - 0.3 * absf(off) / ZONE - 0.1 * float(mini(_tries, 3)))
		return
	# Not there yet: a dent, and which way to go.
	_cutting = true
	_tries += 1
	stage.play(&"pat", -10.0, 1.2)
	var dent: Tween = create_tween()
	dent.tween_method(_press_down, 0.0, 0.32, 0.09)
	dent.tween_method(_press_down, 0.32, 0.0, 0.16)
	dent.tween_callback(func() -> void: _cutting = false)
	stage.hint_changed.emit("A bit more butter than that" if off < 0.0 else "A bit less butter than that")


func _press_down(t: float) -> void:
	_down = t
	_place_knife()


func _cut(care: float) -> void:
	_cutting = true
	_part = item.mark
	stage.play(&"squish", -8.0, 1.15)
	# The string slips off to the side.
	var slip: Tween = _string.create_tween()
	slip.tween_property(_string, "position:y", _string.position.y + 0.22, 0.12)
	slip.parallel().tween_property(_string, "scale", Vector3(1.0, 0.2, 1.0), 0.2)
	slip.tween_callback(_string.queue_free)
	var tween: Tween = create_tween()
	# (Cold butter: it gives slowly, then all at once.)
	tween.tween_method(_press_down, 0.2, 0.75, 0.24).set_trans(Tween.TRANS_SINE)
	tween.tween_method(_press_down, 0.75, 1.0, 0.07).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"tock", -8.0, 0.9)
		_whole.visible = false
		_left.visible = true
		_slice.visible = true)
	tween.tween_property(_slice, "position:x", _slice.position.x + 0.09, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_slice, "rotation:z", -0.07, 0.15)
	# Carried over on the flat of the knife.
	tween.tween_callback(_carry.bind(care))


func _carry(care: float) -> void:
	_knife.visible = false
	_slice.reparent(counter.top)
	stage.look(Vector3(0.7, 0.85, 0.0), 0.52, 8.6)
	var from: Vector3 = _slice.position
	var over := Vector3(0.45, MixingBowl.TALL + 0.75, 0.15)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		_slice.position = from.lerp(over, t) + Vector3(0.0, sin(t * PI) * 0.45, 0.0)
		_slice.rotation = Vector3(0.0, 0.4 * t, 0.35 * t), 0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: counter.bowl.drop_in(_slice, true, 1.0))
	tween.tween_interval(0.27)
	tween.tween_callback(func() -> void:
		stage.play(&"pat", -3.0, 0.9)
		counter.put_back(item, 0.3)
		finish(care))
