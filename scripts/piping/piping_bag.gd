class_name PipingBag
extends Node3D
## The piping bag that follows the cursor: a soft, milky bag gathered and
## twisted at the top (with the chosen frosting colour, or both colours of a
## two-tone bag, showing through), a ribbed coupler and a steel nozzle whose
## cut opening matches the selected tip and size. It glides after the cursor,
## leans out from the cake like a hand-held bag, and squishes when squeezed.

const BAG_SHADER: Shader = preload("res://art/shaders/piping_bag.gdshader")

const BAG_SCALE: float = 0.8
## Gap between the nozzle tip and the surface, in tip radii.
const NOZZLE_GAP: float = 1.25

var _body := Node3D.new()
var _frosting_material := StandardMaterial3D.new()
var _bag_material := ShaderMaterial.new()
var _plug := MeshInstance3D.new()
var _nozzle := MeshInstance3D.new()
var _nozzle_material := StandardMaterial3D.new()
var _target_position := Vector3.ZERO
var _target_basis := Basis.IDENTITY
var _squeeze: float = 0.0
var _squeeze_velocity: float = 0.0
var _squeeze_goal: float = 0.0
var _visible_amount: float = 0.0
var _show: bool = false
var _snap_next: bool = true
var _tip_key: String = ""
var _flow_pulse: float = 0.0


func _ready() -> void:
	name = "PipingBag"
	top_level = true
	scale = Vector3.ONE * BAG_SCALE
	add_child(_body)
	_build()
	visible = false


func set_color(color: Color, stripe := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	_frosting_material.albedo_color = color
	_bag_material.set_shader_parameter("frosting", color)
	_bag_material.set_shader_parameter("stripe", stripe)


## Rebuilds the nozzle for a tip and the size being piped.
func set_tip(tip: TipDefinition, size: float = 0.05) -> void:
	if tip == null:
		return
	# Steps of half a millimetre: turning the size wheel is not a rebuild a frame.
	var opening: float = clampf(snappedf(size * 0.95 / BAG_SCALE, 0.005), 0.035, 0.1)
	var key: String = "%s:%.3f" % [tip.id, opening]
	if key == _tip_key:
		return
	_tip_key = key
	_nozzle.mesh = build_nozzle(tip.shape(), opening)
	_plug.mesh = _build_plug(tip.shape(), opening)


## Moves the bag so its nozzle sits just above `world_point`. The bag is held
## like a right-handed baker would: mostly upright, leaning out from the
## surface and a little to the right, always clear of the cake and of the spot
## being piped. Looking down from above it lies further over to the side.
func aim(world_point: Vector3, world_normal: Vector3, camera: Camera3D, tip_radius: float, lean: Vector3 = Vector3.ZERO) -> void:
	var to_camera: Vector3 = (camera.global_position - world_point).normalized()
	var camera_right: Vector3 = camera.global_basis.x
	# Out from the middle of the cake, so the bag never leans into a side or an
	# upper tier.
	var outward := Vector3(world_point.x, 0.0, world_point.z).limit_length(1.0)
	var flat_normal := Vector3(world_normal.x, 0.0, world_normal.z)
	var overhead: float = smoothstep(0.75, 1.0, camera.global_basis.z.y)
	var axis: Vector3 = (Vector3.UP + flat_normal * 0.5 + outward * 0.2 + camera_right * (0.72 + 0.7 * overhead) - lean * 0.3)
	# A fast lean must not tip it back into the cake.
	var clear: float = axis.normalized().dot(world_normal)
	if clear < 0.42:
		axis += world_normal * (0.42 - clear) * 1.6
	axis = axis.normalized()
	var side: Vector3 = axis.cross(to_camera)
	if side.length_squared() < 0.001:
		side = TubeBuilder.any_perpendicular(axis)
	side = side.normalized()
	var forward: Vector3 = side.cross(axis).normalized()
	_target_basis = Basis(side, axis, forward)
	_target_position = world_point + world_normal * tip_radius * NOZZLE_GAP
	if _snap_next:
		global_position = _target_position
		basis = _target_basis.scaled(Vector3.ONE * BAG_SCALE)
		_snap_next = false


func set_shown(shown: bool) -> void:
	if shown == _show:
		return
	_show = shown
	if shown and _visible_amount <= 0.0:
		_snap_next = true


## 0 = relaxed, 1 = squeezing hard.
func set_squeeze(amount: float) -> void:
	_squeeze_goal = amount


## A quick extra squish, e.g. at the start of a stroke.
func pulse(strength: float = 1.0) -> void:
	_squeeze_velocity += 9.0 * strength


## Gentle breathing while frosting flows (0..1).
func set_flow(amount: float) -> void:
	_flow_pulse = amount


func _process(delta: float) -> void:
	_visible_amount = move_toward(_visible_amount, 1.0 if _show else 0.0, delta * 8.0)
	visible = _visible_amount > 0.0
	if not visible:
		return
	var follow: float = 1.0 - exp(-26.0 * delta)
	global_position = global_position.lerp(_target_position, follow)
	var current: Quaternion = basis.orthonormalized().get_rotation_quaternion()
	var wanted: Quaternion = _target_basis.get_rotation_quaternion()
	var rotation_now: Quaternion = current.slerp(wanted, 1.0 - exp(-12.0 * delta))
	basis = Basis(rotation_now).scaled(Vector3.ONE * BAG_SCALE * _ease_pop(_visible_amount))

	# Springy squeeze: squash wide and short, wobble back.
	var goal: float = _squeeze_goal + sin(Time.get_ticks_msec() * 0.012) * 0.06 * _flow_pulse
	var stiffness: float = 260.0
	var damping: float = 14.0
	_squeeze_velocity += ((goal - _squeeze) * stiffness - _squeeze_velocity * damping) * delta
	_squeeze += _squeeze_velocity * delta
	var squash: float = _squeeze * 0.09
	# Shorter from the coupler up; the shader pinches the top and plumps the rest.
	_body.scale = Vector3(1.0, 1.0 - squash * 0.7, 1.0)
	_body.position.y = NOZZLE_EXTRA + NECK * squash * 0.7
	_bag_material.set_shader_parameter("squeeze", _squeeze)


static func _ease_pop(t: float) -> float:
	# Small overshoot when appearing.
	return 1.0 + 0.08 * sin(t * PI) if t < 1.0 else 1.0


## Height where the bag meets the coupler.
const NECK: float = 0.33
## The nozzle shows this much more than the coupler hides.
const NOZZLE_EXTRA: float = 0.1
## The bag's outline: (height, radius) from the coupler, over the full belly,
## to the twisted neck and the frill above it.
const OUTLINE: Array = [[0.31, 0.104], [0.36, 0.112], [0.46, 0.14], [0.6, 0.192], [0.76, 0.25], [0.9, 0.285], [1.02, 0.284],
	[1.12, 0.24], [1.2, 0.17], [1.27, 0.105], [1.32, 0.074], [1.37, 0.07], [1.43, 0.1], [1.5, 0.148], [1.56, 0.172]]
const PLEATS: float = 13.0


func _build() -> void:
	_bag_material.shader = BAG_SHADER
	var bag := MeshInstance3D.new()
	bag.name = "Bag"
	bag.mesh = _build_bag()
	bag.material_override = _bag_material
	bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(bag)

	# The coupler: a small ribbed ring that holds the nozzle on.
	var ring := PackedVector2Array([
		Vector2(0.09, 0.262), Vector2(0.112, 0.262), Vector2(0.121, 0.27), Vector2(0.124, 0.283), Vector2(0.124, 0.33),
		Vector2(0.121, 0.344), Vector2(0.112, 0.352), Vector2(0.09, 0.354),
	])
	var ring_profile: Dictionary = LatheMesh.smooth_profile(ring)
	var ribs: Callable = func(a: float) -> float: return 1.0 + 0.022 * cos(a * 26.0)
	var coupler := MeshInstance3D.new()
	coupler.name = "Coupler"
	coupler.mesh = LatheMesh.build(ring_profile["points"], ring_profile["normals"], 156, ribs, 1)
	coupler.material_override = Materials.standard(Color(0.95, 0.72, 0.75), 0.38)
	coupler.position.y = NOZZLE_EXTRA
	coupler.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coupler)

	_nozzle_material.albedo_color = Color(0.66, 0.67, 0.71)
	_nozzle_material.metallic = 1.0
	_nozzle_material.roughness = 0.2
	_nozzle.name = "Nozzle"
	_nozzle.material_override = _nozzle_material
	_nozzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nozzle)

	_frosting_material.albedo_color = Color(1.0, 0.96, 0.9)
	_frosting_material.roughness = 0.55
	_plug.name = "Plug"
	_plug.material_override = _frosting_material
	_plug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plug)


static func _outline_at(y: float) -> float:
	for i in range(1, OUTLINE.size()):
		if y <= float(OUTLINE[i][0]):
			var a: Array = OUTLINE[maxi(i - 2, 0)]
			var b: Array = OUTLINE[i - 1]
			var c: Array = OUTLINE[i]
			var d: Array = OUTLINE[mini(i + 1, OUTLINE.size() - 1)]
			var t: float = clampf((y - float(b[0])) / (float(c[0]) - float(b[0])), 0.0, 1.0)
			return cubic_interpolate(float(b[1]), float(c[1]), float(a[1]), float(d[1]), t)
	return float(OUTLINE[OUTLINE.size() - 1][1])


## The bag as a grid round and up, with soft creases down its length and deep
## pleats where the top is gathered and twisted shut.
static func _build_bag() -> ArrayMesh:
	const ROWS: int = 44
	const AROUND: int = 104
	var out := MeshArrays.new()
	var bottom: float = float(OUTLINE[0][0])
	var top: float = float(OUTLINE[OUTLINE.size() - 1][0])
	for i in range(ROWS + 1):
		var y: float = lerpf(bottom, top, float(i) / float(ROWS))
		var r: float = _outline_at(y)
		var gathered: float = smoothstep(0.98, 1.3, y)
		var twist: float = 1.5 * smoothstep(1.02, 1.5, y)
		var belly: float = smoothstep(0.4, 0.7, y) * (1.0 - gathered)
		for j in range(AROUND):
			var a: float = TAU * float(j) / float(AROUND)
			var turned: float = a + twist
			var pleat: float = 0.17 * gathered * (absf(cos(turned * PLEATS * 0.5)) * 1.5 - 0.95 + 0.25 * sin(turned * 3.0))
			var crease: float = belly * (0.022 * sin(a * 3.0 + y * 4.0) + 0.012 * sin(a * 7.0 - y * 9.0))
			var rr: float = r * (1.0 + pleat + crease)
			# The frill's edge is not cut dead straight.
			var edge: float = smoothstep(1.45, top, y) * 0.022 * sin(turned * 4.0 + 1.0)
			out.add_vertex(Vector3(cos(a) * rr, y + edge, sin(a) * rr), Vector3.UP, Color.WHITE, Vector2.ZERO)
	_skin(out, 0, ROWS, AROUND, false)
	DecorationBuilder.smooth_normals(out)
	return out.to_mesh()


## Joins `rows` + 1 closed loops of `count` points, facing out (or in).
static func _skin(out: MeshArrays, start: int, rows: int, count: int, inside: bool) -> void:
	for i in range(rows):
		for j in range(count):
			var a: int = start + i * count + j
			var b: int = start + i * count + (j + 1) % count
			var c: int = a + count
			var d: int = b + count
			if inside:
				out.add_triangle(a, c, b)
				out.add_triangle(b, c, d)
			else:
				out.add_triangle(a, b, c)
				out.add_triangle(b, d, c)


## How far up the cut goes at a point of the outline: the frosting's ridges
## come out of the slots, so the steel between them is left as teeth.
static func _slots(shape: ProfileShape) -> PackedFloat32Array:
	var low: float = INF
	var high: float = 0.0
	for p in shape.points:
		low = minf(low, p.length())
		high = maxf(high, p.length())
	var out := PackedFloat32Array()
	for p in shape.points:
		out.append((p.length() - low) / (high - low) if high - low > 0.02 else 0.0)
	return out


## A steel cone that turns from a circle at the coupler into the tip's shape,
## with a rolled bead near the top, a cut edge with some thickness, and the
## inside wall.
static func build_nozzle(shape: ProfileShape, opening: float) -> ArrayMesh:
	const HEIGHT: float = 0.3 + NOZZLE_EXTRA
	const ROWS: int = 16
	const WALL: float = 0.0055
	var out := MeshArrays.new()
	var count: int = shape.points.size()
	var slots: PackedFloat32Array = _slots(shape)
	var top_radius: float = maxf(0.094, opening * 1.12)
	var depth: float = opening * 0.55
	var wall: Callable = func(t: float, j: int, thickness: float) -> Vector3:
		var p: Vector2 = shape.points[j]
		var circle: Vector2 = p.normalized()
		var bead: float = 0.007 * exp(-pow((t - 0.13) / 0.035, 2.0))
		var r: float = lerpf(top_radius, opening, pow(t, 0.92)) + bead - thickness
		var cut: float = smoothstep(0.42, 1.0, t)
		var flat: Vector2 = circle.lerp(p, cut * cut) * r
		return Vector3(flat.x, HEIGHT * (1.0 - t) + depth * slots[j] * smoothstep(0.6, 1.0, t), flat.y)
	# Outside, from the tip up (so the loops run upward like the bag's).
	for i in range(ROWS + 1):
		for j in range(count):
			out.add_vertex(wall.call(1.0 - float(i) / float(ROWS), j, 0.0), Vector3.UP, Color.WHITE, Vector2.ZERO)
	_skin(out, 0, ROWS, count, false)
	DecorationBuilder.smooth_normals(out)
	# Inside, the lower half (all that can be seen).
	var inner: int = out.vertex_count()
	for i in range(ROWS / 2 + 1):
		for j in range(count):
			out.add_vertex(wall.call(1.0 - float(i) / float(ROWS), j, WALL), Vector3.UP, Color.WHITE, Vector2.ZERO)
	_skin(out, inner, ROWS / 2, count, true)
	DecorationBuilder.smooth_normals(out, inner)
	# The cut edge between them.
	var rim: int = out.vertex_count()
	for thickness: float in [WALL, 0.0]:
		for j in range(count):
			out.add_vertex(wall.call(1.0, j, thickness), Vector3.DOWN, Color.WHITE, Vector2.ZERO)
	_skin(out, rim, 1, count, false)
	DecorationBuilder.smooth_normals(out, rim)
	return out.to_mesh()


## Frosting waiting just inside the opening.
static func _build_plug(shape: ProfileShape, opening: float) -> ArrayMesh:
	var out := MeshArrays.new()
	var count: int = shape.points.size()
	var y: float = opening * 0.42
	out.add_vertex(Vector3(0.0, y - opening * 0.3, 0.0), Vector3.DOWN, Color.WHITE, Vector2.ZERO)
	for p in shape.points:
		out.add_vertex(Vector3(p.x * opening * 0.93, y, p.y * opening * 0.93), Vector3.DOWN, Color.WHITE, Vector2.ZERO)
	for j in range(count):
		DecorationBuilder._add_face(out, 0, 1 + j, 1 + (j + 1) % count, Vector3.DOWN)
	DecorationBuilder.smooth_normals(out)
	return out.to_mesh()
