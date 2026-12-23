extends RefCounted
## Techniques: every fitting tip and technique pair makes sound geometry, live
## piping matches a rebuild from saved data, spacing and the third colour
## survive saving, and cakes from before techniques existed do not change.

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


## Every tip on the shelf with every technique that suits it.
static func pairs() -> Array:
	var out: Array = []
	for tip in Content.shelf_tips():
		for technique in Content.techniques_for(tip):
			out.append([tip, technique])
	return out


static func _stroke(tip: TipDefinition, technique: TechniqueDefinition, samples: int, length: float) -> StrokeData:
	var stroke: StrokeData = load("res://tests/stroke_builder_tests.gd").make_wavy_stroke(tip.id, samples, length)
	stroke.technique_id = technique.id
	stroke.radius = tip.preset_size(1)
	return stroke


static func _all(pieces: Array[MeshArrays]) -> MeshArrays:
	var out := MeshArrays.new()
	for piece in pieces:
		out.append(piece)
	return out


static func _build(stroke: StrokeData) -> MeshArrays:
	return _all(StrokeBuilder.build_stroke(stroke, Content.recipe(stroke.tip_id, stroke.technique_id)).pieces)


func test_technique_files_are_valid() -> void:
	var ids: Dictionary = {}
	var orders: Dictionary = {}
	for technique in Content.techniques():
		var problems: PackedStringArray = technique.validate()
		check(problems.is_empty(), "%s is valid %s" % [technique.id, problems])
		check(not ids.has(technique.id) and not orders.has(technique.sort_order), "%s has its own id and place" % technique.id)
		ids[technique.id] = true
		orders[technique.sort_order] = true
		check(Content.shelf_tips().any(func(tip: TipDefinition) -> bool: return technique.suits(tip)), "some tip can do %s" % technique.id)
	for wanted: StringName in [&"writing", &"dots", &"pearl_border", &"star", &"shell", &"reverse_shell", &"rope", &"zigzag", &"rosette", &"swirl",
			&"drop_flower", &"leaf", &"petal_flower", &"ruffle", &"basketweave", &"grass", &"lattice", &"scrollwork"]:
		check(ids.has(wanted), "there is a %s technique" % wanted)
	for tip in Content.shelf_tips():
		var start: TechniqueDefinition = Content.technique(tip.default_technique)
		check(start != null and start.suits(tip), "%s starts with a technique that fits it" % tip.id)
	for id: StringName in [&"bead", &"shell", &"rosette"]:
		for tip_id: StringName in [&"round", &"open_star"]:
			check(Content.technique(id).suits(Content.tip(tip_id)), "%s can be piped with %s" % [id, tip_id])


func test_every_pair_is_sound() -> void:
	for pair: Array in pairs():
		var label: String = "%s with %s" % [pair[1].id, pair[0].id]
		for samples: int in [1, 60]:
			var stroke: StrokeData = _stroke(pair[0], pair[1], samples, 1.6)
			var mesh: MeshArrays = _build(stroke)
			var broken: int = 0
			for i in range(mesh.verts.size()):
				if not mesh.verts[i].is_finite() or absf(mesh.normals[i].length() - 1.0) > 0.01:
					broken += 1
			check(mesh.vertex_count() > 20 and broken == 0, "%s, %d samples: sound geometry (%d vertices, %d broken)" % [label, samples, mesh.vertex_count(), broken])
			var agree: int = 0
			var counted: int = 0
			for i in range(0, mesh.indices.size(), 3):
				var a: Vector3 = mesh.verts[mesh.indices[i]]
				var face: Vector3 = (mesh.verts[mesh.indices[i + 2]] - a).cross(mesh.verts[mesh.indices[i + 1]] - a)
				if face.length_squared() < 1e-16:
					continue
				counted += 1
				if face.dot(mesh.normals[mesh.indices[i]] + mesh.normals[mesh.indices[i + 1]] + mesh.normals[mesh.indices[i + 2]]) > 0.0:
					agree += 1
			# Tight turns tuck a little frosting inside itself, out of sight.
			check(float(agree) / float(maxi(counted, 1)) > 0.88, "%s, %d samples: faces point outward (%.1f%%)" % [label, samples, 100.0 * float(agree) / float(maxi(counted, 1))])


func test_live_matches_rebuild() -> void:
	for pair: Array in pairs():
		var stroke: StrokeData = _stroke(pair[0], pair[1], 45, 1.2)
		stroke.spacing = 1.2
		var recipe: TipDefinition = Content.recipe(stroke.tip_id, stroke.technique_id)
		var live: StrokeBuilder = StrokeBuilder.for_stroke(stroke, recipe)
		var shown: int = 0
		for i in range(stroke.points.size()):
			# Pressure grows while a sample is the newest, as it does in the game.
			live.add_sample(stroke.points[i], stroke.normals[i], stroke.pressures[i] * 0.7)
			live.preview()
			live.set_open_pressure(stroke.pressures[i])
			shown = live.preview().vertex_count()
		var before: int = live.vertex_total()
		live.finish()
		var a: MeshArrays = _all(live.pieces)
		var b: MeshArrays = _build(stroke)
		check(a.verts == b.verts and a.indices == b.indices and a.colors == b.colors, "%s with %s: live piping equals a rebuild" % [pair[1].id, pair[0].id])
		if Content.recipe(stroke.tip_id, stroke.technique_id).behavior == TipDefinition.Behavior.CONTINUOUS:
			check(before + shown == live.vertex_total(), "%s with %s: nothing pops when the button is let go" % [pair[1].id, pair[0].id])


func test_old_strokes_do_not_change() -> void:
	for tip in Content.tips():
		check(Content.recipe(tip.id, &"") == tip, "%s without a technique is the tip itself" % tip.id)
	var stroke := StrokeData.from_dict({"tip": "shell", "radius": 0.07, "points": SaveMath.pack_vec3(PackedVector3Array([Vector3.ZERO]), 0.0001), "normals": SaveMath.pack_vec3(PackedVector3Array([Vector3.UP]), 0.001)})
	check(stroke.technique_id == &"" and stroke.spacing == 1.0 and stroke.stripe2.a == 0.0, "an older stroke loads as it was")
	var plain: Dictionary = stroke.to_dict()
	check(not plain.has("technique") and not plain.has("spacing") and not plain.has("stripe2"), "and saves without anything new")


func test_new_choices_are_saved() -> void:
	var stroke: StrokeData = _stroke(Content.tip(&"open_star"), Content.technique(&"shell"), 40, 1.2)
	stroke.spacing = 1.35
	stroke.stripe = Color(1.0, 0.5, 0.5)
	stroke.stripe2 = Color(0.5, 0.5, 1.0)
	var copy: StrokeData = StrokeData.from_dict(JSON.parse_string(JSON.stringify(stroke.to_dict())))
	check(copy.technique_id == &"shell" and is_equal_approx(copy.spacing, 1.35), "technique and spacing are saved")
	check(copy.stripe2.is_equal_approx(stroke.stripe2.clamp()) or copy.stripe2.to_html(false) == stroke.stripe2.to_html(false), "the third colour is saved")
	check(_build(copy).vertex_count() == _build(stroke).vertex_count(), "the loaded stroke has the same shells")
	check(stroke.duplicate_data().technique_id == &"shell" and stroke.duplicate_data().spacing == stroke.spacing, "copies keep them")
	var colours: Dictionary = {}
	for c in TubeBuilder.bag_colors(Content.tip(&"round").shape(), Color.WHITE, stroke.stripe, 0.0, stroke.stripe2):
		colours[c.to_html()] = true
	check(colours.size() == 3, "a three-colour bag has three colours (%d)" % colours.size())


func test_spacing_spreads_things_out() -> void:
	for id: StringName in [&"shell", &"zigzag", &"dots"]:
		var stroke: StrokeData = _stroke(Content.tip(&"open_star"), Content.technique(id), 80, 2.0)
		stroke.spacing = 0.7
		var tight: int = _build(stroke).vertex_count()
		stroke.spacing = 1.6
		check(_build(stroke).vertex_count() < tight * 0.75, "wider %s uses less frosting" % id)


func test_techniques_are_fast_to_pipe() -> void:
	for id: StringName in [&"zigzag", &"loops", &"lattice", &"reverse_shell", &"rope", &"scrollwork", &"swirl"]:
		var stroke: StrokeData = _stroke(Content.tip(&"open_star"), Content.technique(id), 300, 5.0)
		var builder: StrokeBuilder = StrokeBuilder.for_stroke(stroke, Content.recipe(stroke.tip_id, id))
		var times := PackedInt32Array()
		for i in range(stroke.points.size()):
			var started: int = Time.get_ticks_usec()
			builder.add_sample(stroke.points[i], stroke.normals[i], stroke.pressures[i])
			builder.preview()
			times.append(Time.get_ticks_usec() - started)
		times.sort()
		var typical: float = float(times[times.size() / 2]) / 1000.0
		check(typical < 6.0, "%s: %.2f ms per step" % [id, typical])
		print("  %s: typical %.2f ms, slowest tenth %.2f ms" % [id, typical, float(times[times.size() * 9 / 10]) / 1000.0])
