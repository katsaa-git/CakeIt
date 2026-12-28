@tool
class_name StandDefinition
extends Resource
## A cake stand (one .tres per stand in data/stands/). The plate is always the
## same size and height, so cakes, the camera and the turntable don't care
## which one is there; everything else is up to the stand.

enum Surface { GLAZE, MARBLE, WOOD, BRUSHED }

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var sort_order: int = 0
@export_group("Pedestal")
## (distance from the middle, height), from the floor up to 0.8.
@export var pedestal: PackedVector2Array
@export var foot_waves: int = 0
@export_range(0.0, 0.2) var foot_depth: float = 0.03
## Rings of trim round the pedestal: (from height, to height).
@export var trim_bands: PackedVector2Array
## Height of a ring of beads round the pedestal, 0 for none.
@export var foot_beads: float = 0.0
@export_group("Plate")
@export var rim_waves: int = 0
@export_range(0.0, 0.1) var rim_depth: float = 0.012
## A raised lip round the plate; otherwise its edge is plainly rounded.
@export var lip: bool = true
@export var trim_rim: bool = true
## Beads along the edge of the plate, 0 for none.
@export var beads: int = 0
@export_group("Look")
@export var plate_surface: Surface = Surface.GLAZE
@export var foot_surface: Surface = Surface.GLAZE
@export var plate_color: Color = Color(0.94, 0.91, 0.86)
@export var foot_color: Color = Color(0.94, 0.91, 0.86)
@export var trim_color: Color = Color(0.89, 0.66, 0.6)
## 1 makes that part metal.
@export_range(0.0, 1.0) var plate_metal: float = 0.0
@export_range(0.0, 1.0) var foot_metal: float = 0.0
@export_range(0.0, 1.0) var trim_metal: float = 0.0


func validate() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or display_name.is_empty():
		out.append("needs an id and a name")
	if pedestal.size() < 4 or absf(pedestal[pedestal.size() - 1].y - Turntable.STAND_HEIGHT) > 0.001:
		out.append("the pedestal must reach the plate")
	for i in range(1, pedestal.size()):
		if pedestal[i].y < pedestal[i - 1].y - 0.001:
			out.append("the pedestal goes back down at point %d" % i)
	return out
