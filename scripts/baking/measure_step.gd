extends BakeStep
## Measure: everything stands where it always stands, and the recipe says what
## goes in. Take the things in any order; each has its own small action (see
## measure_station.gd) and goes straight into the bowl.

const AT_COUNTER: bool = true

var station: MeasureStation

var _care: float = 0.0
var _count: int = 0


func hint() -> String:
	return "Everything on the card goes in. Start with whatever you like"


func build() -> void:
	stand_at_counter(false)
	stage.notes["dense"] = 0.0
	_step_back()


## The whole counter in view, and a free hand.
func _step_back() -> void:
	counter.choosing = true
	stage.look(Vector3(0.0, 0.8, -0.95), 0.5, 11.2)


func press() -> void:
	if station != null:
		station.press()
		return
	var item: CounterItem = counter.pointed_at()
	if item == null:
		return
	if not item.needed:
		counter.shake(item)
		stage.play(&"tock", -12.0, 1.1)
		var called: String = item.ingredient.display_name.to_lower()
		stage.hint_changed.emit("The %s will have its turn once it's mixed" % called if item.later else "No %s in this one" % called)
		return
	counter.choosing = false
	station = MeasureStation.of(item.ingredient.kind)
	counter.top.add_child(station)
	station.setup(counter, item)
	station.measured.connect(_on_measured)
	stage.hint_changed.emit(station.hint())
	station.begin()


func move() -> void:
	if station != null:
		station.move()


func release() -> void:
	if station != null:
		station.release()


func work(delta: float) -> void:
	if station != null:
		station.work(delta)


func _on_measured(care: float) -> void:
	_care += care
	_count += 1
	# (It still tidies up after itself; the hand is free already.)
	station = null
	if counter.is_ready():
		stage.finish(_care / float(_count), 0.5)
		return
	_step_back()
