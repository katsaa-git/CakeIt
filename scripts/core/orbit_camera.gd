class_name OrbitCamera
extends Camera3D
## A camera that orbits the cake. Input is fed in by the tool controller
## (right-drag orbits, wheel zooms, middle-drag pans up and down). Every move
## eases toward its goal so the view always glides instead of snapping.
##
## Also owns the depth-of-field focus (always on the cake) and a small
## spring "nudge" used for satisfying feedback on big actions.

const MIN_DISTANCE: float = 3.0
const MAX_DISTANCE: float = 13.0
const MIN_PITCH: float = 0.05
## Straight down: a flat, true view of the top for careful decorating.
const MAX_PITCH: float = PI * 0.5
## Photo mode allows getting closer and looking from lower.
const PHOTO_MIN_DISTANCE: float = 1.2
const PHOTO_MIN_PITCH: float = -0.15
## How far round the cake the camera may swing either side of the front. The
## turntable turns the cake itself, so the set behind always looks composed.
const YAW_LIMIT: float = 1.15
const PHOTO_YAW_LIMIT: float = 1.5
const ORBIT_SPEED: float = 0.0055
const SMOOTHING: float = 14.0
## Without a shelf (photo mode) the cake sits just a touch above the middle.
const MIN_LIFT: float = 0.045

## Where the camera looks, and where that point is gliding to.
var target := Vector3(0.0, 1.5, 0.0)
var target_goal := Vector3(0.0, 1.5, 0.0)
var yaw: float = 0.0
var pitch: float = 0.42
var distance: float = 7.0
var yaw_goal: float = 0.0
var pitch_goal: float = 0.42
var distance_goal: float = 7.0
## Extra vertical offset from middle-drag panning.
var pan_goal: float = 0.0
var pan: float = 0.0
var photo_mode: bool = false
## How far up the screen the cake sits, as a part of the screen's height: the
## shelf covers the bottom, so the middle of what is left is higher up.
var lift_goal: float = MIN_LIFT
var lift: float = MIN_LIFT
## The tilt to go back to when the top view is switched off again.
var _pitch_before_top: float = 0.42
## Where depth of field focuses (world space). Set by whoever knows best.
var focus_point := Vector3(0.0, 1.5, 0.0)

var dof: CameraAttributesPractical

var _nudge := Vector3.ZERO
var _nudge_velocity := Vector3.ZERO


func _ready() -> void:
	fov = 34.0
	cull_mask &= ~StudioLighting.REFLECTED_LAYER
	near = 0.05
	far = 300.0
	dof = CameraAttributesPractical.new()
	dof.dof_blur_far_enabled = true
	dof.dof_blur_near_enabled = true
	dof.dof_blur_amount = 0.11
	dof.auto_exposure_enabled = false
	attributes = dof
	_apply()


## Is where it was going at once (behind a closed curtain).
func jump() -> void:
	yaw = yaw_goal
	pitch = pitch_goal
	distance = distance_goal
	pan = pan_goal
	lift = lift_goal
	target = target_goal


func orbit(relative: Vector2) -> void:
	var yaw_limit: float = PHOTO_YAW_LIMIT if photo_mode else YAW_LIMIT
	yaw_goal = clampf(yaw_goal - relative.x * ORBIT_SPEED, -yaw_limit, yaw_limit)
	var min_pitch: float = PHOTO_MIN_PITCH if photo_mode else MIN_PITCH
	pitch_goal = clampf(pitch_goal + relative.y * ORBIT_SPEED, min_pitch, MAX_PITCH)


## True when looking (or gliding to look) straight down on the cake.
func is_top_view() -> bool:
	return pitch_goal > MAX_PITCH - 0.02


## Glides to a view straight down on the cake, and back again.
func toggle_top_view() -> void:
	if is_top_view():
		pitch_goal = _pitch_before_top
	else:
		_pitch_before_top = pitch_goal
		pitch_goal = MAX_PITCH


func zoom(steps: float) -> void:
	var min_distance: float = PHOTO_MIN_DISTANCE if photo_mode else MIN_DISTANCE
	distance_goal = clampf(distance_goal * pow(0.9, steps), min_distance, MAX_DISTANCE)


func pan_vertical(relative_y: float) -> void:
	pan_goal = clampf(pan_goal + relative_y * 0.004 * distance / 7.0, -1.5, 2.5)


## A small shove that springs back, e.g. when a tier lands. `strength` ~0.1.
func nudge(direction: Vector3, strength: float) -> void:
	_nudge_velocity += direction.normalized() * strength * 6.0


func set_photo_mode(enabled: bool) -> void:
	photo_mode = enabled
	if not enabled:
		distance_goal = clampf(distance_goal, MIN_DISTANCE, MAX_DISTANCE)
		yaw_goal = clampf(yaw_goal, -YAW_LIMIT, YAW_LIMIT)
		pitch_goal = clampf(pitch_goal, MIN_PITCH, MAX_PITCH)


func _process(delta: float) -> void:
	var k: float = 1.0 - exp(-SMOOTHING * delta)
	yaw = lerpf(yaw, yaw_goal, k)
	pitch = lerpf(pitch, pitch_goal, k)
	distance = lerpf(distance, distance_goal, 1.0 - exp(-10.0 * delta))
	pan = lerpf(pan, pan_goal, k)
	lift = lerpf(lift, MIN_LIFT if photo_mode else lift_goal, 1.0 - exp(-6.0 * delta))
	target = target.lerp(target_goal, 1.0 - exp(-5.0 * delta))
	# Critically damped spring back to rest.
	var stiffness: float = 120.0
	var damping: float = 2.0 * sqrt(stiffness)
	# In small steps: after one long frame a single big step overshoots, and
	# the camera would fly off.
	var left: float = minf(delta, 0.5)
	while left > 0.0:
		var step: float = minf(left, 0.02)
		_nudge_velocity += (-_nudge * stiffness - _nudge_velocity * damping) * step
		_nudge += _nudge_velocity * step
		left -= step
	_apply()
	_update_focus()


func _apply() -> void:
	var look_at_point: Vector3 = target + Vector3(0.0, pan, 0.0)
	var offset := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * distance
	position = look_at_point + offset + _nudge
	# Straight down has no "up" for look_at, so the turn comes from the angles;
	# the nudge only tips the view a little.
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	if _nudge.length_squared() > 1e-10:
		var toward: Vector3 = (look_at_point + _nudge * 0.5 - position).normalized()
		basis = Basis(Quaternion(-basis.z, toward)) * basis
	position -= basis.y * lift * 2.0 * tan(deg_to_rad(fov) * 0.5) * distance


func _update_focus() -> void:
	if dof == null:
		return
	var focus_distance: float = global_position.distance_to(focus_point)
	# Sharp around the cake, gently soft in front of and behind it.
	dof.dof_blur_far_distance = focus_distance + 1.8
	dof.dof_blur_far_transition = 4.0
	dof.dof_blur_near_distance = maxf(focus_distance - 2.8, 0.3)
	dof.dof_blur_near_transition = 1.2
