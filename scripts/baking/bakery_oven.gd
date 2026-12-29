class_name BakeryOven
extends Node3D
## The bakery's oven: a tall enamelled double-decker on brass feet, with a big
## dial for the heat, a lamp, and a window to watch the cake through. It only
## looks and moves; what the hand does with it is in oven_step.gd.
##
## Its front is at z = 0, the floor of the upper oven at y = 0.4.

const FLOOR: float = -6.4
const WIDE: float = 7.0
const DEEP: float = 4.4
const MOUTH := Vector2(5.0, 2.5)
const MOUTH_Y: float = 0.4
const RACK: float = 0.72
const TOP: float = 5.0
const DIAL := Vector3(0.0, 4.02, 0.06)
const COLDEST: float = 100.0
const HOTTEST: float = 240.0
## Half of the dial's sweep, in radians.
const SWEEP: float = 2.2

## What the dial says now.
var degrees: float = COLDEST

var _pointer: Node3D
var _plate: Label3D
var _heart: Node3D
var _lamp: StandardMaterial3D
var _door: Node3D
var _lining: StandardMaterial3D
var _light: OmniLight3D
var _coil: StandardMaterial3D


static func turn_of(value: float) -> float:
	return lerpf(-SWEEP, SWEEP, (value - COLDEST) / (HOTTEST - COLDEST))


## A point on the dial at this temperature, `away` from its middle.
func dial_point(value: float, away: float) -> Vector3:
	var a: float = turn_of(value)
	return to_global(DIAL + Vector3(sin(a) * away, cos(a) * away, 0.1))


func setup(wanted: int) -> void:
	var enamel: StandardMaterial3D = Props.glaze(Color(0.62, 0.81, 0.75), 0.22)
	var cream: StandardMaterial3D = Props.glaze(KitchenProps.CREAM, 0.24)
	var brass: StandardMaterial3D = KitchenProps.brass()
	_lining = StandardMaterial3D.new()
	_lining.albedo_color = Color(0.4, 0.29, 0.25)
	_lining.roughness = 0.7
	_lining.emission_enabled = true
	_lining.emission = Color(1.0, 0.48, 0.18)
	_lining.emission_energy_multiplier = 0.0
	var back: float = -DEEP * 0.5
	var side: float = (WIDE - MOUTH.x) * 0.5
	var mouth_top: float = MOUTH_Y + MOUTH.y
	# The body, built round the upper oven's hollow.
	for part: Array in [
		[Vector3(WIDE, TOP - mouth_top, DEEP), Vector3(0.0, (TOP + mouth_top) * 0.5, back)],
		[Vector3(WIDE, MOUTH_Y - FLOOR - 0.8, DEEP), Vector3(0.0, (MOUTH_Y + FLOOR + 0.8) * 0.5, back)],
		[Vector3(side, MOUTH.y + 0.3, DEEP), Vector3(-(MOUTH.x + side) * 0.5, MOUTH_Y + MOUTH.y * 0.5, back)],
		[Vector3(side, MOUTH.y + 0.3, DEEP), Vector3((MOUTH.x + side) * 0.5, MOUTH_Y + MOUTH.y * 0.5, back)],
	]:
		add_child(KitchenProps.node(BakeProps.rounded_box(part[0], 0.1), enamel, part[1]))
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(WIDE + 0.3, 0.22, DEEP + 0.3), 0.1), cream, Vector3(0.0, TOP + 0.08, back + 0.05)))
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(WIDE - 0.5, 0.16, DEEP - 0.5), 0.07), brass, Vector3(0.0, TOP + 0.24, back)))
	# The flue goes up into the ceiling.
	add_child(KitchenProps.node(Props._lathe([Vector2(0.62, 0.0), Vector2(0.6, 0.08), Vector2(0.42, 0.3), Vector2(0.4, 0.45), Vector2(0.4, 9.0)], 40), brass, Vector3(2.0, TOP + 0.3, back - 0.5)))
	# A cream panel with the dial, between two brass lines.
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(WIDE - 0.5, 1.62, 0.12), 0.05), cream, Vector3(0.0, 4.02, 0.02)))
	for y: float in [3.08, -0.98]:
		add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(WIDE + 0.06, 0.09, 0.1), 0.04), brass, Vector3(0.0, y, 0.02)))
	for x: float in [-WIDE * 0.5 + 0.55, WIDE * 0.5 - 0.55]:
		for z: float in [-0.55, -DEEP + 0.55]:
			add_child(KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.24, 0.06), Vector2(0.16, 0.2), Vector2(0.2, 0.55), Vector2(0.34, 0.8), Vector2(0.0, 0.84)], 36), brass, Vector3(x, FLOOR, z)))
	_build_inside(brass)
	_build_dial(wanted, cream, brass)
	# The oven below, closed; its towel shows that it is used every day.
	var lower: Node3D = _make_door(cream, brass, Vector2(MOUTH.x + 0.5, 3.1), true)
	lower.position = Vector3(0.0, -4.55, 0.08)
	add_child(lower)
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(MOUTH.x + 0.5, 0.62, 0.14), 0.06), cream, Vector3(0.0, -5.12, 0.04)))
	for x: float in [-1.2, 1.2]:
		var pull := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.06, 0.08), Vector2(0.12, 0.14), Vector2(0.1, 0.22), Vector2(0.0, 0.24)], 28), brass, Vector3(x, -5.12, 0.1))
		pull.rotation.x = PI * 0.5
		add_child(pull)
	add_child(_towel(Vector3(1.05, -1.72, 0.52)))
	_door = _make_door(cream, brass, Vector2(MOUTH.x + 0.5, MOUTH.y + 0.36), false)
	_door.position = Vector3(0.0, MOUTH_Y - 0.18, 0.1)
	add_child(_door)
	set_degrees(COLDEST)


func _build_inside(brass: StandardMaterial3D) -> void:
	var inner := Vector3(MOUTH.x, MOUTH.y, DEEP - 0.3)
	var middle := Vector3(0.0, MOUTH_Y + inner.y * 0.5, -inner.z * 0.5)
	for wall: Array in [[Vector3(inner.x, inner.y, 0.05), Vector3(0.0, 0.0, -inner.z * 0.5)], [Vector3(0.05, inner.y, inner.z - 0.1), Vector3(-inner.x * 0.5, 0.0, -0.05)], [Vector3(0.05, inner.y, inner.z - 0.1), Vector3(inner.x * 0.5, 0.0, -0.05)], [Vector3(inner.x, 0.05, inner.z - 0.1), Vector3(0.0, inner.y * 0.5, -0.05)], [Vector3(inner.x, 0.05, inner.z - 0.1), Vector3(0.0, -inner.y * 0.5, -0.05)]]:
		var box := BoxMesh.new()
		box.size = wall[0]
		add_child(KitchenProps.node(box, _lining, middle + (wall[1] as Vector3)))
	add_child(KitchenProps.node(KitchenProps.frame(MOUTH + Vector2(0.16, 0.16), MOUTH - Vector2(0.06, 0.06), 0.2, 0.14, 0.1, 0.03), brass, Vector3(0.0, MOUTH_Y + MOUTH.y * 0.5, 0.0)))
	# Bars at the sides and a rack of wires to stand on.
	var wires := MeshArrays.new()
	for y: float in [RACK - 0.04, RACK + 0.75, RACK + 1.35]:
		for x: float in [-MOUTH.x * 0.5 + 0.08, MOUTH.x * 0.5 - 0.08]:
			DecorationBuilder.add_tube(wires, PackedVector3Array([Vector3(x, y, -0.15), Vector3(x, y, -DEEP + 0.5)]), PackedFloat32Array([0.035, 0.035]), Color.WHITE, 8)
	for k in range(15):
		var x: float = lerpf(-MOUTH.x * 0.5 + 0.1, MOUTH.x * 0.5 - 0.1, float(k) / 14.0)
		DecorationBuilder.add_tube(wires, PackedVector3Array([Vector3(x, RACK - 0.03, -0.2), Vector3(x, RACK - 0.03, -DEEP + 0.55)]), PackedFloat32Array([0.02, 0.02]), Color.WHITE, 6)
	for z: float in [-0.2, -DEEP * 0.5, -DEEP + 0.55]:
		DecorationBuilder.add_tube(wires, PackedVector3Array([Vector3(-MOUTH.x * 0.5 + 0.08, RACK - 0.05, z), Vector3(MOUTH.x * 0.5 - 0.08, RACK - 0.05, z)]), PackedFloat32Array([0.03, 0.03]), Color.WHITE, 8)
	add_child(KitchenProps.node(wires.to_mesh(), BakeProps.steel()))
	# The heating coil along the top glows when it is on.
	_coil = StandardMaterial3D.new()
	_coil.albedo_color = Color(0.35, 0.27, 0.25)
	_coil.emission_enabled = true
	_coil.emission = Color(1.0, 0.36, 0.12)
	_coil.emission_energy_multiplier = 0.0
	var coil := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(61):
		var t: float = float(k) / 60.0
		points.append(Vector3(sin(t * TAU * 3.0) * 2.0, MOUTH_Y + MOUTH.y - 0.14, lerpf(-0.8, -3.6, t)))
		radii.append(0.04)
	DecorationBuilder.add_tube(coil, points, radii, Color.WHITE, 8)
	add_child(KitchenProps.node(coil.to_mesh(), _coil))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.7, 0.4)
	_light.omni_range = 5.0
	_light.omni_attenuation = 0.7
	_light.light_specular = 0.1
	_light.light_energy = 0.0
	_light.shadow_enabled = true
	_light.position = Vector3(0.6, MOUTH_Y + MOUTH.y - 0.4, -0.7)
	add_child(_light)


func _build_dial(wanted: int, cream: StandardMaterial3D, brass: StandardMaterial3D) -> void:
	var dial := Node3D.new()
	dial.position = DIAL
	add_child(dial)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.66
	rim.outer_radius = 0.76
	rim.rings = 72
	rim.ring_segments = 14
	var hoop := KitchenProps.node(rim, brass, Vector3(0.0, 0.0, 0.03))
	hoop.rotation.x = PI * 0.5
	dial.add_child(hoop)
	var face := CylinderMesh.new()
	face.top_radius = 0.7
	face.bottom_radius = 0.7
	face.height = 0.05
	face.radial_segments = 72
	var disc := KitchenProps.node(face, Materials.standard(Color(1.0, 0.98, 0.94), 0.4), Vector3(0.0, 0.0, 0.03))
	disc.rotation.x = PI * 0.5
	dial.add_child(disc)
	var ink: StandardMaterial3D = Materials.standard(KitchenProps.INK, 0.6)
	for value in range(int(COLDEST), int(HOTTEST) + 1, 10):
		var a: float = turn_of(float(value))
		var way := Vector3(sin(a), cos(a), 0.0)
		var big: bool = value % 40 == 20
		var tick := KitchenProps.node(BakeProps.rounded_box(Vector3(0.022 if big else 0.012, 0.09 if big else 0.05, 0.012), 0.005), ink, way * 0.6 + Vector3(0.0, 0.0, 0.06))
		tick.rotation.z = -a
		dial.add_child(tick)
		if big:
			var number: Label3D = KitchenProps.words(str(value), 0.125)
			number.position = way * 0.475 + Vector3(0.0, 0.0, 0.065)
			dial.add_child(number)
	# The heart sits outside the ring, at what the recipe asks for.
	var goal: float = turn_of(float(wanted))
	_heart = KitchenProps.heart(0.13, UiTheme.ACCENT, 0.07)
	_heart.position = Vector3(sin(goal), cos(goal), 0.0) * 0.71 + Vector3(0.0, 0.0, 0.09)
	dial.add_child(_heart)
	_pointer = Node3D.new()
	_pointer.position.z = 0.06
	dial.add_child(_pointer)
	var knob := KitchenProps.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.29, 0.03), Vector2(0.26, 0.15), Vector2(0.2, 0.19), Vector2(0.0, 0.2)], 56), Props.glaze(KitchenProps.PINK, 0.24))
	knob.rotation.x = PI * 0.5
	_pointer.add_child(knob)
	_pointer.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.09, 0.5, 0.09), 0.035), Props.glaze(KitchenProps.PINK, 0.24), Vector3(0.0, 0.02, 0.2)))
	_pointer.add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(0.035, 0.17, 0.03), 0.012), cream, Vector3(0.0, 0.15, 0.25)))
	# The little window that says it in figures.
	add_child(KitchenProps.node(KitchenProps.frame(Vector2(1.36, 0.66), Vector2(1.18, 0.48), 0.16, 0.1, 0.12, 0.03), brass, Vector3(1.95, 4.02, 0.1)))
	add_child(KitchenProps.node(BakeProps.rounded_box(Vector3(1.24, 0.54, 0.06), 0.02), Materials.standard(Color(1.0, 0.98, 0.94), 0.4), Vector3(1.95, 4.02, 0.07)))
	_plate = KitchenProps.words("", 0.32)
	_plate.position = Vector3(1.95, 4.02, 0.108)
	add_child(_plate)
	# The lamp, and a button beside it for company.
	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color(0.75, 0.55, 0.42)
	_lamp.roughness = 0.12
	_lamp.emission_enabled = true
	_lamp.emission = Color(1.0, 0.58, 0.22)
	_lamp.emission_energy_multiplier = 0.0
	for k in range(2):
		var x: float = -2.3 + 0.75 * float(k)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.15
		ring.outer_radius = 0.22
		var seat := KitchenProps.node(ring, brass, Vector3(x, 4.02, 0.1))
		seat.rotation.x = PI * 0.5
		add_child(seat)
		var dome := SphereMesh.new()
		dome.radius = 0.16
		dome.height = 0.32
		var bulb := KitchenProps.node(dome, _lamp if k == 0 else Props.glaze(KitchenProps.PINK, 0.2), Vector3(x, 4.02, 0.08))
		bulb.scale.z = 0.6
		add_child(bulb)


## A door that hangs from its lower edge: a cream frame, a window, a brass bar.
func _make_door(cream: StandardMaterial3D, brass: StandardMaterial3D, size: Vector2, dark: bool) -> Node3D:
	var door := Node3D.new()
	var middle := Vector3(0.0, size.y * 0.5, 0.0)
	var hole := Vector2(size.x - 1.1, size.y - 1.0)
	door.add_child(KitchenProps.node(KitchenProps.frame(size, hole, 0.28, 0.24, 0.24, 0.07), cream, middle))
	door.add_child(KitchenProps.node(KitchenProps.frame(hole + Vector2(0.12, 0.12), hole - Vector2(0.05, 0.05), 0.28, 0.22, 0.28, 0.03), brass, middle))
	var pane := BoxMesh.new()
	pane.size = Vector3(hole.x, hole.y, 0.03)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.36, 0.27, 0.25) if dark else Color(1.0, 0.92, 0.82, 0.08)
	glass.roughness = 0.08
	glass.metallic_specular = 0.4
	if not dark:
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var window := KitchenProps.node(pane, glass, middle)
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door.add_child(window)
	var bar := MeshArrays.new()
	var y: float = size.y - 0.24
	var reach: float = size.x * 0.5 - 0.6
	DecorationBuilder.add_tube(bar, PackedVector3Array([Vector3(-reach - 0.25, y, 0.4), Vector3(-reach - 0.2, y, 0.4), Vector3(reach + 0.2, y, 0.4), Vector3(reach + 0.25, y, 0.4)]), PackedFloat32Array([0.05, 0.075, 0.075, 0.05]), Color.WHITE, 16)
	for x: float in [-reach, reach]:
		DecorationBuilder.add_tube(bar, PackedVector3Array([Vector3(x, y, 0.08), Vector3(x, y, 0.16), Vector3(x, y, 0.4)]), PackedFloat32Array([0.11, 0.06, 0.055]), Color.WHITE, 14)
	door.add_child(KitchenProps.node(bar.to_mesh(), brass))
	return door


## A checked towel over the lower bar.
func _towel(at: Vector3) -> MeshInstance3D:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 40, 24, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * 1.5
		# Up the back, over the bar, and down the front.
		var s: float = v * 3.0 - 1.1
		var bend: float = clampf(s / 0.3, -1.0, 1.0) * PI * 0.5
		var hang: float = maxf(absf(s) - 0.3, 0.0)
		var wave: float = 0.05 * sin(x * 7.0 + 0.6) * smoothstep(0.0, 1.2, hang)
		return Vector3(x * (1.0 + 0.05 * hang), cos(bend) * 0.1 - hang, sin(bend) * 0.1 + (wave if s > 0.0 else 0.0)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	# (The checks are laid out in x and z: so the towel is built lying, in a way.)
	var cotton := StandardMaterial3D.new()
	cotton.albedo_texture = _checks()
	cotton.roughness = 0.95
	cotton.uv1_scale = Vector3(1.0, 2.0, 1.0)
	cotton.cull_mode = BaseMaterial3D.CULL_DISABLED
	return KitchenProps.node(out.to_mesh(), cotton, at)


static func _checks() -> ImageTexture:
	var size: int = 256
	var image := Image.create_empty(size, size, true, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var a: float = 0.5 * (float(x * 6 / size % 2) + float(y * 6 / size % 2))
			image.set_pixel(x, y, Color(1.0, 0.97, 0.93).lerp(KitchenProps.PINK, a * 0.85))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# --- What it does --------------------------------------------------------------------

func set_degrees(value: float) -> void:
	degrees = clampf(value, COLDEST, HOTTEST)
	_pointer.rotation.z = -turn_of(degrees)
	_plate.text = "%d°" % (roundi(degrees / 5.0) * 5)


func beat(time: float) -> void:
	_heart.scale = Vector3.ONE * (1.0 + 0.14 * sin(time * 4.0))


## 0 is cold and dark, 1 hot and glowing.
func set_heat(amount: float) -> void:
	_lamp.emission_energy_multiplier = 2.2 * minf(amount * 3.0, 1.0)
	_lamp.albedo_color = Color(0.75, 0.55, 0.42).lerp(Color(1.0, 0.72, 0.4), amount)
	_lining.emission_energy_multiplier = 0.2 * amount
	_coil.emission_energy_multiplier = 2.4 * amount
	_light.light_energy = 1.25 * amount


## 0 is closed, 1 lies open.
func set_door(amount: float) -> void:
	_door.rotation.x = PI * 0.5 * amount
