class_name MeasureStation
extends Node3D
## What the hand does with one ingredient, from the moment it is taken until
## it is in the bowl. Subclasses: pour it (sugar, milk), cut it (butter), crack
## it (eggs), scoop and level it (flour, cocoa).
##
## A station is a child of the counter's `top`, so its space is the wood's.

## It is in the bowl; `care` 0 to 1.
signal measured(care: float)

var stage: BakingStage
var counter: KitchenCounter
var item: CounterItem


static func of(kind: IngredientDefinition.Kind) -> MeasureStation:
	match kind:
		IngredientDefinition.Kind.BUTTER:
			return ButterStation.new()
		IngredientDefinition.Kind.EGG:
			return EggStation.new()
		IngredientDefinition.Kind.SCOOP:
			return ScoopStation.new()
	return PourStation.new()


func setup(new_counter: KitchenCounter, new_item: CounterItem) -> void:
	counter = new_counter
	stage = counter.stage
	item = new_item
	item.taken = true
	build()


func build() -> void:
	pass


func hint() -> String:
	return ""


## The hand has it.
func begin() -> void:
	pass


func press() -> void:
	pass


func move() -> void:
	pass


func release() -> void:
	pass


func work(_delta: float) -> void:
	pass


## In the bowl, and crossed off the card.
func finish(care: float) -> void:
	item.used = true
	counter.cross_off(item.ingredient.id)
	measured.emit(care)


## The mouse in this station's space, on a level plane or an upright one.
func on_level(y: float) -> Vector3:
	return to_local(stage.on_level(to_global(Vector3(0.0, y, 0.0)).y))


func on_wall(z: float) -> Vector3:
	return to_local(stage.on_wall(z))


## The mouse in parts of the screen's height, so that neither the size of the
## window nor the kind of mouse matters.
func pointer() -> Vector2:
	return stage.pointer / stage.get_viewport().get_visible_rect().size.y
