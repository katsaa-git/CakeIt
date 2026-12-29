extends BakeStep
## Measure: everything stands ready on a checked cloth, and the hand goes from
## one thing to the next: cut the butter, pour the sugar, crack the eggs.
## What is done at each place is in measure_station.gd and its subclasses.

const GAP: float = 1.85

var stations: Array[MeasureStation] = []
var current: int = 0

var _names: Array[Label] = []
var _care: float = 0.0
var _moving: bool = false


func hint() -> String:
	return stations[0].hint() if not stations.is_empty() else ""


func build() -> void:
	var count: int = recipe.ingredients.size()
	var cloth: MeshInstance3D = KitchenProps.cloth(Vector2(GAP * float(count) + 1.1, 3.7))
	cloth.position.z = -0.3
	add_child(cloth)
	for i in range(count):
		var ingredient: IngredientDefinition = StoryContent.ingredient(recipe.ingredients[i])
		var station: MeasureStation = MeasureStation.of(ingredient.kind)
		add_child(station)
		station.position.x = (float(i) - float(count - 1) * 0.5) * GAP
		station.setup(stage, ingredient, recipe.marks[i], PourStation.ZONE, recipe.eggs)
		station.measured.connect(_on_measured)
		stations.append(station)
		var label: Label = stage.tag(station.position + MeasureStation.FRONT + Vector3(0.0, -0.1, 0.72), ingredient.display_name)
		label.modulate.a = 1.0 if i == 0 else 0.55
		_names.append(label)
	_look()
	stations[0].begin()


## The camera leans towards the thing in hand.
func _look() -> void:
	stage.look(Vector3(stations[current].position.x * 0.62, 0.86, -0.1), 0.4, 8.0)


func press() -> void:
	if not _moving:
		stations[current].press()


func release() -> void:
	if not _moving:
		stations[current].release()


func work(delta: float) -> void:
	if not _moving and stations[current].active:
		stations[current].work(delta)


func _on_measured(care: float) -> void:
	_care += care
	_moving = true
	stage.play(&"twinkle", -4.0, 0.9 + 0.1 * float(current))
	_names[current].modulate.a = 1.0
	_names[current].add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.2))
	create_tween().tween_callback(_next).set_delay(0.34)


func _next() -> void:
	if current + 1 >= stations.size():
		stage.look(Vector3(0.0, 0.8, -0.1), 0.42, 10.4)
		stage.finish(_care / float(stations.size()), "All measured!", Vector3(0.0, 1.4, 0.8))
		return
	current += 1
	_moving = false
	_names[current].modulate.a = 1.0
	_look()
	stations[current].begin()
	stage.hint_changed.emit(stations[current].hint())
