extends BakeStep
## The step that is only this cake's own. The recipe names one or more
## SignatureActs; they are done one after another over the mixed batter.

const AT_COUNTER: bool = true

var act: SignatureAct

var _index: int = -1
var _care: float = 0.0


func hint() -> String:
	return act.hint() if act != null else ""


func build() -> void:
	stand_at_counter(true)
	counter.make_room()
	counter.bowl.smooth_out()
	_next()


func _next() -> void:
	_index += 1
	if _index >= recipe.signature.size():
		stage.finish(_care / float(_index), 0.35)
		return
	counter.bowl.turn_from(recipe.batter_after(_index), recipe.batter_after(_index + 1))
	counter.bowl.flavour(0.0)
	act = SignatureAct.of_kind(recipe.signature[_index])
	act.last_use = recipe.specials.find(recipe.specials[_index], _index + 1) < 0
	counter.top.add_child(act)
	act.setup(counter, counter.item_of(recipe.specials[_index]))
	act.measured.connect(func(care: float) -> void:
		_care += care
		_next())
	if _index > 0:
		stage.hint_changed.emit(act.hint())
	act.begin()


func press() -> void:
	act.press()


func move() -> void:
	act.move()


func release() -> void:
	act.release()


func work(delta: float) -> void:
	act.work(delta)
