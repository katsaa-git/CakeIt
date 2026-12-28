class_name StrokeData
extends RefCounted
## One piped stroke as plain data: which tip, what size and colour, and the
## path it followed. The mesh is always rebuilt from this, never saved.
##
## Points and normals are in the tier's local space (origin at the centre of
## the tier's bottom face), so a stroke moves with its tier. `pressures` are
## thickness multipliers (1.0 = normal) recorded while piping.

var id: int = 0
var tier_id: int = 0
var tip_id: StringName = &"round"
## What was done with the tip (empty in older cakes: just the tip itself).
var technique_id: StringName = &""
## How far apart the shapes are: 1 = normal, less is tighter.
var spacing: float = 1.0
## Which named size preset was used (0, 1, 2), or -1 for a fine-tuned size.
var size_index: int = 1
var radius: float = 0.07
var color: Color = Color(1.0, 0.96, 0.92)
## Second colour of a two-tone bag (alpha 0 = a plain bag).
var stripe := Color(0.0, 0.0, 0.0, 0.0)
## Third colour of a three-colour bag (alpha 0 = none).
var stripe2 := Color(0.0, 0.0, 0.0, 0.0)
## 0 = plain buttercream, 1 = metallic paint (see Finish).
var shine: float = 0.0
var rng_seed: int = 0
var points := PackedVector3Array()
var normals := PackedVector3Array()
var pressures := PackedFloat32Array()
## For a single click (one sample), the direction the shell, leaf or petal
## points along the surface (tier-local). Zero when the path itself says.
var forward := Vector3.ZERO
## Strokes piped in one go (repeated round the cake) share a number (0 = alone).
var set_id: int = 0
## The decoration it was piped on (0 = the cake): it goes where that goes.
var rest_id: int = 0


func sample_count() -> int:
	return points.size()


func add_sample(point: Vector3, normal: Vector3, pressure: float) -> void:
	points.append(point)
	normals.append(normal)
	pressures.append(pressure)


func duplicate_data() -> StrokeData:
	var copy := StrokeData.new()
	copy.id = id
	copy.tier_id = tier_id
	copy.tip_id = tip_id
	copy.technique_id = technique_id
	copy.spacing = spacing
	copy.stripe2 = stripe2
	copy.size_index = size_index
	copy.radius = radius
	copy.color = color
	copy.stripe = stripe
	copy.shine = shine
	copy.rng_seed = rng_seed
	copy.points = points.duplicate()
	copy.normals = normals.duplicate()
	copy.pressures = pressures.duplicate()
	copy.forward = forward
	copy.set_id = set_id
	copy.rest_id = rest_id
	return copy


## The same stroke `turn` radians further round the cake (its id still to be set).
func turned(turn: float) -> StrokeData:
	var copy: StrokeData = duplicate_data()
	var spin := Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	copy.points = spin * points
	copy.normals = spin * normals
	copy.forward = spin * forward
	return copy


## Path length along the raw samples, in units.
func length() -> float:
	var total: float = 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


func to_dict() -> Dictionary:
	var data := {
		"id": id,
		"tier": tier_id,
		"tip": String(tip_id),
		"size_index": size_index,
		"radius": snappedf(radius, 0.00001),
		"color": color.to_html(false),
		"seed": rng_seed,
		"points": SaveMath.pack_vec3(points, 0.0001),
		"normals": SaveMath.pack_vec3(normals, 0.001),
		"pressures": SaveMath.pack_floats(pressures, 0.001),
	}
	if forward != Vector3.ZERO:
		data["forward"] = SaveMath.pack_vec3(PackedVector3Array([forward]), 0.001)
	if stripe.a > 0.0:
		data["stripe"] = stripe.to_html(false)
	if stripe2.a > 0.0:
		data["stripe2"] = stripe2.to_html(false)
	if technique_id != &"":
		data["technique"] = String(technique_id)
	if spacing != 1.0:
		data["spacing"] = snappedf(spacing, 0.00001)
	if shine > 0.0:
		data["shine"] = snappedf(shine, 0.01)
	if set_id != 0:
		data["set"] = set_id
	if rest_id != 0:
		data["on"] = rest_id
	return data


static func from_dict(data: Dictionary) -> StrokeData:
	var stroke := StrokeData.new()
	stroke.id = int(data.get("id", 0))
	stroke.tier_id = int(data.get("tier", 0))
	stroke.tip_id = StringName(data.get("tip", "round"))
	stroke.size_index = int(data.get("size_index", -1))
	stroke.radius = float(data.get("radius", 0.07))
	stroke.color = Color.from_string(String(data.get("color", "ffffff")), Color.WHITE)
	stroke.rng_seed = int(data.get("seed", 0))
	stroke.points = SaveMath.unpack_vec3(data.get("points", []))
	stroke.normals = SaveMath.unpack_vec3(data.get("normals", []))
	stroke.pressures = SaveMath.unpack_floats(data.get("pressures", []))
	var forward: PackedVector3Array = SaveMath.unpack_vec3(data.get("forward", []))
	if forward.size() == 1:
		stroke.forward = forward[0]
	if data.has("stripe"):
		stroke.stripe = Color.from_string(String(data["stripe"]), Color.WHITE)
	if data.has("stripe2"):
		stroke.stripe2 = Color.from_string(String(data["stripe2"]), Color.WHITE)
	stroke.technique_id = StringName(data.get("technique", ""))
	stroke.spacing = clampf(float(data.get("spacing", 1.0)), 0.3, 4.0)
	stroke.shine = clampf(float(data.get("shine", 0.0)), 0.0, 1.0)
	stroke.set_id = int(data.get("set", 0))
	stroke.rest_id = int(data.get("on", 0))
	# Repair mismatched arrays from a hand-edited or damaged file.
	var count: int = mini(stroke.points.size(), stroke.normals.size())
	stroke.points.resize(count)
	stroke.normals.resize(count)
	if stroke.pressures.size() != count:
		var old: int = stroke.pressures.size()
		stroke.pressures.resize(count)
		for i in range(old, count):
			stroke.pressures[i] = 1.0
	return stroke
