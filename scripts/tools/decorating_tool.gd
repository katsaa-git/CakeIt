class_name DecoratingTool
extends Node
## Base class for the decorating tools (piping, coat, decorations, tiers).
## The ToolController feeds each active tool the current pointer hit every
## frame and forwards left-button presses and releases.

var context: EditorContext
var tool_id: StringName = &""
## Every pointer position since the last update, oldest first, while the left
## button is held. A quick hand moves far between two frames; tools that draw
## follow this instead of jumping straight to where the pointer ended up.
var trail := PackedVector2Array()


func setup(new_context: EditorContext) -> void:
	context = new_context


func activate() -> void:
	pass


func deactivate() -> void:
	pass


## Left button pressed over the cake (hit may be null when over empty space).
## Return true if the tool started something.
func press(_hit: CakePicker.Hit, _screen_position: Vector2) -> bool:
	return false


func release() -> void:
	pass


## Completes whatever is going on right away (before an undo).
func finish_now() -> void:
	release()


## Called every frame while the tool is active.
func update(_delta: float, _hit: CakePicker.Hit, _screen_position: Vector2) -> void:
	pass


## True while a press is in progress (piping, scattering...).
func is_busy() -> bool:
	return false


## The mouse cursor over the cake.
func cursor_shape() -> Input.CursorShape:
	return Input.CURSOR_ARROW


## True if a press here is for the tool even on the rim of the stand.
func claims_pointer(_hit: CakePicker.Hit, _screen_position: Vector2) -> bool:
	return false


## A key press (or repeat) offered to the tool first. True: it was used.
func handle_key(_key: InputEventKey) -> bool:
	return false


## A wheel step with Ctrl or Shift held, offered to the tool first.
func handle_wheel(_direction: float, _ctrl: bool, _shift: bool) -> bool:
	return false


## True while the tool works on top of placed decorations as well as the cake.
func builds_on_pieces() -> bool:
	return false


## True when the tool draws its own cursor in 3D (the OS cursor is hidden).
func hides_cursor() -> bool:
	return false
