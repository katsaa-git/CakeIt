class_name FruitSkin
extends RefCounted
## What fruit.gdshader draws on a surface, sent in the texture coordinates.

enum Kind { PLAIN, FIG_CUT, CITRUS_CUT, KIWI_CUT, BLOOM, FIG_SKIN, ARIL, PEEL, CHERRY, LEMON_CUT, KIWI_SKIN, DRUPELET }


## Texture coordinates for a place `at` (within -2..2) on that skin.
static func chart(skin: int, at: Vector2) -> Vector2:
	return Vector2(float(skin) * 8.0 + at.x, at.y)
