class_name FineTierMesh
extends RefCounted
## The dense mesh a tier wears once the spatula has worked it, so thick
## frosting really stands out: it changes the outline, casts shadows and gets
## its own occlusion. One mesh serves every round tier: a vertex only says
## where on the profile it is (x: turn 0..1; y: 0-1 foot, 1-2 side, 2-3 edge,
## 3-4 top), and the coat's shader puts it in place for the tier's size.

const AROUND: int = 448
const FOOT: int = 3
const SIDE: int = 60
const EDGE: int = 9
const TOP: int = 80

static var _mesh: ArrayMesh
static var _job: int = -1
static var _arrays: Array = []


## Starts building it on a worker, so the first dab does not wait for it.
static func prepare() -> void:
	if _mesh == null and _job < 0:
		_job = WorkerThreadPool.add_task(func() -> void: _arrays = _build(), false, "fine tier mesh")


static func get_mesh() -> ArrayMesh:
	if _mesh == null:
		prepare()
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
		_arrays = []
	return _mesh


## Collects the worker (the game is closing).
static func shut_down() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	_mesh = null
	_arrays = []


static func _build() -> Array:
	var rows := PackedFloat32Array()
	for part: Array in [[FOOT, 0.0], [SIDE, 1.0], [EDGE, 2.0], [TOP, 3.0]]:
		for i in range(part[0]):
			rows.append(part[1] + float(i) / float(part[0]))
	rows.append(4.0)
	var points := PackedVector3Array()
	points.resize(rows.size() * (AROUND + 1))
	var at: int = 0
	for row in rows:
		for i in range(AROUND + 1):
			points[at] = Vector3(float(i) / float(AROUND), row, 0.0)
			at += 1
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var corners := PackedInt32Array()
	corners.resize((rows.size() - 1) * AROUND * 6)
	at = 0
	for j in range(rows.size() - 1):
		for i in range(AROUND):
			var a: int = j * (AROUND + 1) + i
			var b: int = a + AROUND + 1
			corners[at] = a
			corners[at + 1] = a + 1
			corners[at + 2] = b
			corners[at + 3] = a + 1
			corners[at + 4] = b + 1
			corners[at + 5] = b
			at += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	return arrays
