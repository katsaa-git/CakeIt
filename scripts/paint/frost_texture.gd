class_name FrostTexture
extends Resource
## A pattern the spatula can comb into the frosting (data/textures/). The
## pattern belongs to the cake, not to the hand: brushing over it reveals it,
## so lines always meet, however unsteady the stroke.

enum Pattern { LINES, WAVES, SWIRL, FREEHAND }

@export var id: StringName = &""
@export var display_name: String = ""
@export var hint: String = ""
@export var sort_order: int = 0
@export var pattern: Pattern = Pattern.LINES
## Distance between ridges, in game units (0.1 = 1 cm).
@export var spacing: float = 0.1
## Ridge height at full depth.
@export var height: float = 0.012
## How often it repeats round the tier (waves, slanting folds).
@export var turns: int = 12
