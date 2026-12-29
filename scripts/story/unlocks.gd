class_name Unlocks
extends RefCounted
## What is on the shelves. Sandbox has everything; Story opens one set of
## things after another (see UnlockSet). The shelves, the tool buttons, the
## colours and the keys all ask here, so nothing else has to know about modes.

signal changed

## The kinds of things that can be locked, as named in UnlockSet.
const KINDS: Array[StringName] = [&"tools", &"looks", &"decorations", &"coats", &"palettes"]

## Nothing is locked.
var everything: bool = true

var _open: Dictionary = {}


func allows(kind: StringName, id: StringName) -> bool:
	return everything or (_open.get(kind, {}) as Dictionary).has(id)


func open_everything() -> void:
	everything = true
	changed.emit()


## Only what is in these sets.
func open_sets(sets: Array[UnlockSet]) -> void:
	everything = false
	_open.clear()
	for each in sets:
		for kind in KINDS:
			if not _open.has(kind):
				_open[kind] = {}
			for id: StringName in each.ids(kind):
				_open[kind][id] = true
	changed.emit()
