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


func _init() -> void:
	tool_id = &"pipe"


func setup(new_context: EditorContext) -> void:
	super.setup(new_context)
	bag = PipingBag.new()
	add_child(bag)
	preview = CursorPreview.new()
	add_child(preview)
	context.tip_changed.connect(func(_tip: TipDefinition) -> void: _refresh_looks())
	context.size_changed.connect(func(_size: float, _index: int) -> void: _refresh_looks())
	context.color_changed.connect(func(_color: Color) -> void: _refresh_looks())
	context.stripe_changed.connect(func(_on: bool, _color: Color) -> void: _refresh_looks())


func activate() -> void:
	_refresh_looks()


func deactivate() -> void:
	release()
	bag.set_shown(false)
	preview.visible = false


func is_busy() -> bool:
	return _builder != null


func hides_cursor() -> bool:
	return preview.visible


func press(hit: CakePicker.Hit, screen_position: Vector2) -> bool:
	_button_held = true
	_jump_pointer(screen_position)
	if hit == null:
		return false
	_begin(hit)
	return true


func release() -> void:
	_button_held = false
	if _builder != null:
		# Pipe the last little way to where the button was let go.
		_follow(0.0, _screen_goal, true)
	trail = PackedVector2Array()
	_finish()


func update(delta: float, hit: CakePicker.Hit, screen_position: Vector2) -> void:
	var camera_position: Vector3 = context.camera.global_position
	if _builder != null:
		_follow(delta, screen_position)
	elif _button_held and hit != null:
		# Came back onto the cake with the button still down.
		_jump_pointer(screen_position)
		_begin(hit)

	if hit != null:
		# Lean the bag back against the direction of travel, like a real hand.
		var lean_goal := Vector3.ZERO
		if _builder != null:
			lean_goal = ((hit.world_position - _last_hit_world) / maxf(delta, 0.001)).limit_length(1.5) * 0.4
		_last_hit_world = hit.world_position
		_lean = _lean.lerp(lean_goal, 1.0 - exp(-6.0 * delta))
		bag.aim(hit.world_position, hit.world_normal, camera_position, context.size, _lean)
		bag.set_shown(true)
		var forward: Vector3 = context.camera.global_basis.y
		preview.show_at(hit.world_position, hit.world_normal, forward)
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


func _refresh_looks() -> void:
	if context.tip == null:
		return
	bag.set_tip(context.tip)
	bag.set_color(context.color)
	preview.configure(context.tip, context.size, context.color, context.stripe())


func _begin(hit: CakePicker.Hit) -> void:
	_tier_id = hit.tier_id
	_tier_base = context.model.tier_base_y(_tier_id)
	var view: TierView = context.view.view_for(_tier_id)
	if view == null:
		return
	_builder = StrokeBuilder.new(context.tip, context.size, context.color, randi(), context.stripe(), context.shine)
	# For a single-click stamp, face the shell or leaf toward the camera's right.
	var right: Vector3 = context.camera.global_basis.x
	_builder.fallback_forward = context.picker.spin_root.global_basis.inverse() * right
	_live = LiveStroke.new()
	_live.setup(_builder, view.strokes.material)
	view.add_child(_live)
	_press_time = 0.0
	_speed = 0.0
	_dwell_time = 0.0
	_dwell_extra = 0.0
	_path_point = hit.local_position
	_last_sample = _path_point
	_last_normal = hit.cake_normal
	_builder.add_sample(_path_point, hit.cake_normal, _pressure())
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
	var hit: CakePicker.Hit = context.picker.pick(screen_point, [], spin)
	if hit != null and _builder != null:
		var limit: float = maxf(context.size * MAX_JUMP, MIN_JUMP)
		var point: Vector3 = hit.cake_position - Vector3(0.0, _tier_base, 0.0)
		if point.distance_to(_path_point) > limit:
			if splits < MAX_SPLITS:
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
	_path_point = point
	if delta > 0.0:
		_speed = lerpf(_speed, moved / delta, 1.0 - exp(-delta / 0.08))
		_update_dwell(delta, moved / delta < context.size * 1.5)
	# Normals settle with time or distance, whichever is quicker, so a fast
	# line stays upright on the surface as it goes round the curve.
	var settle: float = maxf(delta / 0.03, moved / context.size)
	_last_normal = _last_normal.slerp(hit.cake_normal, 1.0 - exp(-settle)).normalized()
	var quick: float = smoothstep(15.0, 60.0, _speed / context.size)
	if point.distance_to(_last_sample) >= context.size * lerpf(MIN_STEP, MIN_STEP_FAST, quick):
		_builder.add_sample(point, _last_normal, _pressure())
		_last_sample = point
	else:
		_builder.set_open_pressure(_pressure())


func _update_dwell(delta: float, still: bool) -> void:
	if still:
		_dwell_time += delta
		var growth: float = context.tip.dwell_growth if context.tip != null else 0.0
		_dwell_extra = maxf(_dwell_extra, growth * (1.0 - exp(-maxf(_dwell_time - 0.12, 0.0) / 0.9)))
	else:
		_dwell_time = 0.0
		_dwell_extra *= exp(-delta / 0.12)


## Thickness multiplier right now.
func _pressure() -> float:
	var pop: float = 1.0 + (POP_START - 1.0) * exp(-_press_time * POP_DECAY) * cos(_press_time * POP_FREQUENCY)
	var thinning: float = 0.0
	if context.tip != null:
		var relative_speed: float = _speed / maxf(context.size * 25.0, 0.001)
		thinning = context.tip.speed_thinning * smoothstep(0.3, 2.0, relative_speed)
	return pop * (1.0 - thinning) * (1.0 + _dwell_extra)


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
	if builder.pieces.is_empty():
		live.free()
		return
	var stroke := StrokeData.new()
	stroke.id = context.model.new_id()
	stroke.tier_id = _tier_id
	stroke.tip_id = context.tip.id
	stroke.size_index = context.size_index
	stroke.radius = builder.radius
	stroke.color = builder.color
	stroke.stripe = builder.stripe
	stroke.shine = builder.shine
	stroke.rng_seed = builder.rng_seed
	stroke.forward = builder.fallback_forward
	builder.export_samples(stroke)
	# The batch adopts the live stroke node itself, so nothing is rebuilt and
	# nothing pops when the button is released.
	context.view.offer_prebuilt(stroke.id, builder, live)
	context.commands.run(AddStrokeCommand.new(stroke))
	stroke_finished.emit(stroke)
