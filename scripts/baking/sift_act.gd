extends SignatureAct
## Cocoa through the sieve: scoop some out of its tin, then shake the mouse
## from side to side. It comes down like snow, lies on the batter where the
## sieve has been, and slowly turns it dark.

enum Phase { SCOOP, FILL, SHAKE, LAST, DONE }

const HIGH: float = 1.02
## Seconds of brisk shaking until the sieve is empty, and what is brisk (in
## heights of the screen a second). Slower only takes longer.
const TIME: float = 4.4
const BRISK: float = 0.9

var phase: Phase = Phase.SCOOP
## How much is still in the sieve.
var left: float = 1.0

var _scoop: SiftScoop
var _sieve: Node3D
var _heap: MeshInstance3D
var _snow: CPUParticles3D
var _before := Vector2.ZERO
var _pace: float = 0.0
var _way: float = 0.0
var _speed := Vector2.ZERO
var _dark: float = 0.0
var _since: float = 0.0
var _reach: float = 0.0
var _taps: int = 0


func hint() -> String:
	return "Scoop up some %s" % item.ingredient.display_name.to_lower()


func build() -> void:
	var color: Color = item.ingredient.color
	_sieve = ShelfThings.sieve()
	_sieve.position = Vector3(0.0, 4.6, 0.0)
	add_child(_sieve)
	_heap = Pantry.node(Pantry.heap(0.5, 0.2, 5.3), Materials.standard(color.darkened(0.14), 1.0), Vector3(0.0, 0.03, 0.0))
	_heap.scale = Vector3.ONE * 0.01
	_heap.visible = false
	_sieve.add_child(_heap)
	_snow = _make_snow(color)
	_sieve.add_child(_snow)
	counter.bowl.expect_topping(color.darkened(0.08), 1.0)
	_scoop = SiftScoop.new()
	counter.top.add_child(_scoop)
	_scoop.setup(counter, item)
	_scoop.tipping.connect(_on_tipping)
	_scoop.emptied.connect(func() -> void:
		phase = Phase.SHAKE
		_before = pointer()
		stage.hint_changed.emit("Now shake it from side to side"))


## Slow, light and a little adrift, not a stream.
func _make_snow(color: Color) -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.amount = 420
	out.lifetime = 0.95
	out.emitting = false
	out.local_coords = false
	out.position.y = 0.0
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	out.emission_ring_axis = Vector3.UP
	out.emission_ring_radius = 0.52
	out.emission_ring_inner_radius = 0.0
	out.emission_ring_height = 0.02
	out.direction = Vector3.DOWN
	out.spread = 18.0
	out.initial_velocity_min = 0.15
	out.initial_velocity_max = 0.45
	out.gravity = Vector3(0.0, -1.55, 0.0)
	out.scale_amount_min = 0.5
	out.scale_amount_max = 1.4
	var flake := SphereMesh.new()
	flake.radius = 0.011
	flake.height = 0.022
	flake.radial_segments = 5
	flake.rings = 2
	out.mesh = flake
	out.material_override = Materials.standard(color.lightened(0.05), 1.0)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func begin() -> void:
	_scoop.begin()
	var tween: Tween = _sieve.create_tween()
	tween.tween_property(_sieve, "position:y", level() + HIGH, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.25)


func press() -> void:
	if phase == Phase.SCOOP:
		_scoop.press()


func release() -> void:
	if phase == Phase.SCOOP:
		_scoop.release()


func _on_tipping() -> void:
	phase = Phase.FILL
	look_at_bowl(7.2)
	_heap.visible = true
	_heap.create_tween().tween_property(_heap, "scale", Vector3.ONE, 0.45).set_delay(0.62).set_trans(Tween.TRANS_SINE)


func work(delta: float) -> void:
	match phase:
		Phase.SCOOP:
			_scoop.work(delta)
		Phase.SHAKE:
			_shake(delta)
		Phase.LAST:
			_last(delta)
	# What lies there is taken in bit by bit, and the batter with it.
	if phase >= Phase.SHAKE:
		var gone: float = 1.0 - left
		_dark = move_toward(_dark, gone if phase == Phase.LAST else gone * 0.9, delta * (0.3 if phase == Phase.SHAKE else 0.75))
		counter.bowl.flavour(smoothstep(0.0, 1.0, _dark))
		counter.bowl.take_in(1.0 - exp(-(0.75 if phase == Phase.SHAKE else 3.0) * delta), 0.35 if phase == Phase.SHAKE else 1.7, delta)


func _shake(delta: float) -> void:
	var now: Vector2 = pointer()
	var moved: Vector2 = now - _before
	_before = now
	if absf(moved.x) > 0.0015:
		stage.begun()
		if signf(moved.x) != _way:
			# The hoop knocks against the hand.
			_way = signf(moved.x)
			if _pace > 0.15:
				stage.audio.play_limited(&"tok", 0.13, -19.0, 1.7)
	var pace: float = clampf((absf(moved.x) + absf(moved.y) * 0.35) / maxf(delta, 0.001) / BRISK, 0.0, 1.0)
	_pace = lerpf(_pace, pace, 1.0 - exp(-9.0 * delta))
	var goal: Vector2 = hand(0.62)
	var before: Vector2 = spot
	spot = spot.lerp(goal, 1.0 - exp(-22.0 * delta))
	_speed = _speed.lerp((spot - before) / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta))
	_sieve.position = Vector3(spot.x, level() + HIGH, spot.y)
	_sieve.rotation = Vector3(clampf(_speed.y * 0.02, -0.12, 0.12), 0.0, clampf(-_speed.x * 0.022, -0.16, 0.16))
	_reach = maxf(_reach, spot.length())
	left = maxf(left - delta * _pace / TIME, 0.0)
	_show_heap()
	_snow.emitting = _pace > 0.08
	if _snow.emitting:
		counter.bowl.drop_topping(spot, 0.62, delta * _pace * 1.5)
		stage.audio.hold_loop(&"powder", 0.55 * _pace, 1.3, 9.0)
		stage.audio.hold_loop(&"scrape", 0.12 * _pace, 1.9, 12.0)
	if left <= 0.0:
		phase = Phase.LAST
		_leave()


func _show_heap() -> void:
	_heap.scale = Vector3(lerpf(0.35, 1.0, sqrt(left)), maxf(left, 0.03), lerpf(0.35, 1.0, sqrt(left)))
	_heap.position.x = -_speed.x * 0.006
	_heap.visible = left > 0.01


## Two taps on the hoop for the last of it, then it is put away.
func _leave() -> void:
	_heap.visible = false
	_snow.emitting = false
	var tween: Tween = _sieve.create_tween()
	for k in range(2):
		tween.tween_property(_sieve, "rotation:z", 0.09, 0.07)
		tween.tween_property(_sieve, "rotation:z", 0.0, 0.07)
		tween.tween_callback(stage.play.bind(&"tok", -10.0, 1.25 + 0.1 * float(k)))
	tween.tween_property(_sieve, "position", _sieve.position + Vector3(3.6, 2.8, 0.4), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _last(delta: float) -> void:
	_since += delta
	if _dark >= 1.0 and _since > 1.15:
		phase = Phase.DONE
		counter.bowl.flavour(1.0)
		# All over the bowl is the careful way; it is never less than good.
		finish(0.75 + 0.25 * clampf(_reach / 0.35, 0.0, 1.0))
