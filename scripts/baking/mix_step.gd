extends BakeStep
## Mix: everything is in the bowl; stir until it is one silky batter. What it
## is mixed with (the spoon, the hand mixer, the stand mixer) is a MixTool; the
## batter itself is the MixingBowl's.

const AT_COUNTER: bool = true

var tool: MixTool
var done: float = 0.0

var _stream: PourStream
var _finished: bool = false
var _since: float = 0.0


func hint() -> String:
	return tool.hint()


func build() -> void:
	stand_at_counter(true)
	tool = MixTool.of(stage.mixer)
	tool.stage = stage
	tool.counter = counter
	add_child(tool)
	tool.look()
	tool.build()
	_stream = PourStream.new()
	add_child(_stream)
	_stream.setup(recipe.plain_batter, false, 0.06)
	_measure()
	tool.arrive()


## Where the bowl is now, for the tool.
func _measure() -> void:
	tool.pot = to_local(counter.bowl.global_position)
	tool.wide = counter.bowl.wide()
	tool.level = tool.pot.y + counter.bowl.level()


func press() -> void:
	tool.press()


func work(delta: float) -> void:
	_measure()
	if not tool.ready_to_mix or _finished:
		_furrow(delta, false)
		return
	done = minf(done + tool.work(delta), 1.0)
	tool.done = done
	counter.bowl.stir(done, tool.spin, delta)
	_furrow(delta, true)
	if done >= 1.0:
		_finished = true
		counter.bowl.smooth_out()
		tool.leave()
		stage.play(&"tok", -9.0, 0.8)
		stage.finish(tool.care(), tool.leaving())


## It is smooth: lifted out, the batter runs off in a ribbon.
## (The stage has stopped working by then.)
func _process(delta: float) -> void:
	if not _finished:
		return
	_since += delta
	tool.spin *= exp(-2.0 * delta)
	_furrow(delta, false)
	var tip: Vector3 = tool.drip()
	var top: float = counter.bowl.global_position.y + counter.bowl.level()
	if _since < 0.95 and tip.y > top + 0.05:
		_stream.flow(tip, Vector3(tip.x, top, tip.z))
		counter.bowl.furrow(PackedVector2Array([Vector2(tip.x - tool.pot.x, tip.z - tool.pot.z) + Vector2.from_angle(_since * 9.0) * 0.1]), 0.0, delta, 2.0)


func _furrow(delta: float, working: bool) -> void:
	counter.bowl.furrow(tool.touches() if working else PackedVector2Array(), tool.spin, delta, lerpf(2.6, 1.0, done) if not _finished else 2.4)
