class_name FillStepMaths
extends RefCounted
## How a cake of the ordered height divides into sponge and filling, so the
## stacked cake is exactly the one that arrives on the decorating stand.

const FILLING: float = 0.07
## A cake with heaped flour stays this much lower.
const LOWER: float = 0.08


static func height(order: OrderDefinition, dense: float = 0.0) -> float:
	return order.height * (1.0 - LOWER * clampf(dense, 0.0, 1.0))


static func slab_height(order: OrderDefinition, dense: float = 0.0) -> float:
	return (height(order, dense) - FILLING * float(order.layers - 1)) / float(order.layers)


## Where a layer's underside is, counted from the bottom layer (0).
static func slab_y(order: OrderDefinition, layer: int, dense: float = 0.0) -> float:
	return float(layer) * (slab_height(order, dense) + FILLING)
