class_name CounterItem
extends RefCounted
## One ingredient standing on the counter: where it belongs, how easily it is
## pointed at, and whether it is in the bowl already.

var ingredient: IngredientDefinition
var node: Node3D
var place := Vector3.ZERO
var turn: float = 0.0
## Pointing at it means near the line from its foot to its top.
var foot := Vector3.ZERO
var top := Vector3.ZERO
var reach: float = 0.4
## The recipe asks for it (then how much), or it only lives here.
var needed: bool = false
var mark: float = 0.5
## The recipe asks for it, but only after mixing.
var later: bool = false
var used: bool = false
## In somebody's hand: the counter leaves it alone.
var taken: bool = false
var lift: float = 0.0


## It lifts a little when it is pointed at, and settles again.
func settle(hovered: bool, delta: float) -> void:
	if taken:
		return
	lift = lerpf(lift, 1.0 if hovered else 0.0, 1.0 - exp(-14.0 * delta))
	node.position = place + Vector3(0.0, 0.11 * lift, 0.05 * lift)
	node.rotation = Vector3(-0.03 * lift, turn, 0.0)
