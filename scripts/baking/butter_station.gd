class_name ButterStation
extends MeasureStation
## Butter: move the knife along the block to the heart, and click to cut. The
## knife is drawn to the mark when it is close; further off it only presses a
## dent and says which way to go. The slice then hops onto the scale.

const ZONE: float = 0.075
const PULL: float = 0.05
const ON_BOARD: float = 0.14

var _knife: Node3D
var _left: MeshInstance3D
var _slice: MeshInstance3D
var _scale: Node3D
var _marker: Node3D
## Where the knife is, as the part of the block to its right (the slice).
var _part: float = 0.12
var _down: float = 0.0
var _lift: float = 1.2
var _cutting: bool = false
var _time: float = 0.0


func build() -> void:
	glass.visible = false
	_scale = KitchenProps.kitchen_scale()
	_scale.position = BACK + Vector3(0.0, 0.0, -0.1)
	add_child(_scale)
	_needle(0.0)
	var board: Node3D = KitchenProps.butter_board()
	board.position = FRONT
	add_child(board)
	var size: Vector3 = KitchenProps.BLOCK
	var butter: StandardMaterial3D = KitchenProps.butter_material()
	_left = KitchenProps.node(KitchenProps.butter_piece(1.0 - glass.mark), butter, _middle(glass.mark, 1.0))
	_slice = KitchenProps.node(KitchenProps.butter_piece(glass.mark), butter, _middle(0.0, glass.mark))
	add_child(_left)
	add_child(_slice)
	# Until it is cut the seam must not show: one whole block lies over both.
	var whole := KitchenProps.node(BakeProps.rounded_box(size + Vector3.ONE * 0.006, 0.033), butter, _middle(0.0, 1.0))
	whole.name = "Whole"
	add_child(whole)
	_left.visible = false
	_slice.visible = false
	# Marks pressed along the top edge, every tenth, and the heart to cut at.
	var lines := MeshArrays.new()
	for k in range(1, 10):
		var x: float = _x(float(k) / 10.0)
		var long: float = 0.2 if k % 5 == 0 else 0.11
		DecorationBuilder.add_tube(lines, PackedVector3Array([Vector3(x, ON_BOARD + size.y - 0.05, FRONT.z + size.z * 0.5 + 0.004), Vector3(x, ON_BOARD + size.y - 0.05 - long, FRONT.z + size.z * 0.5 + 0.004)]), PackedFloat32Array([0.007, 0.007]), Color.WHITE, 6)
	var ink := KitchenProps.node(lines.to_mesh(), Materials.standard(Color(0.8, 0.55, 0.3), 0.6))
	ink.name = "Marks"
	add_child(ink)
	_marker = Node3D.new()
	_marker.position = Vector3(_x(glass.mark), ON_BOARD, FRONT.z)
	add_child(_marker)
	var rose: StandardMaterial3D = Materials.standard(UiTheme.ACCENT, 0.5)
	_marker.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.024, size.y - 0.06, 0.012), 0.005), rose, Vector3(0.0, size.y * 0.5, size.z * 0.5 + 0.006)))
	_marker.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.024, 0.012, size.z - 0.06), 0.005), rose, Vector3(0.0, size.y + 0.004, 0.0)))
	var little := KitchenProps.heart(0.09, UiTheme.ACCENT, 0.05)
	little.name = "Heart"
	little.position = Vector3(0.0, size.y * 0.42, size.z * 0.5 + 0.01)
	_marker.add_child(little)
	_marker.visible = false
	_knife = KitchenProps.butter_knife()
	_knife.visible = false
	add_child(_knife)


## The x of a cut that leaves `part` of the block to its right.
func _x(part: float) -> float:
	return KitchenProps.BLOCK.x * (0.5 - part)


## The middle of the piece between two cuts.
func _middle(from: float, to: float) -> Vector3:
	return Vector3(_x((from + to) * 0.5), ON_BOARD + KitchenProps.BLOCK.y * 0.5, FRONT.z)


func hint() -> String:
	return "Slide the knife to the heart, then click to cut the butter"


func begin() -> void:
	super.begin()
	_knife.visible = true
	_marker.visible = true
	_lift = 1.2
	create_tween().tween_property(self, "_lift", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not active or _cutting:
		return
	_time += delta
	(_marker.get_node("Heart") as Node3D).scale = Vector3.ONE * (1.0 + 0.12 * sin(_time * 4.0))


func work(delta: float) -> void:
	if _cutting:
		return
	var at: float = to_local(stage.on_wall(FRONT.z + 0.28)).x
	var goal: float = clampf(0.5 - at / KitchenProps.BLOCK.x, 0.04, 0.96)
	# Close to the heart it is drawn in.
	if absf(goal - glass.mark) < PULL:
		goal = lerpf(goal, glass.mark, 0.65)
	_part = lerpf(_part, goal, 1.0 - exp(-14.0 * delta))
	_place_knife()


func _place_knife() -> void:
	var over: float = ON_BOARD + KitchenProps.BLOCK.y + 0.1 + _lift
	_knife.position = Vector3(_x(_part), lerpf(over, ON_BOARD, _down), FRONT.z + 0.04)
	_knife.rotation = Vector3(-0.1 * (1.0 - _down), 0.0, 0.0)


func press() -> void:
	if _cutting or _lift > 0.3:
		return
	stage.begun()
	var off: float = _part - glass.mark
	if absf(off) > ZONE:
		# Not there yet: a dent, a wobble, and which way to go.
		_cutting = true
		stage.play(&"pat", -10.0, 1.2)
		var dent: Tween = create_tween()
		dent.tween_method(_press_down, 0.0, 0.2, 0.09)
		dent.tween_method(_press_down, 0.2, 0.0, 0.16)
		dent.tween_callback(func() -> void: _cutting = false)
		stage.hint_changed.emit("A little more butter: move the knife left" if off < 0.0 else "A little less butter: move the knife right")
		return
	_cut(1.0 - 0.4 * absf(off) / ZONE)


func _press_down(t: float) -> void:
	_down = t
	_place_knife()


func _cut(care: float) -> void:
	_cutting = true
	_part = glass.mark
	stage.play(&"squish", -7.0, 1.15)
	var tween: Tween = create_tween()
	tween.tween_method(_press_down, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"tock", -8.0, 0.9)
		get_node("Whole").queue_free()
		get_node("Marks").queue_free()
		_marker.visible = false
		_left.visible = true
		_slice.visible = true)
	# The slice leans away from the knife.
	tween.tween_property(_slice, "position:x", _slice.position.x + 0.09, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_slice, "rotation:z", -0.07, 0.16)
	tween.tween_property(_knife, "position:y", 3.4, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var pan: Vector3 = _scale.position + Vector3(0.0, 1.07 + KitchenProps.BLOCK.y * 0.5, 0.0)
	var start := Vector3(_slice.position.x + 0.09, _slice.position.y, _slice.position.z)
	tween.parallel().tween_method(func(t: float) -> void:
		_slice.position = start.lerp(pan, t) + Vector3(0.0, sin(t * PI) * 0.75, 0.0)
		_slice.rotation = Vector3(-t * TAU, 0.3 * t, -0.07 * (1.0 - t)), 0.0, 1.0, 0.42)
	tween.tween_callback(func() -> void:
		stage.play(&"pat", -4.0)
		_knife.visible = false
		var tray := _scale.get_node("Pan") as Node3D
		var bounce: Tween = create_tween()
		bounce.tween_property(tray, "position:y", 0.97, 0.07)
		bounce.tween_property(tray, "position:y", 1.02, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# The needle swings past the heart and comes to rest on it.
		create_tween().tween_method(_needle, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	tween.tween_interval(0.3)
	tween.tween_callback(func() -> void: finish(care))


func _needle(t: float) -> void:
	(_scale.find_child("Needle", true, false) as Node3D).rotation.z = -PI * 0.5 * t


func finish(care: float) -> void:
	super.finish(care)
	stage.juice.hearts(_scale.global_position + Vector3(0.0, 1.6, 0.5), 4)
