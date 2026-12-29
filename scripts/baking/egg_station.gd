class_name EggStation
extends MeasureStation
## Eggs: the egg is in the hand. Flick it against the bowl, then drag its
## halves apart.
##
## How hard it hits is measured against how fast this player usually moves the
## mouse, never in pixels, so a slow mouse and a quick one work the same:
##   soft  a hairline crack; the next tap always opens it
##   good  a clean crack
##   hard  it opens too, but a bit of shell falls in and has to be fished out

enum Phase { COMING, HAND, SPLIT, FISH }

## Times the usual speed.
const SOFT: float = 1.3
const HARD: float = 6.5
const HOVER := Vector3(2.3, 1.95, 0.25)
const OVER := Vector3(0.05, 1.98, 0.2)
## How far the halves are dragged apart, as a part of the screen's height.
const APART: float = 0.1

var phase: Phase = Phase.COMING
var egg: Node3D
var bit: Node3D
var done: int = 0

var _halves: Array[Node3D] = []
var _shell: MeshInstance3D
var _crack: Node3D
var _taps: int = 0
var _pull: float = 0.0
## How far the hand has dragged: letting go early does not lose it.
var _dragged: float = 0.0
var _pressed_at := Vector2.ZERO
var _touching: bool = false
var _since: float = 1.0
var _care: float = 0.0
var _slipped: float = 0.0
var _holding: bool = false
var _bit_home := Vector3.ZERO
## The last moments of the mouse: time, x, y.
var _track: Array[Vector3] = []
var _quick: float = 0.0
## This player's own usual speed, in screen heights a second.
var _usual: float = 0.8


func hint() -> String:
	return "Flick the egg against the edge of the bowl"


func begin() -> void:
	stage.look(Vector3(0.95, 1.05, 0.0), 0.44, 7.9, 0.03)
	_fetch()


func _fetch() -> void:
	phase = Phase.COMING
	_taps = 0
	_pull = 0.0
	_dragged = 0.0
	var lying := item.node.get_node("Egg%d" % done) as Node3D
	egg = Node3D.new()
	counter.top.add_child(egg)
	egg.global_transform = lying.global_transform
	lying.visible = false
	_shell = Pantry.egg(done)
	egg.add_child(_shell)
	stage.play(&"tok", -13.0, 1.5)
	var from: Vector3 = egg.position
	var turn: Quaternion = egg.quaternion
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		egg.position = from.lerp(HOVER, t) + Vector3(0.0, sin(t * PI) * 0.35, 0.0)
		egg.quaternion = turn.slerp(Quaternion(Vector3.BACK, 0.4), t), 0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		phase = Phase.HAND
		_touching = false
		_since = 0.0)


# --- How fast the mouse goes ------------------------------------------------------------

func move() -> void:
	feel(float(Time.get_ticks_usec()) / 1000000.0, pointer())


## The mouse was at `p` (in screen heights) at `now` seconds.
func feel(now: float, p: Vector2) -> void:
	_track.append(Vector3(now, p.x, p.y))
	while _track.size() > 2 and now - _track[0].x > 0.08:
		_track.pop_front()
	if _track.size() < 2:
		return
	var way: float = 0.0
	var span: float = 0.0
	for i in range(1, _track.size()):
		way += Vector2(_track[i].y - _track[i - 1].y, _track[i].z - _track[i - 1].z).length()
		# (After a rest the first move did not take as long as the rest did.)
		span += minf(_track[i].x - _track[i - 1].x, 0.03)
	var speed: float = way / maxf(span, 0.03)
	_quick = maxf(_quick, speed)
	if speed > 0.05:
		# (By time, not by event: a gaming mouse sends ten times as many.)
		var last: float = minf(_track[-1].x - _track[-2].x, 0.03)
		_usual = clampf(lerpf(_usual, speed, 1.0 - exp(-last / 2.5)), 0.2, 2.0)


## How hard a touch is right now, in times the usual speed.
func force() -> float:
	return _quick / _usual


func work(delta: float) -> void:
	_since += delta
	_quick *= exp(-7.0 * delta)
	match phase:
		Phase.HAND:
			_carry(delta)
		Phase.SPLIT:
			_part(delta)
		Phase.FISH:
			_fish(delta)


# --- Against the bowl ---------------------------------------------------------------------

func _carry(delta: float) -> void:
	var hand: Vector3 = on_wall(HOVER.z)
	hand = Vector3(clampf(hand.x, -2.6, 4.2), clampf(hand.y, 0.4, 3.0), HOVER.z)
	var before: Vector3 = egg.position
	var goal: Vector3 = before.lerp(hand, 1.0 - exp(-24.0 * delta))
	# The bowl is in the way: the egg meets its rim.
	var near: float = clampf(goal.x, -MixingBowl.RIM, MixingBowl.RIM)
	var rim := Vector3(near, MixingBowl.TALL, HOVER.z)
	var off := Vector2(goal.x - rim.x, goal.y - rim.y)
	var hit: bool = false
	const ROOM: float = 0.27
	if goal.y < MixingBowl.TALL:
		# Beside the bowl, whose side slants away below.
		var side: float = signf(before.x) * (MixingBowl.RIM + 0.24)
		if absf(goal.x) < absf(side):
			goal.x = side
			hit = true
	elif off.length() < ROOM:
		var out: Vector2 = off.normalized() if off.length() > 0.01 else Vector2.UP
		goal = Vector3(rim.x + out.x * ROOM, rim.y + out.y * ROOM, goal.z)
		hit = true
	egg.position = goal
	egg.rotation.z = lerpf(egg.rotation.z, 0.4 - clampf((goal.x - before.x) / maxf(delta, 0.001) * 0.05, -0.5, 0.5), 1.0 - exp(-10.0 * delta))
	if hit and not _touching and _since > 0.22:
		_tap(force())
	_touching = hit


func _tap(strength: float) -> void:
	_since = 0.0
	stage.begun()
	stage.context.camera.nudge(Vector3.LEFT, 0.012)
	_taps += 1
	if strength < SOFT and _taps < 2:
		stage.play(&"crack", -13.0, 1.5)
		egg.add_child(_crack_line(0.12, 0.42))
		stage.hint_changed.emit("Only a hairline. Once more")
		_care += 0.45
		return
	var hard: bool = strength > HARD
	_care += 0.45 if _taps > 1 else (0.7 if hard else 1.0)
	stage.play(&"crack", -2.0 if hard else -5.0, 0.85 if hard else 1.05)
	bit = _shell_bit() if hard else null
	_ready_to_split()


## A thin dark line round the egg, from `from` to `to` of the way.
func _crack_line(from: float, to: float) -> MeshInstance3D:
	var line := PackedVector3Array()
	var thin := PackedFloat32Array()
	var steps: int = maxi(int((to - from) * 44.0), 5)
	for k in range(steps + 1):
		var t: float = float(k) / float(steps)
		var u: float = lerpf(from, to, t)
		line.append(KitchenProps._egg_at(u, KitchenProps.jag(u)) * 1.006)
		thin.append(0.0075 * minf(minf(t, 1.0 - t) * 5.0 + 0.25, 1.0))
	var out := MeshArrays.new()
	DecorationBuilder.add_tube(out, line, thin, Color.WHITE, 5)
	return Pantry.node(out.to_mesh(), Materials.standard(Color(0.3, 0.2, 0.14), 0.9))


func _ready_to_split() -> void:
	phase = Phase.COMING
	for child in egg.get_children():
		child.queue_free()
	_halves.clear()
	for upper: bool in [true, false]:
		var half := Node3D.new()
		half.add_child(Pantry.node(Pantry.kept("half%s" % upper, KitchenProps.shell_half.bind(upper)), Pantry.eggshell(done)))
		half.add_child(Pantry.node(Pantry.kept("half%s" % upper, KitchenProps.shell_half.bind(upper)), KitchenProps.shell_inside()))
		egg.add_child(half)
		_halves.append(half)
	_crack = _crack_line(0.0, 1.0)
	egg.add_child(_crack)
	stage.hint_changed.emit("Now drag the halves apart")
	var tween: Tween = create_tween()
	tween.tween_property(egg, "position", OVER, 0.26).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(egg, "rotation", Vector3(0.0, 0.0, PI * 0.5), 0.26)
	tween.tween_callback(func() -> void:
		phase = Phase.SPLIT
		_pressed_at = pointer())


# --- Apart ----------------------------------------------------------------------------------

func press() -> void:
	_pressed_at = pointer()
	if phase == Phase.FISH:
		_holding = stage.on_screen(bit.global_position).distance_to(stage.pointer) < stage.get_viewport().get_visible_rect().size.y * 0.09
		_slipped = 0.0


func release() -> void:
	if phase == Phase.FISH and _holding:
		_holding = false
		# Well on its way out is out.
		if Vector2(bit.position.x - _bit_home.x, bit.position.z - _bit_home.z).length() > 0.35:
			_bit_out()


func _part(delta: float) -> void:
	if stage.pressed:
		_dragged = maxf(_dragged, clampf(_pressed_at.distance_to(pointer()) / APART, 0.0, 1.0))
		# Most of the way is all the way, however quick the hand was.
		if _dragged > 0.8:
			_dragged = 1.0
	if _dragged > _pull + 0.002:
		_pull = lerpf(_pull, _dragged, 1.0 - exp(-26.0 * delta))
		stage.audio.play_limited(&"crack", 0.11, -17.0, 1.7)
	if not stage.pressed:
		_pressed_at = pointer()
	_open(_pull)
	if _pull > 0.9:
		_spill()


func _open(t: float) -> void:
	# (The egg lies on its side: up is left.)
	_crack.visible = t < 0.04
	for k in range(2):
		var side: float = 1.0 if k == 0 else -1.0
		_halves[k].position = Vector3(0.05 * t, side * 0.19 * t, 0.0)
		_halves[k].rotation.z = -side * 0.62 * t


func _spill() -> void:
	phase = Phase.COMING
	stage.begun()
	var yolk: Node3D = KitchenProps.yolk()
	counter.top.add_child(yolk)
	yolk.position = egg.position + Vector3(0.0, -0.12, 0.0)
	yolk.scale = Vector3(0.6, 1.3, 0.6)
	var last: bool = done + 1 >= counter.recipe.eggs
	counter.bowl.drop_in(yolk, false, 1.0 / float(counter.recipe.eggs))
	var tween: Tween = create_tween()
	tween.tween_method(_open, 1.0, 1.5, 0.14)
	tween.tween_interval(0.12)
	tween.tween_callback(func() -> void: stage.play(&"plop", -4.0, 1.0 + 0.12 * float(done)))
	if bit != null:
		counter.bowl.add_child(bit)
		# At the front, on top of whatever is there, where it is easy to see.
		var spot := Vector2(0.24, 0.5)
		bit.position = Vector3(spot.x, 2.0, spot.y)
		var fall: Tween = bit.create_tween()
		fall.tween_property(bit, "position:y", counter.bowl.level() + 0.07 + counter.bowl.ground(spot), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_throw_away(egg, tween)
	done += 1
	tween.tween_callback(func() -> void:
		if bit != null:
			_bit_home = bit.position
			phase = Phase.FISH
			stage.look(Vector3(0.25, 0.85, 0.1), 0.72, 6.0)
			stage.hint_changed.emit("A bit of shell got in. Drag it out")
		elif last:
			_finish()
		else:
			_fetch())


## The shells land in the little enamel bowl.
func _throw_away(shells: Node3D, tween: Tween) -> void:
	var from: Vector3 = shells.position
	var goal: Vector3 = KitchenCounter.SCRAPS + Vector3(0.09 * float(done % 2) - 0.04, 0.3 + 0.1 * float(done), 0.05)
	tween.tween_method(func(t: float) -> void:
		shells.position = from.lerp(goal, t) + Vector3(0.0, sin(t * PI) * 0.45, 0.0)
		shells.rotation = Vector3(0.7 * t, 0.9 * t * float(1 + done % 2), PI * 0.5 + 0.8 * t), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: stage.play(&"tok", -12.0, 1.7))


# --- Fishing ---------------------------------------------------------------------------------

func _shell_bit() -> Node3D:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 5, 9, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var reach: float = (0.085 + 0.022 * sin(a * 3.0 + 1.0) + 0.012 * sin(a * 5.0)) * (1.0 - v)
		return Vector3(cos(a) * reach, 0.03 * (1.0 - pow(reach / 0.1, 2.0)), sin(a) * reach),
		func(_u: float, _v: float) -> Color: return Color(1.0, 0.0, 0.0))
	var root := Node3D.new()
	root.add_child(Pantry.node(out.to_mesh(), KitchenProps.shell_material(Pantry.EGGS[done % Pantry.EGGS.size()].darkened(0.12))))
	root.rotation = Vector3(0.25, 0.6, 0.2)
	return root


func _fish(delta: float) -> void:
	var goal: Vector3 = _bit_home
	var grip: float = 9.0
	if _holding:
		_slipped += delta
		var hand: Vector3 = counter.bowl.to_local(counter.top.to_global(on_level(MixingBowl.TALL * 0.8)))
		var out: float = Vector2(hand.x, hand.z).length() / MixingBowl.RIM
		goal = Vector3(hand.x, maxf(_bit_home.y, MixingBowl.TALL * clampf(out * 1.3, 0.0, 1.25)), hand.z)
		# Egg white is slippery: it lags behind the finger at first.
		grip = lerpf(3.5, 17.0, smoothstep(0.0, 0.3, _slipped))
	bit.position = bit.position.lerp(goal, 1.0 - exp(-grip * delta))
	if Vector2(bit.position.x, bit.position.z).length() > MixingBowl.RIM * 0.9:
		_bit_out()


func _bit_out() -> void:
	phase = Phase.COMING
	var piece: Node3D = bit
	bit = null
	stage.begun()
	piece.reparent(counter.top)
	stage.play(&"plip", -8.0, 1.5)
	var from: Vector3 = piece.position
	var goal: Vector3 = KitchenCounter.SCRAPS + Vector3(0.15, 0.27, 0.12)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		piece.position = from.lerp(goal, t) + Vector3(0.0, sin(t * PI) * 0.6, 0.0)
		piece.rotation.x = t * 5.0, 0.0, 1.0, 0.3)
	tween.tween_callback(func() -> void:
		stage.play(&"tick", -10.0, 1.3)
		if done >= counter.recipe.eggs:
			_finish()
		else:
			stage.look(Vector3(0.95, 1.05, 0.0), 0.44, 7.9, 0.03)
			stage.hint_changed.emit("One more: a lighter flick this time")
			_fetch())


func _finish() -> void:
	item.taken = false
	item.used = true
	finish(_care / float(counter.recipe.eggs))
