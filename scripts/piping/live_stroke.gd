class_name LiveStroke
extends Node3D
## Shows a stroke while it is being piped. Sealed chunks from the builder get
## their own mesh once and are never touched again; only the short tail near
## the nozzle is re-uploaded each frame, so cost stays flat however long the
## line gets. Lives under the tier's view, so it turns with the turntable.

var builder: StrokeBuilder
var material: Material

var _shown: int = 0
var _tail_mesh := ArrayMesh.new()
var _tail: MeshInstance3D
## The same stroke again, further round the cake: nodes turned about the
## tier's middle that share the meshes, so copies cost next to nothing.
var _copies: Array[Node3D] = []


func setup(new_builder: StrokeBuilder, new_material: Material) -> void:
	builder = new_builder
	material = new_material
	name = "LiveStroke"
	_tail = MeshInstance3D.new()
	_tail.mesh = _tail_mesh
	add_child(_tail)


## Shows the stroke `count` times round the cake in all. On a square or heart
## the copies are only shown stiff, set down where the first one began (`at`).
func repeat(count: int, tier: TierData = null, at: Vector3 = Vector3.ZERO) -> void:
	for i in range(1, count):
		var copy := Node3D.new()
		copy.name = "Copy%d" % i
		var here := Transform3D(Basis.IDENTITY, at)
		copy.transform = TierOutline.of_tier(tier).carried(here, TAU * float(i) / float(count), tier.radius if tier != null else 1.0) * here.affine_inverse()
		var tail := MeshInstance3D.new()
		tail.mesh = _tail_mesh
		copy.add_child(tail)
		add_child(copy)
		_copies.append(copy)


func copy_nodes() -> Array[Node3D]:
	return _copies


## Call once per frame after feeding the builder.
func refresh() -> void:
	while _shown < builder.pieces.size():
		var piece: MeshArrays = builder.pieces[_shown]
		var instance := MeshInstance3D.new()
		instance.mesh = piece.to_mesh(material)
		add_child(instance)
		for copy in _copies:
			var again := MeshInstance3D.new()
			again.mesh = instance.mesh
			copy.add_child(again)
		_shown += 1
	builder.preview().commit_to(_tail_mesh, material)
