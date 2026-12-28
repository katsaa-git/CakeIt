class_name PipingTool
extends DecoratingTool
## Pipes frosting where the mouse is, on tiers, the stand and other piping.
##
## Feel:
##  - each stroke starts with a soft "pop" of pressure (a little overshoot);
##  - moving fast thins the line slightly, holding still grows a blob;
##  - the path is lightly filtered so hand jitter never shows;
##  - every mouse event between two frames is followed in small steps, each
##    one placed on the cake's surface, so a quick flick of the hand (or a
##    slow frame) still pipes one smooth, unbroken line round the curve;
##  - sliding off the cake or jumping to another tier ends the stroke and
##    starts a new one, so nothing ever stretches across thin air.
##  - with guided piping the bag is gently pulled onto a tier's natural border
##    lines and a ring closes itself when it meets its start; with full rings
##    one click pipes the whole circle (see PipingGuides).
## Works while the turntable spins: hold the mouse still on the side and the
## line wraps around the cake.

signal stroke_started(world_position: Vector3, world_normal: Vector3, color: Color)
signal stroke_finished(stroke: StrokeData)
## 0..1 how much frosting is flowing right now (for sound and the bag).
signal flow_changed(amount: float)

## How fast the start-of-stroke pressure settles (per second) and wobbles.
const POP_DECAY: float = 13.0
const POP_FREQUENCY: float = 15.0
const POP_START: float = 0.6
## Cursor filtering time constant (seconds).
const FILTER_TIME: float = 0.018
## ...but the filter never trails further behind than this many pixels, so a
## quick hand's curves are not rounded off.
const MAX_LAG: float = 4.0
## Minimum distance between samples, in tip radii: close together for slow,
## careful work, further apart when the hand is quick (keeps saves small).
const MIN_STEP: float = 0.15
const MIN_STEP_FAST: float = 0.5
## The pointer's way since the last frame is followed in steps of about this
## many pixels (and the turntable's in steps of this many units).
const STEP_PIXELS: float = 6.0
const STEP_SPIN: float = 0.03
const MAX_STEPS: int = 64
## Two steps further apart than this on the cake (in tip radii, or 0.2
## units) are looked at more closely; a real gap starts a new stroke.
const MAX_JUMP: float = 3.0
const MIN_JUMP: float = 0.2
const MAX_SPLITS: int = 5

## A full ring is piped in about this many seconds, a little longer for big ones.
const RING_TIME: float = 1.1

var bag: PipingBag
var preview: CursorPreview

var _builder: StrokeBuilder
var _live: LiveStroke
var _tier_id: int = 0
var _tier_base: float = 0.0
var _press_time: float = 0.0
## The lightly filtered pointer (screen), and where it was heading.
var _screen := Vector2.ZERO
var _screen_goal := Vector2.ZERO
var _spin: float = 0.0
## The last point followed (tier-local), whether or not it became a sample.
var _path_point := Vector3.ZERO
var _last_sample := Vector3.ZERO
var _last_normal := Vector3.UP
var _speed: float = 0.0
var _dwell_time: float = 0.0
var _dwell_extra: float = 0.0
var _button_held: bool = false
var _flow: float = 0.0
var _lean := Vector3.ZERO
var _last_hit_world := Vector3.ZERO
## The border line being piped along (guided), or null.
var _line: PipingGuides.Line
var _guide_ring: GuideRing
## How far round the cake this stroke has gone along its line (radians).
var _swept: float = 0.0
## A ring just closed: wait for the button to be let go.
var _closed: bool = false
## A full ring being piped by itself: its samples, and how far along it is.
var _ring: Dictionary = {}
var _ring_time: float = 0.0
var _ring_fed: int = 0
## What the stroke was started with, whatever is picked meanwhile.
var _stroke_tip: StringName = &""
var _stroke_technique: StringName = &""
var _stroke_size_index: int = 1
## The decoration being piped on (0: the cake). A line begun on the cake stays
## on it, so piping close to a flower never climbs up its petals.
var _on_piece: int = 0


func _init() -> void:
	tool_id = &"pipe"


func setup(new_context: EditorContext) -> void:
	super.setup(new_context)
	bag = PipingBag.new()
	add_child(bag)
	preview = CursorPreview.new()
	add_child(preview)
	_guide_ring = GuideRing.new()
	add_child(_guide_ring)
	context.technique_changed.connect(func(_technique: TechniqueDefinition) -> void: _refresh_looks())
	context.spacing_changed.connect(func(_spacing: float) -> void: _refresh_looks())
	context.tip_changed.connect(func(_tip: TipDefinition) -> void: _refresh_looks())
	context.size_changed.connect(func(_size: float, _index: int) -> void: _refresh_looks())
	context.color_changed.connect(func(_color: Color) -> void: _refresh_looks())
	context.stripe_changed.connect(func(_on: bool, _color: Color) -> void: _refresh_looks())
	context.route_changed.connect(_let_go_of_line)
	context.guide_changed.connect(func(_mode: int) -> void: _let_go_of_line())


func _let_go_of_line() -> void:
	if _builder == null:
		_line = null


func activate() -> void:
	_refresh_looks()


func deactivate() -> void:
	finish_now()
	_guide_ring.visible = false
	_guide_ring.hide_spots()
	bag.set_shown(false)
	preview.visible = false


func is_busy() -> bool:
	return _builder != null


func builds_on_pieces() -> bool:
	return context.guide != PipingGuides.Mode.RING and (_builder == null or _on_piece != 0)


func hides_cursor() -> bool:
	return preview.visible


func press(hit: CakePicker.Hit, screen_position: Vector2) -> bool:
	if not _ring.is_empty():
		return true
	_button_held = true
	_closed = false
	_jump_pointer(screen_position)
	if hit == null:
		return false
	if context.guide == PipingGuides.Mode.RING and _begin_ring(hit):
		return true
	_begin(_guided(hit))
	return true


func release() -> void:
	_button_held = false
	_closed = false
	if not _ring.is_empty():
		# A ring finishes by itself.
		return
	if _builder != null:
		# Pipe the last little way to where the button was let go.
		_follow(0.0, _screen_goal, true)
	trail = PackedVector2Array()
	_finish()


func finish_now() -> void:
	if not _ring.is_empty():
		_feed_ring(1.0)
		_ring = {}
		_finish()
	release()


func update(delta: float, hit: CakePicker.Hit, screen_position: Vector2) -> void:
	if not _ring.is_empty():
		_update_ring(delta)
		return
	if _builder != null:
		_follow(delta, screen_position)
	elif _button_held and hit != null and not _closed and context.guide != PipingGuides.Mode.RING:
		# Came back onto the cake with the button still down.
		_jump_pointer(screen_position)
		_begin(_guided(hit))
	hit = _show_guide(hit)

	if hit != null:
		# Lean the bag back against the direction of travel, like a real hand.
		var lean_goal := Vector3.ZERO
		if _builder != null:
			lean_goal = ((hit.world_position - _last_hit_world) / maxf(delta, 0.001)).limit_length(1.5) * 0.4
		_last_hit_world = hit.world_position
		_lean = _lean.lerp(lean_goal, 1.0 - exp(-6.0 * delta))
		bag.aim(hit.world_position, hit.world_normal, context.camera, context.size, _lean)
		bag.set_shown(true)
		preview.show_at(hit.world_position, hit.world_normal, context.camera.global_basis.x)
		preview.set_ghost_visible(_builder == null)
	else:
		bag.set_shown(_builder != null)
		preview.visible = false

	var flow_goal: float = 0.0
	if _builder != null:
		flow_goal = clampf(0.35 + _speed / (context.size * 30.0), 0.0, 1.0)
	_flow = lerpf(_flow, flow_goal, 1.0 - exp(-10.0 * delta))
	bag.set_flow(_flow)
	flow_changed.emit(_flow)


## `hit` pulled onto a border line, if guided piping is on and one is near.
func _guided(hit: CakePicker.Hit) -> CakePicker.Hit:
	if hit == null or context.guide != PipingGuides.Mode.GUIDED or hit.kind == &"decoration":
		_line = null
		return hit
	var recipe: TipDefinition = context.recipe()
	var held: PipingGuides.Line = _line if _builder != null else null
	_line = PipingGuides.find(hit, context.model, recipe, context.size, context.spacing, held, context.route)
	if _line == null and context.route.is_curved():
		# Swags can hang from anywhere: this one goes through the pointer.
		_line = PipingGuides.line_through(hit, context.model, PipingGuides.half_width(recipe, context.size, context.spacing), context.route)
	if _line == null:
		return hit
	var snap: float = maxf(context.size * 1.2, 0.07) if _builder == null else 0.0
	return PipingGuides.moved_to(hit, _line, context.model, context.turntable.spin_root, snap)


## The line a full ring from `hit` would follow (null: too near the middle).
func _ring_line(hit: CakePicker.Hit) -> PipingGuides.Line:
	var recipe: TipDefinition = context.recipe()
	var line: PipingGuides.Line = PipingGuides.find(hit, context.model, recipe, context.size, context.spacing, null, context.route)
	if line == null:
		line = PipingGuides.line_through(hit, context.model, PipingGuides.half_width(recipe, context.size, context.spacing), context.route)
	return line


## Shows the line the bag is drawn to, and returns where the bag really is.
func _show_guide(hit: CakePicker.Hit) -> CakePicker.Hit:
	var line: PipingGuides.Line = null
	if hit != null and context.guide == PipingGuides.Mode.RING and _builder == null:
		line = _ring_line(hit)
		if line != null:
			hit = PipingGuides.moved_to(hit, line, context.model, context.turntable.spin_root, INF)
	elif hit != null:
		hit = _guided(hit)
		line = _line
	_guide_ring.show_line(line, context.model.tier_base_y(line.tier_id) if line != null else 0.0, context.turntable.spin_root)
	_guide_ring.show_spots(context.copies() if _builder == null and (hit == null or hit.kind != &"decoration") else 1, hit, context.turntable.spin_root, context.model.tier_by_id(hit.tier_id) if hit != null else null)
	return hit


## Starts piping a whole ring. False if there is no ring to be made here.
func _begin_ring(hit: CakePicker.Hit) -> bool:
	var line: PipingGuides.Line = _ring_line(hit)
	if line == null:
		return false
	# (Swags begin at a point.)
	var start: CakePicker.Hit = PipingGuides.moved_to(hit, line, context.model, context.turntable.spin_root, INF)
	var angle: float = line.turn_at(hit.cake_position)
	# Set off toward the right of the screen.
	var right: Vector3 = context.turntable.spin_root.global_basis.inverse() * context.camera.global_basis.x
	var way: float = 1.0 if right.dot(line.point(angle + 0.01) - line.point(angle - 0.01)) >= 0.0 else -1.0
	var ring: Dictionary = PipingGuides.ring(line, angle, way, context.recipe(), context.size, context.spacing)
	_begin(start, ring["spacing"], (ring["pressures"] as PackedFloat32Array)[0])
	if _builder == null:
		return false
	_ring = ring
	_ring_time = 0.0
	_ring_fed = 1
	return true


func _update_ring(delta: float) -> void:
	var length: float = float((_ring["points"] as PackedVector3Array).size()) * context.size * 0.25
	_ring_time += delta / (RING_TIME * clampf(length / 9.0, 0.7, 1.4))
	# Ease in and out, like a practised hand.
	_feed_ring(smoothstep(-0.12, 1.05, _ring_time))
	_live.refresh()
	var at: int = _ring_fed - 1
	var root: Transform3D = context.turntable.spin_root.global_transform
	var point: Vector3 = root * ((_ring["points"] as PackedVector3Array)[at] + Vector3(0.0, _tier_base, 0.0))
	var normal: Vector3 = root.basis * (_ring["normals"] as PackedVector3Array)[at]
	bag.aim(point, normal, context.camera, context.size, Vector3.ZERO)
	bag.set_shown(true)
	bag.set_flow(1.0)
	flow_changed.emit(0.8)
	preview.visible = false
	if _ring_time >= 1.0:
		finish_now()
		_guide_ring.visible = false


## Pipes the ring up to `amount` of the way (0..1).
func _feed_ring(amount: float) -> void:
	var points: PackedVector3Array = _ring["points"]
	var normals: PackedVector3Array = _ring["normals"]
	var pressures: PackedFloat32Array = _ring["pressures"]
	var until: int = clampi(ceili(amount * float(points.size())), _ring_fed, points.size())
	while _ring_fed < until:
		_builder.add_sample(points[_ring_fed], normals[_ring_fed], pressures[_ring_fed])
		_ring_fed += 1


func _refresh_looks() -> void:
	if context.tip == null:
		return
	bag.set_tip(context.tip, context.size)
	bag.set_color(context.color, context.stripe())
	preview.configure(context.recipe(), context.size, context.color, context.stripe(), context.stripe2(), context.spacing)


## `spacing` and `pressure` are given for full rings, which are perfectly even.
func _begin(hit: CakePicker.Hit, spacing: float = -1.0, pressure: float = -1.0) -> void:
	_tier_id = hit.tier_id
	_on_piece = hit.item_id if hit.kind == &"decoration" else 0
	_tier_base = context.model.tier_base_y(_tier_id)
	var view: TierView = context.view.view_for(_tier_id)
	if view == null:
		return
	_builder = StrokeBuilder.new(context.recipe(), context.size, context.color, randi(), context.stripe(), context.shine, false, context.stripe2())
	_builder.spacing_scale = spacing if spacing > 0.0 else context.spacing
	_stroke_tip = context.tip.id
	_stroke_technique = context.technique_id()
	_stroke_size_index = context.size_index
	_swept = 0.0
	# For a single-click stamp, face the shell or leaf toward the camera's right.
	var right: Vector3 = context.camera.global_basis.x
	_builder.fallback_forward = context.picker.spin_root.global_basis.inverse() * right
	_live = LiveStroke.new()
	_live.setup(_builder, view.strokes.material)
	view.add_child(_live)
	if _ring.is_empty() and pressure <= 0.0 and hit.kind != &"decoration":
		_live.repeat(context.copies(), context.model.tier_by_id(_tier_id), hit.local_position)
	_press_time = 0.0
	_speed = 0.0
	_dwell_time = 0.0
	_dwell_extra = 0.0
	_path_point = hit.local_position
	_last_sample = _path_point
	_last_normal = hit.cake_normal
	_builder.add_sample(_path_point, hit.cake_normal, pressure if pressure > 0.0 else _pressure())
	_live.refresh()
	bag.set_squeeze(1.0)
	bag.pulse(1.0)
	stroke_started.emit(hit.world_position, hit.world_normal, context.color)


func _jump_pointer(screen_position: Vector2) -> void:
	_screen = screen_position
	_screen_goal = screen_position
	_spin = context.turntable.angle


## Pipes along everything the pointer (and the turntable) did since the last
## frame. `catch_up` goes all the way to the last position, unfiltered.
func _follow(delta: float, screen_position: Vector2, catch_up: bool = false) -> void:
	var way: PackedVector2Array = trail
	trail = PackedVector2Array()
	if way.is_empty() or (not catch_up and way[way.size() - 1] != screen_position):
		way.append(screen_position)
	var length: float = 0.0
	var from: Vector2 = _screen if catch_up else _screen_goal
	var previous: Vector2 = from
	for point in way:
		length += previous.distance_to(point)
		previous = point
	var spin_goal: float = context.turntable.angle
	var spin_from: float = _spin
	var reach: float = Vector2(_path_point.x, _path_point.z).length()
	var steps: int = ceili(maxf(length / STEP_PIXELS, absf(spin_goal - spin_from) * reach / STEP_SPIN))
	steps = clampi(steps, 0 if catch_up else 1, MAX_STEPS)
	var dt: float = delta / float(maxi(steps, 1))
	var segment: int = 0
	var segment_start: Vector2 = from
	var walked: float = 0.0
	for k in range(1, steps + 1):
		# The point this far along the pointer's way.
		var goal_length: float = length * float(k) / float(steps)
		while segment < way.size() - 1 and walked + segment_start.distance_to(way[segment]) < goal_length:
			walked += segment_start.distance_to(way[segment])
			segment_start = way[segment]
			segment += 1
		var raw: Vector2 = segment_start.move_toward(way[segment], goal_length - walked)
		if k == steps:
			raw = way[way.size() - 1]
		var next: Vector2 = raw
		if not catch_up:
			next += ((_screen - raw) * exp(-dt / FILTER_TIME)).limit_length(MAX_LAG)
		var next_spin: float = lerpf(spin_from, spin_goal, float(k) / float(steps))
		_step_to(dt, next, next_spin, 0)
	_screen_goal = way[way.size() - 1]
	if _live != null:
		_live.refresh()


## One small step of the pointer. If the cake's surface runs away between the
## last step and this one (a steep view, an edge), the way is halved until it
## is either close enough or clearly a gap.
func _step_to(dt: float, screen_point: Vector2, spin: float, splits: int) -> void:
	if _closed:
		return
	var held: PipingGuides.Line = _line
	var hit: CakePicker.Hit = _guided(context.picker.pick_on(screen_point, {}, spin) if _on_piece != 0 else context.picker.pick(screen_point, [], spin))
	if hit != null and _builder != null:
		var limit: float = maxf(context.size * MAX_JUMP, MIN_JUMP)
		var point: Vector3 = hit.cake_position - Vector3(0.0, _tier_base, 0.0)
		if point.distance_to(_path_point) > limit:
			if splits < MAX_SPLITS:
				_line = held
				var half: Vector2 = (_screen + screen_point) * 0.5
				var half_spin: float = (_spin + spin) * 0.5
				_step_to(dt * 0.5, half, half_spin, splits + 1)
				_step_to(dt * 0.5, screen_point, spin, splits + 1)
				return
			_screen = screen_point
			_spin = spin
			_finish()
			_begin(hit)
			return
	_screen = screen_point
	_spin = spin
	_continue(dt, hit)


func _continue(delta: float, hit: CakePicker.Hit) -> void:
	if _builder == null:
		if hit != null:
			_begin(hit)
		return
	_press_time += delta
	if hit == null:
		# Off the cake: keep the blob growing in place but add no path.
		_update_dwell(delta, true)
		_builder.set_open_pressure(_pressure())
		return
	var point: Vector3 = hit.cake_position - Vector3(0.0, _tier_base, 0.0)
	var moved: float = point.distance_to(_path_point)
	if _line != null and _close_ring(_path_point, point):
		return
	_path_point = point
	if delta > 0.0:
		_speed = lerpf(_speed, moved / delta, 1.0 - exp(-delta / 0.08))
		_update_dwell(delta, moved / delta < context.size * 1.5)
	# Normals settle with time or distance, whichever is quicker, so a fast
	# line stays upright on the surface as it goes round the curve.
	var settle: float = maxf(delta / 0.03, moved / context.size)
	var share: float = 1.0 - exp(-settle)
	# Between two nearly equal directions there is no axis to turn round.
	if _last_normal.dot(hit.cake_normal) > 0.999:
		_last_normal = _last_normal.lerp(hit.cake_normal, share).normalized()
	else:
		_last_normal = _last_normal.slerp(hit.cake_normal, share).normalized()
	var quick: float = smoothstep(15.0, 60.0, _speed / context.size)
	if point.distance_to(_last_sample) >= context.size * lerpf(MIN_STEP, MIN_STEP_FAST, quick):
		_builder.add_sample(point, _last_normal, _pressure())
		_last_sample = point
	else:
		_builder.set_open_pressure(_pressure())


## Keeps count of how far round a guided line has gone. Once it is back where
## it began it ends there by itself, so nothing is piped over the start.
func _close_ring(from: Vector3, to: Vector3) -> bool:
	_swept += wrapf(_line.turn_at(to) - _line.turn_at(from), -PI, PI)
	var recipe: TipDefinition = _builder.tip
	var gap: float = context.size * 0.2
	if recipe.behavior == TipDefinition.Behavior.STAMP:
		gap = recipe.stamp_spacing * _builder.radius * _builder.spacing_scale * 0.6
	if absf(_swept) < TAU - gap / (_line.radius * _line.outline.girth):
		return false
	_closed = true
	_finish()
	context.toast("Full circle!")
	return true


func _update_dwell(delta: float, still: bool) -> void:
	if still:
		_dwell_time += delta
		var growth: float = _builder.tip.dwell_growth if _builder != null else 0.0
		_dwell_extra = maxf(_dwell_extra, growth * (1.0 - exp(-maxf(_dwell_time - 0.12, 0.0) / 0.9)))
	else:
		_dwell_time = 0.0
		_dwell_extra *= exp(-delta / 0.12)


## Thickness multiplier right now.
func _pressure() -> float:
	var pop: float = 1.0 + (POP_START - 1.0) * exp(-_press_time * POP_DECAY) * cos(_press_time * POP_FREQUENCY)
	var thinning: float = 0.0
	if _builder != null:
		var relative_speed: float = _speed / maxf(context.size * 25.0, 0.001)
		thinning = _builder.tip.speed_thinning * smoothstep(0.3, 2.0, relative_speed)
	var swell: float = 1.0
	if _line != null and _line.is_curved():
		swell = _line.pressure(_line.turn_at(_path_point))
	return pop * (1.0 - thinning) * (1.0 + _dwell_extra) * swell


func _finish() -> void:
	if _builder == null:
		return
	var builder: StrokeBuilder = _builder
	var live: LiveStroke = _live
	_builder = null
	_live = null
	bag.set_squeeze(0.0)
	bag.pulse(-0.6)
	builder.finish()
	if not is_instance_valid(live):
		# The cake was changed for another one while the button was down.
		return
	if builder.pieces.is_empty():
		live.free()
		return
	var stroke := StrokeData.new()
	stroke.id = context.model.new_id()
	stroke.tier_id = _tier_id
	stroke.tip_id = _stroke_tip
	stroke.technique_id = _stroke_technique
	stroke.spacing = builder.spacing_scale
	stroke.size_index = _stroke_size_index
	stroke.radius = builder.radius
	stroke.color = builder.color
	stroke.stripe = builder.stripe
	stroke.stripe2 = builder.stripe2
	stroke.shine = builder.shine
	stroke.rng_seed = builder.rng_seed
	stroke.forward = builder.fallback_forward
	stroke.rest_id = _on_piece
	builder.export_samples(stroke)
	# The batch adopts the live stroke node itself, so nothing is rebuilt and
	# nothing pops when the button is released.
	var copies: Array[StrokeData] = _offer_copies(stroke, builder, live)
	context.view.offer_prebuilt(stroke.id, builder, live)
	context.commands.run(AddStrokeCommand.new(stroke, copies))
	stroke_finished.emit(stroke)


## The stroke's copies round the cake, each handed over with the nodes already
## showing it. The geometry is the same, turned.
func _offer_copies(stroke: StrokeData, builder: StrokeBuilder, live: LiveStroke) -> Array[StrokeData]:
	var out: Array[StrokeData] = []
	var nodes: Array[Node3D] = live.copy_nodes()
	if not nodes.is_empty():
		stroke.set_id = stroke.id
	var tier: TierData = context.model.tier_by_id(stroke.tier_id)
	for i in range(nodes.size()):
		var turn: float = TAU * float(i + 1) / float(nodes.size() + 1)
		if not TierOutline.of_tier(tier).is_round:
			# Bent to where it lies, so it is made afresh.
			var bent: StrokeData = StrokeMoves.repeated(stroke, tier, turn)
			bent.id = context.model.new_id()
			var again := StrokeBuilder.for_stroke(bent, Content.recipe(bent.tip_id, bent.technique_id))
			for k in range(bent.points.size()):
				again.add_sample(bent.points[k], bent.normals[k], bent.pressures[k])
			again.finish()
			context.view.offer_geometry(bent.id, again.pieces, again.collision_faces)
			nodes[i].visible = false
			out.append(bent)
			continue
		var copy: StrokeData = stroke.turned(turn)
		copy.id = context.model.new_id()
		var pieces: Array[MeshArrays] = []
		for piece in builder.pieces:
			pieces.append(piece.turned(turn))
		context.view.offer_geometry(copy.id, pieces, PipingGuides.turned(builder.collision_faces, turn), nodes[i])
		out.append(copy)
	return out
