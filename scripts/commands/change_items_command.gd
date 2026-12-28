class_name ChangeItemsCommand
extends CakeCommand
## Changes, adds or takes away any mix of piping and decorations as one undo
## step: everything in the `out` lists goes, everything in the `in` lists
## comes. Something that is only changed is in both, with the same id.

var pieces_out: Array[DecorationData] = []
var pieces_in: Array[DecorationData] = []
var strokes_out: Array[StrokeData] = []
var strokes_in: Array[StrokeData] = []


func _init(new_label: String = "Change") -> void:
	label = new_label


func is_empty() -> bool:
	return pieces_out.is_empty() and pieces_in.is_empty() and strokes_out.is_empty() and strokes_in.is_empty()


func execute(model: CakeModel) -> void:
	_swap(model, pieces_out, pieces_in, strokes_out, strokes_in)


func revert(model: CakeModel) -> void:
	_swap(model, pieces_in, pieces_out, strokes_in, strokes_out)


static func _swap(model: CakeModel, old_pieces: Array[DecorationData], new_pieces: Array[DecorationData],
		old_strokes: Array[StrokeData], new_strokes: Array[StrokeData]) -> void:
	for stroke in old_strokes:
		model.remove_stroke(stroke.id)
	for piece in old_pieces:
		model.remove_decoration(piece.id)
	for stroke in new_strokes:
		model.add_stroke(stroke)
	for piece in new_pieces:
		model.add_decoration(piece)
