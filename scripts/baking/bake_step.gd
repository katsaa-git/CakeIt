class_name BakeStep
extends Node3D
## One step of baking: its own few things on the counter and one mouse action.
## Every step sets itself up from the order alone, so the Story can go on from
## any of them. Nothing here can go wrong: imprecise work is rounded off, and
## careful work is only remembered as `care` (0 to 1) for a small bonus.

var stage: BakingStage
var order: OrderDefinition
var recipe: RecipeDefinition


## Says what to do in one short line.
func hint() -> String:
	return ""


## Puts everything in place. Local space is world space once it has slid in.
func build() -> void:
	pass


## The mouse button goes down, moves (also while it is up), and is let go.
func press() -> void:
	pass


func move() -> void:
	pass


func release() -> void:
	pass


## Every frame, once the step is in place.
func work(_delta: float) -> void:
	pass


## The step is done in another part of the bakery, which it brings along. (Such
## a script has a constant ELSEWHERE.)
func is_elsewhere() -> bool:
	return (get_script() as GDScript).get_script_constant_map().has("ELSEWHERE")


## The step uses the cake stand, which then slides in with it.
func needs_stand() -> bool:
	return false
