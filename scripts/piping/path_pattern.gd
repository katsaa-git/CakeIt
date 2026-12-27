@tool
class_name PathPattern
extends Resource
## How the bag wanders around the way it is dragged: zigzags, loops, or the
## two crossing lines of a lattice. All sizes are in tip radii.

enum Kind { ZIGZAG, LOOPS, LATTICE, CORNELLI }

@export var kind: Kind = Kind.ZIGZAG
## How far to either side it goes.
@export_range(0.2, 8.0) var amplitude: float = 1.6
## Length along the drag of one whole zigzag, loop or diamond.
@export_range(0.5, 12.0) var wave_length: float = 2.6
## Loops: how far the bag swings back over itself.
@export_range(0.0, 4.0) var swing: float = 1.0
## How much the line rises where it crosses another.
@export_range(0.0, 2.0) var rise: float = 0.0
## How much higher the middle stands than the turns: a plump, wound garland.
@export_range(0.0, 2.0) var crown: float = 0.0
## True: squeezing harder also makes the whole pattern wider, so a garland is
## fat where the bag is squeezed and thin at its ends.
@export var swells: bool = false
## Thickness of the line, as a fraction of the tip radius.
@export_range(0.1, 1.0) var line_size: float = 1.0
## What a single click makes, in wave lengths.
@export_range(0.5, 4.0) var click_waves: float = 1.0

## Points worked out per wave.
const STEPS: int = 24


func lines() -> int:
	return 2 if kind == Kind.LATTICE else 1


## Offset from the drag path after `waves` wave lengths, for line `line`:
## (along the drag, across it, away from the cake).
func offset(waves: float, line: int) -> Vector3:
	var angle: float = waves * TAU
	match kind:
		Kind.LOOPS:
			return Vector3(-swing * sin(angle), amplitude * -cos(angle), rise * (0.5 + 0.5 * sin(angle)))
		Kind.LATTICE:
			var across: float = _zigzag(angle) * (1.0 if line == 0 else -1.0)
			return Vector3(0.0, amplitude * across, rise * pow(cos(angle), 4.0) if line == 1 else 0.0)
		Kind.CORNELLI:
			# Lanes that swing across at uneven distances, with a wriggle on
			# the way, so it wanders without a pattern the eye can catch.
			var reach: float = 0.74 + 0.26 * sin(waves * 2.17 + 0.6)
			var middle: float = 0.24 * sin(waves * 1.43)
			var along: float = wave_length * (-0.115 * sin(angle * 2.0) + 0.07 * sin(angle * 0.62) + 0.05 * sin(angle * 3.0))
			return Vector3(along, amplitude * (middle + reach * sin(angle)), 0.0)
		_:
			# Hurrying round the turns makes them round instead of pinched.
			return Vector3(-0.3 * minf(wave_length / 2.0, 1.0) * sin(angle * 2.0), amplitude * sin(angle), crown * pow(cos(angle), 2.0))


## Straight slopes with softly rounded turns.
static func _zigzag(angle: float) -> float:
	return asin(sin(angle) * 0.96) / asin(0.96)
