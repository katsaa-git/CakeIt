extends BakeStep
## Bake: drag the tin into the oven, then watch the cake rise and turn golden
## through the window. It takes care of itself and cannot burn.

const FRONT: float = -1.0
const RACK: float = 0.6
const WIDE: float = 4.5
const HIGH: float = 2.75
const TIME: float = 5.0

var _tin: Node3D
var _cake := ArrayMesh.new()
var _material: ShaderMaterial
var _door: Node3D
var _light: OmniLight3D
var _glow: StandardMaterial3D
var _held: bool = false
var _grip := Vector3.ZERO
var _in: bool = false
var _rest := Vector3(0.0, 0.0, 2.1)


func hint() -> String:
	return "Drag the tin into the oven"


func build() -> void:
	stage.look(Vector3(0.0, 1.0, 0.4), 0.4, 11.2)
	_build_oven()
	_tin = Node3D.new()
	add_child(_tin)
	_tin.add_child(BakeProps.tin(order.radius, BakeProps.tin_height(order)))
	_material = BakeProps.sponge_material(recipe, 0.0)
	var cake := MeshInstance3D.new()
	cake.mesh = _cake
	cake.material_override = _material
	_tin.add_child(cake)
	_tin.position = _rest
	_rise(0.0)


func _build_oven() -> void:
	var enamel: StandardMaterial3D = Props.glaze(Color(0.72, 0.86, 0.82), 0.24)
	var cream: StandardMaterial3D = Props.glaze(Color(0.98, 0.95, 0.89), 0.26)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.87, 0.68, 0.4)
	brass.metallic = 0.6
	brass.roughness = 0.3
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.34, 0.25, 0.22)
	_glow.roughness = 0.8
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.5, 0.2)
	_glow.emission_energy_multiplier = 0.0
	var deep: float = 3.5
	var z: float = FRONT - deep * 0.5
	var side: float = 0.38
	var parts: Array = [
		[Vector3(WIDE, 0.75, deep), Vector3(0.0, HIGH - 0.375, z), enamel],
		[Vector3(WIDE, 0.44, deep), Vector3(0.0, 0.3, z), enamel],
		[Vector3(side, HIGH - 0.2, deep), Vector3(-WIDE * 0.5 + side * 0.5, HIGH * 0.5 + 0.02, z), enamel],
		[Vector3(side, HIGH - 0.2, deep), Vector3(WIDE * 0.5 - side * 0.5, HIGH * 0.5 + 0.02, z), enamel],
		[Vector3(WIDE + 0.16, 0.12, deep + 0.12), Vector3(0.0, HIGH + 0.03, z + 0.02), cream],
	]
	for part: Array in parts:
		add_child(BakeProps.node(BakeProps.rounded_box(part[0], 0.09 if part[2] == enamel else 0.055), part[2], part[1]))
	# The dark inside, just within the enamel.
	var inner := Vector3(WIDE - side * 2.0, HIGH - 0.75 - 0.5, deep - 0.3)
	var middle := Vector3(0.0, 0.5 + inner.y * 0.5, FRONT - 0.12 - inner.z * 0.5)
	for wall: Array in [[Vector3(inner.x, inner.y, 0.05), Vector3(0.0, 0.0, -inner.z * 0.5)], [Vector3(0.05, inner.y, inner.z), Vector3(-inner.x * 0.5, 0.0, 0.0)], [Vector3(0.05, inner.y, inner.z), Vector3(inner.x * 0.5, 0.0, 0.0)], [Vector3(inner.x, 0.05, inner.z), Vector3(0.0, inner.y * 0.5, 0.0)], [Vector3(inner.x, 0.05, inner.z), Vector3(0.0, -inner.y * 0.5 + 0.03, 0.0)]]:
		var box := BoxMesh.new()
		box.size = wall[0]
		add_child(BakeProps.node(box, _glow, middle + (wall[1] as Vector3)))
	for x: float in [-1.75, 1.75]:
		for foot_z: float in [FRONT - 0.4, FRONT - deep + 0.4]:
			var foot := CylinderMesh.new()
			foot.top_radius = 0.16
			foot.bottom_radius = 0.11
			foot.height = 0.14
			add_child(BakeProps.node(foot, brass, Vector3(x, 0.05, foot_z)))
	# Three knobs and a little dial.
	for k in range(4):
		var x: float = [-1.55, -0.95, 0.95, 1.55][k]
		var knob := BakeProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.17, 0.02), Vector2(0.165, 0.09), Vector2(0.12, 0.13), Vector2(0.0, 0.135)], 32), cream, Vector3(x, HIGH - 0.39, FRONT))
		knob.rotation.x = PI * 0.5
		add_child(knob)
		add_child(BakeProps.node(BakeProps.rounded_box(Vector3(0.035, 0.2, 0.05), 0.015), brass, Vector3(x, HIGH - 0.39, FRONT + 0.14)))
	var dial := BakeProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.25, 0.0), Vector2(0.27, 0.02), Vector2(0.255, 0.055), Vector2(0.225, 0.04), Vector2(0.0, 0.04)], 48), brass, Vector3(0.0, HIGH - 0.39, FRONT))
	dial.rotation.x = PI * 0.5
	add_child(dial)
	var face := CylinderMesh.new()
	face.top_radius = 0.222
	face.bottom_radius = 0.222
	face.height = 0.02
	var plate := BakeProps.node(face, cream, Vector3(0.0, HIGH - 0.39, FRONT + 0.042))
	plate.rotation.x = PI * 0.5
	add_child(plate)
	var needle := BakeProps.node(BakeProps.rounded_box(Vector3(0.022, 0.17, 0.02), 0.008), Props.glaze(UiTheme.ACCENT.darkened(0.15), 0.4), Vector3(0.045, HIGH - 0.34, FRONT + 0.062))
	needle.rotation.z = -0.8
	add_child(needle)
	# The rack.
	var wires := MeshArrays.new()
	for k in range(11):
		var x: float = lerpf(-1.7, 1.7, float(k) / 10.0)
		DecorationBuilder.add_tube(wires, PackedVector3Array([Vector3(x, RACK - 0.03, FRONT - 0.15), Vector3(x, RACK - 0.03, FRONT - 3.1)]), PackedFloat32Array([0.018, 0.018]), Color.WHITE, 6)
	add_child(BakeProps.node(wires.to_mesh(), BakeProps.steel()))
	# The door hangs from its lower edge.
	_door = Node3D.new()
	_door.position = Vector3(0.0, 0.48, FRONT + 0.05)
	add_child(_door)
	var tall: float = 1.54
	var wide: float = WIDE - 0.42
	var frame: float = 0.3
	for bar: Array in [[Vector3(wide, frame, 0.16), Vector3(0.0, frame * 0.5, 0.0)], [Vector3(wide, frame + 0.04, 0.16), Vector3(0.0, tall - frame * 0.5, 0.0)], [Vector3(frame, tall - 0.1, 0.16), Vector3(-wide * 0.5 + frame * 0.5, tall * 0.5, 0.0)], [Vector3(frame, tall - 0.1, 0.16), Vector3(wide * 0.5 - frame * 0.5, tall * 0.5, 0.0)]]:
		_door.add_child(BakeProps.node(BakeProps.rounded_box(bar[0], 0.06), cream, bar[1]))
	var pane := BoxMesh.new()
	pane.size = Vector3(wide - frame * 1.6, tall - frame * 1.6, 0.03)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.93, 0.84, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic_specular = 0.35
	var window := BakeProps.node(pane, glass, Vector3(0.0, tall * 0.5, 0.0))
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door.add_child(window)
	var handle := MeshArrays.new()
	DecorationBuilder.add_tube(handle, PackedVector3Array([Vector3(-1.32, tall - 0.15, 0.24), Vector3(-1.3, tall - 0.15, 0.24), Vector3(1.3, tall - 0.15, 0.24), Vector3(1.32, tall - 0.15, 0.24)]), PackedFloat32Array([0.03, 0.045, 0.045, 0.03]), Color.WHITE, 12)
	for x: float in [-1.12, 1.12]:
		DecorationBuilder.add_tube(handle, PackedVector3Array([Vector3(x, tall - 0.15, 0.06), Vector3(x, tall - 0.15, 0.24)]), PackedFloat32Array([0.036, 0.036]), Color.WHITE, 10)
	_door.add_child(BakeProps.node(handle.to_mesh(), brass))
	_door.rotation.x = PI * 0.5
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.68, 0.38)
	_light.omni_range = 4.0
	_light.omni_attenuation = 0.6
	_light.light_specular = 0.0
	_light.light_energy = 0.0
	_light.shadow_enabled = true
	_light.position = middle + Vector3(0.0, 0.5, 1.2)
	add_child(_light)


## 0 is flat, wet batter; 1 a risen, golden cake.
func _rise(t: float) -> void:
	var up: float = smoothstep(0.0, 0.85, t)
	BakeProps.tin_cake(_cake, order.radius - 0.005, lerpf(order.height * 0.46, order.height * 0.84, up), order.height * 0.2 * up)
	_material.set_shader_parameter("baked", smoothstep(0.25, 1.0, t))


func press() -> void:
	if _in:
		return
	# Anywhere near the tin is a good grip.
	if stage.on_screen(_tin.position + Vector3(0.0, 0.5, 0.0)).distance_to(stage.pointer) < 260.0:
		_held = true
		_grip = _tin.position - stage.on_level(0.0)
		stage.begun()
		stage.play(&"tok", -6.0)


func release() -> void:
	if not _held or _in:
		return
	_held = false
	if _tin.position.z < 0.9:
		_slide_in()


func work(delta: float) -> void:
	if _in:
		return
	var goal: Vector3 = _rest
	if _held:
		goal = stage.on_level(0.0) + _grip
	elif _tin.position.z >= 0.9:
		goal = _rest
	goal.z = clampf(goal.z, -3.0, 2.3)
	goal.x = clampf(goal.x, -1.6, 1.6) * smoothstep(0.4, 2.0, goal.z)
	# Up onto the open door, and in.
	goal.y = (RACK + 0.03) * smoothstep(2.0, 1.1, goal.z) + (0.06 if _held else 0.0)
	_tin.position = _tin.position.lerp(goal, 1.0 - exp(-12.0 * delta))
	if _held and _tin.position.z < 0.0:
		_held = false
		_slide_in()


func _slide_in() -> void:
	_in = true
	stage.hint_changed.emit("")
	var tween: Tween = create_tween()
	stage.play(&"swish", -8.0)
	tween.tween_property(_tin, "position", Vector3(0.0, RACK, -2.65), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_door, "rotation:x", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		stage.play(&"thunk", -2.0, 0.85)
		stage.context.camera.nudge(Vector3.DOWN, 0.03)
		stage.look(Vector3(0.0, 1.3, -1.4), 0.16, 7.0))
	tween.tween_property(_light, "light_energy", 1.0, 0.5)
	tween.parallel().tween_property(_glow, "emission_energy_multiplier", 0.16, 0.5)
	tween.tween_method(_rise, 0.0, 1.0, TIME)
	tween.tween_callback(func() -> void:
		stage.play(&"ding", -1.0)
		stage.look(Vector3(0.0, 1.2, 0.0), 0.42, 8.4))
	tween.tween_interval(0.15)
	tween.tween_property(_door, "rotation:x", PI * 0.5, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_light, "light_energy", 0.4, 0.5)
	tween.parallel().tween_property(_glow, "emission_energy_multiplier", 0.03, 0.5)
	tween.tween_property(_tin, "position", Vector3(0.0, RACK + 0.06, 0.35), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		stage.juice.puff(_tin.position + Vector3(0.0, order.height + 0.2, 0.2), Color(1.0, 0.97, 0.93), 24, 0.3)
		stage.finish(1.0, "Golden!", _tin.position + Vector3(0.0, order.height + 0.2, 0.6)))
