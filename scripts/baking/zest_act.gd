extends SignatureAct
## Zest: hold the lemon down and rub it to and fro along the fine grater that
## lies across the bowl. Yellow curls snow onto the batter, and the lemon
## turns pale.

const HIGH: float = 1.32
## How far it has to be rubbed, and how fast is brisk (units a second).
const FAR: float = 11.0
const BRISK: float = 5.0

var left: float = 1.0

var _rasp: Node3D
var _lemon: MeshInstance3D
var _snow: CPUParticles3D
var _before: float = 0.0
var _x: float = 0.0
var _z: float = 0.0
var _down: float = 0.0
var _turned: float = 0.0
var _way: float = 0.0
var _since: float = 0.0
var _ready_to_rub: bool = false
var _scale: float = 1.0


func hint() -> String:
	return "Hold the lemon down and rub it to and fro"


func build() -> void:
	_rasp = MarketThings.rasp()
	_rasp.position = Vector3(5.0, 2.6, 0.2)
	_rasp.rotation = Vector3(0.12, 0.06, 0.0)
	add_child(_rasp)
	_snow = CPUParticles3D.new()
	_snow.amount = 90
	_snow.lifetime = 0.5
	_snow.emitting = false
	_snow.local_coords = false
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(0.2, 0.01, 0.16)
	_snow.direction = Vector3.DOWN
	_snow.spread = 25.0
	_snow.initial_velocity_min = 0.1
	_snow.initial_velocity_max = 0.4
	_snow.gravity = Vector3(0.0, -4.5, 0.0)
	_snow.angle_max = 180.0
	var curl := BoxMesh.new()
	curl.size = Vector3(0.012, 0.012, 0.055)
	_snow.mesh = curl
	_snow.particle_flag_rotate_y = true
	_snow.material_override = Materials.standard(item.ingredient.color, 0.8)
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)
	counter.bowl.expect_topping(item.ingredient.color, 1.0)


func begin() -> void:
	look_at_bowl(6.6)
	_rasp.create_tween().tween_property(_rasp, "position", Vector3(0.0, HIGH, -0.05), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lemon = item.node.get_node("Lemon0") as MeshInstance3D
	_lemon.reparent(self)
	stage.play(&"swish", -15.0, 1.3)
	var from: Transform3D = _lemon.transform
	var tween: Tween = create_tween()
	tween.tween_interval(0.15)
	tween.tween_method(func(t: float) -> void:
		_lemon.position = from.origin.lerp(Vector3(0.0, HIGH + 0.75, -0.05), t) + Vector3(0.0, 0.5 * sin(t * PI), 0.0)
		_lemon.quaternion = from.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, t), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_ready_to_rub = true
		_before = on_level(HIGH).x)


func press() -> void:
	stage.begun()


func work(delta: float) -> void:
	if left > 0.0 and _ready_to_rub:
		_rub(delta)
	elif left <= 0.0:
		_since += delta
		if _since > 1.35:
			_since = -100.0
			finish(1.0)
	var gone: float = 1.0 - left
	counter.bowl.flavour(smoothstep(0.0, 1.0, gone * 0.7 if left > 0.0 else minf(0.7 + _since, 1.0) if _since >= 0.0 else 1.0))
	counter.bowl.take_in(1.0 - exp(-(0.35 if left > 0.0 else 2.6) * delta), 0.12 if left > 0.0 else 1.6, delta)


func _rub(delta: float) -> void:
	var mouse: Vector3 = on_level(HIGH)
	# What the hand does counts, not how far the lemon gets.
	var rubbed: float = absf(clampf(mouse.x, -1.05, 1.05) - clampf(_before, -1.05, 1.05))
	var way: float = signf(mouse.x - _before)
	_before = mouse.x
	var last: float = _x
	_x = lerpf(_x, clampf(mouse.x, -0.95, 0.95), 1.0 - exp(-24.0 * delta))
	_z = lerpf(_z, clampf(mouse.z * 0.15, -0.06, 0.06), 1.0 - exp(-8.0 * delta))
	_down = move_toward(_down, 1.0 if stage.pressed else 0.0, delta * 7.0)
	_turned += delta * 0.9 * _down
	_lemon.position = Vector3(_x, HIGH + MarketThings.LEMON_R * 0.93 + 0.4 * (1.0 - _down), _z - 0.05)
	_lemon.rotation = Vector3(_turned, 0.18 * sin(_turned), clampf((_x - last) * -1.4, -0.16, 0.16))
	_snow.emitting = false
	if _down < 0.8 or rubbed < 0.002:
		return
	var pace: float = minf(rubbed, BRISK * 1.6 * delta)
	left = maxf(left - pace / FAR, 0.0)
	(_lemon.material_override as ShaderMaterial).set_shader_parameter("zested", 1.0 - left)
	_snow.position = Vector3(_x, HIGH - 0.1, -0.05)
	_snow.emitting = true
	counter.bowl.drop_topping(Vector2(_x * 0.8, -0.05 + 0.2 * sin(_turned * 5.0)), 0.36, pace * 0.32)
	stage.audio.hold_loop(&"scrape", clampf(pace / maxf(delta, 0.001) / BRISK, 0.0, 1.0) * 0.4, 1.55, 14.0)
	if way != _way:
		_way = way
		stage.audio.play_limited(&"tick", 0.1, -20.0, 0.9)
	if left <= 0.0:
		_leave()


## A knock for the last of it; the bald lemon goes back to the others.
func _leave() -> void:
	_snow.emitting = false
	var tween: Tween = _rasp.create_tween()
	for k in range(2):
		tween.tween_property(_rasp, "position:y", HIGH + 0.07, 0.06)
		tween.tween_property(_rasp, "position:y", HIGH, 0.05)
		tween.tween_callback(stage.play.bind(&"tick", -8.0, 0.8 + 0.1 * float(k)))
	tween.tween_property(_rasp, "position", Vector3(5.0, 3.2, 0.6), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var from: Vector3 = _lemon.position
	_lemon.reparent(item.node)
	var start: Vector3 = _lemon.position
	var goal := Vector3(0.05, 0.53, 0.16)
	var back: Tween = _lemon.create_tween()
	back.tween_method(func(t: float) -> void: _lemon.position = start.lerp(goal, t) + Vector3(0.0, 0.6 * sin(t * PI), 0.0), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	back.tween_callback(func() -> void:
		item.taken = false
		stage.play(&"tock", -12.0, 1.2))
