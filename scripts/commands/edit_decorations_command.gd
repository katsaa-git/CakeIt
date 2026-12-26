class_name EditDecorationsCommand
extends CakeCommand
## Changes placed decorations (moved, turned, resized, recoloured, reworded)
## as one undo step. Holds each piece as it was and as it became; the pieces
## keep their ids, so later steps still find them.

var before: Array[DecorationData] = []
var after: Array[DecorationData] = []


func _init(old_pieces: Array[DecorationData], new_pieces: Array[DecorationData], new_label: String = "Move") -> void:
	before = old_pieces
	after = new_pieces
	label = new_label


func execute(model: CakeModel) -> void:
	for piece in after:
		model.replace_decoration(piece)


func revert(model: CakeModel) -> void:
	for piece in before:
		model.replace_decoration(piece)
