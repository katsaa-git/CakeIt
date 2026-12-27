class_name AddStrokeCommand
extends CakeCommand
## Adds one piped stroke, and its copies when it repeats round the cake.

var stroke: StrokeData
var copies: Array[StrokeData] = []


func _init(new_stroke: StrokeData, new_copies: Array[StrokeData] = []) -> void:
	stroke = new_stroke
	copies = new_copies
	label = "Piping"


func execute(model: CakeModel) -> void:
	model.add_stroke(stroke)
	for copy in copies:
		model.add_stroke(copy)


func revert(model: CakeModel) -> void:
	for i in range(copies.size() - 1, -1, -1):
		model.remove_stroke(copies[i].id)
	model.remove_stroke(stroke.id)
