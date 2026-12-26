class_name RemoveDecorationsCommand
extends CakeCommand
## Takes decorations off the cake as one undo step.

var decorations: Array[DecorationData] = []


func _init(pieces: Array[DecorationData], new_label: String = "Remove") -> void:
	decorations = pieces
	label = new_label


func execute(model: CakeModel) -> void:
	for piece in decorations:
		model.remove_decoration(piece.id)


func revert(model: CakeModel) -> void:
	for piece in decorations:
		model.add_decoration(piece)
