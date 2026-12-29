class_name MixTool
extends Node3D
## What the batter is mixed with. This one is the wooden spoon; the mixers
## (hand_mixer.gd, stand_mixer.gd) do the same things their own way. The
## mixing step looks after the bowl and the batter, the tool after the hand.

var stage: BakingStage
var counter: KitchenCounter
## The bowl: its middle, and how wide the batter is and how high it stands.
var pot := Vector3.ZERO
var wide: float = 1.3
var level: float = 0.7
## How smooth the batter is, 0 to 1 (set by the step).
var done: float = 0.0
## In the hand, and at work.
var ready_to_mix: bool = false
## How fast the batter is carried round, in radians a second.
var spin: float = 0.0

## Where it is in the bowl (from its middle), and how fast it moves.
var spot := Vector2(0.4, 0.3)
var speed := Vector2.ZERO
var _time: float = 0.0
var _round: float = 0.0
var _loose: float = 0.0
var _body: Node3D


static func of(id: StringName) -> MixTool:
	match id:
		&"hand_mixer":
			return HandMixer.new()
		&"stand_mixer":
			return StandMixer.new()
	return MixTool.new()


func look() -> void:
	stage.look(Vector3(0.0, 0.72, 0.0), 0.74, 7.6)


func build() -> void:
	pass


func hint() -> String:
	return "Hold the button and stir until it's smooth"


## Everything is in the bowl: into the hand with it.
func arrive() -> void:
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(BakeProps.spoon())
	_body.position = pot + Vector3(spot.x, 3.4, spot.y)
	ready_to_mix = true


func press() -> void:
	stage.begun()


## The batter's points that are pushed right now, from the bowl's middle.
func touches() -> PackedVector2Array:
	return PackedVector2Array([spot]) if stage.pressed else PackedVector2Array()


## Follows the mouse on a spring. `grip` is how firmly: thick batter holds the
## spoon back, so it trails behind the hand; `most` is as fast as it goes.
func follow(delta: float, grip: float, most: float) -> void:
	var goal: Vector3 = stage.on_level(level) - pot
	var flat := Vector2(goal.x, goal.z).limit_length(wide * 0.76)
	# In small steps: a stiff spring and one long frame do not go together.
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, 0.008)
		if stage.pressed:
			speed += ((flat - spot) * grip - speed * 2.0 * sqrt(grip)) * step
		else:
			speed *= exp(-9.0 * step)
		speed = speed.limit_length(most)
		spot = (spot + speed * step).limit_length(wide * 0.76)
		left -= step


## One frame of mixing; gives back how much smoother the batter got.
func work(delta: float) -> float:
	_time += delta
	var before: Vector2 = spot
	var rough: float = (1.0 - done) * (1.0 - done)
	# At first the spoon has to be pulled through, and catches on the lumps; by
	# the end it glides.
	var lump: float = sin(spot.x * 9.0 + 1.0) * sin(spot.y * 8.0 + _time * 0.7)
	follow(delta, lerpf(30.0, 260.0, smoothstep(0.0, 0.9, done)), lerpf(3.4, 11.0, done) * (1.0 - 0.45 * rough * maxf(lump, 0.0)))
	var moved: Vector2 = spot - before
	var turned: float = 0.0
	if spot.length() > 0.14 and before.length() > 0.14:
		turned = wrapf(spot.angle() - before.angle(), -PI, PI)
	# Round and round counts most, but any stirring gets there.
	var effort: float = maxf(absf(turned), moved.length() / wide * 0.6)
	_round += absf(turned)
	_loose += maxf(effort - absf(turned), 0.0)
	# The batter follows the spoon; thin and smooth, it coasts on by itself.
	var pull: float = 5.0 if stage.pressed else lerpf(6.0, 1.1, done)
	spin = lerpf(spin, turned / maxf(delta, 0.001), 1.0 - exp(-pull * delta))
	var shake: float = rough * minf(speed.length() * 0.2, 1.0)
	var foot := pot + Vector3(spot.x + sin(_time * 37.0) * 0.022 * shake, level - pot.y - 0.16 + sin(_time * 29.0) * 0.03 * shake, spot.y)
	_body.position = _body.position.lerp(foot, 1.0 - exp(-lerpf(18.0, 30.0, done) * delta))
	# It leans back against the drag, most of all while the batter is stiff.
	var lean: Vector2 = speed * lerpf(0.075, 0.028, done)
	_body.rotation = Vector3(-0.3 + spot.y * 0.16 + lean.y, spot.angle() * 0.12, -0.3 - spot.x * 0.16 - lean.x)
	if effort > 0.002:
		var pace: float = clampf(speed.length() * 0.16, 0.0, 1.0)
		stage.audio.hold_loop(&"trickle", pace * lerpf(0.25, 0.5, done), 0.5 + 0.3 * done, 5.0)
		stage.audio.hold_loop(&"scrape", pace * 0.4 * rough, 0.6, 6.0)
		if spot.length() > wide * 0.7:
			stage.audio.play_limited(&"tok", 0.45, -17.0, 0.8 + 0.1 * done)
		if rough > 0.35:
			stage.audio.play_limited(&"squish", 0.38, -17.0, 0.75)
	return effort / (TAU * 6.0)


## 0.7 to 1: round and round is the careful way.
func care() -> float:
	return 0.7 + 0.3 * _round / maxf(_round + _loose * 3.0, 0.01)


## Up out of the batter, a moment to let it run off, and away.
func leave() -> void:
	ready_to_mix = false
	var tween: Tween = _body.create_tween()
	tween.tween_property(_body, "position:y", level + 0.95, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_body, "rotation", Vector3(-0.55, 0.0, -0.35), 0.4)
	tween.tween_interval(0.45)
	tween.tween_property(_body, "position:y", 5.4, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


## How long that takes.
func leaving() -> float:
	return 1.2


## Where batter runs off it.
func drip() -> Vector3:
	return _body.to_global(Vector3(0.0, -0.08, 0.0))
