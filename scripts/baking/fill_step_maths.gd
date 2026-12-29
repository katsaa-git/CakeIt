class_name FillStepMaths
extends RefCounted
## How a cake of the ordered height divides into sponge and filling, so the
## stacked cake is exactly the one that arrives on the decorating stand.

const FILLING: float = 0.07


static func slab_height(order: OrderDefinition) -> float:
	return (order.height - FILLING * float(order.layers - 1)) / float(order.layers)


## Where a layer's underside is, counted from the bottom layer (0).
static func slab_y(order: OrderDefinition, layer: int) -> float:
	return float(layer) * (slab_height(order) + FILLING)
