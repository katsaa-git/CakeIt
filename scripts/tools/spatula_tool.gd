class_name SpatulaTool
extends DecoratingTool
## The spatula works the frosting that is already on the cake:
##   Dabs     a palette knife lays flat ovals and strokes of colour
##   Blend    drags the colours into each other, streak by streak (ombre)
##   Texture  a comb leaves ridges, waves or swirls
##   Smooth   a bench scraper takes marks away again; keep going and the whole
##            coat turns glass smooth
## Hold it still and let the turntable bring the cake to it, or drag. Each
## press is one undo step. The painting happens in the tier's PaintCanvas.

## Something is being scraped, spread or combed.
signal smoothing(world_position: Vector3, amount: float)
signal fully_smooth(world_position: Vector3)
signal dabbed(world_position: Vector3, color: Color)

enum Mode { DABS, BLEND, TEXTURE, SMOOTH }

const MODE_NAMES: Array[String] = ["Dabs", "Blend", "Texture", "Smooth"]
const MIN_RADIUS: float = 0.06
const MAX_RADIUS: float = 0.6
## Small, medium and large (radius) for each mode.
const PRESETS: Array = [[0.09, 0.15, 0.25], [0.15, 0.24, 0.38], [0.2, 0.32, 0.5], [0.25, 0.4, 0.55]]
## Smoothness of the whole coat gained per unit of surface under the blade.
const SMOOTH_PER_UNIT: float = 0.065
## A dab squashes out over this many seconds while the blade is pressed.
const PRESS_SECONDS: float = 0.13
## Blending works in steps of this many blade sizes. Shorter ones would blur
## the streaks away by copying them too often.
const BLEND_STEP: float = 0.2
## Moving this far (in blade sizes) turns a dab into a stroke.
const STROKE_AFTER: float = 0.45

var _tools: Array[Node3D] = []
var _smear := StandardMaterial3D.new()
var _ring := MeshInstance3D.new()
var _ring_material := StandardMaterial3D.new()

var _pressing: bool = false
var _tier_id: int = 0
var _canvas: PaintCanvas
var _start_smoothness: float = 0.0
var _smoothness: float = 0.0
var _celebrated: bool = false
var _has_last: bool = false
var _last := Vector3.ZERO
var _press_point := Vector3.ZERO
var _along: float = 0.0
var _seed: float = 0.0
## True while the press is still a single dab.
var _is_oval: bool = false
var _oval_dab: PaintCanvas.Dab
var _pressed_for: float = 0.0
var _direction := Vector3.RIGHT
var _spin: float = 0.0
var _painted: bool = false
var _warned: bool = false

var _target := Transform3D.IDENTITY
var _shown: bool = false


func _init() -> void:
	tool_id = &"spatula"


func setup(new_context: EditorContext) -> void:
	super.setup(new_context)
	_tools = [_build_knife(), _build_knife(), _build_comb(), _build_scraper()]
	for each in _tools:
		add_child(each)
		each.visible = false
	_ring.mesh = TorusMesh.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_material.albedo_color = Color(1.0, 1.0, 1.0, 0.75)
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)
	context.color_changed.connect(func(_c: Color) -> void: _refresh_look())
	context.spatula_changed.connect(_refresh_look)
	_refresh_look()


func activate() -> void:
	_refresh_look()


func deactivate() -> void:
	release()
	_shown = false
	_ring.visible = false
	for each in _tools:
		each.visible = false


func is_busy() -> bool:
	return _pressing


func hides_cursor() -> bool:
	return _shown


func mode() -> int:
	return context.spatula_mode


func radius() -> float:
	return context.spatula_sizes[mode()]


func strength() -> float:
	return context.spatula_strengths[mode()]


# --- Keys ------------------------------------------------------------------------

func handle_key(key: InputEventKey) -> bool:
	if key.ctrl_pressed or key.meta_pressed:
		return false
	match key.keycode:
		KEY_Q:
			if not key.echo and not _pressing:
				context.set_spatula_mode(mode() + (-1 if key.shift_pressed else 1))
				context.toast("Spatula: %s" % MODE_NAMES[mode()].to_lower())
		KEY_1, KEY_2, KEY_3:
			context.set_spatula_size(PRESETS[mode()][key.keycode - KEY_1])
		KEY_BRACKETLEFT:
			context.set_spatula_size(radius() / 1.08)
		KEY_BRACKETRIGHT:
			context.set_spatula_size(radius() * 1.08)
		KEY_COMMA:
			context.set_spatula_strength(strength() - 0.05)
		KEY_PERIOD:
			context.set_spatula_strength(strength() + 0.05)
		KEY_TAB:
			# Tab changes the piping tip; that would only confuse here.
			pass
		_:
			return false
	return true


func handle_wheel(direction: float, ctrl: bool, _shift: bool) -> bool:
	if ctrl:
		context.set_spatula_size(radius() * (1.06 if direction > 0.0 else 1.0 / 1.06))
	else:
		context.set_spatula_strength(strength() + 0.05 * direction)
	return true


# --- Pressing ----------------------------------------------------------------------

func press(hit: CakePicker.Hit, _screen_position: Vector2) -> bool:
	if hit == null:
		return false
	if hit.tier_id == CakeModel.BOARD_ID:
		context.toast("The spatula works on the cake itself: try a tier")
		return true
	var tier: TierData = context.model.tier_by_id(hit.tier_id)
	if tier == null:
		return false
	if not tier.coated and mode() >= Mode.TEXTURE:
		context.toast("Give this tier a smooth coat first (C), then shape it")
		return true
	var style: CoatStyle = CoatStyle.of_tier(tier)
	if tier.coated and not style.takes_combing and mode() >= Mode.TEXTURE:
		context.toast("%s is already set: use the spatula on a buttercream coat (C)" % style.title)
		return true
	if mode() == Mode.BLEND and not tier.has_paint():
		context.toast("Nothing to blend yet: add a few dabs of colour first")
		return true
	if not _start(tier):
		return true
	_step_to(hit.local_position)
	_show_live()
	return true


## Starts a stroke on a tier. False if this computer cannot paint.
func _start(tier: TierData) -> bool:
	var view: TierView = context.view.view_for(tier.id)
	_canvas = view.begin_painting(tier) if view != null else null
	if _canvas == null and mode() != Mode.SMOOTH:
		context.toast("This graphics card cannot run the spatula")
		return false
	_pressing = true
	_tier_id = tier.id
	_start_smoothness = tier.smoothness
	_smoothness = tier.smoothness
	_celebrated = _smoothness >= 0.99
	_has_last = false
	_painted = false
	_along = 0.0
	_seed = float((context.commands.undo_count() * 37 + tier.id * 11) % 997)
	_spin = context.turntable.angle
	if _canvas != null:
		_canvas.begin_stroke()
	return true


func release() -> void:
	if not _pressing:
		return
	_finish_oval()
	_pressing = false
	var tier: TierData = context.model.tier_by_id(_tier_id)
	if tier == null:
		_canvas = null
		return
	var before: Array[FrostPaint.Patch] = []
	var after: Array[FrostPaint.Patch] = []
	if _canvas != null and _painted:
		var old: FrostPaint = tier.paint if tier.paint != null else FrostPaint.new()
		for area: Array in _canvas.touched():
			before.append(old.patch(area[0], area[1]))
			after.append(_canvas.read(area[0], area[1]))
	_canvas = null
	var smoother: bool = _smoothness > _start_smoothness + 0.001
	if after.is_empty() and not smoother:
		return
	var titles: Array[String] = ["Frosting dab", "Blending", "Frosting texture", "Smoothing"]
	context.commands.run(PaintFrostingCommand.new(tier, before, after, titles[mode()], _smoothness if smoother else -1.0))


func update(delta: float, hit: CakePicker.Hit, screen_position: Vector2) -> void:
	_show_cursor(delta, hit)
	if not _pressing:
		return
	_press_down(delta)
	var before: Vector3 = _last
	var travelled: float = _follow(hit, screen_position)
	if travelled <= 0.0:
		return
	_show_live()
	if hit != null:
		smoothing.emit(hit.world_position, travelled / maxf(delta, 0.001))
	if mode() == Mode.SMOOTH:
		_smooth_coat(travelled, hit.world_position if hit != null else before)


## Follows everything the hand and the turntable did since the last frame.
func _follow(hit: CakePicker.Hit, screen_position: Vector2) -> float:
	var way: PackedVector2Array = trail
	if way.is_empty() or way[way.size() - 1] != screen_position:
		way.append(screen_position)
	var spin_from: float = _spin
	_spin = context.turntable.angle
	var travelled: float = 0.0
	# At most a dozen looks per frame; the steps between are filled in anyway.
	var looks: int = clampi(way.size(), 1, 12)
	for i in range(looks):
		var last: bool = i == looks - 1
		var here: CakePicker.Hit = hit if last else context.picker.pick(way[(i + 1) * way.size() / looks - 1], [], lerpf(spin_from, _spin, float(i + 1) / float(looks)))
		if here == null or here.tier_id != _tier_id:
			# Off the tier: lift the knife, and set it down where it comes back.
			_has_last = false
			continue
		travelled += _step_to(here.local_position)
	return travelled


## Moves the knife over the surface to a tier-local point, painting on the
## way. Returns how far it went.
func _step_to(point: Vector3) -> float:
	var tier: TierData = context.model.tier_by_id(_tier_id)
	var edge: float = TierShape.get_shape(tier.shape_id).edge_radius(tier)
	var goal: Vector3 = snap_to(point, tier.radius, tier.height, edge, TierOutline.of_tier(tier))
	if not _has_last:
		_has_last = true
		_last = goal
		_press_point = goal
		if not _painted and mode() == Mode.DABS:
			_oval(goal, tier, edge)
		elif mode() == Mode.TEXTURE or mode() == Mode.SMOOTH:
			# Pressing already leaves a mark under the comb.
			_paint_step(goal, goal, tier, edge)
		return 0.0
	if _is_oval:
		if goal.distance_to(_press_point) < radius() * STROKE_AFTER:
			return 0.0
		# It is a stroke after all: start it again from where it was pressed.
		_is_oval = false
		_oval_dab = null
		_canvas.rewind()
		_last = _press_point
	var distance: float = _last.distance_to(goal)
	if distance < (radius() * BLEND_STEP if mode() == Mode.BLEND else 0.004):
		return 0.0
	if distance > 1.6:
		_last = goal
		return 0.0
	var longest: float = radius() * (0.28 if mode() == Mode.BLEND else 0.45)
	var steps: int = maxi(ceili(distance / longest), 1)
	var start: Vector3 = _last
	var travelled: float = 0.0
	for i in range(steps):
		var next: Vector3 = snap_to(start.lerp(goal, float(i + 1) / float(steps)), tier.radius, tier.height, edge, TierOutline.of_tier(tier))
		travelled += _last.distance_to(next)
		_paint_step(_last, next, tier, edge)
		_last = next
	return travelled


func _paint_step(from: Vector3, to: Vector3, tier: TierData, edge: float) -> void:
	if _canvas == null:
		return
	var dab := _new_dab(from, to)
	var normal: Vector3 = normal_of(to, tier.radius, tier.height, edge, TierOutline.of_tier(tier))
	var way: Vector3 = to - from
	way -= normal * way.dot(normal)
	if way.length_squared() > 1e-8:
		_direction = way.normalized()
	else:
		_direction = (_direction - normal * _direction.dot(normal))
		_direction = _direction.normalized() if _direction.length_squared() > 0.01 else TubeBuilder.any_perpendicular(normal)
	dab.direction = _direction
	dab.along_from = _along
	_along += from.distance_to(to)
	dab.along_to = _along
	_canvas.paint([dab] as Array[PaintCanvas.Dab])
	_painted = true


## One press of the rounded blade: an oval standing up on the side, pointing
## outward on the top, like a petal.
func _oval(at: Vector3, tier: TierData, edge: float) -> void:
	_is_oval = true
	var dab := _new_dab(at, at)
	dab.oval = true
	var normal: Vector3 = normal_of(at, tier.radius, tier.height, edge, TierOutline.of_tier(tier))
	var outward: Vector3 = TierOutline.of_tier(tier).outward(atan2(at.z, at.x)) if Vector2(at.x, at.z).length() > 0.02 else Vector3.RIGHT
	var way: Vector3 = Vector3.UP if normal.y < 0.7 else outward
	# No two presses are quite alike.
	way = way.rotated(normal, sin(_seed * 12.9) * 0.16)
	dab.direction = (way - normal * way.dot(normal)).normalized()
	dab.strength = 0.0
	_oval_dab = dab
	_pressed_for = 0.0
	_canvas.paint([dab] as Array[PaintCanvas.Dab])
	_painted = true
	dabbed.emit(context.picker.to_world(at + Vector3(0.0, context.model.tier_base_y(_tier_id), 0.0)), context.color)


## The frosting gives way under the blade: a dab spreads for a moment.
func _press_down(delta: float) -> void:
	if not _is_oval or _oval_dab == null:
		return
	_pressed_for += delta
	_oval_dab.strength = ease(minf(_pressed_for / PRESS_SECONDS, 1.0), 0.45)
	_canvas.rewind()
	_canvas.paint([_oval_dab] as Array[PaintCanvas.Dab])
	_show_live()
	if _pressed_for >= PRESS_SECONDS:
		_oval_dab = null


## A quick click still gives the whole dab.
func _finish_oval() -> void:
	if _is_oval and _oval_dab != null:
		_press_down(PRESS_SECONDS)
	_oval_dab = null
	_is_oval = false


func _new_dab(from: Vector3, to: Vector3) -> PaintCanvas.Dab:
	var dab := PaintCanvas.Dab.new()
	dab.mode = [PaintCanvas.Mode.DAB, PaintCanvas.Mode.BLEND, PaintCanvas.Mode.TEXTURE, PaintCanvas.Mode.FLATTEN][mode()]
	dab.from = from
	dab.to = to
	dab.radius = radius()
	dab.color = context.color
	dab.shine = context.shine
	dab.strength = strength()
	dab.seed_value = _seed
	dab.height = lerpf(0.022, 0.062, strength())
	if mode() == Mode.TEXTURE:
		var pattern: FrostTexture = Content.texture(context.spatula_texture)
		dab.pattern = pattern.pattern
		dab.spacing = pattern.spacing
		dab.turns = float(pattern.turns)
		dab.height = pattern.height * lerpf(0.6, 2.2, strength())
		# One pattern for the whole tier, whichever stroke it came with.
		dab.seed_value = float(_tier_id)
	return dab


func _show_live() -> void:
	if _canvas != null:
		_canvas.refresh_levels()


func _smooth_coat(travelled: float, world_position: Vector3) -> void:
	_smoothness = minf(_smoothness + travelled * SMOOTH_PER_UNIT, 1.0)
	var view: TierView = context.view.view_for(_tier_id)
	if view != null and view.material != null:
		view.material.set_shader_parameter("smoothness", _smoothness)
		view.material.set_shader_parameter("prev_smoothness", _smoothness)
	if _smoothness >= 0.999 and not _celebrated:
		_celebrated = true
		context.toast("Silky smooth!")
		fully_smooth.emit(world_position)


## A whole stroke in one go (scripted scenes and tests): press, a path of
## tier-local points, release. One undo step, in the current mode.
func work_path(tier_id: int, points: PackedVector3Array) -> void:
	var tier: TierData = context.model.tier_by_id(tier_id)
	if tier == null or points.is_empty() or not _start(tier):
		return
	for point in points:
		var travelled: float = _step_to(point)
		if mode() == Mode.SMOOTH:
			_smooth_coat(travelled, point)
	_show_live()
	release()


# --- The tier's surface (the twins of `snap` and `normal_at` in the paint program) ---

static func snap_to(p: Vector3, tier_radius: float, tier_height: float, edge: float, outline: TierOutline = TierOutline.of(&"round")) -> Vector3:
	var r: float = outline.round_radius(p, tier_radius)
	var core := Vector2(minf(r, tier_radius - edge), minf(p.y, tier_height - edge))
	var away: Vector2 = Vector2(r, p.y) - core
	var s: Vector2
	if away.x > 0.0 and away.y > 0.0:
		s = core + away.normalized() * edge
	elif away.x > 0.0:
		s = Vector2(tier_radius, p.y)
	elif away.y > 0.0 or tier_radius - r >= tier_height - p.y:
		s = Vector2(r, tier_height)
	else:
		s = Vector2(tier_radius, p.y)
	return outline.point(s.x, atan2(p.z, p.x), maxf(s.y, 0.0), tier_radius)


static func normal_of(p: Vector3, tier_radius: float, tier_height: float, edge: float, outline: TierOutline = TierOutline.of(&"round")) -> Vector3:
	var r: float = outline.round_radius(p, tier_radius)
	var n := Vector2(maxf(r - tier_radius + edge, 0.0), maxf(p.y - tier_height + edge, 0.0))
	n = n.normalized() if n.length_squared() > 1e-10 else Vector2(0.0, 1.0)
	return outline.direction(n.x, n.y, atan2(p.z, p.x))


# --- The tool in the hand -------------------------------------------------------------

func _refresh_look() -> void:
	_smear.albedo_color = context.color
	# The same fine line whatever the size.
	var line := _ring.mesh as TorusMesh
	line.inner_radius = radius() - 0.0075
	line.outer_radius = radius() + 0.0075
	line.rings = 64
	line.ring_segments = 6
	_smear.metallic = context.shine
	for i in range(_tools.size()):
		if i != mode():
			_tools[i].visible = false


func _show_cursor(delta: float, hit: CakePicker.Hit) -> void:
	var tool: Node3D = _tools[mode()]
	_shown = hit != null and hit.tier_id != CakeModel.BOARD_ID
	_ring.visible = _shown
	if _shown:
		var up: Vector3 = hit.world_normal
		var forward: Vector3 = TubeBuilder.any_perpendicular(up)
		_ring.global_transform = Transform3D(Basis(up.cross(forward), up, forward), hit.world_position + up * 0.012)
		_target = _blade_transform(hit) if mode() >= Mode.TEXTURE else _knife_transform(hit)
		if not tool.visible:
			tool.global_transform = _target
		tool.visible = true
	else:
		tool.visible = _pressing
	if tool.visible:
		var out: Vector3 = _target.basis.x.normalized() if mode() >= Mode.TEXTURE else hit.world_normal if hit != null else Vector3.ZERO
		var goal: Transform3D = _target.translated(out * (-0.012 if _pressing else 0.02))
		tool.global_transform = tool.global_transform.interpolate_with(goal, 1.0 - exp(-24.0 * delta))


## The knife's rounded tip rests on the spot; the handle comes toward the
## player's right hand, so the frosting stays in view.
func _knife_transform(hit: CakePicker.Hit) -> Transform3D:
	var n: Vector3 = hit.world_normal
	var camera: Basis = context.camera.global_basis
	var hand: Vector3 = camera.x * 0.8 - camera.y * 0.75
	hand -= n * hand.dot(n)
	hand = hand.normalized() if hand.length_squared() > 0.01 else TubeBuilder.any_perpendicular(n)
	var length: Vector3 = (hand + n * 0.34).normalized()
	var side: Vector3 = n.cross(length).normalized()
	var size: float = clampf(radius() / 0.15, 0.7, 1.7)
	return Transform3D(Basis(side, length.cross(side), length).orthonormalized().scaled(Vector3.ONE * size), hit.world_position)


# Blade edge on the surface, standing out along the normal, upright on the
# side of the cake (flat-ish on the top), angled a little like a real scrape.
func _blade_transform(hit: CakePicker.Hit) -> Transform3D:
	var n: Vector3 = hit.world_normal
	var up: Vector3 = Vector3.UP - n * n.dot(Vector3.UP)
	if up.length_squared() < 0.05:
		up = context.camera.global_basis.y - n * n.dot(context.camera.global_basis.y)
	up = up.normalized()
	var x: Vector3 = n.rotated(up, 0.45)
	var z: Vector3 = x.cross(up).normalized()
	return Transform3D(Basis(x, up, z).scaled(Vector3.ONE * (radius() / 0.42)), hit.world_position)


static func _steel() -> StandardMaterial3D:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.93, 0.94, 0.96)
	steel.metallic = 0.55
	steel.roughness = 0.24
	return steel


static func _wood() -> StandardMaterial3D:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.72, 0.52, 0.34)
	wood.roughness = 0.55
	return wood


static func _part(root: Node3D, mesh: Mesh, material: Material, at: Vector3, turned := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.rotation = turned
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	return part


## A flat blade along +Z from `from` to `to`, with a rounded tip at the start.
static func _blade_mesh(from: float, to: float, half_width: float, neck: float) -> ArrayMesh:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS: int = 18
	var rows: Array[Vector3] = []
	for i in range(STEPS + 1):
		var t: float = float(i) / float(STEPS)
		var z: float = lerpf(from, to, t * t * 0.4 + t * 0.6)
		var length: float = (z - from) / (to - from)
		var tip: float = sqrt(clampf(1.0 - pow(1.0 - minf(length / 0.3, 1.0), 2.0), 0.0, 1.0))
		var width: float = tip * lerpf(half_width, neck, smoothstep(0.35, 1.0, length))
		# The blade springs up a little toward the neck.
		rows.append(Vector3(width, length * length * 0.05, z))
	for side: float in [1.0, -1.0]:
		var lift := Vector3(0.0, 0.004 * side, 0.0)
		for i in range(STEPS):
			var a: Vector3 = Vector3(-rows[i].x, rows[i].y, rows[i].z) + lift
			var b: Vector3 = rows[i] + lift
			var c: Vector3 = Vector3(-rows[i + 1].x, rows[i + 1].y, rows[i + 1].z) + lift
			var d: Vector3 = rows[i + 1] + lift
			for corner: Vector3 in ([a, b, c, b, d, c] if side > 0.0 else [a, c, b, b, c, d]):
				# Slightly crowned, so light slides across it.
				top.set_normal(Vector3(0.55 * signf(corner.x), side, -0.25 + 0.7 * (corner.z - from) / (to - from)).normalized())
				top.add_vertex(corner)
	return top.commit()


## A palette knife: a rounded, springy blade with frosting on its tip, a
## cranked steel neck and a turned wooden handle. The tip is at the origin.
func _build_knife() -> Node3D:
	var root := Node3D.new()
	root.name = "PaletteKnife"
	root.top_level = true
	var steel := _steel()
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(root, _blade_mesh(-0.1, 0.52, 0.085, 0.022), steel, Vector3.ZERO)
	_smear.roughness = 0.5
	_smear.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frosting := SphereMesh.new()
	frosting.radius = 0.07
	frosting.height = 0.034
	var blob := _part(root, frosting, _smear, Vector3(0.0, 0.006, 0.0))
	blob.scale = Vector3(0.95, 1.0, 1.35)
	blob.visible = _tools.is_empty()
	var neck := CylinderMesh.new()
	neck.top_radius = 0.014
	neck.bottom_radius = 0.018
	neck.height = 0.2
	_part(root, neck, _steel(), Vector3(0.0, 0.085, 0.58), Vector3(PI * 0.5 - 0.45, 0.0, 0.0))
	var handle := CapsuleMesh.new()
	handle.radius = 0.042
	handle.height = 0.62
	_part(root, handle, _wood(), Vector3(0.0, 0.13, 0.94), Vector3(PI * 0.5, 0.0, 0.0))
	return root


## A cake comb: a steel plate with a row of rounded teeth and a wooden grip.
func _build_comb() -> Node3D:
	var root := Node3D.new()
	root.name = "Comb"
	root.top_level = true
	var plate := BoxMesh.new()
	plate.size = Vector3(0.36, 0.84, 0.014)
	var steel := _steel()
	_part(root, plate, steel, Vector3(0.26, 0.0, 0.0))
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.008
	tooth.bottom_radius = 0.03
	tooth.height = 0.1
	tooth.radial_segments = 10
	for i in range(11):
		var each := _part(root, tooth, steel, Vector3(0.045, (float(i) - 5.0) * 0.077, 0.0), Vector3(0.0, 0.0, PI * 0.5))
		each.scale = Vector3(1.0, 1.0, 0.24)
	var grip := CapsuleMesh.new()
	grip.radius = 0.05
	grip.height = 0.92
	_part(root, grip, _wood(), Vector3(0.46, 0.0, 0.0))
	return root


## A bench scraper: a plain steel blade with a wooden grip.
func _build_scraper() -> Node3D:
	var root := Node3D.new()
	root.name = "Scraper"
	root.top_level = true
	var blade := BoxMesh.new()
	blade.size = Vector3(0.45, 0.85, 0.012)
	_part(root, blade, _steel(), Vector3(0.225, 0.0, 0.0))
	var grip := CapsuleMesh.new()
	grip.radius = 0.05
	grip.height = 0.95
	_part(root, grip, _wood(), Vector3(0.48, 0.0, 0.0))
	return root
