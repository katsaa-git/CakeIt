class_name PourStream
extends Node3D
## Milk, batter or flour on its way down: a wobbling thread for anything
## runny, a rain of grains for anything dry. Call `flow` every frame while
## something runs; it thins out and stops by itself.

var _mesh := ArrayMesh.new()
var _thread: MeshInstance3D
var _grains: CPUParticles3D
var _powder: bool = false
var _amount: float = 0.0
var _goal: float = 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _width: float = 0.05
var _color := Color.WHITE
var _time: float = 0.0


func setup(color: Color, powder: bool, width: float = 0.05) -> void:
	_color = color
	_powder = powder
	_amount = 0.0
	_width = width
	if _thread == null:
		_thread = MeshInstance3D.new()
		_thread.mesh = _mesh
		add_child(_thread)
		_grains = CPUParticles3D.new()
		_grains.amount = 220
		_grains.lifetime = 0.42
		_grains.emitting = false
		_grains.local_coords = false
		_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_grains.emission_sphere_radius = 0.09
		_grains.direction = Vector3.DOWN
		_grains.spread = 7.0
		_grains.gravity = Vector3(0.0, -9.0, 0.0)
		_grains.scale_amount_min = 0.6
		_grains.scale_amount_max = 1.5
		var grain := SphereMesh.new()
		grain.radius = 0.016
		grain.height = 0.032
		grain.radial_segments = 6
		grain.rings = 3
		_grains.mesh = grain
		add_child(_grains)
	_thread.material_override = Materials.standard(color, 0.3)
	_grains.emitting = false
	_grains.visible = powder
	_grains.material_override = Materials.standard(color, 0.9)


## Runs from `from` to `to` (world) right now.
func flow(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	_goal = 1.0


func is_running() -> bool:
	return _amount > 0.05


func _process(delta: float) -> void:
	_time += delta
	_amount = move_toward(_amount, _goal, delta * 7.0)
	_goal = 0.0
	if _thread == null:
		return
	if _powder:
		_thread.visible = false
		_grains.global_position = _from
		var fall: float = maxf(_from.y - _to.y, 0.05)
		_grains.initial_velocity_min = 0.6
		_grains.initial_velocity_max = 0.9
		_grains.lifetime = clampf((-0.75 + sqrt(0.56 + 18.0 * fall)) / 9.0, 0.08, 0.8)
		_grains.emitting = _amount > 0.3
		return
	_thread.visible = _amount > 0.02
	if not _thread.visible:
		return
	var out := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(13):
		var t: float = float(k) / 12.0
		var p: Vector3 = _from.lerp(_to, t)
		# It leaves the lip sideways, then falls.
		p.y = lerpf(_from.y, _to.y, t * t * 0.55 + t * 0.45)
		p.x += sin(_time * 9.0 + t * 7.0) * 0.012 * t
		p.z += cos(_time * 7.0 + t * 6.0) * 0.012 * t
		points.append(to_local(p))
		radii.append(_width * _amount * (1.25 - 0.55 * sin(t * PI * 0.6) + 0.06 * sin(t * 22.0 - _time * 24.0)) * (1.5 if k == 12 else 1.0))
	DecorationBuilder.add_tube(out, points, radii, Color.WHITE, 10)
	out.commit_to(_mesh)
