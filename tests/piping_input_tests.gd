extends RefCounted
## The parts behind fast, long strokes: looking up places on a long path,
## merging a long stroke over several frames, and the straight-down camera.

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


func _piece(count: int) -> MeshArrays:
	var piece := MeshArrays.new()
	for i in range(count):
		piece.add_vertex(Vector3(float(i), 0.0, 0.0), Vector3.UP, Color.WHITE, Vector2.ZERO)
	for i in range(count - 2):
		piece.add_triangle(i, i + 1, i + 2)
	return piece


func _batch() -> StrokeBatch:
	var batch := StrokeBatch.new()
	batch.setup(1, null, null)
	return batch


func _drawn_indices(batch: StrokeBatch) -> int:
	var total: int = 0
	for chunk: StrokeBatch.Chunk in batch.get("_chunks"):
		if chunk.mesh.get_surface_count() > 0:
			total += chunk.mesh.surface_get_array_index_len(0)
	return total


func test_long_stroke_merges_over_several_steps() -> void:
	var batch := _batch()
	var pieces: Array[MeshArrays] = []
	var wanted: int = 0
	for i in range(12):
		pieces.append(_piece(9000))
		wanted += (9000 - 2) * 3
	batch.add(1, pieces, PackedVector3Array())
	var steps: int = 0
	# (On a busy computer a step can run out of its tiny budget before it begins.)
	while batch.pending_count() > 0 and steps < 100000:
		batch.call("_merge", 1)
		batch.call("_build_collision", 1)
		steps += 1
	check(steps >= 12, "a tiny budget merges one piece at a time (%d steps)" % steps)
	check(batch.chunk_count() > 1, "a long stroke spreads over several chunks (%d)" % batch.chunk_count())
	check(_drawn_indices(batch) == wanted, "every triangle is drawn exactly once (%d of %d)" % [_drawn_indices(batch), wanted])
	for chunk: StrokeBatch.Chunk in batch.get("_chunks"):
		check(chunk.verts.size() <= StrokeBatch.MAX_CHUNK_VERTS, "chunks stay within their size")
		var highest: int = 0
		for index in chunk.strokes[1]:
			highest = maxi(highest, index)
		check(highest == chunk.verts.size() - 1, "indices match their own chunk")
	batch.free()


func test_undo_in_the_middle_of_merging() -> void:
	var batch := _batch()
	var short: Array[MeshArrays] = [_piece(500)]
	batch.add(1, short, PackedVector3Array())
	batch.flush()
	var pieces: Array[MeshArrays] = []
	for i in range(8):
		pieces.append(_piece(9000))
	batch.add(2, pieces, PackedVector3Array())
	for i in range(3):
		batch.call("_merge", 1)
	var back: Array = batch.remove(2)
	batch.flush()
	check((back[0] as Array).size() == 8, "undo hands back the whole stroke")
	check(_drawn_indices(batch) == (500 - 2) * 3, "only the other stroke is left on the cake")
	batch.add(2, back[0], back[1])
	batch.flush()
	check(_drawn_indices(batch) == (500 - 2) * 3 + 8 * (9000 - 2) * 3, "redo brings all of it back")
	batch.free()


func test_places_along_a_long_path() -> void:
	var builder := StrokeBuilder.new(Content.tip(&"shell"), 0.07, Color.WHITE, 1)
	for i in range(400):
		builder.add_sample(Vector3(float(i) * 0.013, 0.0, 0.0), Vector3.UP, 1.0)
	var worst: float = 0.0
	for k in range(200):
		var s: float = float(k) * 0.0259
		worst = maxf(worst, absf((builder.call("_raw_at", s)[0] as Vector3).x - s))
	check(worst < 0.0005, "a place on the path is found exactly (off by %.5f)" % worst)
	check(is_equal_approx((builder.call("_raw_at", 99.0)[0] as Vector3).x, 399.0 * 0.013), "past the end gives the end")


func test_top_view_camera() -> void:
	var camera := OrbitCamera.new()
	camera.pitch_goal = 0.5
	camera.toggle_top_view()
	check(camera.is_top_view(), "the top view looks straight down")
	camera.pitch = camera.pitch_goal
	camera.yaw = 0.7
	camera.call("_apply")
	check(camera.basis.is_finite() and (-camera.basis.z).distance_to(Vector3.DOWN) < 0.001, "straight down is a sound view, with no flip")
	check(camera.basis.x.distance_to(Vector3(cos(0.7), 0.0, -sin(0.7))) < 0.001, "and keeps the camera's turn")
	camera.toggle_top_view()
	check(is_equal_approx(camera.pitch_goal, 0.5), "and goes back to where it was")
	camera.free()
