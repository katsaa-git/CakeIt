class_name Turntable
extends Node3D
## The cake stand. Its plate spins (carrying the cake) with gentle inertia
## and friction, so the player can flick it and pipe a smooth line around the
## side while it turns.
##
## Ways to spin:
##  - grab the plate's rim (or anywhere with Space held) and drag: the plate
##    sticks under the cursor, and keeps turning when released with a flick;
##  - hold A / D for a smooth motorised turn;
##  - toggle the slow auto-spin.

signal grab_started
signal grab_ended(speed: float)

const STAND_HEIGHT: float = 0.8
const PLATE_THICKNESS: float = 0.12
const PLATE_RADIUS: float = 2.25
## The rim zone you can grab, measured in from the plate edge.
const RIM_WIDTH: float = 0.5
## How quickly a free spin slows down (higher stops sooner).
const FRICTION: float = 0.9
const MAX_SPEED: float = 9.0
const KEY_SPEED: float = 1.6
const KEY_ACCEL: float = 5.0
const AUTO_SPEED: float = 0.55

## Rotation of the plate, radians (unbounded).
var angle: float = 0.0
## Radians per second.
var velocity: float = 0.0
var auto_spin: bool = false
## -1, 0 or 1 while A / D are held.
var key_direction: float = 0.0

var spin_root: Node3D
var plate_material: ShaderMaterial

var _pedestal: MeshInstance3D
var _plate: MeshInstance3D
var _settle: Tween

var _grabbing: bool = false
var _grab_offset: float = 0.0
var _grab_mode_drag: bool = false
var _grab_last_x: float = 0.0
var _grab_target: float = 0.0
var _history: Array[Vector2] = []
var _hover_rim: bool = false
var _rim_glow: float = 0.0


func _ready() -> void:
	name = "Turntable"
	spin_root = Node3D.new()
	spin_root.name = "SpinRoot"
	spin_root.position.y = top_height()
	add_child(spin_root)
	_pedestal = MeshInstance3D.new()
	_pedestal.name = "Pedestal"
	add_child(_pedestal)
	_plate = MeshInstance3D.new()
	_plate.name = "Plate"
	spin_root.add_child(_plate)
	set_stand(Content.stand(CakeModel.DEFAULT_STAND))


## Puts the cake on another stand.
func set_stand(stand: StandDefinition, animate: bool = false) -> void:
	_pedestal.mesh = StandBuilder.pedestal(stand)
	_pedestal.material_override = StandBuilder.material(stand.foot_surface)
	_plate.mesh = StandBuilder.plate(stand)
	plate_material = StandBuilder.material(stand.plate_surface)
	_plate.material_override = plate_material
	if _settle != null:
		_settle.kill()
	_pedestal.scale = Vector3.ONE
	_plate.scale = Vector3.ONE
	if not animate or not is_inside_tree():
		return
	# Set down with a soft bump. (Only sideways: the cake must not sink in.)
	_pedestal.scale = Vector3(0.86, 1.0, 0.86)
	_plate.scale = Vector3(0.95, 1.0, 0.95)
	_settle = create_tween().set_parallel().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_settle.tween_property(_pedestal, "scale", Vector3.ONE, 0.6)
	_settle.tween_property(_plate, "scale", Vector3.ONE, 0.5)


func top_height() -> float:
	return STAND_HEIGHT + PLATE_THICKNESS


func is_grabbing() -> bool:
	return _grabbing


func is_moving() -> bool:
	return absf(velocity) > 0.02 or _grabbing


## True if the cake-frame point (on the plate's top plane) is in the rim zone.
func is_rim_point(cake_point: Vector3, cake_radius: float) -> bool:
	var r: float = Vector2(cake_point.x, cake_point.z).length()
	var inner: float = maxf(PLATE_RADIUS - RIM_WIDTH, cake_radius + 0.12)
	return r >= inner and r <= PLATE_RADIUS + 0.12


func set_rim_hover(hover: bool) -> void:
	_hover_rim = hover


## Starts dragging the plate. `world_point` is where the cursor meets the
## plate plane (world space); pass null to spin with sideways mouse motion.
func begin_grab(world_point: Variant, mouse_x: float) -> void:
	_grabbing = true
	_history.clear()
	velocity = 0.0
	_grab_target = angle
	if world_point == null:
		_grab_mode_drag = true
		_grab_last_x = mouse_x
	else:
		_grab_mode_drag = false
		_grab_offset = _world_angle(world_point) + angle
	grab_started.emit()


func update_grab(world_point: Variant, mouse_x: float) -> void:
	if not _grabbing:
		return
	if _grab_mode_drag or world_point == null:
		_grab_target -= (mouse_x - _grab_last_x) * 0.008
		_grab_last_x = mouse_x
	else:
		var wanted: float = _grab_offset - _world_angle(world_point)
		# Unwrap so crossing the +-PI seam does not jump.
		_grab_target += wrapf(wanted - _grab_target, -PI, PI)


## Grabs the plate by an angle in the world's top-down view (radians, same
## convention as atan2(z, x)). Used by the on-screen turntable ring.
func begin_grab_angle(pointer_angle: float) -> void:
	_grabbing = true
	_grab_mode_drag = false
	_history.clear()
	velocity = 0.0
	_grab_target = angle
	_grab_offset = pointer_angle + angle
	grab_started.emit()


func update_grab_angle(pointer_angle: float) -> void:
	if not _grabbing:
		return
	var wanted: float = _grab_offset - pointer_angle
	_grab_target += wrapf(wanted - _grab_target, -PI, PI)


func end_grab() -> void:
	if not _grabbing:
		return
	_grabbing = false
	velocity = clampf(_flick_speed(), -MAX_SPEED, MAX_SPEED)
	if absf(velocity) < 0.15:
		velocity = 0.0
	grab_ended.emit(velocity)


## Instantly stop (e.g. when the player starts a precise action).
func stop() -> void:
	velocity = 0.0


func _process(delta: float) -> void:
	if _grabbing:
		# Follow the cursor closely but not rigidly: smooths mouse jitter.
		var previous: float = angle
		angle = lerpf(angle, _grab_target, 1.0 - exp(-28.0 * delta))
		var now: float = Time.get_ticks_msec() / 1000.0
		_history.append(Vector2(now, angle))
		while _history.size() > 2 and now - _history[0].x > 0.1:
			_history.pop_front()
		velocity = (angle - previous) / maxf(delta, 0.0001)
	elif key_direction != 0.0:
		velocity = move_toward(velocity, key_direction * KEY_SPEED, KEY_ACCEL * delta)
		angle += velocity * delta
	elif auto_spin:
		velocity = move_toward(velocity, AUTO_SPEED, 1.2 * delta)
		angle += velocity * delta
	else:
		velocity *= exp(-FRICTION * delta)
		if absf(velocity) < 0.02:
			velocity = 0.0
		angle += velocity * delta
	spin_root.rotation.y = angle

	var glow_goal: float = 1.0 if (_hover_rim or _grabbing) else 0.0
	_rim_glow = move_toward(_rim_glow, glow_goal, delta * 5.0)
	plate_material.set_shader_parameter("glow", _rim_glow * 0.12)


func _flick_speed() -> float:
	if _history.size() < 2:
		return 0.0
	var first: Vector2 = _history[0]
	var last: Vector2 = _history[_history.size() - 1]
	var dt: float = last.x - first.x
	if dt < 0.012:
		return 0.0
	return (last.y - first.y) / dt


## Angle of a world point around the stand's axis, as seen from above.
func _world_angle(world_point: Vector3) -> float:
	var local: Vector3 = world_point - global_position
	return atan2(local.z, local.x)
