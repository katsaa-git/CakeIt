class_name RoundTierShape
extends TierShape
## A round tier: a cylinder with plump, softened edges, like a cake smoothed by
## hand. The visible mesh is up to about a millimetre uneven (never enough for
## piping or decorations to float), a little differently on every tier.

const SEGMENTS: int = 176
## How far the hand-smoothed surface wanders, in game units (0.01 = 1 mm).
const UNEVEN: float = 0.008


func build_mesh(tier: TierData) -> ArrayMesh:
	var arrays: MeshArrays = LatheMesh.build_arrays(_profile(tier), _profile_normals(tier), SEGMENTS)
	_make_uneven(arrays, tier)
	return arrays.to_mesh()


const EDGE_STEPS: int = 9
const SIDE_STEPS: int = 12
const TOP_STEPS: int = 5


## Bottom centre, a small foot where the frosting settles on the plate, up the
## side, over the plump top edge and in to the middle.
func _profile(tier: TierData) -> PackedVector2Array:
	var e: float = edge_radius(tier)
	var foot: float = minf(0.03, e)
	var r: float = tier.radius
	var out := PackedVector2Array([Vector2.ZERO])
	for i in range(5):
		var a: float = -PI * 0.5 + PI * 0.5 * float(i) / 4.0
		out.append(Vector2(r - foot + cos(a) * foot, foot + sin(a) * foot))
	for i in range(1, SIDE_STEPS):
		out.append(Vector2(r, lerpf(foot, tier.height - e, float(i) / float(SIDE_STEPS))))
	for i in range(EDGE_STEPS + 1):
		var a: float = PI * 0.5 * float(i) / float(EDGE_STEPS)
		out.append(Vector2(r - e + cos(a) * e, tier.height - e + sin(a) * e))
	for i in range(1, TOP_STEPS + 1):
		out.append(Vector2((r - e) * (1.0 - float(i) / float(TOP_STEPS)), tier.height))
	return out


func _profile_normals(tier: TierData) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0.0, -1.0)])
	for i in range(5):
		var a: float = -PI * 0.5 + PI * 0.5 * float(i) / 4.0
		out.append(Vector2(cos(a), sin(a)))
	for i in range(1, SIDE_STEPS):
		out.append(Vector2(1.0, 0.0))
	for i in range(EDGE_STEPS + 1):
		var a: float = PI * 0.5 * float(i) / float(EDGE_STEPS)
		out.append(Vector2(cos(a), sin(a)))
	for i in range(1, TOP_STEPS + 1):
		out.append(Vector2(0.0, 1.0))
	return out


func _make_uneven(arrays: MeshArrays, tier: TierData) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.85
	noise.seed = tier.id * 101 + 5
	for i in range(arrays.verts.size()):
		var v: Vector3 = arrays.verts[i]
		if v.y < 0.02:
			# It settles flat on the plate or the tier below.
			continue
		arrays.verts[i] = v + arrays.normals[i] * noise.get_noise_3d(v.x, v.y * 1.6, v.z) * UNEVEN


func build_collision(tier: TierData) -> Shape3D:
	var profile: Dictionary = LatheMesh.rounded_cylinder_profile(tier.radius, tier.height, edge_radius(tier), 4)
	var arrays: MeshArrays = LatheMesh.build_arrays(profile["points"], profile["normals"], 96)
	var shape := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	TubeBuilder.triangles_for_collision(arrays, faces)
	shape.set_faces(faces)
	shape.backface_collision = true
	return shape


func rim_point(tier: TierData, angle: float) -> Array:
	var e: float = edge_radius(tier)
	# Middle of the rounded top edge, normal pointing out and up.
	var n := Vector3(cos(angle) * 0.7071, 0.7071, sin(angle) * 0.7071)
	var centre := Vector3(cos(angle) * (tier.radius - e), tier.height - e, sin(angle) * (tier.radius - e))
	return [centre + n * e, n]


func side_point(tier: TierData, angle: float, y: float) -> Array:
	var n := Vector3(cos(angle), 0.0, sin(angle))
	return [n * tier.radius + Vector3(0.0, y, 0.0), n]


## Plumper than the base class: hand-smoothed buttercream never has a knife edge.
func edge_radius(tier: TierData) -> float:
	return minf(0.085, tier.height * 0.14)
