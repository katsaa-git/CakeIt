class_name MeasureStation
extends Node3D
## One place at the counter in the measuring step: an ingredient, where it
## comes from and what it goes into. Subclasses say what the hand does there.

## Measured, `care` 0 to 1.
signal measured(care: float)

const BACK := Vector3(0.0, 0.0, -1.2)
const FRONT := Vector3(0.0, 0.0, 0.5)

var stage: BakingStage
var glass: MeasureGlass
## The player's hand is here now.
var active: bool = false


static func of(kind: IngredientDefinition.Kind) -> MeasureStation:
	match kind:
		IngredientDefinition.Kind.BUTTER:
			return ButterStation.new()
		IngredientDefinition.Kind.EGG:
			return EggStation.new()
	return PourStation.new()


func setup(new_stage: BakingStage, ingredient: IngredientDefinition, mark: float, zone: float, eggs: int) -> void:
	stage = new_stage
	glass = MeasureGlass.new()
	add_child(glass)
	glass.setup(ingredient, mark, zone, eggs)
	glass.position = FRONT
	glass.show_band(false)
	build()


func build() -> void:
	pass


func hint() -> String:
	return ""


## The hand comes here.
func begin() -> void:
	active = true
	glass.show_band(true)


func press() -> void:
	pass


func release() -> void:
	pass


func work(_delta: float) -> void:
	pass


## Done here: a heart, a little sound, and on.
func finish(care: float) -> void:
	active = false
	glass.show_band(false)
	stage.juice.hearts(glass.top() + Vector3(0.0, 0.25, 0.3), 5)
	measured.emit(care)
