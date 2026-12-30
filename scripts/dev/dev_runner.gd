class_name DevRunner
extends Node
## Developer automation, only active when the game is started with extra
## arguments after "--". Used to take screenshots with the real renderer and
## to measure performance, without anyone clicking.
##
##   --shots=<folder>      save screenshots there, then quit
##   --scenario=<name>     empty | showcase | bench
##   --angles=<list>       comma list of: front, close, high, side, low
##
## Example:
##   Godot_v4.7.2-stable_win64_console.exe --path . -- --scenario=showcase --shots=C:/temp/shots

const ANGLES: Dictionary = {
	"front": [0.35, 0.36, 7.2, 0.0],
	"close": [0.6, 0.3, 4.2, 0.25],
	"high": [0.2, 0.95, 7.5, 0.0],
	"side": [1.4, 0.18, 6.0, 0.0],
	"low": [-0.3, 0.08, 5.4, -0.2],
	"wide": [0.35, 0.3, 11.5, 0.0],
	"overhead": [0.35, 1.2, 4.4, -0.1],
}

var main: Node3D
var args: Dictionary = {}


static func attach_if_requested(main_scene: Node3D) -> void:
	var parsed: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var parts: PackedStringArray = arg.substr(2).split("=", true, 1)
			parsed[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if parsed.is_empty():
		return
	var runner := DevRunner.new()
	runner.name = "DevRunner"
	runner.main = main_scene
	runner.args = parsed
	main_scene.add_child(runner)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var scenario: String = args.get("scenario", "empty")
	var context: EditorContext = main.get("context")
	if args.get("hide_ui", "false") == "true":
		main.get("hud").call("set_interface_visible", false)
	match scenario:
		"showcase":
			_build_showcase(context)
		"gallery":
			_build_gallery(context)
		"fringe":
			await _wait_for_cake(context)
			await _fringe(context)
		"start_picture":
			await _draw_start_picture()
			get_tree().quit()
			return
		"catalog":
			await _wait_for_cake(context)
			await _catalog(context)
		"proof":
			await _wait_for_cake(context)
			await _proof(context)
		"shimmer":
			_build_shimmer(context)
		"light_trial":
			# Tries light settings side by side: --file=list.json holds a list of
			# {"env": {...}, "sun": {...}, "fill": {...}}, each a set of properties.
			if args.get("cake", "vintage") == "vintage":
				_build_vintage_cake(context)
			elif args["cake"] == "sweets":
				_build_sweets_cake(context)
			elif args["cake"] == "flowers":
				_build_flower_cake(context)
			elif args["cake"] == "stacks":
				await _build_stacks(context)
			elif args["cake"] == "tiers":
				await _build_tiers(context)
			elif args["cake"] == "decorated":
				_build_decorated(context)
				context.camera.distance_goal = 4.2
			await _wait_for_cake(context)
			await _light_trial()
			get_tree().quit()
			return
		"shapes":
			await _shape_shots(context)
			get_tree().quit()
			return
		"light_audit":
			await _light_audit(context)
			get_tree().quit()
			return
		"fx":
			await _wait_for_cake(context)
			await _fx_shots(context)
		"glitter":
			_build_glitter(context)
		"weave":
			_build_weave(context)
		"tips":
			_build_tip_sampler(context)
		"rings":
			_build_ring_cake(context)
		"sweets_cake":
			_build_sweets_cake(context)
		"flower_cake":
			_build_flower_cake(context)
		"fruit_cake":
			_build_fruit_cake(context)
		"vintage":
			_build_vintage_cake(context)
		"round4":
			await _wait_for_cake(context)
			await _round4_shots(context)
			get_tree().quit()
			return
		"piping_ui":
			await _wait_for_cake(context)
			await _piping_ui_shots(context)
			get_tree().quit()
			return
		"stack_bench":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			await _build_stacks(context)
			await _stack_bench(context)
		"vintage_bench":
			_build_vintage_cake(context)
			await _wait_for_cake(context)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			context.turntable.auto_spin = true
			await _measure(context, 1.0, func(_t: float) -> void: pass)
			print("BENCH vintage cake, spinning: %s" % _describe(await _measure(context, 5.0, func(_t: float) -> void: pass)))
		"ring_bench":
			_build_ring_cake(context)
			await _wait_for_cake(context)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			context.turntable.auto_spin = true
			await _measure(context, 1.0, func(_t: float) -> void: pass)
			print("BENCH ring cake, spinning: %s" % _describe(await _measure(context, 5.0, func(_t: float) -> void: pass)))
		"techniques":
			_build_technique_sampler(context)
		"spatula":
			await _spatula_shots(context)
			get_tree().quit()
			return
		"sizes":
			await _wait_for_cake(context)
			await _size_shots(context)
			get_tree().quit()
			return
		"menu":
			await _wait_for_cake(context)
			await StoryRunner.new(self).menu_shots()
			get_tree().quit()
			return
		"story":
			await _wait_for_cake(context)
			var player := StoryRunner.new(self)
			if args.has("steps"):
				await player.resume()
			else:
				await player.play()
			print("STORY %s" % ("PASSED" if _input_failures == 0 else "FAILED (%d)" % _input_failures))
			get_tree().quit()
			return
		"keeping":
			await _wait_for_cake(context)
			await _keeping_shots(context)
			get_tree().quit()
			return
		"keep_bench":
			await _wait_for_cake(context)
			await _keep_bench(context)
			get_tree().quit()
			return
		"spatula_bench":
			await _wait_for_cake(context)
			await _spatula_bench(context)
			get_tree().quit()
			return
		"arrange":
			_build_decorated(context)
			await _wait_for_cake(context)
			await _arrange_shots(context)
			get_tree().quit()
			return
		"steady":
			_build_decorated(context)
			await _wait_for_cake(context)
			await _steady_check(context)
			get_tree().quit()
			return
		"arrange_bench":
			_build_decorated(context)
			await _wait_for_cake(context)
			await _arrange_bench(context)
			get_tree().quit()
			return
		"decorations":
			_build_decorated(context)
		"deco_bench", "fruit_bench", "flower_bench", "sweets_bench":
			if scenario != "deco_bench":
				if scenario == "fruit_bench":
					_build_fruit_cake(context)
				elif scenario == "sweets_bench":
					_build_sweets_cake(context)
				else:
					_build_flower_cake(context)
				context.camera.pitch_goal = 0.6
				context.camera.distance_goal = 4.2
			else:
				_build_decorated(context)
			await _wait_for_cake(context)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			context.turntable.auto_spin = true
			await _measure(context, 1.0, func(_t: float) -> void: pass)
			print("BENCH decorated cake, spinning: %s" % _describe(await _measure(context, 5.0, func(_t: float) -> void: pass)))
		"tiers":
			await _build_tiers(context)
		"input_test":
			# Somebody may be using the computer meanwhile: their clicks and keys
			# go to their own windows, not into the test.
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
			await _wait_for_cake(context)
			await _input_test(context)
		"fast_strokes":
			await _wait_for_cake(context)
			await _fast_strokes(context)
		"sweep":
			await _wait_for_cake(context)
			await _settings_sweep(context)
		"set_sweep":
			_build_heavy(context)
			await _wait_for_cake(context)
			await _set_sweep(context)
		"shadow_sweep":
			_build_heavy(context)
			await _wait_for_cake(context)
			await _shadow_sweep(context)
		"bench":
			await _wait_for_cake(context)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			var empty: Dictionary = await _measure(context, 3.0, func(_t: float) -> void: pass)
			print("BENCH empty cake: %s" % _describe(empty))
			_build_heavy(context)
	await _wait_for_cake(context)
	if scenario == "bench":
		await _benchmark(context)
	if args.has("tool"):
		(main.get("tools") as ToolController).select_tool(StringName(args["tool"]))
	if args.has("shots") and scenario != "proof" and scenario != "catalog" and scenario != "fringe" and scenario != "fast_strokes":
		await _take_shots(context)
	if args.has("shots") or scenario == "bench" or scenario == "sweep" or scenario == "shadow_sweep" or scenario == "set_sweep" or scenario == "deco_bench" or scenario == "stack_bench" or scenario == "fruit_bench" or scenario == "flower_bench" or scenario == "sweets_bench" or scenario == "proof" or scenario == "catalog" or scenario == "fringe" or scenario == "input_test" or scenario == "fast_strokes":
		get_tree().quit()


func _wait_for_cake(context: EditorContext) -> void:
	for i in range(600):
		await get_tree().process_frame
		var stats: Dictionary = context.view.stats()
		if not context.view.is_building() and int(stats["pending_merge"]) == 0 and i > 20:
			break


func _take_shots(context: EditorContext) -> void:
	var folder: String = args["shots"]
	DirAccess.make_dir_recursive_absolute(folder)
	var names: PackedStringArray = String(args.get("angles", "front,close,high")).split(",")
	var hud: Node = main.get("hud")
	var with_tools: bool = args.get("tools", "false") == "true"
	if not with_tools:
		(main.get("tools") as ToolController).set_enabled(false)
	if args.get("ui", "false") != "true" and hud != null:
		hud.call("set_interface_visible", false)
	for angle_name in names:
		var angle: Array = ANGLES.get(angle_name, ANGLES["front"])
		var camera: OrbitCamera = context.camera
		camera.yaw_goal = angle[0]
		camera.pitch_goal = angle[1]
		camera.distance_goal = angle[2]
		camera.pan_goal = angle[3]
		camera.yaw = angle[0]
		camera.pitch = angle[1]
		camera.distance = angle[2]
		camera.pan = angle[3]
		# Wait in real time (the display may run at 60 or 120 Hz) so animations finish.
		await get_tree().create_timer(1.3).timeout
		if with_tools:
			# Point at the top tier's side facing this camera, so the bag shows there.
			var tier: TierData = context.model.tiers[context.model.tiers.size() - 1]
			var base: float = context.model.tier_base_y(tier.id)
			var a: float = _front_angle(context) - 0.25
			_send_motion(_screen_of(context, Vector3(cos(a) * tier.radius, base + tier.height * 0.62, sin(a) * tier.radius)), Vector2.ZERO, 0)
			await get_tree().create_timer(0.4).timeout
		await get_tree().process_frame
		var image: Image = get_viewport().get_texture().get_image()
		var path: String = folder.path_join("%s_%s.png" % [args.get("scenario", "empty"), angle_name])
		image.save_png(path)
		print("SHOT ", path)


## Round 3: --what=coats (every coat on every stand), or a cake decorated
## while round and then turned into a heart and a square.
func _shape_shots(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var commands: CommandStack = context.commands
	var shots: String = args["shots"]
	DirAccess.make_dir_recursive_absolute(shots)
	main.get("hud").call("set_interface_visible", false)
	var snap: Callable = func(title: String) -> void:
		await _wait_for_cake(context)
		await get_tree().create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, title])
	(main.get("tools") as ToolController).set_enabled(false)
	if args.get("what", "") == "coats":
		var stands: Array[StandDefinition] = Content.stands()
		var colors: Array[Color] = [Color("f3b6c3"), Color("e88fa5"), Color("f0b7a4"), Color("a9cfe6"), Color("8f9aa8"), Color("e26d86"), Color("b48ad0")]
		commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.5, 1.15))
		await get_tree().create_timer(1.0).timeout
		for i in range(CoatStyle.all().size()):
			var style: CoatStyle = CoatStyle.all()[i]
			var tier: TierData = model.tiers[0]
			commands.run(TierCommands.ResizeTier.new(model, tier.id, 1.5, 1.15, TierOutline.SHAPES[i % 3]))
			commands.run(TierCommands.CoatTier.new(model, tier.id, colors[i], style.id != CoatStyle.NAKED, style.smoothness, false, 0.0, style.id))
			commands.run(TierCommands.ChangeStand.new(model, stands[i % stands.size()].id))
			await snap.call("coat_%d_%s" % [i, style.id])
			if i < stands.size():
				context.camera.pitch_goal = 0.06
				await snap.call("stand_%d_%s" % [i, stands[i].id])
				context.camera.pitch_goal = 0.42
		return
	match String(args.get("cake", "vintage")):
		"sweets":
			_build_sweets_cake(context)
		"decorated":
			_build_decorated(context)
		"stacks":
			await _build_stacks(context)
		_:
			_build_vintage_cake(context)
	await _wait_for_cake(context)
	for shape_id: StringName in [&"round", &"heart", &"square"]:
		for tier in model.tiers.duplicate():
			commands.run(TierCommands.ResizeTier.new(model, tier.id, tier.radius, tier.height, shape_id))
		await snap.call("%s_%s" % [args.get("cake", "vintage"), shape_id])
		if shape_id != &"round":
			var pitch: float = context.camera.pitch_goal
			context.camera.pitch_goal = 1.2
			await snap.call("%s_%s_top" % [args.get("cake", "vintage"), shape_id])
			context.camera.pitch_goal = pitch


## Reads how bright bare cakes come out, spot by spot: is there room left at the
## bright end, does the top stand apart from the side, does the side have shape?
## Values are 0 to 255 as shown on screen. "white" = share of spots with no
## detail left. --file= tries other settings, like light_trial.
func _light_audit(context: EditorContext) -> void:
	var model: CakeModel = context.model
	main.get("hud").call("set_interface_visible", false)
	(main.get("tools") as ToolController).set_enabled(false)
	DirAccess.make_dir_recursive_absolute(args["shots"])
	var trials: Array = str_to_var(FileAccess.get_file_as_string(args["file"])) if args.has("file") else [{}]
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, tier.id, 1.5, 1.1))
	tier = model.tiers[0]
	await get_tree().create_timer(1.2).timeout
	for t in range(trials.size()):
		_set_light(trials[t])
		for look: Array in [["white", Color("fffdf8"), 0.42], ["cream", Color(1.0, 0.96, 0.89), 0.8], ["pink", Color("f3b6c3"), 0.42], ["cocoa", Color("6b4431"), 0.42]]:
			context.commands.run(TierCommands.CoatTier.new(model, tier.id, look[1], true, 0.45, false))
			context.camera.pitch_goal = look[2]
			await get_tree().create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			var image: Image = get_viewport().get_texture().get_image()
			image.save_png("%s/%d_%s.png" % [args["shots"], t, look[0]])
			var front: float = _front_angle(context)
			var spots: Dictionary = {"top": [], "left": [], "front": [], "right": [], "foot": []}
			for i in range(24):
				for k in range(1, 7):
					var a: float = TAU * float(i) / 24.0
					spots["top"].append(Vector3(cos(a), 0.0, sin(a)) * tier.radius * 0.14 * float(k) + Vector3(0.0, tier.height, 0.0))
			for name: Array in [["right", -0.95], ["front", 0.0], ["left", 0.95]]:
				for i in range(9):
					for k in range(9):
						var a: float = front + float(name[1]) + (float(i) - 4.0) * 0.04
						spots[name[0]].append(Vector3(cos(a) * tier.radius, tier.height * (0.3 + 0.06 * float(k)), sin(a) * tier.radius))
			for i in range(40):
				var a: float = front + (float(i) - 20.0) * 0.03
				spots["foot"].append(Vector3(cos(a) * tier.radius, 0.05, sin(a) * tier.radius))
			var line: String = "LIGHT %d %-6s" % [t, look[0]]
			for name: String in spots:
				var values: Array[float] = []
				var white: int = 0
				for p: Vector3 in spots[name]:
					var at: Vector2 = _screen_of(context, p)
					var c: Color = image.get_pixel(clampi(int(at.x), 0, image.get_width() - 1), clampi(int(at.y), 0, image.get_height() - 1))
					values.append(c.get_luminance() * 255.0)
					if minf(c.r, minf(c.g, c.b)) > 0.97:
						white += 1
				values.sort()
				line += "  %s %3.0f (%3.0f-%3.0f)" % [name, values[values.size() / 2], values[values.size() / 20], values[values.size() * 19 / 20]]
				if name == "top":
					line += " white %2.0f%%" % (100.0 * float(white) / float(values.size()))
			print(line)


func _set_light(trial: Dictionary) -> void:
	var light: StudioLighting = main.get("lighting")
	var parts: Dictionary = {"env": light.environment, "sun": light.sun, "fill": light.fill, "probe": light.get_node("RoomReflections"), "glow": light.get_node("WindowGlow")}
	if trial.has("photo"):
		light.set_light(PhotoMode.LIGHTS[trial["photo"]])
		return
	for part: String in trial:
		for key: String in trial[part]:
			if key == "toward":
				(parts[part] as Node3D).basis = Basis.looking_at((trial[part][key] as Vector3).normalized(), Vector3.UP)
			else:
				(parts[part] as Object).set(key, trial[part][key])


func _light_trial() -> void:
	main.get("hud").call("set_interface_visible", false)
	(main.get("tools") as ToolController).set_enabled(false)
	DirAccess.make_dir_recursive_absolute(args["shots"])
	var trials: Array = str_to_var(FileAccess.get_file_as_string(args["file"]))  # Colours need all four numbers.
	if args.has("near"):
		(main.get("context") as EditorContext).camera.distance_goal *= float(args["near"])
	for i in range(trials.size()):
		_set_light(trials[i])
		await get_tree().create_timer(0.5 if i > 0 else 1.6).timeout
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [args["shots"], args.get("cake", "vintage"), i])


# --- Scenarios ---------------------------------------------------------------------

func _add(context: EditorContext, stroke: StrokeData) -> void:
	context.commands.run(AddStrokeCommand.new(stroke))


func _add_all(context: EditorContext, strokes: Array[StrokeData]) -> void:
	for stroke in strokes:
		_add(context, stroke)


func _build_showcase(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var pink := Color(0.97, 0.78, 0.82)
	var cream := Color(1.0, 0.97, 0.92)
	var rose := Color(0.93, 0.56, 0.66)
	var bottom: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, bottom.id, pink, true, 0.7))
	main.call("add_tier")
	var top: TierData = model.tiers[1]
	context.commands.run(TierCommands.CoatTier.new(model, top.id, pink, true, 0.7))
	for tier in [bottom, top]:
		_add(context, DemoCake.side_ring(model, tier, 0.05, &"open_star", 1, rose, 0.0, 0, 1.03))
		_add(context, DemoCake.top_ring(model, tier, tier.radius - 0.09, &"open_star", 0, cream, 1.03))
		_add_all(context, DemoCake.swags(model, tier, 8, 0.32, 0.22, &"round", 0, cream))
		_add_all(context, DemoCake.side_dots(model, tier, 8, tier.height - 0.2, &"open_star", 1, rose, 1.25))
	_add_all(context, DemoCake.top_dots(model, top, 7, top.radius * 0.45, &"open_star", 2, rose, 1.2))
	_add(context, DemoCake.rosette(model, top, Vector3(0.0, top.height, 0.0), &"open_star", 2, cream))
	# E2: a satin ribbon with a bow round the bottom tier's base, a whisper of
	# pearl dust over the top tier, and a few sugar peonies on the ledge.
	var tools: ToolController = main.get("tools")
	var deco: DecorationTool = tools.tools[&"decorate"]
	var front: float = _front_angle(context)
	context.set_color(rose)
	deco.wrap_ribbon(Content.decoration(&"satin_ribbon_bow"), bottom.id, 0.0, front - 0.5, front - 0.5 + TAU)
	context.set_color(cream)
	var ledge: float = (bottom.radius + top.radius) * 0.5
	for i in range(3):
		var a: float = front + 0.6 + float(i) * 0.32
		deco.place_one(Content.decoration(&"peony"), bottom.id, Vector3(cos(a) * ledge, bottom.height, sin(a) * ledge), Vector3.UP)
	var dust: DustTool = tools.tools[&"dust"]
	context.set_color(Color(0.97, 0.95, 0.92), 0.5)
	context.set_dust(2, 0, false)
	var veil := PackedVector3Array()
	for k in range(90):
		var a: float = float(k) / 89.0 * TAU * 2.0
		veil.append(Vector3(cos(a) * top.radius, top.height * (0.3 + 0.4 * fmod(float(k) / 45.0, 1.0)), sin(a) * top.radius))
	dust.brush_path(top.id, veil, 0.15)
	context.set_color(cream)


## A deliberately overloaded cake for performance measurements.
func _build_heavy(context: EditorContext) -> void:
	var model: CakeModel = context.model
	main.call("add_tier")
	main.call("add_tier")
	var colors: Array[Color] = [Color(1.0, 0.97, 0.92), Color(0.97, 0.76, 0.8), Color(0.73, 0.88, 0.8), Color(0.68, 0.82, 0.92)]
	var count: int = 0
	for t in range(model.tiers.size()):
		var tier: TierData = model.tiers[t]
		var rings: int = int(tier.height / 0.09)
		for i in range(rings):
			var tip: StringName = &"open_star" if i % 2 == 0 else &"round"
			_add(context, DemoCake.side_ring(model, tier, 0.06 + float(i) * 0.09, tip, 0, colors[i % colors.size()], 0.02, 9, 1.0))
			count += 1
		for k in range(4):
			_add(context, DemoCake.top_ring(model, tier, tier.radius * (0.3 + 0.17 * float(k)), &"open_star", 1, colors[k % colors.size()]))
			count += 1
		_add_all(context, DemoCake.swags(model, tier, 10, 0.25, 0.15, &"round", 0, colors[0]))
		_add_all(context, DemoCake.side_dots(model, tier, 60, tier.height * 0.5, &"round", 1, colors[1]))
		_add_all(context, DemoCake.top_dots(model, tier, 40, tier.radius * 0.85, &"open_star", 1, colors[2]))
		count += 110
	print("BENCH built heavy cake: %d strokes" % model.strokes.size())
	if args.get("dust", "false") == "true":
		# The worst case for the shimmer shader: every tier dusted all over.
		for tier in model.tiers:
			var mask: ShimmerMask = tier.ensure_shimmer()
			mask.image.fill(Color(0.6, 0.5, 0.3, 0.6))
			context.view.view_for(tier.id).apply_shimmer(tier)
		print("BENCH every tier dusted")


func _benchmark(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vertices: int = 0
	for view in context.view.tier_views():
		for child in view.strokes.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
				vertices += ((child as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0) if ((child as MeshInstance3D).mesh as ArrayMesh).get_surface_count() > 0 else 0
	print("BENCH stroke vertices: %d, chunks: %s" % [vertices, context.view.stats()])

	# 1. Idle decorated cake while the turntable spins and the camera orbits.
	context.turntable.auto_spin = true
	var result_spin: Dictionary = await _measure(context, 6.0, func(t: float) -> void:
		context.camera.yaw_goal = 0.35 + t * 0.3)
	print("BENCH spinning heavy cake: %s" % _describe(result_spin))
	if args.has("quick"):
		get_tree().quit()
		return
	context.turntable.auto_spin = false
	context.turntable.stop()

	# 2. Piping a long line live on top of the heavy cake (the real tool path).
	var tool: PipingTool = (main.get("tools") as ToolController).tools[&"pipe"]
	var tier: TierData = context.model.tiers[0]
	var view: TierView = context.view.view_for(tier.id)
	var builder := StrokeBuilder.new(Content.tip(&"open_star"), 0.07, Color(0.9, 0.6, 0.7), 1)
	var live := LiveStroke.new()
	live.setup(builder, Materials.buttercream())
	view.add_child(live)
	var frames: int = 900
	var frame_start: int = Time.get_ticks_usec()
	var worst: int = 0
	var total_cost: int = 0
	for i in range(frames):
		var a: float = float(i) * 0.012
		var y: float = 0.5 + 0.08 * sin(a * 5.0)
		var t0: int = Time.get_ticks_usec()
		builder.add_sample(Vector3(cos(a) * (tier.radius + 0.0), y, sin(a) * tier.radius), Vector3(cos(a), 0.0, sin(a)), 1.0)
		live.refresh()
		var cost: int = Time.get_ticks_usec() - t0
		total_cost += cost
		worst = maxi(worst, cost)
		await get_tree().process_frame
	var elapsed: float = float(Time.get_ticks_usec() - frame_start) / 1000000.0
	print("BENCH live piping (%d frames, %d verts): stroke cost avg %.2f ms, worst %.2f ms; scene %.1f fps" % [frames, builder.vertex_total(), float(total_cost) / frames / 1000.0, worst / 1000.0, frames / elapsed])

	# 3. Releasing the long stroke: hand-over to the merged batch.
	var release_start: int = Time.get_ticks_usec()
	builder.finish()
	var finish_cost: float = float(Time.get_ticks_usec() - release_start) / 1000.0
	var stroke := StrokeData.new()
	stroke.id = context.model.new_id()
	stroke.tier_id = tier.id
	stroke.tip_id = &"open_star"
	stroke.radius = 0.07
	builder.export_samples(stroke)
	context.view.offer_prebuilt(stroke.id, builder, live)
	var t_cmd: int = Time.get_ticks_usec()
	context.commands.run(AddStrokeCommand.new(stroke))
	var command_cost: float = float(Time.get_ticks_usec() - t_cmd) / 1000.0
	var release_cost: float = float(Time.get_ticks_usec() - release_start) / 1000.0
	# Printing to the console is slow on Windows, so print only after timing.
	print("BENCH   finish: %.2f ms, command+batch add: %.2f ms" % [finish_cost, command_cost])
	var worst_after: Dictionary = await _measure(context, 1.0, func(_t: float) -> void: pass)
	print("BENCH release long stroke: %.2f ms on release; next second worst frame %.2f ms" % [release_cost, worst_after["worst_ms"]])

	# 4. Undo and redo of that stroke.
	var undo_start: int = Time.get_ticks_usec()
	context.commands.undo()
	var undo_cost: float = float(Time.get_ticks_usec() - undo_start) / 1000.0
	var redo_start: int = Time.get_ticks_usec()
	context.commands.redo()
	var redo_cost: float = float(Time.get_ticks_usec() - redo_start) / 1000.0
	var after_undo: Dictionary = await _measure(context, 1.0, func(_t: float) -> void: pass)
	print("BENCH undo %.2f ms, redo %.2f ms; next second worst frame %.2f ms" % [undo_cost, redo_cost, after_undo["worst_ms"]])
	if tool == null:
		push_warning("piping tool missing")


func _describe(r: Dictionary) -> String:
	return "avg %.1f fps, 1%% low %.1f fps, worst frame %.1f ms (%d hitches), GPU %.2f ms, CPU render %.2f ms, scripts avg %.2f ms (worst %.2f ms), draw calls %d, primitives %d" % [r["avg_fps"], r["low_fps"], r["worst_ms"], r["hitches"], r["gpu_ms"], r["cpu_ms"], r["process_ms"], r["process_worst_ms"], r["draw_calls"], r["primitives"]]


## Times every node's _process each frame: the first probe runs before all
## other nodes, the second after them. (Godot's own TIME_PROCESS monitor is
## the worst frame of the last second, refreshed once a second, so it cannot
## be averaged per frame.)
class ProcessProbe extends Node:
	var started: int = 0
	var partner: ProcessProbe
	var samples := PackedFloat32Array()

	func _process(_delta: float) -> void:
		if partner == null:
			started = Time.get_ticks_usec()
		else:
			samples.append(float(Time.get_ticks_usec() - partner.started) / 1000.0)


func _measure(_context: EditorContext, seconds: float, each_frame: Callable) -> Dictionary:
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	var first := ProcessProbe.new()
	first.process_priority = -1000000
	var last_probe := ProcessProbe.new()
	last_probe.process_priority = 1000000
	last_probe.partner = first
	add_child(first)
	add_child(last_probe)
	# The first frame after turning on render timing is always slow; skip it.
	await get_tree().process_frame
	var gpu_total: float = 0.0
	var cpu_total: float = 0.0
	var times: Array[float] = []
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var draw_calls: int = 0
	var primitives: int = 0
	while float(Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		each_frame.call(float(Time.get_ticks_usec() - start) / 1000000.0)
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		if times[times.size() - 1] > 20.0:
			print("BENCH   slow frame %d: %.1f ms" % [times.size() - 1, times[times.size() - 1]])
		last = now
		draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		primitives = maxi(primitives, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		gpu_total += RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
		cpu_total += RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
	var process_samples: PackedFloat32Array = last_probe.samples
	first.queue_free()
	last_probe.queue_free()
	var process_total: float = 0.0
	var process_worst: float = 0.0
	for t in process_samples:
		process_total += t
		process_worst = maxf(process_worst, t)
	times.sort()
	var total: float = 0.0
	for t in times:
		total += t
	var avg_ms: float = total / float(times.size())
	var low_index: int = int(float(times.size()) * 0.99)
	var low_ms: float = times[mini(low_index, times.size() - 1)]
	var hitches: int = 0
	for t in times:
		if t > maxf(avg_ms * 3.0, 20.0):
			hitches += 1
	return {
		"hitches": hitches,
		"avg_fps": 1000.0 / avg_ms,
		"low_fps": 1000.0 / low_ms,
		"worst_ms": times[times.size() - 1],
		"draw_calls": draw_calls,
		"primitives": primitives,
		"gpu_ms": gpu_total / float(times.size()),
		"cpu_ms": cpu_total / float(times.size()),
		"process_ms": process_total / float(maxi(process_samples.size(), 1)),
		"process_worst_ms": process_worst,
	}


## Measures the fixed rendering cost of each expensive setting on its own.
func _settings_sweep(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var viewport: Viewport = get_viewport()
	var lighting: StudioLighting = main.get("lighting")
	var env: Environment = lighting.environment
	var camera: OrbitCamera = context.camera
	var steps: Array = [
		["baseline (all on)", func() -> void: pass],
		["shadow atlas 4096", func() -> void: RenderingServer.directional_shadow_atlas_set_size(4096, true)],
		["soft shadows quality low", func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)],
		["no light angular size", func() -> void: lighting.sun.light_angular_distance = 0.0],
		["2 shadow splits", func() -> void: lighting.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
		["SSAO medium", func() -> void: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)],
		["DOF bokeh low", func() -> void: RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, true)],
		["MSAA 2x", func() -> void: viewport.msaa_3d = Viewport.MSAA_2X],
		["no glow", func() -> void: env.glow_enabled = false],
		["no SSAO", func() -> void: env.ssao_enabled = false],
		["no DOF", func() -> void: camera.attributes = null],
		["no MSAA", func() -> void: viewport.msaa_3d = Viewport.MSAA_DISABLED],
		["no shadows", func() -> void: lighting.sun.shadow_enabled = false],
	]
	for step: Array in steps:
		(step[1] as Callable).call()
		await _measure(context, 0.5, func(_t: float) -> void: pass)
		var result: Dictionary = await _measure(context, 2.0, func(_t: float) -> void: pass)
		print("SWEEP %-26s GPU %.2f ms  (%.0f fps)" % [step[0], result["gpu_ms"], result["avg_fps"]])


# --- End-to-end input test --------------------------------------------------------

var _input_failures: int = 0


func _expect(condition: bool, message: String) -> void:
	print("INPUT_TEST %s %s" % ["ok  " if condition else "FAIL", message])
	if not condition:
		_input_failures += 1


## Window position of a cake-frame point (injected events use window coordinates,
## which differ from the 1920x1080 canvas when the window is another size).
## Angle (in the spinning cake frame) of the side currently facing the camera.
func _front_angle(context: EditorContext) -> float:
	var yaw: float = context.camera.yaw
	return atan2(cos(yaw), sin(yaw)) + context.turntable.angle


func _screen_of(context: EditorContext, cake_point: Vector3) -> Vector2:
	var on_canvas: Vector2 = context.camera.unproject_position(context.picker.to_world(cake_point))
	return get_viewport().get_final_transform() * on_canvas


func _send_motion(position: Vector2, relative: Vector2, pressed_mask: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	motion.relative = relative
	motion.button_mask = pressed_mask
	Input.parse_input_event(motion)


func _send_button(position: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.position = position
	button.global_position = position
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = pressed
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(button)


func _send_key(keycode: Key, ctrl: bool) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.ctrl_pressed = ctrl
		key.pressed = pressed
		Input.parse_input_event(key)


## Drags the mouse through screen points, one per frame, with the left button held.
func _drag(points: Array[Vector2]) -> void:
	_send_motion(points[0], Vector2.ZERO, 0)
	await get_tree().process_frame
	_send_button(points[0], true)
	await get_tree().process_frame
	for i in range(1, points.size()):
		_send_motion(points[i], points[i] - points[i - 1], MOUSE_BUTTON_MASK_LEFT)
		await get_tree().process_frame
	_send_button(points[points.size() - 1], false)
	await get_tree().process_frame


func _input_test(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	var front: float = _front_angle(context)

	# 1. Pipe a line across the front of the bottom tier.
	var path: Array[Vector2] = []
	for i in range(50):
		var a: float = front - 0.5 + float(i) * 0.02
		path.append(_screen_of(context, Vector3(cos(a) * tier.radius, tier.height * 0.5, sin(a) * tier.radius)))
	await _drag(path)
	await _wait_frames(5)
	_expect(model.strokes.size() == 1, "a drag across the tier pipes one stroke (got %d)" % model.strokes.size())
	if model.strokes.size() == 1:
		var stroke: StrokeData = model.strokes[0]
		_expect(stroke.tier_id == tier.id, "stroke belongs to the bottom tier")
		_expect(stroke.points.size() > 10, "stroke has a real path (%d samples)" % stroke.points.size())
		_expect(absf(stroke.points[0].y - tier.height * 0.5) < 0.05, "stroke sits where the mouse was (y %.3f)" % stroke.points[0].y)
		_expect(stroke.tip_id == context.tip.id, "stroke uses the selected tip")

	# 2. A single click makes a dot.
	var dot_point: Vector2 = _screen_of(context, Vector3(cos(front) * tier.radius, tier.height * 0.8, sin(front) * tier.radius))
	await _drag([dot_point] as Array[Vector2])
	await get_tree().process_frame
	_expect(model.strokes.size() == 2, "a click pipes a dot (strokes %d)" % model.strokes.size())

	# 3. Undo and redo with the keyboard.
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.strokes.size() == 1, "Ctrl+Z undoes the dot")
	_send_key(KEY_Y, true)
	await get_tree().process_frame
	_expect(model.strokes.size() == 2, "Ctrl+Y brings it back")

	# 4. Pipe on top of the first stroke: the new one should land on it.
	var on_stroke: Vector2 = _screen_of(context, Vector3(cos(front - 0.3) * tier.radius, tier.height * 0.5, sin(front - 0.3) * tier.radius))
	await _wait_frames(20)
	var hit: CakePicker.Hit = context.picker.pick(get_viewport().get_final_transform().affine_inverse() * on_stroke)
	_expect(hit != null and hit.kind == &"stroke", "piping can land on existing piping (hit %s)" % (hit.kind if hit != null else "nothing"))

	# 5. Spin the turntable by dragging its rim.
	var angle_before: float = context.turntable.angle
	var rim: Array[Vector2] = []
	var rim_radius: float = Turntable.PLATE_RADIUS - 0.15
	# Grab the rim off to the side: the front edge sits behind the bottom shelf.
	for i in range(12):
		var a: float = front + 0.75 + float(i) * 0.05
		rim.append(_screen_of(context, Vector3(cos(a) * rim_radius, 0.0, sin(a) * rim_radius)))
	await _drag(rim)
	_expect(absf(context.turntable.angle - angle_before) > 0.2, "dragging the rim spins the stand (%.2f rad)" % (context.turntable.angle - angle_before))
	_expect(model.strokes.size() == 2, "spinning does not pipe")
	await _wait_frames(30)
	_expect(absf(context.turntable.velocity) > 0.0 or absf(context.turntable.angle - angle_before) > 0.3, "a flick keeps it turning a little")

	# 6. Add a tier through the same path as the button, and undo it.
	main.call("add_tier")
	_expect(model.tiers.size() == 2, "add tier")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.tiers.size() == 1, "undo add tier")
	# --part=e2,keeping runs only those groups.
	var wanted: PackedStringArray = String(args.get("part", "")).split(",", false)
	for group: String in ["tools", "decorations", "e2", "techniques", "arrange", "building", "shapes", "looks", "spatula", "sound", "keeping"]:
		if wanted.is_empty() or group in wanted:
			await call("_input_test_" + group, context)
	print("INPUT_TEST %s (%d failures)" % ["PASSED" if _input_failures == 0 else "FAILED", _input_failures])


func _click(position: Vector2) -> void:
	await _drag([position] as Array[Vector2])


func _front_of(context: EditorContext, tier: TierData, height01: float, offset: float = 0.0) -> Vector2:
	var a: float = _front_angle(context) + offset
	var base: float = context.model.tier_base_y(tier.id)
	return _screen_of(context, Vector3(cos(a) * tier.radius, base + tier.height * height01, sin(a) * tier.radius))


func _input_test_tools(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var tier: TierData = model.tiers[0]
	await _wait_frames(30)

	# Coat: pick a colour, press C, click the tier.
	var mint: Color = (Content.palette(&"frosting") as SwatchPalette).colors[7]
	context.set_color(mint)
	_send_key(KEY_C, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"coat", "C selects the coat tool")
	await _click(_front_of(context, tier, 0.4))
	_expect(tier.coat_color.is_equal_approx(mint) and tier.coated, "clicking a tier coats it in the chosen colour")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(not model.tiers[0].coat_color.is_equal_approx(mint), "undo takes the coat back off")
	_send_key(KEY_Y, true)

	# E looks straight down, and back.
	var pitch_before: float = context.camera.pitch_goal
	_send_key(KEY_E, false)
	await get_tree().process_frame
	_expect(context.camera.is_top_view(), "E looks straight down on the cake")
	_send_key(KEY_E, false)
	await get_tree().process_frame
	_expect(is_equal_approx(context.camera.pitch_goal, pitch_before), "E again goes back to the same view")

	# Tiers: select by clicking, resize, check the piping follows.
	_send_key(KEY_T, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"tiers", "T selects the tier tool")
	await _click(_front_of(context, tier, 0.5))
	_expect(context.selected_tier_id == tier.id, "clicking a tier selects it")
	var tier_tool: TierTool = tools.tools[&"tiers"]
	var stroke_before: StrokeData = model.strokes[0]
	var old_radius: float = tier.radius
	tier_tool.set_width(1.6)
	var resized: TierData = model.tier_by_id(tier.id)
	_expect(is_equal_approx(resized.radius, 1.6), "width preset resizes the tier")
	var moved: StrokeData = model.strokes_on(tier.id)[0]
	var p: Vector3 = moved.points[moved.points.size() / 2]
	_expect(absf(Vector2(p.x, p.z).length() - 1.6) < 0.02, "piping moves out with the tier's side (r %.3f)" % Vector2(p.x, p.z).length())
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(is_equal_approx(model.tier_by_id(tier.id).radius, old_radius) and model.strokes.has(stroke_before), "undo restores the size and the original piping")
	tier_tool.add_tier()
	_expect(model.tiers.size() == 2, "add a tier on top")
	tier_tool.remove_selected()
	_expect(model.tiers.size() == 1, "remove the selected tier")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.tiers.size() == 2, "undo brings the removed tier back")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.tiers.size() == 1, "undo the added tier too")

	# The cake under the frosting: a click on the shelf goes to the next flavour.
	var flavour := (main.get("hud") as Node).find_child("Flavour", true, false) as Button
	var was: StringName = model.tiers[0].flavour
	await _wait_frames(20)
	await _click(_spot(flavour))
	await _wait_frames(4)
	_expect(model.tiers[0].flavour != was and flavour.text != "Plain", "the shelf changes the cake's flavour (%s)" % flavour.text)
	if args.has("shots"):
		await _click(_spot(flavour))
		context.commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("fff5e3"), false, 0.45))
		await _wait_frames(70)
		_save_shot(args["shots"], "sandbox_flavour")
		return
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.tiers[0].flavour == was, "undo brings the flavour back")

	# Scraper: hold against the side while the cake spins.
	_send_key(KEY_F, false)
	await get_tree().process_frame
	context.set_spatula_mode(SpatulaTool.Mode.SMOOTH)
	await get_tree().process_frame
	tier = model.tiers[0]
	var smooth_before: float = tier.smoothness
	context.turntable.auto_spin = true
	await _wait_frames(30)
	var spot: Vector2 = _front_of(context, tier, 0.75)
	_send_motion(spot, Vector2.ZERO, 0)
	await get_tree().process_frame
	_send_button(spot, true)
	await _wait_frames(90)
	_send_button(spot, false)
	await get_tree().process_frame
	context.turntable.auto_spin = false
	context.turntable.stop()
	_expect(model.tiers[0].smoothness > smooth_before + 0.02, "the scraper smooths the coat as the cake spins (%.2f -> %.2f)" % [smooth_before, model.tiers[0].smoothness])
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(is_equal_approx(model.tiers[0].smoothness, smooth_before), "undo the smoothing")

	# Turntable ring: dragging its bottom edge to the right turns the front of
	# the cake to the right, the same way as dragging the stand's front rim.
	_send_key(KEY_B, false)
	await get_tree().process_frame
	var front: float = _front_angle(context)
	var rim_radius: float = Turntable.PLATE_RADIUS - 0.15
	var rim: Array[Vector2] = []
	for i in range(10):
		var a: float = front + 0.85 - float(i) * 0.05
		rim.append(_screen_of(context, Vector3(cos(a) * rim_radius, 0.0, sin(a) * rim_radius)))
	var rim_dx: float = rim[rim.size() - 1].x - rim[0].x
	var before_rim: float = context.turntable.angle
	await _drag(rim)
	var rim_change: float = context.turntable.angle - before_rim
	context.turntable.stop()
	await _wait_frames(5)
	var dial: Control = (main.get("hud") as Hud).get_node("Root/TurntableDial")
	var dial_rect: Rect2 = dial.get_global_rect()
	var to_window: Transform2D = get_viewport().get_final_transform()
	var bottom: Vector2 = dial_rect.get_center() + Vector2(0.0, dial_rect.size.y * 0.5 - 14.0)
	var arc: Array[Vector2] = []
	for i in range(10):
		var a: float = PI * 0.5 + 0.5 - float(i) * 0.1
		arc.append(to_window * (dial_rect.get_center() + Vector2(cos(a), sin(a)) * (dial_rect.size.x * 0.5 - 14.0)))
	var before_dial: float = context.turntable.angle
	await _drag(arc)
	var dial_change: float = context.turntable.angle - before_dial
	_expect(absf(dial_change) > 0.2, "dragging the turntable ring spins the cake (%.2f rad)" % dial_change)
	print("INPUT_TEST info rim_change %.3f rim_dx %.1f dial_change %.3f arc_dx %.1f" % [rim_change, rim_dx, dial_change, arc[arc.size() - 1].x - arc[0].x])
	_expect(signf(dial_change) == signf(rim_change) * signf(rim_dx) * signf(arc[arc.size() - 1].x - arc[0].x), "ring and stand rim spin the same way for the same hand motion")
	context.turntable.stop()
	if bottom == Vector2.ZERO:
		pass


## Three tiers in different sizes and coats, with one coat caught mid-sweep.
func _build_tiers(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier_tool: TierTool = (main.get("tools") as ToolController).tools[&"tiers"]
	var palette: SwatchPalette = Content.palette(&"frosting")
	var bottom: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, bottom.id, 1.6, 1.05))
	context.commands.run(TierCommands.CoatTier.new(model, bottom.id, palette.colors[0], false, 0.45))
	tier_tool.add_tier()
	tier_tool.add_tier()
	var middle: TierData = model.tiers[1]
	var top: TierData = model.tiers[2]
	context.commands.run(TierCommands.CoatTier.new(model, middle.id, palette.colors[7], true, 0.9))
	context.commands.run(TierCommands.ResizeTier.new(model, top.id, top.radius, 1.45))
	for i in range(60):
		await get_tree().process_frame
	context.commands.run(TierCommands.CoatTier.new(model, top.id, palette.colors[2], true, 0.45))
	if args.get("midsweep", "false") == "true":
		await get_tree().create_timer(0.42).timeout
		get_tree().paused = false
		var image: Image = get_viewport().get_texture().get_image()
		var folder: String = args.get("shots", OS.get_user_data_dir())
		DirAccess.make_dir_recursive_absolute(folder)
		image.save_png(folder.path_join("tiers_midsweep.png"))
		print("SHOT midsweep")


## Compares shadow layouts on a heavy cake (each measured twice, interleaved,
## so a laptop changing speed does not skew the result).
func _shadow_sweep(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var sun: DirectionalLight3D = (main.get("lighting") as StudioLighting).sun
	var layouts: Array = [
		["2 splits, 22, split 0.25", func() -> void:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 22.0
			sun.directional_shadow_split_1 = 0.25],
		["2 splits, 16, split 0.6", func() -> void:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 16.0
			sun.directional_shadow_split_1 = 0.6],
		["orthogonal, 16", func() -> void:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 16.0],
		["no sun shadow", func() -> void:
			sun.shadow_enabled = false],
		["shadow back on, orthogonal 16", func() -> void:
			sun.shadow_enabled = true],
	]
	for round_index in range(2):
		for layout: Array in layouts:
			(layout[1] as Callable).call()
			await _measure(context, 0.4, func(_t: float) -> void: pass)
			var r: Dictionary = await _measure(context, 1.5, func(_t: float) -> void: pass)
			print("SHADOWS %-32s GPU %.2f ms  primitives %d  draw calls %d" % [layout[0], r["gpu_ms"], r["primitives"], r["draw_calls"]])


## What each part of the bakery set and its lighting costs on the GPU, on the
## heavy cake: every part is switched off on its own and measured, twice,
## interleaved with the full scene so a laptop changing speed shows up.
func _set_sweep(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lighting: StudioLighting = main.get("lighting")
	var env: Environment = lighting.environment
	var set_node: Node3D = main.get_node("BakerySet")
	var by_name: Callable = func(root: Node, wanted: String) -> Array[Node]:
		var out: Array[Node] = []
		for child in root.get_children():
			if String(child.name).contains(wanted):
				out.append(child)
		return out
	var toggle_nodes: Callable = func(nodes: Array[Node], on: bool) -> void:
		for node in nodes:
			(node as Node3D).visible = on
	var props: Array[Node] = []
	for child in set_node.get_children():
		if child is Node3D and not (child is MeshInstance3D):
			props.append(child)
	var parts: Array = [
		["fog", func(on: bool) -> void: env.fog_enabled = on],
		["colour adjustment", func(on: bool) -> void: env.adjustment_enabled = on],
		["glow", func(on: bool) -> void: env.glow_enabled = on],
		["SSAO", func(on: bool) -> void: env.ssao_enabled = on],
		["window glow light", func(on: bool) -> void: toggle_nodes.call(by_name.call(lighting, "WindowGlow"), on)],
		["front fill light", func(on: bool) -> void: lighting.fill.visible = on],
		["reflection probe", func(on: bool) -> void: toggle_nodes.call(by_name.call(lighting, "RoomReflections"), on)],
		["dust motes", func(on: bool) -> void: lighting.dust.visible = on],
		["vignette", func(on: bool) -> void: (lighting.get_node("Vignette") as CanvasLayer).visible = on],
		["curtains", func(on: bool) -> void: toggle_nodes.call(by_name.call(set_node, "Curtain"), on)],
		["window view", func(on: bool) -> void: toggle_nodes.call(by_name.call(set_node, "WindowView"), on)],
		["cloth", func(on: bool) -> void: toggle_nodes.call(by_name.call(set_node, "Cloth"), on)],
		["props (jars, jug, bowl...)", func(on: bool) -> void: toggle_nodes.call(props, on)],
		["whole set", func(on: bool) -> void: set_node.visible = on],
		["depth of field", func(on: bool) -> void: context.camera.attributes = context.camera.dof if on else null],
	]
	for round_index in range(2):
		await _measure(context, 0.4, func(_t: float) -> void: pass)
		var base: Dictionary = await _measure(context, 1.5, func(_t: float) -> void: pass)
		print("SET   full scene                    GPU %.2f ms  draw calls %d" % [base["gpu_ms"], base["draw_calls"]])
		for part: Array in parts:
			(part[1] as Callable).call(false)
			await _measure(context, 0.3, func(_t: float) -> void: pass)
			var r: Dictionary = await _measure(context, 1.5, func(_t: float) -> void: pass)
			(part[1] as Callable).call(true)
			print("SET   without %-24s GPU %.2f ms  (saves %.2f)  draw calls %d" % [part[0], r["gpu_ms"], base["gpu_ms"] - r["gpu_ms"], r["draw_calls"]])


## Chocolate and treats: a ganache drip, shards and wafers stood up on top,
## donuts, macarons and meringues round the ledge, curls all over.
## A cake covered in clusters: drawing it, finding what is under the pointer,
## and laying one more bunch.
func _stack_bench(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var slowest: int = 0
	for tier in model.tiers:
		for reach: float in [0.3, 0.75]:
			var layer := ClusterLayer.new()
			layer.mix = (Content.decoration(&"garden_roses") as DecorationDefinition).cluster
			layer.rng = RandomNumberGenerator.new()
			layer.tier_id = tier.id
			layer.new_id = model.new_id
			layer.ground = func(p: Vector3, _n: Vector3) -> Array: return [Vector3(p.x, tier.height, p.z), Vector3.UP, 0]
			for i in range(160):
				var a: float = TAU * float(i) / 160.0
				var started: int = Time.get_ticks_usec()
				layer.advance(Vector3(cos(a), 0.0, sin(a)) * tier.radius * reach + Vector3.UP * tier.height, Vector3.UP)
				slowest = maxi(slowest, Time.get_ticks_usec() - started)
			context.commands.run(AddDecorationsCommand.new(layer.pieces, "Bench"))
	await _wait_frames(30)
	var middle: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var picks: int = Time.get_ticks_usec()
	for i in range(100):
		context.picker.pick_on(middle + Vector2(float(i % 10) * 20.0 - 100.0, float(i / 10) * 12.0 - 60.0))
	picks = Time.get_ticks_usec() - picks
	print("BENCH stacks: %d pieces, a pick %.3f ms, slowest bunch %.2f ms" % [model.decorations.size(), float(picks) / 100000.0, float(slowest) / 1000.0])
	(main.get("tools") as ToolController).select_tool(tool.tool_id)
	print("BENCH stacks, spinning: %s" % _describe(await _measure(context, 5.0, func(_t: float) -> void: pass)))


## Round 2: clusters, pieces on pieces, piping on pieces.
func _build_stacks(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	context.commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.5, 0.95))
	var upper := TierData.new()
	upper.id = model.new_id()
	upper.radius = 0.95
	upper.height = 0.9
	context.commands.run(TierCommands.AddTier.new(upper, 1))
	for tier in model.tiers:
		context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(1.0, 0.97, 0.93), true, 0.9, false))
	await _wait_frames(40)
	var low: TierData = model.tiers[0]
	var high: TierData = model.tiers[1]
	var front: float = _front_angle(context)
	var mix: Array = String(args.get("mixes", "garden_roses,berry_heap,meadow")).split(",")
	var bank: Callable = func(id: String, tier: TierData, from: float, to: float, reach: float) -> void:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in range(40):
			var a: float = front + lerpf(from, to, float(i) / 39.0)
			points.append(Vector3(cos(a) * reach, tier.height, sin(a) * reach))
			normals.append(Vector3.UP)
		tool.lay_cluster(Content.decoration(StringName(id)), tier.id, points, normals)
	bank.call(mix[0], high, -1.2, 1.0, 0.68)
	bank.call(mix[1 % mix.size()], low, -1.0, -0.15, 1.24)
	bank.call(mix[2 % mix.size()], low, 0.2, 1.1, 1.24)
	context.camera.distance_goal = float(args.get("near", "3.2"))


func _build_sweets_cake(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	context.commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.55, 0.95))
	var upper := TierData.new()
	upper.id = model.new_id()
	upper.radius = 0.95
	upper.height = 0.9
	context.commands.run(TierCommands.AddTier.new(upper, 1))
	for tier in model.tiers:
		context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.98, 0.88, 0.87), true, 0.9, false))
	var low: TierData = model.tiers[0]
	var high: TierData = model.tiers[1]
	var front: float = _front_angle(context)
	context.set_color(Color(0.24, 0.12, 0.07))
	tool.pour_drip(Content.decoration(&"ganache_drip"), high.id, 0.0, TAU)
	var put: Callable = func(id: StringName, tier: TierData, angle: float, reach: float, color: Color) -> void:
		context.set_color(color)
		tool.place_one(Content.decoration(id), tier.id, Vector3(cos(front + angle) * reach, tier.height, sin(front + angle) * reach), Vector3.UP)
	var pink := Color(0.96, 0.62, 0.7)
	var mint := Color(0.68, 0.87, 0.74)
	var lilac := Color(0.79, 0.72, 0.93)
	var cream := Color(1.0, 0.95, 0.86)
	var lemon := Color(1.0, 0.87, 0.52)
	for k in range(5):
		put.call(&"chocolate_shards", high, PI + (float(k) - 2.0) * 0.5, 0.42, cream)
	for k in range(3):
		put.call(&"wafer_roll", high, 1.75 + 0.16 * float(k), 0.55, cream)
	put.call(&"macaron", high, 0.35, 0.5, pink)
	put.call(&"macaron", high, -0.5, 0.52, mint)
	put.call(&"mini_donut", high, -1.3, 0.55, lilac)
	put.call(&"meringue_kiss", high, 1.0, 0.6, cream)
	put.call(&"meringue_kiss", high, 0.0, 0.16, pink)
	for k in range(14):
		put.call(&"chocolate_curls", high, float(k) * 2.4, 0.2 + 0.045 * float(k), cream)
	var ledge: float = (low.radius + high.radius) * 0.5 + 0.02
	var round: Array = [[&"mini_donut", pink], [&"macaron", lilac], [&"meringue_kiss", cream], [&"macaron", mint], [&"mini_donut", cream], [&"meringue_kiss", pink], [&"macaron", lemon]]
	for k in range(21):
		var spec: Array = round[k % round.size()]
		put.call(spec[0], low, TAU * (float(k) - 0.5) / 21.0, ledge, spec[1])
	for k in range(26):
		put.call(&"chocolate_curls", low, float(k) * 2.4, low.radius - 0.09, cream)


## Two tiers of flowers: piped icing ones below, fresh edible ones on top.
func _build_flower_cake(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	context.commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.5, 0.95))
	var upper := TierData.new()
	upper.id = model.new_id()
	upper.radius = 0.95
	upper.height = 0.85
	context.commands.run(TierCommands.AddTier.new(upper, 1))
	for tier in model.tiers:
		context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.99, 0.96, 0.91), true, 0.9, false))
	var low: TierData = model.tiers[0]
	var high: TierData = model.tiers[1]
	var front: float = _front_angle(context)
	var put: Callable = func(id: StringName, tier: TierData, angle: float, reach: float, color: Color) -> void:
		context.set_color(color)
		tool.place_one(Content.decoration(id), tier.id, Vector3(cos(front + angle) * reach, tier.height, sin(front + angle) * reach), Vector3.UP)
	var pink := Color(0.97, 0.68, 0.74)
	var cream := Color(1.0, 0.95, 0.86)
	var peach := Color(1.0, 0.8, 0.64)
	var lilac := Color(0.8, 0.74, 0.94)
	var ledge: float = (low.radius + high.radius) * 0.5
	var piped: Array = [[&"icing_rose", pink], [&"icing_ranunculus", peach], [&"icing_hydrangea", lilac], [&"icing_peony", cream], [&"icing_chrysanthemum", peach], [&"icing_rose", cream], [&"icing_carnation", pink], [&"icing_dahlia", Color(0.93, 0.5, 0.55)], [&"icing_blossom", cream], [&"icing_daisy", Color(1.0, 1.0, 0.98)], [&"icing_rosebud", pink]]
	for k in range(piped.size() * 2):
		var a: float = TAU * (float(k) - 3.0) / float(piped.size() * 2)
		put.call(&"icing_leaf", low, a + 0.13, ledge + 0.1, cream)
		put.call(piped[k % piped.size()][0], low, a, ledge, piped[k % piped.size()][1])
	var fresh: Array = [[&"rose", 0.0, 0.0, pink], [&"peony", 0.9, 0.34, cream], [&"pansy", 0.0, 0.42, pink], [&"nasturtium", -0.8, 0.4, pink], [&"cornflower", 1.7, 0.5, pink], [&"borage", 0.45, 0.62, pink], [&"viola", -0.38, 0.66, pink], [&"marigold", -1.6, 0.42, pink], [&"daisy", 2.6, 0.45, Color(1.0, 1.0, 0.98)], [&"chamomile", -1.15, 0.68, pink], [&"sunflower", -2.6, 0.48, pink], [&"viola", 1.2, 0.72, pink], [&"borage", -2.1, 0.7, pink], [&"chamomile", 0.1, 0.8, pink]]
	for spec: Array in fresh:
		put.call(spec[0], high, spec[1], spec[2], spec[3])
	for k in range(14):
		put.call(&"rose_petals", low, float(k) * 2.4, low.radius - 0.08, pink)
	context.set_decoration(Content.decoration(StringName(args.get("pick", "icing_rose"))))


## A cake piled with every fruit, the way a player would dress one.
func _build_fruit_cake(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, tier.id, 1.5, 1.0))
	tier = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.99, 0.95, 0.88), true, 0.9, false))
	var ring: Callable = func(id: StringName, count: int, reach: float, start: float) -> void:
		for k in range(count):
			var a: float = _front_angle(context) + start + TAU * float(k) / float(count)
			tool.place_one(Content.decoration(id), tier.id, Vector3(cos(a) * reach, tier.height, sin(a) * reach), Vector3.UP)
	ring.call(&"strawberry", 6, 1.12, 0.0)
	ring.call(&"orange_slice", 3, 1.14, TAU / 12.0)
	ring.call(&"lemon_slice", 3, 1.14, TAU / 4.0)
	ring.call(&"strawberry_half", 3, 0.68, 0.0)
	ring.call(&"kiwi_slice", 3, 0.66, TAU / 6.0)
	ring.call(&"blueberry", 12, 0.92, TAU / 24.0)
	ring.call(&"raspberry", 6, 0.36, TAU / 12.0)
	ring.call(&"blackberry", 3, 0.36, 0.0)
	ring.call(&"cherry", 1, 0.0, 0.0)
	ring.call(&"pomegranate_seeds", 24, 1.36, 0.13)


## One shelf tab's decorations laid out on a plain cake for close-up
## judging: a grid on top (sprays as small drifts, strings as three in a
## row), ribbons round the side, and word pieces also on the side to show
## them bending. `--tab=fruit` picks the tab.
func _build_gallery(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, tier.id, 1.6, 1.05))
	tier = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.99, 0.95, 0.88), true, 0.95, false))
	var tab := StringName(args.get("tab", "fruit"))
	var defs: Array[DecorationDefinition] = []
	for res in Content.decorations():
		if (res as DecorationDefinition).category == tab:
			defs.append(res)
	var palette: Array[Color] = [Color(0.97, 0.72, 0.78), Color(0.72, 0.86, 0.78), Color(0.99, 0.84, 0.62), Color(0.74, 0.8, 0.95), Color(0.85, 0.74, 0.93), Color(0.93, 0.4, 0.45)]
	var on_top: Array[DecorationDefinition] = []
	var band_y: float = 0.08
	for def in defs:
		if def.placement == DecorationDefinition.Placement.BAND:
			context.set_color(palette[on_top.size() % palette.size()])
			tool.wrap_ribbon(def, tier.id, band_y, _front_angle(context) - 1.2, _front_angle(context) - 1.2 + TAU)
			band_y += 0.36
		elif def.placement == DecorationDefinition.Placement.RIM:
			tool.pour_drip(def, tier.id, 0.0, TAU)
		else:
			on_top.append(def)
	var columns: int = ceili(sqrt(float(on_top.size())))
	var rows: int = ceili(float(on_top.size()) / float(maxi(columns, 1)))
	var step: float = minf(2.1 / float(maxi(columns, 1)), 0.75)
	var front: float = _front_angle(context)
	# Grid axes on the top, lined up with the camera.
	var right := Vector3(cos(front + PI * 0.5), 0.0, sin(front + PI * 0.5))
	var toward := Vector3(cos(front), 0.0, sin(front))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in range(on_top.size()):
		var def: DecorationDefinition = on_top[i]
		context.set_color(palette[i % palette.size()])
		context.decoration_text = "LOVE" if def.builder is LetterBuilder else "Happy Days"
		var cell := Vector2(float(i % columns) - float(columns - 1) * 0.5, float(i / columns) - float(rows - 1) * 0.5) * step
		var spot: Vector3 = right * cell.x - toward * cell.y + Vector3(0.0, tier.height, 0.0)
		match def.placement:
			DecorationDefinition.Placement.SCATTER:
				for k in range(int(clampf(def.rate * 0.35, 8.0, 70.0))):
					var a: float = rng.randf() * TAU
					var d: float = sqrt(rng.randf()) * step * 0.32
					tool.place_one(def, tier.id, spot + Vector3(cos(a) * d, 0.0, sin(a) * d), Vector3.UP)
			DecorationDefinition.Placement.LINE:
				for k in range(3):
					tool.place_one(def, tier.id, spot + right * (float(k) - 1.0) * def.radius() * def.spacing, Vector3.UP)
			_:
				tool.place_one(def, tier.id, spot, Vector3.UP)
		if def.uses_text() or (def.category == &"fondant" and not def.top_only and i % 2 == 0):
			# Also on the side, facing the camera, to show it hugging the curve.
			var a: float = front + (float(i % 5) - 2.0) * 0.32
			var n := Vector3(cos(a), 0.0, sin(a))
			tool.place_one(def, tier.id, n * tier.radius + Vector3(0.0, tier.height * (0.5 if def.uses_text() else 0.3), 0.0), n)
	context.set_color(Color(1.0, 0.97, 0.92))
	print("GALLERY %s: %d decorations" % [tab, defs.size()])


## Edible glitter and metallic colours: a two-tier cake with piping and sugar
## flowers, gold dust brushed in a band across the front of the bottom tier
## (over coat, piping and pearls alike), pearl dust over the top tier, gold
## painted roses, gold leaf stars and a metallic piped scroll.
func _build_shimmer(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var deco: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var dust: DustTool = (main.get("tools") as ToolController).tools[&"dust"]
	var gold := Color(1.0, 0.8, 0.42)
	var pearl := Color(0.97, 0.95, 0.92)
	var bottom: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, bottom.id, Color(0.98, 0.86, 0.87), true, 0.9, false))
	main.call("add_tier")
	var top: TierData = model.tiers[1]
	context.commands.run(TierCommands.CoatTier.new(model, top.id, Color(0.97, 0.95, 0.92), true, 0.95, false, 0.5))
	_add(context, DemoCake.side_ring(model, bottom, 0.06, &"shell", 1, Color(1.0, 0.97, 0.93), 0.0, 0, 1.0))
	_add(context, DemoCake.top_ring(model, bottom, bottom.radius - 0.07, &"rope", 0, Color(1.0, 0.97, 0.93), 1.03))
	_add(context, DemoCake.side_ring(model, top, 0.06, &"bead", 0, Color(0.98, 0.86, 0.87), 0.0, 0, 1.0))
	_add_all(context, DemoCake.swags(model, bottom, 9, 0.22, 0.2, &"round", 0, Color(1.0, 0.97, 0.93)))
	var front: float = _front_angle(context)
	# A metallic gold scroll piped across the top tier's front.
	var scroll := DemoCake.side_ring(model, top, top.height * 0.55, &"round", 0, gold, 0.06, 7, 1.0)
	scroll.shine = 1.0
	_add(context, scroll)
	# Gold leaf stars and pearls on the bottom tier's side.
	context.set_color(gold, 1.0)
	for i in range(5):
		var a: float = front - 0.8 + float(i) * 0.4
		var n := Vector3(cos(a), 0.0, sin(a))
		deco.place_one(Content.decoration(&"fondant_star"), bottom.id, n * bottom.radius + Vector3(0.0, bottom.height * 0.42, 0.0), n)
	context.set_color(Color(1.0, 0.99, 0.96))
	for i in range(18):
		var a: float = front - 1.1 + float(i) * 0.13
		var n := Vector3(cos(a), 0.0, sin(a))
		deco.place_one(Content.decoration(&"sugar_pearls"), bottom.id, n * bottom.radius + Vector3(0.0, bottom.height * 0.7, 0.0), n)
	# Roses on the ledge, then painted gold with dust.
	var ledge: float = (bottom.radius + top.radius) * 0.5
	context.set_color(Color(1.0, 0.97, 0.93))
	for i in range(7):
		var a: float = front - 0.9 + float(i) * 0.3
		deco.place_one(Content.decoration(&"rose"), bottom.id, Vector3(cos(a) * ledge, bottom.height, sin(a) * ledge), Vector3.UP)
	# Shimmer: a band of gold dust across the bottom tier's front...
	context.set_color(gold, 1.0)
	context.set_dust(2, 1, false)
	var band := PackedVector3Array()
	# Three even passes back and forth, like brushing by hand.
	for pass_index in range(3):
		for k in range(60):
			var t: float = float(k) / 59.0 if pass_index % 2 == 0 else 1.0 - float(k) / 59.0
			var a: float = front - 0.9 + t * 1.8
			band.append(Vector3(cos(a) * bottom.radius, bottom.height * (0.36 + 0.14 * float(pass_index)), sin(a) * bottom.radius))
	dust.brush_path(bottom.id, band, 0.08)
	# ...rich gold paint over the roses on the ledge...
	context.set_dust(1, 2, false)
	var roses := PackedVector3Array()
	for k in range(40):
		var a: float = front - 1.0 + float(k) / 39.0 * 2.0
		roses.append(Vector3(cos(a) * ledge, bottom.height + 0.08, sin(a) * ledge))
	dust.brush_path(bottom.id, roses, 0.3)
	# ...and a whisper of pearl dust over the whole top tier.
	context.set_color(pearl, 0.5)
	context.set_dust(2, 0, false)
	var veil := PackedVector3Array()
	for k in range(120):
		var t: float = float(k) / 119.0
		var a: float = t * TAU * 1.5
		var r: float = top.radius * (0.2 + 0.75 * fmod(t * 3.0, 1.0))
		veil.append(Vector3(cos(a) * r, top.height, sin(a) * r))
	dust.brush_path(top.id, veil, 0.2)
	context.set_color(Color(1.0, 0.97, 0.92))


## The four kinds of edible glitter: a quarter of the tier each on the side,
## one kind on top (`--kind=0..3`), over piping and strawberries too.
func _build_glitter(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var deco: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var dust: DustTool = (main.get("tools") as ToolController).tools[&"dust"]
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(args.get("coat", "f7dcdf")), true, 0.95, false))
	_add(context, DemoCake.side_ring(model, tier, 0.06, &"shell", 1, Color(1.0, 0.97, 0.93), 0.0, 0, 1.0))
	_add(context, DemoCake.top_ring(model, tier, tier.radius - 0.1, &"rope", 1, Color(1.0, 0.97, 0.93), 1.03))
	var front: float = _front_angle(context)
	for k in range(5):
		var a: float = front + (float(k) - 2.0) * 0.6
		deco.place_one(Content.decoration(&"strawberry"), tier.id, Vector3(cos(a) * 0.62, tier.height, sin(a) * 0.62), Vector3.UP)
	var colors: Array[Color] = [Color(1.0, 0.76, 0.32), Color(0.95, 0.45, 0.62), Color(1.0, 0.8, 0.36), Color(0.8, 0.84, 0.95)]
	for kind in range(4):
		context.set_color(colors[kind], 1.0)
		context.set_dust_kind(kind)
		context.set_dust(2, int(args.get("much", "1")), false)
		var band := PackedVector3Array()
		for pass_index in range(4):
			for k in range(16):
				var a: float = front - 1.2 + 0.6 * float(kind) + 0.6 * (float(k) + 0.5) / 16.0
				band.append(Vector3(cos(a) * tier.radius, tier.height * (0.2 + 0.24 * float(pass_index)), sin(a) * tier.radius))
		dust.brush_path(tier.id, band, 0.25)
	var on_top: int = int(args.get("kind", "0"))
	context.set_color(colors[on_top], 1.0)
	context.set_dust_kind(on_top)
	var disc := PackedVector3Array()
	for k in range(150):
		var r: float = tier.radius * 0.92 * sqrt((float(k) + 0.5) / 150.0)
		disc.append(Vector3(cos(float(k) * 2.4) * r, tier.height, sin(float(k) * 2.4) * r))
	dust.brush_path(tier.id, disc, 0.25)


## A basket cake: the whole side woven with the serrated basketweave tip
## (upright stripes, then short bars across them, alternating), with a rope
## border at the top edge. `--tip=basketweave` weaves with the plain tip.
func _build_weave(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.86, 0.68, 0.48), true, 0.9, false))
	var tip_id := StringName(args.get("tip", "basketweave_comb"))
	var tip: TipDefinition = Content.tip(tip_id)
	var color := Color(0.88, 0.7, 0.5)
	var radius: float = tip.preset_size(1)
	var bar: float = tip.click_length * radius
	var columns: int = int(TAU * tier.radius / (bar * 0.6))
	var row_height: float = radius * 2.0
	var rows: int = int((tier.height - 0.04) / row_height)
	for c in range(columns):
		var a: float = TAU * (float(c) + 0.5) / float(columns)
		var normal := Vector3(cos(a), 0.0, sin(a))
		var stripe := StrokeData.new()
		stripe.id = model.new_id()
		stripe.tier_id = tier.id
		stripe.tip_id = tip_id
		stripe.radius = radius
		stripe.color = color
		stripe.rng_seed = stripe.id
		var y: float = 0.03
		while y <= tier.height - 0.03:
			stripe.add_sample(normal * tier.radius + Vector3(0.0, y, 0.0), normal, 1.0)
			y += radius * 0.2
		_add(context, stripe)
	for c in range(columns):
		for row in range(rows):
			if (row + c) % 2 != 0:
				continue
			# Bars sit between two stripes, covering the one behind.
			var a: float = TAU * float(c) / float(columns)
			var normal := Vector3(cos(a), 0.0, sin(a))
			var piece := StrokeData.new()
			piece.id = model.new_id()
			piece.tier_id = tier.id
			piece.tip_id = tip_id
			piece.radius = radius
			piece.color = color
			piece.rng_seed = piece.id
			piece.forward = Vector3(-sin(a), 0.0, cos(a))
			# A click piece starts at the click and runs on along `forward`.
			piece.add_sample(normal * (tier.radius + radius * 0.3) - piece.forward * bar * 0.35 + Vector3(0.0, 0.04 + (float(row) + 0.5) * row_height, 0.0), normal, 1.0)
			_add(context, piece)
	_add(context, DemoCake.top_ring(model, tier, tier.radius - 0.05, &"rope", 1, Color(0.8, 0.6, 0.4), 1.03))


## The original ten tips (page 1 of the tip sampler); page 2 shows the rest.
const FIRST_TIPS: Array[StringName] = [&"round", &"open_star", &"closed_star", &"shell", &"drop_flower", &"leaf", &"petal", &"ruffle", &"basketweave", &"grass"]


## Ten tips on one cake: a line and a click of each on the top (two columns
## of five, in shelf order), and borders around the side. `--page=2` shows
## the E2 tips, with a two-tone bag on a few of them.
func _build_tip_sampler(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var page: int = int(args.get("page", "1"))
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, tier.id, 1.6, 1.05))
	tier = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.99, 0.95, 0.88), true, 0.9, false))
	var colors: Array[Color] = [Color(0.97, 0.72, 0.78), Color(0.72, 0.86, 0.78), Color(0.99, 0.84, 0.62), Color(0.74, 0.8, 0.95), Color(0.85, 0.74, 0.93)]
	var tips: Array[TipDefinition] = []
	for tip in Content.tips():
		if (tip.id in FIRST_TIPS) == (page == 1):
			tips.append(tip)
	var two_tone: Array[StringName] = [&"russian_flower", &"triple_line", &"rosette"]
	var per_column: int = ceili(float(tips.size()) / 2.0)
	for i in range(tips.size()):
		var tip: TipDefinition = tips[i]
		var column: float = -1.0 if i < per_column else 1.0
		var row: float = float(i % per_column)
		var z: float = -0.92 + row * 1.84 / float(maxi(per_column - 1, 1))
		var x0: float = column * 0.42
		var x1: float = column * 1.0
		var stroke := StrokeData.new()
		stroke.id = model.new_id()
		stroke.tier_id = tier.id
		stroke.tip_id = tip.id
		stroke.size_index = 1
		stroke.radius = tip.preset_size(1)
		stroke.color = colors[i % colors.size()]
		stroke.rng_seed = stroke.id * 7919
		if tip.id in two_tone:
			stroke.stripe = Color(1.0, 0.97, 0.93)
		var steps: int = 60
		for k in range(steps + 1):
			var t: float = float(k) / float(steps)
			var p := Vector3(lerpf(x0, x1, t), tier.height, z + sin(t * TAU) * 0.06)
			if Vector2(p.x, p.z).length() > tier.radius - 0.12:
				break
			stroke.add_sample(p, Vector3.UP, 1.0)
		_add(context, stroke)
		var click := StrokeData.new()
		click.id = model.new_id()
		click.tier_id = tier.id
		click.tip_id = tip.id
		click.size_index = 1
		click.radius = tip.preset_size(1)
		click.color = stroke.color
		click.rng_seed = click.id * 7919
		click.stripe = stroke.stripe
		# Clicks sit in the middle, pointing out toward their line.
		click.forward = Vector3(column, 0.0, 0.0)
		click.add_sample(Vector3(column * 0.16, tier.height, z), Vector3.UP, 1.2)
		_add(context, click)
	if page == 1:
		# Around the side: a shell border at the bottom, ruffles, a row of drop
		# flowers, and a closed-star rope at the top edge.
		_add(context, DemoCake.side_ring(model, tier, 0.07, &"shell", 1, Color(1.0, 0.97, 0.92), 0.0, 0, 1.0))
		_add(context, DemoCake.side_ring(model, tier, 0.42, &"ruffle", 1, Color(0.97, 0.72, 0.78), 0.0, 0, 1.0))
		_add(context, DemoCake.side_ring(model, tier, 0.78, &"drop_flower", 1, Color(0.74, 0.8, 0.95), 0.0, 0, 1.0))
		_add(context, DemoCake.top_ring(model, tier, tier.radius - 0.06, &"closed_star", 0, Color(1.0, 0.97, 0.92), 1.03))
	else:
		# A bead border at the bottom, lace scallops hanging from the top, a
		# row of chrysanthemums and a twisted rope round the top edge.
		_add(context, DemoCake.side_ring(model, tier, 0.06, &"bead", 1, Color(1.0, 0.97, 0.92), 0.0, 0, 1.0))
		_add(context, DemoCake.side_ring(model, tier, 0.4, &"chrysanthemum", 0, Color(0.99, 0.84, 0.62), 0.0, 0, 1.0))
		_add(context, DemoCake.side_ring(model, tier, 0.86, &"lace_scallop", 1, Color(1.0, 0.97, 0.93), 0.0, 0, 1.0))
		_add(context, DemoCake.top_ring(model, tier, tier.radius - 0.07, &"rope", 0, Color(0.74, 0.8, 0.95), 1.03))


## Two tiers dressed only with full rings, as one click each would make them.
func _build_ring_cake(context: EditorContext) -> void:
	var model: CakeModel = context.model
	context.commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.5, 1.15))
	var upper := TierData.new()
	upper.id = model.new_id()
	upper.radius = 0.95
	upper.height = 1.0
	context.commands.run(TierCommands.AddTier.new(upper, 1))
	var cream := Color(1.0, 0.97, 0.92)
	var pink := Color(0.96, 0.7, 0.77)
	var sage := Color(0.75, 0.86, 0.76)
	context.commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color(0.99, 0.9, 0.9), true, 0.9, false))
	context.commands.run(TierCommands.CoatTier.new(model, model.tiers[1].id, Color(1.0, 0.96, 0.9), true, 0.9, false))
	# Tier, tip, technique, size, which line (or a height), colours.
	var plan: Array = [
		[0, &"open_star", &"shell", 2, 0, [cream]],
		[0, &"round", &"scallop", 1, 1, [cream]],
		[0, &"open_star", &"reverse_shell", 1, 2, [pink, cream]],
		[0, &"writing", &"lattice", 2, 0.5, [pink]],
		[1, &"round", &"pearl_border", 1, 0, [cream]],
		[1, &"open_star", &"rope", 0, 1, [pink, cream, sage]],
		[1, &"petal", &"petal_flower", 1, 0.45, [pink, cream]],
		[1, &"jumbo_star", &"swirl", 0, 2, [cream, pink]],
	]
	for entry: Array in plan:
		var tier: TierData = model.tiers[entry[0]]
		var tip: TipDefinition = Content.tip(entry[1])
		var recipe: TipDefinition = Content.recipe(entry[1], entry[2])
		var size: float = tip.preset_size(entry[3])
		var line: PipingGuides.Line
		if entry[4] is int:
			line = PipingGuides.lines_for(tier, recipe, size, 1.0)[entry[4]]
		else:
			line = PipingGuides.lines_for(tier, recipe, size, 1.0)[0]
			line.height = tier.height * float(entry[4])
		var ring: Dictionary = PipingGuides.ring(line, -PI * 0.5, 1.0, recipe, size, 1.0)
		var stroke := StrokeData.new()
		stroke.id = model.new_id()
		stroke.tier_id = tier.id
		stroke.tip_id = tip.id
		stroke.technique_id = entry[2]
		stroke.spacing = ring["spacing"]
		stroke.radius = size
		stroke.rng_seed = stroke.id * 7919
		var colors: Array = entry[5]
		stroke.color = colors[0]
		if colors.size() > 1:
			stroke.stripe = colors[1]
		if colors.size() > 2:
			stroke.stripe2 = colors[2]
		for i in range(ring["points"].size()):
			stroke.add_sample(ring["points"][i], ring["normals"][i], 1.0)
		_add(context, stroke)


## A whole ring on `tier`: tip, technique, size preset (or an exact size),
## which border line (or a height as a share of the tier, or -r for a ring on
## the top at r of the radius), colours, and the swags it hangs in.
func _pipe_ring(context: EditorContext, tier: TierData, tip_id: StringName, technique: StringName, size_choice: Variant, where: Variant,
		colors: Array, route: PipingGuides.Route = null, spacing: float = 1.0) -> void:
	var tip: TipDefinition = Content.tip(tip_id)
	var recipe: TipDefinition = Content.recipe(tip_id, technique)
	var size: float = tip.preset_size(size_choice) if size_choice is int else float(size_choice)
	var line: PipingGuides.Line
	if where is int:
		line = PipingGuides.lines_for(tier, recipe, size, spacing, route)[where]
	else:
		var hit := CakePicker.Hit.new()
		hit.kind = &"tier"
		hit.tier_id = tier.id
		var angle: float = PipingGuides.FIRST_POINT
		var out := Vector3(cos(angle), 0.0, sin(angle))
		hit.cake_normal = out if where >= 0.0 else Vector3.UP
		hit.cake_position = out * tier.radius * (1.0 if where >= 0.0 else -float(where)) + Vector3.UP * (context.model.tier_base_y(tier.id) + tier.height * (float(where) if where >= 0.0 else 1.0))
		line = PipingGuides.line_through(hit, context.model, PipingGuides.half_width(recipe, size, spacing), route)
	var ring: Dictionary = PipingGuides.ring(line, PipingGuides.FIRST_POINT, 1.0, recipe, size, spacing)
	var stroke := StrokeData.new()
	stroke.id = context.model.new_id()
	stroke.tier_id = tier.id
	stroke.tip_id = tip_id
	stroke.technique_id = technique
	stroke.spacing = ring["spacing"]
	stroke.radius = size
	stroke.rng_seed = stroke.id * 7919
	stroke.color = colors[0]
	if colors.size() > 1:
		stroke.stripe = colors[1]
	if colors.size() > 2:
		stroke.stripe2 = colors[2]
	for i in range(ring["points"].size()):
		stroke.add_sample(ring["points"][i], ring["normals"][i], ring["pressures"][i])
	_add(context, stroke)


## One click of a tip at the points of the swags (or, with `half`, under their
## middles), `count` times round the side at a share of the tier's height.
func _pipe_points(context: EditorContext, tier: TierData, tip_id: StringName, technique: StringName, size: float, at: float, count: int, colors: Array, half: bool = false, out_by: float = 0.0) -> void:
	for i in range(count):
		var angle: float = PipingGuides.FIRST_POINT + TAU * (float(i) + (0.5 if half else 0.0)) / float(count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var stroke := StrokeData.new()
		stroke.id = context.model.new_id()
		stroke.tier_id = tier.id
		stroke.tip_id = tip_id
		stroke.technique_id = technique
		stroke.radius = size
		stroke.rng_seed = 77
		stroke.color = colors[0]
		if colors.size() > 1:
			stroke.stripe = colors[1]
		stroke.forward = Vector3(-sin(angle), 0.0, cos(angle))
		stroke.add_sample(out * (tier.radius + out_by) + Vector3.UP * tier.height * at, out, 1.0)
		_add(context, stroke)


## Two tiers in the vintage (Lambeth) way: swags in layers, ruffles, garlands,
## bows, shells and scrolls. Everything the piping shelf can do together.
func _build_vintage_cake(context: EditorContext) -> void:
	var model: CakeModel = context.model
	context.commands.run(TierCommands.ResizeTier.new(model, model.tiers[0].id, 1.5, 1.3))
	var upper := TierData.new()
	upper.id = model.new_id()
	upper.radius = 0.95
	upper.height = 1.1
	context.commands.run(TierCommands.AddTier.new(upper, 1))
	var cream := Color(1.0, 0.97, 0.92)
	var pink := Color(0.97, 0.76, 0.81)
	var rose := Color(0.9, 0.52, 0.62)
	context.commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color(0.98, 0.84, 0.86), true, 0.9, false))
	context.commands.run(TierCommands.CoatTier.new(model, model.tiers[1].id, Color(0.98, 0.84, 0.86), true, 0.9, false))
	var low: TierData = model.tiers[0]
	var high: TierData = model.tiers[1]
	var wide := PipingGuides.Route.new()
	wide.course = PipingGuides.Course.SWAGS
	wide.count = 10
	wide.depth = 0.3
	var small := PipingGuides.Route.new()
	small.course = PipingGuides.Course.SWAGS
	small.count = 8
	small.depth = 0.3
	# Bottom tier.
	_pipe_ring(context, low, &"open_star", &"shell", 2, 0, [cream])
	_pipe_ring(context, low, &"ruffle", &"ruffle", 0.08, 0.76, [cream], wide)
	_pipe_ring(context, low, &"open_star", &"garland", 0.07, 0.82, [pink], wide)
	_pipe_ring(context, low, &"writing", &"line", 0.03, 0.88, [cream], wide)
	_pipe_ring(context, low, &"writing", &"line", 0.03, 0.5, [rose], wide)
	_pipe_points(context, low, &"round", &"bow", 0.045, 0.83, 10, [rose], false, 0.07)
	_pipe_points(context, low, &"open_star", &"fleur_de_lis", 0.05, 0.3, 10, [cream])
	_pipe_ring(context, low, &"open_star", &"reverse_shell", 1, 2, [cream])
	# Top tier.
	_pipe_ring(context, high, &"open_star", &"shell", 1, 0, [cream])
	_pipe_ring(context, high, &"petal", &"ruffle", 0.07, 0.74, [pink], small)
	_pipe_ring(context, high, &"open_star", &"shell", 0.045, 0.84, [cream], small)
	_pipe_points(context, high, &"open_star", &"rosette", 0.055, 0.84, 8, [cream, rose])
	_pipe_points(context, high, &"round", &"heart", 0.05, 0.34, 8, [rose], true)
	_pipe_ring(context, high, &"jumbo_star", &"swirl", 0.1, 2, [cream, pink])
	for i in range(3):
		var rose_stroke := StrokeData.new()
		rose_stroke.id = model.new_id()
		rose_stroke.tier_id = high.id
		rose_stroke.tip_id = &"petal"
		rose_stroke.technique_id = &"rose"
		rose_stroke.radius = 0.12
		rose_stroke.color = [rose, cream, pink][i]
		rose_stroke.rng_seed = i + 5
		var angle: float = TAU * float(i) / 3.0 + 0.4
		rose_stroke.add_sample(Vector3(cos(angle) * 0.17, high.height + 0.12, sin(angle) * 0.17), Vector3(cos(angle) * 0.35, 1.0, sin(angle) * 0.35).normalized(), 1.0)
		_add(context, rose_stroke)


## Every technique one tip can do (`--tip=open_star`), in rows on a big flat
## tier: a line of it, and a single click beside it.
func _build_technique_sampler(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.ResizeTier.new(model, tier.id, 2.0, 0.5))
	tier = model.tiers[0]
	var pairs: Array = []
	for name in String(args.get("tip", "open_star")).split(","):
		for technique in Content.techniques_for(Content.tip(StringName(name))):
			pairs.append([Content.tip(StringName(name)), technique])
	var colors: Array[Color] = [Color(0.97, 0.72, 0.78), Color(0.72, 0.86, 0.78), Color(0.99, 0.84, 0.62), Color(0.74, 0.8, 0.95), Color(0.85, 0.74, 0.93)]
	var rows: int = ceili(float(pairs.size()) / 2.0)
	for i in range(pairs.size()):
		var tip: TipDefinition = pairs[i][0]
		var technique: TechniqueDefinition = pairs[i][1]
		var column: float = -1.0 if i < rows else 1.0
		var z: float = -1.3 + float(i % rows) * 2.6 / float(maxi(rows - 1, 1))
		print("TECHNIQUE row %d %s: %s" % [i % rows + 1, "left" if column < 0.0 else "right", technique.id])
		for click: bool in [false, true]:
			var stroke := StrokeData.new()
			stroke.id = model.new_id()
			stroke.tier_id = tier.id
			stroke.tip_id = tip.id
			stroke.technique_id = technique.id
			stroke.radius = tip.preset_size(1) * float(args.get("scale", "1.0"))
			stroke.color = colors[i % colors.size()]
			stroke.rng_seed = stroke.id * 7919
			if args.get("colours", "1") == "3":
				stroke.stripe = Color(1.0, 0.97, 0.93)
				stroke.stripe2 = colors[(i + 2) % colors.size()]
			if click:
				stroke.forward = Vector3.RIGHT
				stroke.add_sample(Vector3(0.0 + column * 0.17, tier.height, z), Vector3.UP, 1.1)
			else:
				for k in range(61):
					var x: float = lerpf(0.42, 1.35, float(k) / 60.0) * column
					stroke.add_sample(Vector3(x if column > 0.0 else -1.77 - x, tier.height, z), Vector3.UP, 1.0)
			_add(context, stroke)


## A two-tier cake wearing every kind of decoration: a chocolate drip, candles
## and a sign on top, roses, daisies and berries between the tiers, a pearl
## string, fondant shapes and dragees on the sides, sprinkles and curls.
func _build_decorated(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tool: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var bottom: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, bottom.id, Color(0.98, 0.84, 0.86), true, 0.85, false))
	main.call("add_tier")
	var top: TierData = model.tiers[1]
	context.commands.run(TierCommands.CoatTier.new(model, top.id, Color(1.0, 0.96, 0.9), true, 0.9, false))
	var d: Callable = func(id: StringName) -> DecorationDefinition: return Content.decoration(id) as DecorationDefinition
	var front: float = _front_angle(context)
	# Ganache over the top tier, all the way round.
	context.set_color(Color(0.36, 0.22, 0.15))
	tool.pour_drip(d.call(&"ganache_drip"), top.id, 0.0, TAU)
	# Candles in an arc at the front of the top, the sign standing behind them
	# and a cherry in the middle.
	context.set_color(Color(0.62, 0.78, 0.95))
	for i in range(5):
		var a: float = front + (float(i) - 2.0) * 0.42
		tool.place_one(d.call(&"candle"), top.id, Vector3(cos(a) * 0.55, top.height + 0.03, sin(a) * 0.55), Vector3.UP)
	context.set_color(Color(1.0, 0.97, 0.92))
	context.decoration_text = "Happy Birthday!"
	tool.place_one(d.call(&"topper_sign"), top.id, Vector3(cos(front + PI) * 0.5, top.height + 0.03, sin(front + PI) * 0.5), Vector3.UP)
	tool.place_one(d.call(&"cherry"), top.id, Vector3(0.0, top.height + 0.03, 0.0), Vector3.UP)
	# Flowers and fruit on the ledge between the tiers.
	var ledge: float = (bottom.radius + top.radius) * 0.5
	var flowers: Array[StringName] = [&"rose", &"raspberry", &"daisy", &"blueberry", &"rose", &"cherry", &"daisy", &"raspberry"]
	for i in range(16):
		var a: float = front - 1.2 + float(i) * 0.16
		var id: StringName = flowers[i % flowers.size()]
		context.set_color(Color(0.93, 0.5, 0.6) if id == &"rose" else Color(1.0, 0.98, 0.95))
		tool.place_one(d.call(id), bottom.id, Vector3(cos(a) * ledge, bottom.height, sin(a) * ledge), Vector3.UP)
	# A string of pearls round the bottom of the bottom tier.
	context.set_color(Color(1.0, 0.98, 0.95))
	var pearls: DecorationDefinition = d.call(&"sugar_pearls")
	var step: float = pearls.spacing * pearls.radius() / bottom.radius
	var angle: float = 0.0
	while angle < TAU:
		var n := Vector3(cos(angle), 0.0, sin(angle))
		tool.place_one(pearls, bottom.id, n * bottom.radius + Vector3(0.0, 0.08, 0.0), n)
		angle += step
	# Fondant shapes and gold dragees on the sides.
	context.set_color(Color(0.98, 0.98, 0.96))
	var shapes: Array[StringName] = [&"fondant_heart", &"fondant_star", &"fondant_blossom"]
	for i in range(9):
		var a: float = front - 1.0 + float(i) * 0.25
		var n := Vector3(cos(a), 0.0, sin(a))
		tool.place_one(d.call(shapes[i % 3]), bottom.id, n * bottom.radius + Vector3(0.0, bottom.height * 0.5, 0.0), n)
		tool.place_one(d.call(&"gold_dragees"), bottom.id, n * bottom.radius + Vector3(0.0, bottom.height * 0.5 + 0.18, 0.0), n)
	# Rainbow sprinkles on the stand's plate, and chocolate curls.
	var sprinkles: DecorationDefinition = d.call(&"rainbow_sprinkles")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(260):
		var a: float = front - 1.3 + rng.randf() * 2.6
		var r: float = rng.randf_range(bottom.radius + 0.12, Turntable.PLATE_RADIUS - 0.15)
		tool.place_one(sprinkles, CakeModel.BOARD_ID, Vector3(cos(a) * r, 0.0, sin(a) * r), Vector3.UP)
	for i in range(6):
		var a: float = front + 0.9 + float(i) * 0.12
		tool.place_one(d.call(&"chocolate_curls"), CakeModel.BOARD_ID, Vector3(cos(a) * 1.85, 0.0, sin(a) * 1.85), Vector3.UP)
	context.set_color((Content.palette(&"frosting") as SwatchPalette).colors[0])
	print("DECORATED: %d decorations" % model.decorations.size())


## Watches the picture while nothing should be happening and reports any frame
## that suddenly looks different (saved as steady_N.png), with the camera and
## mouse at that moment.
func _steady_check(context: EditorContext) -> void:
	var tools: ToolController = main.get("tools")
	tools.select_tool(&"decorate")
	context.set_decoration(Content.decoration(&"rose"))
	await _point_at(_front_of(context, context.model.tiers[0], 0.72, 0.12))
	var folder: String = args.get("shots", "user://")
	var before := PackedByteArray()
	var jumps: int = 0
	var started: int = Time.get_ticks_msec()
	var watched: int = 0
	for i in range(300):
		if Time.get_ticks_msec() - started > 12000:
			break
		watched += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		image.resize(64, 36, Image.INTERPOLATE_NEAREST)
		image.convert(Image.FORMAT_L8)
		var now: PackedByteArray = image.get_data()
		var change: float = 0.0
		for k in range(before.size()):
			change += absf(float(now[k]) - float(before[k]))
		change /= float(now.size())
		if change > 4.0:
			jumps += 1
			var camera: Camera3D = get_viewport().get_camera_3d()
			print("STEADY frame %d jumped by %.1f, camera %s, mouse %s, buttons %d" % [i, change, camera.global_position, get_viewport().get_mouse_position(), Input.get_mouse_button_mask()])
			get_viewport().get_texture().get_image().save_png(folder.path_join("steady_%d.png" % i))
		before = now
	print("STEADY %d jumps in %d frames" % [jumps, watched])


## What arranging costs in script time on a cake with thousands of pieces.
func _arrange_bench(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var tool: ArrangeTool = tools.tools[&"arrange"]
	var definition := Content.decoration(&"rainbow_sprinkles") as DecorationDefinition
	var spray: Array[DecorationData] = []
	var rng := RandomNumberGenerator.new()
	var bottom: TierData = model.tiers[0]
	for i in range(2000):
		var a: float = rng.randf() * TAU
		var normal := Vector3(cos(a), 0.0, sin(a))
		var piece := DecorationData.new()
		piece.id = model.new_id()
		piece.def_id = definition.id
		piece.tier_id = bottom.id
		piece.rng_seed = i
		piece.set_id = i / 50 + 1
		piece.transform = Transform3D(Basis(Vector3.UP.cross(normal), normal, Vector3.UP).orthonormalized(), normal * bottom.radius + Vector3(0.0, rng.randf_range(0.2, bottom.height - 0.2), 0.0))
		spray.append(piece)
	context.commands.run(AddDecorationsCommand.new(spray))
	tools.select_tool(&"arrange")
	await get_tree().process_frame
	var to_canvas: Transform2D = get_viewport().get_final_transform().affine_inverse()
	var spots: Array[Vector2] = []
	for i in range(60):
		spots.append(to_canvas * _front_of(context, bottom, 0.3 + 0.4 * float(i % 7) / 6.0, -0.5 + float(i) / 60.0))
	tool.picker.pick(spots[0], context.picker.pick(spots[0]))
	var times: Array[float] = []
	for spot in spots:
		var hit: CakePicker.Hit = context.picker.pick(spot)
		var started: int = Time.get_ticks_usec()
		tool.picker.pick(spot, hit)
		times.append(float(Time.get_ticks_usec() - started) / 1000.0)
	_print_times("finding the piece under the pointer, %d pieces" % model.decorations.size(), times)
	var rose: DecorationData = _nearest_piece(model, &"rose", _front_angle(context))
	var ribbon_like: DecorationData = _nearest_piece(model, &"topper_sign", _front_angle(context))
	var groups: Array = [["one rose", [rose.id]], ["the sign", [ribbon_like.id]], ["a spray of 50", spray.slice(0, 50).map(func(p: DecorationData) -> int: return p.id)], ["2000 at once", spray.map(func(p: DecorationData) -> int: return p.id)]]
	for group: Array in groups:
		tool.select(group[1])
		tool.set("_press_piece", model.decoration_by_id(group[1][0]))
		tool.set("_press_at", spots[0])
		tool.call("_begin_drag")
		times.clear()
		for i in range(30):
			var started: int = Time.get_ticks_usec()
			tool.update(0.016, null, spots[0] + Vector2(float(i), -float(i)))
			times.append(float(Time.get_ticks_usec() - started) / 1000.0)
			await get_tree().process_frame
		_print_times("moving %s, each frame" % group[0], times)
		var started: int = Time.get_ticks_usec()
		tool.finish_now()
		print("BENCH putting it down: %.1f ms" % (float(Time.get_ticks_usec() - started) / 1000.0))


func _print_times(title: String, times: Array[float]) -> void:
	times.sort()
	print("BENCH %s: typical %.2f ms, slowest %.2f ms" % [title, times[times.size() / 2], times[times.size() - 1]])


## The gallery, photo mode and settings, with a few cakes on the shelf
## (--part=gallery or photo for just one of them).
func _keeping_shots(context: EditorContext) -> void:
	var folder: String = args.get("shots", "user://")
	var part: String = args.get("part", "all")
	var store: CakeStore = main.get("store")
	var hud: Hud = main.get("hud")
	var photo: PhotoMode = main.get("photo_mode")
	_empty_folder(store.folder)
	_empty_folder(photo.folder)
	if part != "photo":
		await _wait_frames(60)
		_save_shot(folder, "keep_0_fresh")
		_build_texture_cake(context)
		await _wait_frames(50)
		store.current.cake_name = "Lavender ridges"
		await main.call("_put_away")
		store.start_new()
		_build_decorated(context)
		store.current.cake_name = "Nan's 80th"
		context.view.flush()
		await _wait_frames(30)
		await main.call("_put_away")
		store.start_new()
	build_spatula_cake(context)
	store.current.cake_name = "Blue petals"
	await _wait_frames(20)
	if part != "photo":
		await main.call("open_gallery")
		await _wait_frames(70)
		_save_shot(folder, "keep_1_gallery")
		var bin: Button = hud.gallery.find_children("Bin", "", true, false)[0]
		bin.pressed.emit()
		await _wait_frames(30)
		_save_shot(folder, "keep_1b_ask")
		(hud.get_node("Root").find_child("No", true, false) as Button).pressed.emit()
		hud.gallery.close()
		await _wait_frames(30)
		hud.toggle_help()
		await _wait_frames(30)
		_save_shot(folder, "keep_2b_help")
		hud.toggle_help()
		hud.toggle_settings()
		await _wait_frames(40)
		_save_shot(folder, "keep_2_settings")
		hud.toggle_settings()
	if part != "gallery":
		main.call("open_photo_mode")
		await _wait_frames(60)
		_save_shot(folder, "keep_3_photo")
		(await photo.compose()).save_png(folder.path_join("keep_5_none.png"))
		photo.shape = 1
		photo.frame_style = &"print"
		photo.look = 1
		photo._apply_look()
		photo._layout()
		context.camera.distance_goal = 5.0
		await _wait_frames(60)
		await photo.shoot()
		await _wait_frames(50)
		_save_shot(folder, "keep_4_print")
		for each: Array in [[2, &"lace", 3, 1], [0, &"card", 2, 2]]:
			photo.shape = each[0]
			photo.frame_style = each[1]
			photo.look = each[2]
			photo.light = each[3]
			photo._apply_look()
			photo._apply_light()
			photo._layout()
			await _wait_frames(30)
			(await photo.compose()).save_png(folder.path_join("keep_5_%s.png" % each[1]))
		photo.close()
		await _wait_frames(30)
		_save_shot(folder, "keep_6_after")
		await main.call("open_gallery")
		hud.gallery.show_tab(1)
		await _wait_frames(60)
		_save_shot(folder, "keep_7_photos")


## The interface with the size and window it was started with
## (--ui_scale=1.2, and --resolution before the --).
func _size_shots(context: EditorContext) -> void:
	var folder: String = args.get("shots", "user://")
	var label: String = args.get("label", "size")
	get_window().content_scale_factor = float(args.get("ui_scale", "1.0"))
	await _wait_frames(260)
	_save_shot(folder, label + "_pipe")
	(main.get("tools") as ToolController).select_tool(&"decorate")
	await _wait_frames(40)
	_save_shot(folder, label + "_decorate")
	main.call("open_photo_mode")
	await _wait_frames(40)
	_save_shot(folder, label + "_photo")


## Where the middle of a control is, for the mouse.
func _spot(control: Control) -> Vector2:
	return get_viewport().get_final_transform() * (control.get_global_transform() * (control.size * 0.5))


func _type(text: String) -> void:
	for letter in text:
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.unicode = letter.unicode_at(0)
			key.keycode = OS.find_keycode_from_string(letter.to_upper())
			key.pressed = pressed
			Input.parse_input_event(key)
		await get_tree().process_frame


## Naming, saving, the gallery, another cake and back, photo mode: all with
## the mouse and the keyboard.
func _input_test_keeping(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var hud: Hud = main.get("hud")
	var store: CakeStore = main.get("store")
	var photo: PhotoMode = main.get("photo_mode")
	# The last test's cake is put away first, then swept out.
	store.start_new()
	_empty_folder(store.folder)
	_empty_folder(photo.folder)
	await _wait_frames(40)
	context.commands.run(TierCommands.CoatTier.new(model, model.tiers[0].id, Color("a7d3b5"), true, 0.4))
	var tools: ToolController = main.get("tools")
	tools.select_tool(&"spatula")
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	await _click(_front_of(context, model.tiers[0], 0.5))
	tools.select_tool(&"pipe")
	await _click(_front_of(context, model.tiers[0], 0.25))
	_expect(model.strokes.size() == 1 and model.tiers[0].has_paint(), "a cake with a dab and a dot")

	# A name, typed; none of the letters may reach the tools.
	var name_box: LineEdit = hud.get_node("Root").find_child("CakeName", true, false)
	await _click(_spot(name_box))
	_expect(name_box.has_focus(), "clicking the name lets you type")
	await _type("mint cv")
	_expect(context.tool_id == &"pipe", "typing does not change tools")
	_send_key(KEY_ENTER, false)
	await _wait_frames(4)
	_expect(store.current.cake_name == "mint cv", "the cake has its name (%s)" % store.current.cake_name)
	_send_key(KEY_S, true)
	await _wait_frames(4)
	_expect(store.is_kept() and not store.is_dirty(), "Ctrl+S saves")
	var look: String = CommandTests.snapshot(model)
	var id: String = store.current.id

	await _click(_spot(hud.get_node("Root").find_child("Cakes", true, false)))
	await _gallery_filled(hud)
	_expect(hud.gallery.visible, "the gallery opens")
	var card: Node = hud.gallery.find_child(id, true, false)
	_expect(card != null, "with this cake in it")
	var strokes: int = model.strokes.size()
	await _click(_front_of(context, model.tiers[0], 0.3))
	_send_key(KEY_C, false)
	await _wait_frames(4)
	_expect(model.strokes.size() == strokes and context.tool_id == &"pipe", "no decorating through the gallery")
	await _click(_spot(hud.gallery.find_child("NewCake", true, false).find_child("Open", true, false)))
	await _wait_frames(60)
	_expect(not hud.gallery.visible and store.current.id != id and model.is_bare(), "New cake: a bare cake on the stand")
	_expect(not context.commands.can_undo(), "with nothing to undo")
	await _drag([_front_of(context, model.tiers[0], 0.5, -0.2), _front_of(context, model.tiers[0], 0.5), _front_of(context, model.tiers[0], 0.5, 0.2)] as Array[Vector2])
	_expect(model.strokes.size() == 1, "and it can be piped on")

	_send_key(KEY_O, true)
	await _gallery_filled(hud)
	card = hud.gallery.find_child(id, true, false)
	_expect(card != null and hud.gallery.find_child("Grid", true, false).get_child_count() == 3, "both cakes are on the shelf")
	if card == null:
		return
	await _click(_spot(card.find_child("Open", true, false)))
	for i in range(240):
		await get_tree().process_frame
		if store.current.id == id and not bool(main.get("_changing")):
			break
	await _wait_frames(30)
	_expect(store.current.id == id and CommandTests.snapshot(model) == look, "opening the first cake brings it back exactly")
	_expect(_same_as_canvas(context, model.tiers[0]), "spatula work and all")
	_expect(name_box.text == "mint cv" and not hud.gallery.visible, "with its name")

	# Throwing the other one away asks first.
	_send_key(KEY_O, true)
	await _gallery_filled(hud)
	var bins: Array[Node] = hud.gallery.find_children("Bin", "", true, false)
	if bins.size() != 1:
		print("INPUT_TEST info gallery open %s, changing %s, busy %s, %d bins, cards %s, on the stand %s, files %s" % [hud.gallery.visible, main.get("_changing"), store.is_dirty(), bins.size(), hud.gallery.find_child("Grid", true, false).get_children().map(func(c: Node) -> String: return c.name), store.current.id, DirAccess.get_files_at(store.folder)])
	_expect(bins.size() == 1, "only the cake that is not on the stand can be thrown away")
	await _click(_spot(bins[0]))
	await _wait_frames(20)
	_expect(store.list().size() == 2, "it asks first")
	await _click(_spot(hud.get_node("Root").find_child("Yes", true, false)))
	await _wait_frames(30)
	_expect(store.list().size() == 1, "yes throws it away")
	_send_key(KEY_ESCAPE, false)
	await _wait_frames(20)
	_expect(not hud.gallery.visible, "Esc closes the gallery")

	# Photo mode.
	var yaw: float = context.camera.yaw_goal
	_send_key(KEY_P, false)
	await _wait_frames(30)
	_expect(photo.is_open() and not hud.get_node("Root").visible, "P opens photo mode")
	var middle := Vector2(get_window().size) * 0.45
	await _drag([middle, middle + Vector2(30.0, 0.0), middle + Vector2(80.0, 0.0)] as Array[Vector2])
	_expect(absf(context.camera.yaw_goal - yaw) > 0.1 and model.strokes.size() == 1, "dragging looks around, and pipes nothing")
	await _click(_spot(photo.find_child("Square", true, false)))
	await _click(_spot(photo.find_child("Print", true, false)))
	_expect(photo.shape == 1 and photo.frame_style == &"print", "a square print")
	await _click(_spot(photo.find_child("Shutter", true, false)))
	# By the clock, not in frames: a fast computer draws 300 frames before the
	# picture is written.
	await _wait_frames(6)
	var latest: int = Time.get_ticks_msec() + 20000
	while photo._busy and Time.get_ticks_msec() < latest:
		await get_tree().process_frame
	var photos: PackedStringArray = DirAccess.get_files_at(photo.folder)
	var image: Image = Image.load_from_file(photo.folder.path_join(photos[0])) if photos.size() == 1 else null
	_expect(image != null and image.get_size() == Vector2i(2400, 2400), "the shutter saves one big photo")
	_send_key(KEY_ESCAPE, false)
	await _wait_frames(20)
	_expect(not photo.is_open() and hud.get_node("Root").visible and tools.is_enabled(), "Esc goes back to decorating")
	_expect(is_equal_approx(context.camera.yaw_goal, yaw), "with the same view as before")
	store.start_new()


## What keeping cakes costs with a very full cake: the pause of an autosave,
## putting it back on the stand, its picture, the gallery and a photo.
func _keep_bench(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var store: CakeStore = main.get("store")
	var hud: Hud = main.get("hud")
	var photo: PhotoMode = main.get("photo_mode")
	_empty_folder(store.folder)
	_empty_folder(photo.folder)
	build_spatula_cake(context)
	_build_heavy(context)
	context.view.flush()
	await _wait_frames(120)
	print("KEEP cake: %d strokes, %d decorations" % [context.model.strokes.size(), context.model.decorations.size()])
	var plain: float = await _worst_frame(60)
	var pauses: PackedStringArray = []
	var frames: PackedStringArray = []
	for i in range(5):
		store.touch()
		var start: int = Time.get_ticks_usec()
		store.save_soon()
		pauses.append("%.1f" % ((Time.get_ticks_usec() - start) / 1000.0))
		var worst_after: float = await _worst_frame(10)
		# The next save only ever starts when this one is written.
		while store._job >= 0 and not WorkerThreadPool.is_task_completed(store._job):
			worst_after = maxf(worst_after, await _worst_frame(5))
		frames.append("%.1f" % worst_after)
	print("KEEP autosave: main thread %s ms, worst frame after it %s ms (without saving %.1f)" % [" ".join(pauses), " ".join(frames), plain])
	# The real thing: autosave on, one change, and what the next seconds cost.
	var saves: Array[int] = [0]
	store.saved.connect(func(_e: Error) -> void: saves[0] += 1)
	for round_number in range(3):
		if round_number > 0:
			store.set_process(true)
			store.touch()
			await _wait_frames(110)
		var before: int = saves[0]
		print("KEEP %s: %s, %d saves" % ["autosave off" if round_number == 0 else "autosaving", _describe(await _measure(context, 3.0, func(_t: float) -> void: pass)), saves[0] - before])
	store.set_process(false)
	var id: String = store.current.id
	print("KEEP file: %d kB" % (FileAccess.get_file_as_bytes(store.path_of(id)).size() / 1024))
	for i in range(3):
		var start: int = Time.get_ticks_usec()
		await (main.get("cake_camera") as CakeCamera).take_card()
		print("KEEP picture for the card: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	for i in range(11):
		store.duplicate_cake(id)
	var began: int = 0
	for visit in range(3):
		began = Time.get_ticks_usec()
		hud.gallery.open()
		var spent: PackedStringArray = []
		var last: int = began
		var grid: Node = hud.gallery.find_child("Grid", true, false)
		var full_after: float = 0.0
		for i in range(60):
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			if (now - last) / 1000.0 > 16.0:
				spent.append("frame %d (%d cards): %.0f ms" % [i, grid.get_child_count(), (now - last) / 1000.0])
			if full_after == 0.0 and grid.get_child_count() == 13:
				full_after = (now - began) / 1000.0
			last = now
		print("KEEP gallery with 12 cakes, visit %d: all there after %.0f ms, slow frames: %s" % [visit + 1, full_after, ", ".join(spent) if not spent.is_empty() else "none"])
		hud.gallery.close()
		await _wait_frames(30)
	store.start_new()
	await _wait_frames(30)
	began = Time.get_ticks_usec()
	await main.call("open_cake", id)
	print("KEEP opening this cake, curtain and all: %.0f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	photo.open()
	await _wait_frames(30)
	for i in range(3):
		began = Time.get_ticks_usec()
		await photo.compose()
		print("KEEP photo 3840x2160: %.0f ms" % ((Time.get_ticks_usec() - began) / 1000.0))


func _worst_frame(count: int) -> float:
	var worst: float = 0.0
	var last: int = Time.get_ticks_usec()
	for i in range(count):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return worst


## Until the gallery shows every saved cake (a worker reads them), 10 s at most.
func _gallery_filled(hud: Hud) -> void:
	var start: int = Time.get_ticks_msec()
	await _wait_frames(20)
	var grid: Node = hud.gallery.find_child("Grid", true, false)
	while Time.get_ticks_msec() - start < 10000 and (not hud.gallery.visible or grid.get_child_count() < 1 + hud.store.list().size()):
		await get_tree().process_frame
	await _wait_frames(20)


## Waits this many frames, and at least as long as they take at 60 a second:
## the interface moves by the clock, and frames can be much shorter.
func _wait_frames(count: int) -> void:
	var start: int = Time.get_ticks_msec()
	var frames: int = 0
	while frames < count or Time.get_ticks_msec() - start < count * 17:
		await get_tree().process_frame
		frames += 1


## Clears a developer folder (never the player's own).
func _empty_folder(folder: String) -> void:
	if not folder.get_file().begins_with("dev_"):
		return
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))


## What the spatula costs: painting with the widest blade, letting go, undo,
## a painted coat against a plain one (taken in turns, so a throttling
## laptop slows both the same), and the memory of many strokes.
func _spatula_bench(context: EditorContext) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	(main.get("hud") as Hud).set_interface_visible(false)
	context.model.tiers[0].coated = true
	(main.get("tools") as ToolController).set_enabled(false)
	var spatula: SpatulaTool = (main.get("tools") as ToolController).tools[&"spatula"]
	var tier: TierData = context.model.tiers[0]
	var view: TierView = context.view.view_for(tier.id)
	var plain: Dictionary = await _measure(context, 1.5, func(_t: float) -> void: pass)
	spatula.work_path(tier.id, _round_side(tier, 0.5, 0.2))
	for mode in range(4):
		context.set_spatula_mode(mode)
		context.set_spatula_size(SpatulaTool.MAX_RADIUS)
		spatula._start(tier)
		var costs: Array[float] = []
		var way: PackedVector3Array = _round_side(tier, 0.5)
		for k in range(180):
			await get_tree().process_frame
			var t0: int = Time.get_ticks_usec()
			# A quick hand: a full turn in three seconds.
			var at: float = float(k) / 3.0
			spatula._step_to(way[int(at)].lerp(way[mini(int(at) + 1, 60)], fmod(at, 1.0)))
			spatula._show_live()
			costs.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		var live: Dictionary = await _measure(context, 1.0, func(t: float) -> void:
			spatula._step_to(way[int(t * 20.0)])
			spatula._show_live())
		var t1: int = Time.get_ticks_usec()
		spatula.release()
		var release_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0
		await get_tree().process_frame
		t1 = Time.get_ticks_usec()
		context.commands.undo()
		var undo_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0
		context.commands.redo()
		costs.sort()
		print("BENCH %-8s script %.2f ms typical, %.2f ms slowest; GPU frame %.2f ms (plain cake %.2f); letting go %.1f ms, undo %.1f ms" % [SpatulaTool.MODE_NAMES[mode], costs[90], costs[178], live["gpu_ms"], plain["gpu_ms"], release_ms, undo_ms])
	# The painted coat against the plain one, close up, in turns.
	context.camera.distance_goal = 3.0
	await _measure(context, 1.0, func(_t: float) -> void: pass)
	var with_paint: float = 0.0
	var without: float = 0.0
	for i in range(4):
		view._show_paint(true, true)
		with_paint += float((await _measure(context, 0.8, func(_t: float) -> void: pass))["gpu_ms"]) / 4.0
		view._show_paint(false, false)
		without += float((await _measure(context, 0.8, func(_t: float) -> void: pass))["gpu_ms"]) / 4.0
	view._show_paint(true, true)
	print("BENCH close up: GPU %.2f ms painted, %.2f ms plain" % [with_paint, without])
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_spatula_size(0.15)
	var before: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var t2: int = Time.get_ticks_usec()
	for i in range(100):
		var a: float = float(i) * 0.37
		spatula.work_path(tier.id, PackedVector3Array([Vector3(cos(a) * tier.radius, tier.height * (0.15 + 0.7 * fmod(float(i) * 0.31, 1.0)), sin(a) * tier.radius)]))
	var dabs_ms: float = float(Time.get_ticks_usec() - t2) / 100000.0
	FrostPaint.Patch.finish_jobs()
	await get_tree().process_frame
	print("BENCH 100 dabs: %.1f ms each, undo history %.2f MB" % [dabs_ms, (Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0])
	before = Performance.get_monitor(Performance.MEMORY_STATIC)
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	context.set_spatula_size(SpatulaTool.MAX_RADIUS)
	for i in range(10):
		spatula.work_path(tier.id, _round_side(tier, 0.5))
	FrostPaint.Patch.finish_jobs()
	await get_tree().process_frame
	print("BENCH 10 full-turn blends: undo history %.2f MB" % ((Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0))
	var t3: int = Time.get_ticks_usec()
	var data: Dictionary = tier.to_dict()
	print("BENCH tier to save data: %.1f ms, %d kB" % [float(Time.get_ticks_usec() - t3) / 1000.0, JSON.stringify(data).length() / 1024])


## Two cakes made with the spatula, and the tool at work (--part=1 or 2 for
## just one of the cakes).
## The piping interface at work: a swag about to be piped, one half way, and a
## little motif repeating round the cake.
## The simple shelf, favourites and the first-cake card. Run with --simple=true.
func _round4_shots(context: EditorContext) -> void:
	var folder: String = args.get("shots", "user://")
	DirAccess.make_dir_recursive_absolute(folder)
	var hud: Hud = main.get("hud")
	var tools: ToolController = main.get("tools")
	context.favourites.looks.clear()
	context.favourites.recent_looks.clear()
	context.favourites.pieces.clear()
	context.favourites.recent_pieces.clear()
	hud.hide_first_hint()
	context.set_color(Color("f3a6b8"))
	Content.look(&"shell_border").apply(context)
	await get_tree().create_timer(4.0).timeout
	for tab: StringName in [&"borders", &"swags", &"flowers", &"lines", &"mine"]:
		hud.looks_shelf().show_tab(tab)
		await get_tree().create_timer(1.6).timeout
		_save_shot(folder, "shelf_" + tab)
	for id: StringName in [&"garland_swags", &"rose", &"pearls"]:
		context.favourites.toggle_look(Content.look(id))
	context.favourites.used_look(Content.look(&"writing"))
	hud.looks_shelf().show_tab(&"mine")
	Content.look(&"garland_swags").apply(context)
	context.set_bag_colors(2)
	await get_tree().create_timer(0.8).timeout
	_save_shot(folder, "shelf_mine_full")
	context.set_bag_colors(1)
	hud.show_all_tips(true)
	await get_tree().create_timer(0.8).timeout
	_save_shot(folder, "shelf_all")
	hud.show_all_tips(false)
	context.favourites.toggle_piece(&"strawberry")
	context.favourites.toggle_piece(&"macaron")
	tools.select_tool(&"decorate")
	((hud.get("_shelves") as Dictionary)[&"decorate"] as Shelves.DecorationShelf).call("_show_category", &"mine")
	await get_tree().create_timer(1.5).timeout
	_save_shot(folder, "deco_mine")
	tools.select_tool(&"pipe")
	Content.look(&"shell_border").apply(context)
	hud.toggle_help()
	await get_tree().create_timer(0.6).timeout
	_save_shot(folder, "help")
	hud.toggle_help()
	await get_tree().create_timer(0.4).timeout
	hud.first_cake.start()
	for step in range(7):
		hud.first_cake.call("_go_to", step)
		await get_tree().create_timer(0.7).timeout
		_save_shot(folder, "first_%d" % step)
		if step == 2:
			tools.select_tool(&"coat")


func _piping_ui_shots(context: EditorContext) -> void:
	var folder: String = args.get("shots", "user://")
	DirAccess.make_dir_recursive_absolute(folder)
	var tier: TierData = context.model.tiers[0]
	context.set_tip(Content.tip(&"open_star"))
	context.set_technique(Content.technique(&"garland"))
	context.set_color(Color(0.96, 0.62, 0.7))
	context.set_course(PipingGuides.Course.SWAGS)
	await _wait_frames(40)
	await _point_at(_front_of(context, tier, 0.72))
	_save_shot(folder, "piping_1_swag_guide")
	context.set_guide(PipingGuides.Mode.RING)
	await _click(_front_of(context, tier, 0.72))
	await get_tree().create_timer(0.5).timeout
	_save_shot(folder, "piping_2_swags_half_way")
	await get_tree().create_timer(2.0).timeout
	context.set_course(PipingGuides.Course.STRAIGHT)
	context.set_guide(PipingGuides.Mode.GUIDED)
	context.set_repeat_around(true)
	context.set_technique(Content.technique(&"bow"))
	context.set_size_index(0)
	await _point_at(_front_of(context, tier, 0.35))
	_save_shot(folder, "piping_3_repeat_guide")
	await _click(_front_of(context, tier, 0.35))
	await _wait_frames(10)
	_save_shot(folder, "piping_4_repeated")


func _spatula_shots(context: EditorContext) -> void:
	var tools: ToolController = main.get("tools")
	var folder: String = args.get("shots", "user://")
	DirAccess.make_dir_recursive_absolute(folder)
	var part: String = args.get("part", "all")
	var hud: Hud = main.get("hud")
	if part == "3":
		await _blend_shots(context, folder)
		return
	if part != "2":
		build_spatula_cake(context)
		tools.select_tool(&"spatula")
		await _point_at(Vector2(960.0, 80.0))
		_save_shot(folder, "spatula_1_ombre_ui")
		hud.set_interface_visible(false)
		await _spatula_views(context, folder, "spatula_2_ombre")
		hud.set_interface_visible(true)
	if part != "1":
		_build_texture_cake(context)
		tools.select_tool(&"spatula")
		for mode in range(4):
			context.set_spatula_mode(mode)
			await _point_at(_front_of(context, context.model.tiers[0], 0.55))
			_save_shot(folder, "spatula_3_mode_%d" % mode)
		_send_key(KEY_H, false)
		for i in range(40):
			await get_tree().process_frame
		_save_shot(folder, "spatula_5_help")
		_send_key(KEY_H, false)
		hud.set_interface_visible(false)
		tools.set_enabled(false)
		await _spatula_views(context, folder, "spatula_4_texture")


## The same three bands of colour after 0, 1, 3 and 8 passes of the blade, and
## a few long strokes of frosting.
func _blend_shots(context: EditorContext, folder: String) -> void:
	var tools: ToolController = main.get("tools")
	var spatula: SpatulaTool = tools.tools[&"spatula"]
	var tier: TierData = context.model.tiers[0]
	(main.get("hud") as Hud).set_interface_visible(false)
	tools.set_enabled(false)
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_spatula_size(0.2)
	var bands: Array[Color] = [Color(0.9, 0.45, 0.56), Color(0.98, 0.8, 0.5), Color(0.6, 0.78, 0.88)]
	for i in range(3):
		context.set_color(bands[i])
		spatula.work_path(tier.id, _round_side(tier, 0.17 + 0.32 * float(i)))
	for i in range(5):
		context.set_color(bands[i % 3])
		context.set_spatula_size(0.12 + 0.03 * float(i % 3))
		var a: float = float(i) * 1.25
		var way := PackedVector3Array()
		for k in range(12):
			way.append(Vector3(cos(a), 0.0, sin(a)) * tier.radius * 0.72 + Vector3(-sin(a), 0.0, cos(a)) * (float(k) - 6.0) * 0.07 + Vector3(0.0, tier.height, 0.0))
		spatula.work_path(tier.id, way)
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	context.set_spatula_size(0.28)
	context.set_spatula_strength(0.7)
	var camera: OrbitCamera = context.camera
	camera.pitch_goal = 0.3
	camera.distance_goal = 4.4
	var passes: Array[int] = [0, 1, 3, 8]
	for i in range(4):
		var middle: float = TAU * float(i) / 4.0
		for n in range(passes[i]):
			for level: float in [0.33, 0.66]:
				var arc: PackedVector3Array = _round_side(tier, level, 1.35, middle - 0.67)
				if n % 2 == 1:
					arc.reverse()
				spatula.work_path(tier.id, arc)
		camera.yaw_goal = atan2(cos(middle), sin(middle))
		await _wait_frames(70)
		_save_shot(folder, "blend_%d" % passes[i])


func _spatula_views(context: EditorContext, folder: String, shot_name: String) -> void:
	var camera: OrbitCamera = context.camera
	for view: Array in [["front", 0.35, camera.pitch_goal, 7.0], ["close", 0.6, 0.25, 4.2], ["top", 0.35, 0.95, 5.0]]:
		camera.yaw_goal = view[1]
		camera.pitch_goal = view[2]
		camera.distance_goal = view[3]
		for i in range(70):
			await get_tree().process_frame
		_save_shot(folder, "%s_%s" % [shot_name, view[0]])


## Level points round a tier's side, a full turn (or part of one).
func _round_side(tier: TierData, height01: float, turn: float = TAU + 0.15, start: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(61):
		var a: float = start + turn * float(i) / 60.0
		out.append(Vector3(cos(a) * tier.radius, tier.height * height01, sin(a) * tier.radius))
	return out


func _spiral_top(tier: TierData, turns: float, reach: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var count: int = int(turns * 40.0)
	for i in range(count + 1):
		var t: float = float(i) / float(count)
		out.append(Vector3(cos(t * turns * TAU), 0.0, sin(t * turns * TAU)) * reach * t * tier.radius + Vector3(0.0, tier.height, 0.0))
	return out


## An ombre tier under a tier of knife-painted petals.
func build_spatula_cake(context: EditorContext) -> void:
	var tools: ToolController = main.get("tools")
	var spatula: SpatulaTool = tools.tools[&"spatula"]
	(tools.tools[&"tiers"] as TierTool).add_tier()
	var bottom: TierData = context.model.tiers[0]
	var top: TierData = context.model.tiers[1]
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_spatula_size(0.24)
	var shades: Array[Color] = [Color(0.9, 0.48, 0.58), Color(0.95, 0.66, 0.71), Color(0.985, 0.82, 0.82)]
	for i in range(3):
		context.set_color(shades[i])
		spatula.work_path(bottom.id, _round_side(bottom, 0.16 + 0.29 * float(i)))
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	context.set_spatula_size(0.3)
	context.set_spatula_strength(0.8)
	for i in range(2):
		spatula.work_path(bottom.id, _round_side(bottom, 0.31 + 0.29 * float(i)))
	spatula.work_path(bottom.id, _round_side(bottom, 0.9))
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_spatula_size(0.125)
	context.set_spatula_strength(0.6)
	var petals: Array[Color] = [Color(0.56, 0.7, 0.87), Color(0.71, 0.81, 0.93), Color(0.83, 0.88, 0.96), Color(0.97, 0.94, 0.9)]
	for row in range(4):
		context.set_color(petals[row])
		var count: int = 24
		for i in range(count):
			var a: float = TAU * (float(i) + 0.5 * float(row % 2)) / float(count)
			spatula.work_path(top.id, PackedVector3Array([Vector3(cos(a) * top.radius, top.height * (0.14 + 0.225 * float(row)), sin(a) * top.radius)]))
	context.set_spatula_mode(SpatulaTool.Mode.TEXTURE)
	context.set_spatula_texture(&"swirl")
	context.set_spatula_size(0.35)
	spatula.work_path(top.id, _spiral_top(top, 3.0, 0.88))
	context.set_spatula_mode(SpatulaTool.Mode.DABS)


## Every texture: ridges below; waves, free-hand lines and a smoothed patch
## above; rings and a few long strokes on top.
func _build_texture_cake(context: EditorContext) -> void:
	context.model.make_default()
	context.commands.clear_history()
	var tools: ToolController = main.get("tools")
	var spatula: SpatulaTool = tools.tools[&"spatula"]
	(tools.tools[&"tiers"] as TierTool).add_tier()
	var bottom: TierData = context.model.tiers[0]
	var top: TierData = context.model.tiers[1]
	context.commands.run(TierCommands.CoatTier.new(context.model, bottom.id, Color(0.82, 0.77, 0.92), true, 0.45, true))
	context.set_spatula_mode(SpatulaTool.Mode.TEXTURE)
	context.set_spatula_size(0.6)
	context.set_spatula_texture(&"lines")
	spatula.work_path(bottom.id, _round_side(bottom, 0.5))
	context.set_spatula_size(0.3)
	spatula.work_path(bottom.id, _spiral_top(bottom, 4.0, 0.97))
	context.set_spatula_size(0.6)
	context.set_spatula_texture(&"waves")
	spatula.work_path(top.id, _round_side(top, 0.5, PI, 0.3))
	context.set_spatula_texture(&"swirl")
	spatula.work_path(top.id, _round_side(top, 0.5, PI * 0.9, PI + 0.45))
	context.set_spatula_texture(&"freehand")
	context.set_spatula_size(0.3)
	var wavy := PackedVector3Array()
	for i in range(31):
		var x: float = -0.75 + 0.05 * float(i)
		wavy.append(Vector3(x, top.height, 0.62 + 0.13 * sin(x * 6.0)))
	spatula.work_path(top.id, wavy)
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_spatula_size(0.15)
	for i in range(3):
		context.set_color([Color(0.96, 0.78, 0.42), Color(0.93, 0.55, 0.6), Color(0.55, 0.75, 0.65)][i])
		var z: float = -0.55 + 0.32 * float(i)
		spatula.work_path(top.id, PackedVector3Array([Vector3(-0.45, top.height, z), Vector3(0.0, top.height, z + 0.08), Vector3(0.5, top.height, z - 0.03)]))


## Pictures of the Arrange tool at work: hovering, one piece chosen, a group,
## a ribbon, and a piece in the hand.
func _arrange_shots(context: EditorContext) -> void:
	var tools: ToolController = main.get("tools")
	var tool: ArrangeTool = tools.tools[&"arrange"]
	var placing: DecorationTool = tools.tools[&"decorate"]
	var folder: String = args.get("shots", "user://")
	var model: CakeModel = context.model
	var bottom: TierData = model.tiers[0]
	context.set_color(Color(0.95, 0.7, 0.76))
	placing.wrap_ribbon(Content.decoration(&"satin_ribbon_bow"), model.tiers[1].id, 0.1, _front_angle(context), _front_angle(context) + TAU)
	tools.select_tool(&"decorate")
	context.set_decoration(Content.decoration(&"rose"))
	# The shelf pictures are drawn a couple of frames each.
	for i in range(260):
		await get_tree().process_frame
	await _point_at(_front_of(context, bottom, 0.72, 0.2))
	_save_shot(folder, "arrange_0_placing")
	main.get("hud").call("toggle_help")
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_9_help")
	main.get("hud").call("toggle_help")
	tools.select_tool(&"arrange")
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_1_empty")
	var front: float = _front_angle(context)
	var rose: DecorationData = _nearest_piece(model, &"rose", front)
	await _point_at(_piece_on_screen(context, rose))
	_save_shot(folder, "arrange_2_hover")
	tool.select([rose.id])
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_3_chosen")
	var heart: DecorationData = _nearest_piece(model, &"fondant_heart", front)
	tool.select([heart.id, _nearest_piece(model, &"fondant_star", front).id])
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_4_two")
	tool.select([_nearest_piece(model, &"satin_ribbon_bow", front).id])
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_5_ribbon")
	tool.select([_nearest_piece(model, &"topper_sign", front).id])
	await _point_at(Vector2(960.0, 80.0))
	_save_shot(folder, "arrange_6_sign")
	tool.select([])
	var from: Vector2 = _piece_on_screen(context, rose)
	_send_motion(from, Vector2.ZERO, 0)
	await get_tree().process_frame
	_send_button(from, true)
	var to: Vector2 = _front_of(context, bottom, 0.45, -0.1)
	for i in range(12):
		_send_motion(from.lerp(to, float(i) / 11.0), Vector2.ONE, MOUSE_BUTTON_MASK_LEFT)
		await get_tree().process_frame
	for i in range(14):
		await get_tree().process_frame
	_save_shot(folder, "arrange_7_carried")
	_send_button(to, false)
	for i in range(40):
		await get_tree().process_frame
	_save_shot(folder, "arrange_8_landed")


func _point_at(position: Vector2) -> void:
	_send_motion(position, Vector2.ONE, 0)
	for i in range(24):
		await get_tree().process_frame


## The piece of one kind nearest to an angle round the cake.
func _nearest_piece(model: CakeModel, def_id: StringName, angle: float) -> DecorationData:
	var best: DecorationData = null
	var least: float = INF
	for piece in model.decorations:
		var at: Vector3 = piece.transform.origin
		var away: float = absf(wrapf(atan2(at.z, at.x) - angle, -PI, PI))
		if piece.def_id == def_id and away < least:
			least = away
			best = piece
	return best


func _piece_on_screen(context: EditorContext, piece: DecorationData) -> Vector2:
	var ball: Array = PiecePicker.bounds(piece, context.model)
	return _screen_of(context, (ball[0] as Vector3) + Vector3(0.0, context.model.tier_base_y(piece.tier_id), 0.0))


## Arrange with the real mouse and keys: choose, drag from the top down onto
## the side, turn and resize with the knobs, recolour, copy, remove, sets, and
## one undo for each.
## The spatula with a real mouse: a dab, a stroke, blending on the turning
## cake, combing, smoothing, undoing it all, and saving.
func _input_test_spatula(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	context.turntable.stop()
	context.commands.run(TierCommands.ClearAll.new(model))
	var tier: TierData = model.tiers[0]
	_send_key(KEY_F, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"spatula", "F picks the spatula")
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	var count: int = context.commands.undo_count()
	await _click(_front_of(context, tier, 0.5))
	_expect(context.commands.undo_count() == count and not tier.has_paint(), "blending a bare tier only gives a hint")
	_send_key(KEY_Q, false)
	_send_key(KEY_Q, false)
	_send_key(KEY_Q, false)
	await get_tree().process_frame
	_expect(context.spatula_mode == SpatulaTool.Mode.DABS, "Q goes round the four modes")
	_send_key(KEY_3, false)
	await get_tree().process_frame
	_expect(is_equal_approx(context.spatula_sizes[0], SpatulaTool.PRESETS[0][2]), "3 picks the large knife")
	_send_key(KEY_BRACKETLEFT, false)
	await get_tree().process_frame
	_expect(context.spatula_sizes[0] < SpatulaTool.PRESETS[0][2], "[ makes it a little smaller")

	context.set_color(Color(0.85, 0.2, 0.3))
	await _click(_front_of(context, tier, 0.4))
	_expect(context.commands.undo_count() == count + 1 and tier.has_paint(), "a click leaves a dab, as one undo step")
	var red: Color = _paint_at(tier, _front_angle(context), 0.4)
	_expect(red.a > 0.9 and absf(red.r - 0.85) < 0.06 and red.g < 0.3, "the dab has the chosen colour (%s)" % red)
	_expect(_paint_at(tier, _front_angle(context) + 1.2, 0.4).a < 0.01, "and stays where it was put")
	var one_dab: int = _painted_pixels(tier)
	var front: float = _front_angle(context)
	var on_dab := Vector3(cos(front) * tier.radius, tier.height * 0.4, sin(front) * tier.radius)
	var stands: float = tier.paint.height_at(on_dab, tier.radius, tier.height, 0.085)
	_expect(stands > 0.015, "the dab has real thickness (%.3f)" % stands)
	var touch: CakePicker.Hit = context.picker.pick_ray(on_dab + Vector3(cos(front), 0.0, sin(front)) * 2.0, -Vector3(cos(front), 0.0, sin(front)))
	_expect(touch != null and Vector2(touch.local_position.x, touch.local_position.z).length() > tier.radius + stands * 0.6, "what is put there lies on top of it")

	context.set_color(Color(0.2, 0.3, 0.85))
	var way: Array[Vector2] = []
	for i in range(9):
		way.append(_front_of(context, tier, 0.72, -0.6 + 0.15 * float(i)))
	await _drag(way)
	_expect(context.commands.undo_count() == count + 2, "a dragged stroke is one undo step")
	_expect(_painted_pixels(tier) > one_dab * 2, "it covers more than a dab (%d, %d)" % [one_dab, _painted_pixels(tier)])
	var gaps: int = 0
	for i in range(12):
		if _paint_at(tier, _front_angle(context) - 0.55 + 0.1 * float(i), 0.72).a < 0.6:
			gaps += 1
	_expect(gaps == 0, "without gaps (%d)" % gaps)

	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	context.set_spatula_size(0.3)
	context.set_spatula_strength(0.8)
	var before_blend: String = CommandTests.snapshot(model)
	# How far it turns meanwhile depends on the computer: remember this side.
	var combed: float = _front_angle(context)
	context.turntable.auto_spin = true
	var spot: Vector2 = _front_of(context, tier, 0.56)
	_send_motion(spot, Vector2.ZERO, 0)
	await get_tree().process_frame
	_send_button(spot, true)
	await _wait_frames(80)
	_send_button(spot, false)
	await get_tree().process_frame
	context.turntable.auto_spin = false
	context.turntable.stop()
	_expect(context.commands.undo_count() == count + 3 and CommandTests.snapshot(model) != before_blend, "holding still on the turning cake blends")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(CommandTests.snapshot(model) == before_blend, "undo puts the unblended colours back exactly")
	_expect(_same_as_canvas(context, tier), "and the picture on the cake matches")

	context.set_spatula_mode(SpatulaTool.Mode.TEXTURE)
	context.set_spatula_texture(&"lines")
	context.set_spatula_size(0.5)
	context.turntable.angle += combed - _front_angle(context)
	await _wait_frames(2)
	await _drag(way)
	_expect(_relief(tier) > 0.004, "the comb leaves ridges (%.4f)" % _relief(tier))
	_expect(_paint_at(tier, _front_angle(context), 0.72).a > 0.6, "and keeps the colours")
	context.set_spatula_mode(SpatulaTool.Mode.SMOOTH)
	context.set_spatula_size(0.6)
	var ridged: float = _relief(tier)
	await _drag(way)
	_expect(_relief(tier) < ridged * 0.35, "the scraper flattens them again (%.4f)" % _relief(tier))

	# Blending is work: one pass leaves most of the colours, more passes less.
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	context.set_spatula_size(0.3)
	context.set_spatula_strength(0.5)
	var spatula: SpatulaTool = tools.tools[&"spatula"]
	var bands: Array[Color] = [Color(0.9, 0.2, 0.2), Color(0.2, 0.2, 0.9)]
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	for i in range(2):
		context.set_color(bands[i])
		spatula.work_path(tier.id, _round_side(tier, 0.3 + 0.36 * float(i), 1.6, 3.0))
	context.set_spatula_mode(SpatulaTool.Mode.BLEND)
	var contrast: Array[float] = [_band_contrast(tier)]
	for i in range(8):
		spatula.work_path(tier.id, _round_side(tier, 0.48, 1.6, 3.0))
		contrast.append(_band_contrast(tier))
	print("INPUT_TEST info blending pass by pass %s" % [contrast])
	_expect(contrast[1] > contrast[0] * 0.7, "one pass does not blend it all (%.2f of %.2f)" % [contrast[1], contrast[0]])
	_expect(contrast[8] < contrast[1] * 0.85, "going over it again does (%.2f)" % contrast[8])

	# Over the edge from the top down the side, in one stroke.
	context.set_spatula_mode(SpatulaTool.Mode.DABS)
	context.set_color(Color(0.2, 0.7, 0.4))
	var a: float = _front_angle(context)
	var over: Array[Vector2] = []
	for i in range(5):
		over.append(_screen_of(context, Vector3(cos(a), 0.0, sin(a)) * tier.radius * (0.6 + 0.08 * float(i)) + Vector3(0.0, tier.height, 0.0)))
	for i in range(5):
		over.append(_front_of(context, tier, 0.85 - 0.1 * float(i)))
	await _drag(over)
	_expect(not tier.paint.color[FrostPaint.Part.TOP].is_invisible(), "a stroke can run from the top over the edge")
	_expect(_same_as_canvas(context, tier), "what is saved is what is on the cake")

	# Saving keeps it; a fresh coat covers it; undo brings it back.
	var text: String = JSON.stringify(tier.to_dict())
	_expect(TierData.from_dict(JSON.parse_string(text)).has_paint(), "a saved cake keeps it (%d kB)" % (text.length() / 1024))
	var painted: String = CommandTests.snapshot(model)
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.95, 0.9, 0.8), true, 0.2, true))
	_expect(not tier.has_paint(), "a new coat covers the old work")
	await _wait_frames(8)
	context.commands.undo()
	_expect(CommandTests.snapshot(model) == painted, "undo brings the work back from under the coat")
	await _wait_frames(90)
	_expect(_same_as_canvas(context, tier), "on the cake too")
	while context.commands.undo_count() > count:
		context.commands.undo()
	_expect(not tier.has_paint(), "undoing everything leaves the tier clean")
	_expect(_same_as_canvas(context, tier), "with nothing left on the cake")
	tools.select_tool(&"pipe")


func _paint_at(tier: TierData, angle: float, height01: float) -> Color:
	if tier.paint == null:
		return Color(0, 0, 0, 0)
	var image: Image = tier.paint.color[FrostPaint.Part.SIDE]
	return image.get_pixel(posmod(int((angle / TAU + 0.5) * image.get_width()), image.get_width()), int(height01 * image.get_height()))


## How different the test's red and blue bands still are near their border.
func _band_contrast(tier: TierData) -> float:
	var sum: float = 0.0
	for i in range(24):
		for k in range(8):
			var angle: float = 3.3 + 0.04 * float(i)
			sum += _paint_at(tier, angle, 0.36 + 0.01 * float(k)).r - _paint_at(tier, angle, 0.53 + 0.01 * float(k)).r
	return sum / 192.0


func _painted_pixels(tier: TierData) -> int:
	var count: int = 0
	var bytes: PackedByteArray = tier.paint.color[FrostPaint.Part.SIDE].get_data()
	for i in range(3, bytes.size(), 4):
		if bytes[i] > 128:
			count += 1
	return count


## How bumpy the front of the tier's side is, at the height the test combs.
func _relief(tier: TierData) -> float:
	var image: Image = tier.paint.surface[FrostPaint.Part.SIDE]
	var x: int = posmod(int((_front_angle(main.get("context")) / TAU + 0.5) * image.get_width()), image.get_width())
	var low: float = 1.0
	var high: float = -1.0
	for y in range(int(image.get_height() * 0.55), int(image.get_height() * 0.85)):
		var pixel: Color = image.get_pixel(x, y)
		if pixel.a8 == 0:
			continue
		var h: float = (float((((pixel.r8 << 8) | pixel.g8) ^ 0x8000) / 16) - 2048.0) / 2047.0 * 0.08
		low = minf(low, h)
		high = maxf(high, h)
	return high - low


## True if the graphics card's pictures are the tier's saved ones.
func _same_as_canvas(context: EditorContext, tier: TierData) -> bool:
	var canvas: PaintCanvas = context.view.view_for(tier.id).canvas_for(tier)
	for part in range(2):
		var whole := Rect2i(Vector2i.ZERO, FrostPaint.SIZES[part])
		var shown: FrostPaint.Patch = canvas.read(part, whole)
		var saved: FrostPaint.Patch = (tier.paint if tier.paint != null else FrostPaint.new()).patch(part, whole)
		var a: PackedByteArray = shown.surface_bytes()
		var b: PackedByteArray = saved.surface_bytes()
		if a != b or shown.color_bytes() != saved.color_bytes():
			var off: int = 0
			for i in range(a.size()):
				off += 1 if a[i] != b[i] else 0
			var c: PackedByteArray = shown.color_bytes()
			var d: PackedByteArray = saved.color_bytes()
			var first: int = -1
			var colors: int = 0
			for i in range(c.size()):
				if c[i] != d[i]:
					colors += 1
					first = i if first < 0 else first
			var shown_off: int = 0
			for i in range(0, a.size(), 4):
				if a.slice(i, i + 4) != b.slice(i, i + 4) and shown_off < 6:
					shown_off += 1
					print("INPUT_TEST info surface at %d: shown %s saved %s" % [i / 4, a.slice(i, i + 4), b.slice(i, i + 4)])
			print("INPUT_TEST info part %d differs, %d surface bytes, %d colour bytes, first at %d: shown %s saved %s" % [part, off, colors, first, c.slice(maxi(first / 4 * 4, 0), maxi(first / 4 * 4, 0) + 4), d.slice(maxi(first / 4 * 4, 0), maxi(first / 4 * 4, 0) + 4)])
			return false
	return true


## Pieces on pieces, leaning, clusters, and changing piping afterwards.
## Presses a button of the interface by what it says.
func _press_button(text: String) -> bool:
	for node: Node in (main.get("hud") as Node).find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == text and button.is_visible_in_tree() and not button.disabled:
			await _click(get_viewport().get_final_transform() * button.get_global_rect().get_center())
			await _wait_frames(3)
			return true
	return false


func _input_test_shapes(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var folder: String = args.get("shots", "")
	context.turntable.stop()
	context.turntable.angle = 0.0
	context.commands.run(TierCommands.ClearAll.new(model))
	tools.select_tool(&"tiers")
	await _wait_frames(20)
	for wanted: Array in [["Square", &"square"], ["Heart", &"heart"]]:
		_expect(await _press_button(wanted[0]) and model.tiers[0].shape_id == wanted[1], "the %s button makes the tier a %s" % [wanted[0], wanted[1]])
		context.commands.run(TierCommands.ClearAll.new(model))
		var tier: TierData = model.tiers[0]
		var outline := TierOutline.of_tier(tier)
		await _wait_frames(80)
		if folder != "":
			_save_shot(folder, "shapes_%s_shelf" % wanted[1])

		# Guided piping with swags, dragged along the side.
		tools.select_tool(&"pipe")
		context.set_guide(PipingGuides.Mode.GUIDED)
		context.set_repeat_around(false)
		await _wait_frames(4)
		var front: float = outline.turn_of(_front_angle(context))
		var along: Callable = func(from: float, to: float, y: float) -> Array[Vector2]:
			var path: Array[Vector2] = []
			for i in range(41):
				path.append(_screen_of(context, outline.point(tier.radius, outline.angle_of(front + lerpf(from, to, float(i) / 40.0)), y, tier.radius)))
			return path
		var count: int = model.strokes.size()
		if folder != "":
			_save_shot(folder, "shapes_%s_pipe" % wanted[1])
		await _drag(along.call(-0.35, 0.45, 0.07))
		_expect(model.strokes.size() == count + 1, "%s: a guided drag pipes" % wanted[1])
		if model.strokes.size() > count:
			var off: float = 0.0
			for p in model.strokes[count].points:
				off = maxf(off, absf(outline.round_radius(p, tier.radius) - tier.radius))
			_expect(off < 0.08, "%s: along the foot of the side (%.3f off)" % [wanted[1], off])

		# The same again all round the cake.
		context.set_guide(PipingGuides.Mode.FREE)
		context.set_repeat_around(true)
		await _wait_frames(3)
		count = model.strokes.size()
		await _drag(along.call(-0.12, 0.2, 0.6))
		await _wait_frames(4)
		_expect(model.strokes.size() == count + context.copies(), "%s: piped %d times round it" % [wanted[1], context.copies()])
		var worst: float = 0.0
		for i in range(count, model.strokes.size()):
			for p in model.strokes[i].points:
				worst = maxf(worst, absf(outline.round_radius(p, tier.radius) - tier.radius))
		_expect(worst < 0.03, "%s: every copy lies on its side (%.3f off)" % [wanted[1], worst])
		context.set_repeat_around(false)

		# A whole ring with one click.
		context.set_guide(PipingGuides.Mode.RING)
		await _wait_frames(3)
		count = model.strokes.size()
		await _click(_screen_of(context, outline.point(tier.radius - 0.1, outline.angle_of(front), tier.height, tier.radius)))
		await _wait_frames(200)
		_expect(model.strokes.size() == count + 1, "%s: a full ring on top" % wanted[1])
		context.set_guide(PipingGuides.Mode.GUIDED)

		# Drip from the rim.
		tools.select_tool(&"decorate")
		context.set_decoration(Content.decoration(&"ganache_drip"))
		context.set_color(Color(0.33, 0.18, 0.11))
		await _wait_frames(3)
		count = model.decorations.size()
		await _drag(along.call(-0.6, 0.6, tier.height - 0.03))
		_expect(model.decorations.size() == count + 1, "%s: ganache drips from its rim" % wanted[1])

		# Spatula.
		tools.select_tool(&"spatula")
		context.set_spatula_mode(SpatulaTool.Mode.values()[0])
		context.set_color(Color(0.62, 0.8, 0.9))
		await _wait_frames(3)
		await _drag(along.call(-0.3, 0.3, 0.35))
		await _wait_frames(6)
		_expect(model.tiers[0].has_paint(), "%s: the spatula paints it" % wanted[1])
		await _wait_frames(40)
		if folder != "":
			_save_shot(folder, "shapes_%s_used" % wanted[1])
		context.set_color(Color(0.97, 0.78, 0.81))
		tools.select_tool(&"tiers")
		await _wait_frames(4)
	var before: String = CommandTests.snapshot(model)
	_expect(await _press_button("Round") and model.tiers[0].shape_id == &"round", "and round again")
	_send_key(KEY_Z, true)
	await _wait_frames(3)
	_expect(CommandTests.snapshot(model) == before, "undo gives the heart back with everything on it")
	await _click(_spot((main.get("hud") as Node).find_child("Next_stand", true, false) as Button))
	await _wait_frames(3)
	_expect(model.stand_id == Content.stands()[1].id, "the arrow brings the next stand")
	await _click(_spot((main.get("hud") as Node).find_child("Before_stand", true, false) as Button))
	await _wait_frames(3)
	_expect(model.stand_id == Content.stands()[0].id, "and back")

	# Coats.
	context.commands.run(TierCommands.ClearAll.new(model))
	tools.select_tool(&"coat")
	await _wait_frames(4)
	_expect(await _press_button("Mirror glaze") and context.coat_style == &"glaze", "mirror glaze is on the coat shelf")
	await _click(_front_of(context, model.tiers[0], 0.5))
	_expect(CoatStyle.of_tier(model.tiers[0]).id == &"glaze", "a click pours it")
	await _wait_frames(75)
	if folder != "":
		_save_shot(folder, "shapes_glaze")
	tools.select_tool(&"spatula")
	context.set_spatula_mode(SpatulaTool.Mode.TEXTURE)
	await _wait_frames(3)
	var steps: int = context.commands.undo_count()
	await _click(_front_of(context, model.tiers[0], 0.5))
	_expect(context.commands.undo_count() == steps, "glaze cannot be combed")


func _input_test_building(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var tool: ArrangeTool = tools.tools[&"arrange"]
	var placing: DecorationTool = tools.tools[&"decorate"]
	var folder: String = args.get("shots", "")
	context.turntable.stop()
	context.commands.run(TierCommands.ClearAll.new(model))
	var tier: TierData = model.tiers[model.tiers.size() - 1]
	var base: float = model.tier_base_y(tier.id)
	var front: float = _front_angle(context)
	var out := Vector3(cos(front), 0.0, sin(front))
	var side := Vector3(-out.z, 0.0, out.x)
	var top: Vector3 = out * tier.radius * 0.4 + Vector3(0.0, tier.height, 0.0)
	await _wait_frames(90)

	# A raspberry dropped on a macaron, by mouse.
	context.set_color(Color(0.97, 0.78, 0.81))
	placing.place_one(Content.decoration(&"macaron"), tier.id, top, Vector3.UP)
	var macaron: DecorationData = model.decorations[0]
	tools.select_tool(&"decorate")
	context.set_decoration(Content.decoration(&"raspberry"))
	await _wait_frames(3)
	await _click(_piece_on_screen(context, macaron))
	_expect(model.decorations.size() == 2, "a click on the macaron places a raspberry")
	var berry: DecorationData = model.decorations[1]
	_expect(berry.rest_id == macaron.id and berry.transform.origin.y > macaron.transform.origin.y + 0.05, "it rests on top of it (%.2f higher)" % (berry.transform.origin.y - macaron.transform.origin.y))

	# Piping on the macaron.
	tools.select_tool(&"pipe")
	context.set_guide(PipingGuides.Mode.FREE)
	context.set_size_index(0)
	await _wait_frames(3)
	var spot: Vector2 = _screen_of(context, macaron.transform * Vector3(0.0, 0.0, 0.0) + Vector3(0.0, base, 0.0) + side * 0.09 + out * 0.04 + Vector3(0.0, 0.1, 0.0))
	await _click(spot)
	_expect(model.strokes.size() == 1 and model.strokes[0].rest_id == macaron.id, "piping lands on the macaron")
	if model.strokes.is_empty():
		return
	var dab: StrokeData = model.strokes[0]
	_expect(dab.points[0].y > tier.height + 0.03, "on its top, not through it (%.2f)" % (dab.points[0].y - tier.height))
	await _wait_frames(4)
	if folder != "":
		_save_shot(folder, "building_0_on_top")

	# Dragging the macaron takes both along.
	tools.select_tool(&"arrange")
	await _wait_frames(2)
	var gap: Vector3 = berry.transform.origin - macaron.transform.origin
	var start: Vector2 = _screen_of(context, macaron.transform.origin + Vector3(0.0, base + 0.03, 0.0) + out * 0.11)
	var path: Array[Vector2] = []
	for i in range(16):
		path.append(start + Vector2(9.0 * float(i), 0.0))
	var steps: int = context.commands.undo_count()
	await _drag(path)
	var macaron_now: DecorationData = model.decoration_by_id(macaron.id)
	var berry_now: DecorationData = model.decoration_by_id(berry.id)
	var went: Vector3 = macaron_now.transform.origin - macaron.transform.origin
	_expect(went.length() > 0.2, "the macaron was dragged (%.2f)" % went.length())
	_expect((berry_now.transform.origin - macaron_now.transform.origin).distance_to(gap) < 0.02, "the raspberry stayed on it")
	_expect(model.stroke_by_id(dab.id).points[0].distance_to(dab.points[0] + went) < 0.02, "and so did the piping")
	_expect(context.commands.undo_count() == steps + 1, "as one undo step")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decoration_by_id(berry.id) == berry and model.stroke_by_id(dab.id) == dab, "undo puts all three back")
	_send_key(KEY_Y, true)
	await _wait_frames(3)

	# Leaning, with the knob and with the keys.
	tool.select([berry.id])
	await _wait_frames(14)
	var handles: PieceHandles = (main.get("hud") as Hud).get_node("Root/PieceHandles")
	var to_window: Transform2D = get_viewport().get_final_transform()
	_expect(handles.tilt_knob.visible, "there is a knob to lean it")
	var knob: Vector2 = to_window * handles.tilt_knob.get_global_rect().get_center()
	path.clear()
	for i in range(12):
		path.append(knob + Vector2(5.0 * float(i), 0.0))
	var up_before: Vector3 = berry_now.transform.basis.y.normalized()
	await _drag(path)
	var leaned: Vector3 = model.decoration_by_id(berry.id).transform.basis.y.normalized()
	var across: Vector3 = context.picker.spin_root.global_basis.inverse() * context.camera.global_basis.x
	_expect(leaned.dot(across) > up_before.dot(across) + 0.3, "dragging it right leans the berry right (%.0f degrees)" % rad_to_deg(up_before.angle_to(leaned)))
	if folder != "":
		_save_shot(folder, "building_1_lean")
	for i in range(4):
		_send_key(KEY_LEFT, true)
	await get_tree().process_frame
	tool.finish_now()
	_expect(model.decoration_by_id(berry.id).transform.basis.y.normalized().dot(across) < leaned.dot(across) - 0.2, "Ctrl + left leans it back")

	# Taking the macaron away drops the raspberry onto the cake.
	tool.select([macaron.id])
	_send_key(KEY_DELETE, false)
	await get_tree().process_frame
	berry_now = model.decoration_by_id(berry.id)
	_expect(berry_now != null and berry_now.rest_id == 0 and absf(berry_now.transform.origin.y - tier.height) < 0.05, "without the macaron the raspberry lies on the cake (%.2f)" % (berry_now.transform.origin.y - tier.height))
	_expect(model.strokes.is_empty(), "and the piping on it went with it")

	# Choosing, moving, colouring and removing piping.
	context.commands.run(TierCommands.ClearAll.new(model))
	tools.select_tool(&"pipe")
	context.set_tip(Content.tip(&"open_star") if Content.tip(&"open_star").id == &"open_star" else Content.tips()[1])
	context.set_size_index(1)
	context.set_color(Color(1.0, 0.97, 0.92))
	await _wait_frames(3)
	path.clear()
	for i in range(24):
		var a: float = front - 0.25 + 0.5 * float(i) / 23.0
		path.append(_screen_of(context, Vector3(cos(a) * tier.radius, base + tier.height * 0.4, sin(a) * tier.radius)))
	await _drag(path)
	_expect(model.strokes.size() == 1, "a line on the side")
	context.view.flush()
	await _wait_frames(3)
	var line: StrokeData = model.strokes[0]
	tools.select_tool(&"arrange")
	await _wait_frames(2)
	var on_line: Vector2 = _screen_of(context, line.points[line.points.size() / 2] + line.normals[line.points.size() / 2] * line.radius + Vector3(0.0, base, 0.0))
	await _click(on_line)
	_expect(tool.has_piping() and tool.strokes.ids() == [line.id], "a click chooses the piping")
	await _wait_frames(12)
	if folder != "":
		_save_shot(folder, "building_2_piping")
	steps = context.commands.undo_count()
	path.clear()
	for i in range(14):
		path.append(on_line + Vector2(0.0, -4.0 * float(i)))
	await _drag(path)
	await _wait_frames(6)
	var moved: StrokeData = model.stroke_by_id(line.id)
	var middle: int = line.points.size() / 2
	_expect(moved.points[middle].y > line.points[middle].y + 0.1, "dragging moves it up the side (%.2f)" % (moved.points[middle].y - line.points[middle].y))
	var off: float = 0.0
	for p in moved.points:
		off = maxf(off, absf(Vector2(p.x, p.z).length() - tier.radius))
	_expect(off < 0.03, "it still lies on the frosting (%.3f off)" % off)
	_expect(context.commands.undo_count() == steps + 1, "as one undo step")
	context.set_color(Color(0.9, 0.4, 0.5))
	tool.finish_now()
	_expect(model.stroke_by_id(line.id).color.is_equal_approx(Color(0.9, 0.4, 0.5)), "picking a colour recolours it")
	await _wait_frames(4)
	if folder != "":
		_save_shot(folder, "building_3_recoloured")
	_send_key(KEY_Z, true)
	_send_key(KEY_Z, true)
	await _wait_frames(2)
	_expect(model.stroke_by_id(line.id) == line and context.view.view_for(tier.id).strokes.has_stroke(line.id), "undo brings the old line back at once")
	_send_key(KEY_Y, true)
	_send_key(KEY_Y, true)
	await _wait_frames(2)
	tool.select_strokes([line.id])
	_send_key(KEY_D, true)
	await _wait_frames(4)
	_expect(model.strokes.size() == 2 and tool.strokes.ids() == [model.strokes[1].id], "Ctrl+D copies it")
	_send_key(KEY_DELETE, false)
	await get_tree().process_frame
	_expect(model.strokes.size() == 1 and not tool.has_selection(), "Delete removes the copy")

	# A cluster in one drag, that can be taken as one.
	tools.select_tool(&"decorate")
	context.set_decoration(Content.decoration(&"garden_roses"))
	await _wait_frames(6)
	if folder != "":
		_save_shot(folder, "building_4_shelf")
	path.clear()
	for i in range(30):
		var a: float = front - 0.7 + 1.4 * float(i) / 29.0
		path.append(_screen_of(context, Vector3(cos(a) * tier.radius * 0.65, base + tier.height, sin(a) * tier.radius * 0.65)))
	steps = context.commands.undo_count()
	await _drag(path)
	await _wait_frames(20)
	var kinds: Dictionary = {}
	var resting: int = 0
	var sets: Dictionary = {}
	for piece in model.decorations:
		kinds[piece.def_id] = true
		sets[piece.set_id] = true
		resting += int(piece.rest_id != 0)
	_expect(model.decorations.size() > 15 and kinds.size() >= 4, "one drag lays %d pieces of %d kinds" % [model.decorations.size(), kinds.size()])
	_expect(resting >= 3, "%d of them rest on others" % resting)
	_expect(context.commands.undo_count() == steps + 1 and sets.size() == 1, "one undo step and one set")
	if folder != "":
		_save_shot(folder, "building_5_cluster")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decorations.is_empty(), "undo takes the whole cluster off")
	context.set_guide(PipingGuides.Mode.GUIDED)


func _input_test_arrange(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var tool: ArrangeTool = tools.tools[&"arrange"]
	var placing: DecorationTool = tools.tools[&"decorate"]
	context.turntable.stop()
	context.commands.run(TierCommands.ClearAll.new(model))
	var tier: TierData = model.tiers[model.tiers.size() - 1]
	var front: float = _front_angle(context)
	var top := Vector3(cos(front), 0.0, sin(front)) * tier.radius * 0.45 + Vector3(0.0, tier.height, 0.0)
	context.set_color(Color(0.95, 0.6, 0.7))
	placing.place_one(Content.decoration(&"fondant_heart"), tier.id, top, Vector3.UP)
	var id: int = model.decorations[0].id
	_send_key(KEY_M, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"arrange", "M selects the arrange tool")
	# (The camera may still be gliding from the tier test; on a slow computer
	# it takes a while to come to rest.)
	await _wait_frames(90)
	var start: Vector2 = _piece_on_screen(context, model.decorations[0])
	await _click(start)
	_expect(tool.selection().size() == 1, "a click chooses the heart")
	_expect(model.decorations[0].transform.origin.distance_to(top) < 0.05, "choosing does not move it")
	var steps: int = context.commands.undo_count()
	var path: Array[Vector2] = []
	var goal: Vector2 = _front_of(context, tier, 0.5, 0.15)
	for i in range(20):
		path.append(start.lerp(goal, float(i) / 19.0))
	await _drag(path)
	var moved: DecorationData = model.decoration_by_id(id)
	_expect(context.commands.undo_count() == steps + 1, "one drag is one undo step")
	_expect(absf(moved.transform.origin.y - tier.height * 0.5) < 0.12 and absf(Vector2(moved.transform.origin.x, moved.transform.origin.z).length() - tier.radius) < 0.03, "it slid over the edge onto the side (%s)" % moved.transform.origin)
	_expect(moved.transform.basis.z.normalized().y > 0.9 or moved.transform.basis.orthonormalized().y.y < 0.1, "it lies flat against the side")
	_expect(moved.transform.basis.z.normalized().y > 0.9, "with its lobes up (%.2f)" % moved.transform.basis.z.normalized().y)
	await _wait_frames(16)
	# The knobs.
	var handles: PieceHandles = (main.get("hud") as Hud).get_node("Root/PieceHandles")
	var to_window: Transform2D = get_viewport().get_final_transform()
	_expect(handles.visible and handles.turn_knob.visible, "the ring shows round the chosen piece")
	var middle: Vector2 = to_window * (tool.screen_bounds()["center"] as Vector2)
	var knob: Vector2 = to_window * (handles.turn_knob.get_global_rect().get_center())
	path.clear()
	for i in range(16):
		path.append(middle + (knob - middle).rotated(PI * 0.5 * float(i) / 15.0))
	var up_before: Vector3 = moved.transform.basis.z.normalized()
	await _drag(path)
	moved = model.decoration_by_id(id)
	var turned: float = up_before.angle_to(moved.transform.basis.z.normalized())
	_expect(absf(turned - PI * 0.5) < 0.15, "the turn knob turns it a quarter (%.0f degrees)" % rad_to_deg(turned))
	_expect(context.commands.undo_count() == steps + 2, "as one undo step")
	await _wait_frames(3)
	knob = to_window * (handles.size_knob.get_global_rect().get_center())
	var size: float = PieceMoves.size_of(moved)
	path.clear()
	for i in range(12):
		path.append(middle + (knob - middle) * (1.0 + 0.5 * float(i) / 11.0))
	await _drag(path)
	moved = model.decoration_by_id(id)
	_expect(absf(PieceMoves.size_of(moved) / size - 1.5) < 0.1, "the size knob makes it half as big again (%.2f)" % (PieceMoves.size_of(moved) / size))
	# Colour, then keys gathered into one step.
	context.set_color(Color(0.5, 0.7, 0.95))
	_send_key(KEY_COMMA, false)
	_send_key(KEY_COMMA, false)
	await get_tree().process_frame
	_expect(context.commands.undo_count() == steps + 3, "small changes wait to be one step")
	tool.finish_now()
	_expect(context.commands.undo_count() == steps + 4 and model.decoration_by_id(id).color.is_equal_approx(Color(0.5, 0.7, 0.95)), "then the colour is kept")
	for i in range(4):
		_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decoration_by_id(id).transform.origin.distance_to(top) < 0.05, "undo goes all the way back")
	for i in range(4):
		_send_key(KEY_Y, true)
	await get_tree().process_frame
	_expect(absf(model.decoration_by_id(id).transform.origin.y - moved.transform.origin.y) < 0.001, "and redo forward again")
	# Copy and remove.
	tool.select([id])
	_send_key(KEY_D, true)
	await get_tree().process_frame
	_expect(model.decorations.size() == 2, "Ctrl+D makes a copy")
	if model.decorations.size() == 2:
		var apart: float = model.decorations[0].transform.origin.distance_to(model.decorations[1].transform.origin)
		_expect(apart > 0.08 and apart < 0.8 and tool.selection()[0].id == model.decorations[1].id, "beside the first, and chosen (%.2f apart)" % apart)
	_send_key(KEY_DELETE, false)
	await get_tree().process_frame
	_expect(model.decorations.size() == 1 and not tool.has_selection(), "Delete takes the copy off")
	# A string of pearls is one set.
	tools.select_tool(&"decorate")
	context.set_decoration(Content.decoration(&"sugar_pearls"))
	path.clear()
	for i in range(30):
		var a: float = front - 0.4 + float(i) * 0.02
		path.append(_screen_of(context, Vector3(cos(a) * tier.radius * 0.7, model.tier_base_y(tier.id) + tier.height, sin(a) * tier.radius * 0.7)))
	await _drag(path)
	var pearls: int = model.decorations.size() - 1
	_expect(pearls > 3, "a string of pearls (%d)" % pearls)
	tools.select_tool(&"arrange")
	await get_tree().process_frame
	var pearl: Vector2 = _piece_on_screen(context, model.decorations[2])
	await _click(pearl)
	_expect(tool.selection().size() == 1, "a click takes one pearl")
	await _click(pearl)
	_expect(tool.selection().size() == pearls, "a double click takes the string (%d)" % tool.selection().size())
	var heights: float = 0.0
	path.clear()
	for i in range(12):
		path.append(pearl + Vector2(0.0, -4.0 * float(i)))
	await _drag(path)
	for piece in tool.selection():
		heights = maxf(heights, absf(piece.transform.origin.y - tier.height))
	_expect(heights < 0.05, "the string moved together and still lies on the top (%.3f)" % heights)
	# A group too big to follow piece by piece still ends up on the surface.
	var spray: Array[DecorationData] = []
	for i in range(90):
		var piece := DecorationData.new()
		piece.id = model.new_id()
		piece.def_id = &"rainbow_sprinkles"
		piece.tier_id = tier.id
		piece.transform.origin = Vector3(cos(front), 0.0, sin(front)) * tier.radius * 0.5 + Vector3(float(i % 10) * 0.02 - 0.1, tier.height, float(i / 10) * 0.02 - 0.1)
		spray.append(piece)
	context.commands.run(AddDecorationsCommand.new(spray, "Sprinkles"))
	var ids: Array = spray.map(func(piece: DecorationData) -> int: return piece.id)
	tool.select(ids)
	var at: Vector2 = _piece_on_screen(context, spray[45])
	var was: Vector3 = spray[45].transform.origin
	await get_tree().process_frame
	path.clear()
	for i in range(14):
		path.append(at + Vector2(6.0 * float(i), 0.0))
	await _drag(path)
	heights = 0.0
	for id_now: int in ids:
		heights = maxf(heights, absf(model.decoration_by_id(id_now).transform.origin.y - tier.height))
	_expect(model.decoration_by_id(ids[45]).transform.origin.distance_to(was) > 0.1 and heights < 0.06, "ninety sprinkles move together and land on the top (%.3f off)" % heights)
	await _drag([pearl + Vector2(0.0, -300.0)] as Array[Vector2])
	_send_key(KEY_B, false)
	await get_tree().process_frame
	_expect(not tool.has_selection(), "leaving the tool lets go")


## Decorations through real mouse and keyboard input: a click places a
## cherry, a sprinkle drag is one undo step, a drag along the rim pours a
## drip, and a candle is refused on the side of a tier.
func _input_test_decorations(context: EditorContext) -> void:
	var model: CakeModel = context.model
	context.turntable.stop()
	_send_key(KEY_V, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"decorate", "V selects the decorations tool")
	var tier: TierData = model.tiers[0]
	var front: float = _front_angle(context)
	var on_top: Callable = func(r: float, offset: float) -> Vector2:
		var a: float = front + offset
		return _screen_of(context, Vector3(cos(a) * r, model.tier_base_y(tier.id) + tier.height, sin(a) * r))

	context.set_decoration(Content.decoration(&"cherry"))
	var before: int = model.decorations.size()
	await _click(on_top.call(tier.radius * 0.5, 0.0))
	_expect(model.decorations.size() == before + 1, "a click places a cherry")
	if model.decorations.size() == before + 1:
		var cherry: DecorationData = model.decorations[model.decorations.size() - 1]
		_expect(cherry.tier_id == tier.id and absf(cherry.transform.origin.y - tier.height) < 0.05, "the cherry sits on top of the tier (y %.3f)" % cherry.transform.origin.y)
		_expect(cherry.color.is_equal_approx((Content.decoration(&"cherry") as DecorationDefinition).colors[0]), "a cherry keeps its own red")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decorations.size() == before, "undo takes the cherry off")
	_send_key(KEY_Y, true)
	await get_tree().process_frame

	context.set_decoration(Content.decoration(&"rainbow_sprinkles"))
	before = model.decorations.size()
	var path: Array[Vector2] = []
	for i in range(40):
		path.append(on_top.call(tier.radius * 0.45, -0.4 + float(i) * 0.02))
	await _drag(path)
	var sprayed: int = model.decorations.size() - before
	_expect(sprayed > 10, "a drag sprinkles lots of sprinkles (%d)" % sprayed)
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decorations.size() == before, "one undo takes the whole sprinkle drag back")

	context.set_decoration(Content.decoration(&"ganache_drip"))
	before = model.decorations.size()
	var rim: Array[Vector2] = []
	for i in range(30):
		rim.append(on_top.call(tier.radius - 0.06, -0.45 + float(i) * 0.03))
	await _drag(rim)
	_expect(model.decorations.size() == before + 1, "a drag along the rim pours one drip")
	if model.decorations.size() == before + 1:
		var drip: DecorationData = model.decorations[model.decorations.size() - 1]
		var span: Vector2 = DripBuilder.span(drip.path)
		_expect(span.y - span.x > 0.5, "the drip covers the dragged stretch of rim (%.2f rad)" % (span.y - span.x))
	_send_key(KEY_Z, true)
	await get_tree().process_frame

	context.set_decoration(Content.decoration(&"candle"))
	before = model.decorations.size()
	var side: Vector2 = _front_of(context, tier, 0.5)
	await _click(side)
	_expect(model.decorations.size() == before, "a candle is not placed on the side of a tier")
	_send_key(KEY_B, false)
	await get_tree().process_frame


## E2 through real input: a click wraps a ribbon round a tier, the dust
## brush dusts the side in one undo step, the palette's Metallic tab gives a
## shiny colour, and a two-tone bag pipes a striped line.
func _input_test_e2(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	var to_window: Transform2D = get_viewport().get_final_transform()
	context.turntable.stop()
	# Ribbon: V, pick the satin ribbon, click the side.
	_send_key(KEY_V, false)
	await get_tree().process_frame
	context.set_decoration(Content.decoration(&"satin_ribbon"))
	var before: int = model.decorations.size()
	await _click(_front_of(context, tier, 0.5))
	_expect(model.decorations.size() == before + 1, "a click on the side wraps a ribbon")
	if model.decorations.size() == before + 1:
		var ribbon: DecorationData = model.decorations[model.decorations.size() - 1]
		var span: Vector2 = DripBuilder.span(ribbon.path)
		_expect(span.y - span.x >= TAU - 0.01, "a click wraps it all the way round (%.2f rad)" % (span.y - span.x))
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.decorations.size() == before, "undo takes the ribbon off")
	# Palette: the Metallic tab, then its first swatch (gold).
	var hud: Hud = main.get("hud")
	var palette: PalettePanel = hud.get_node("Root/Palette")
	var metallic: Button = palette.get("_tabs")[&"metallic"]
	await _click(to_window * metallic.get_global_rect().get_center())
	await get_tree().process_frame
	var gold: SwatchButton = (palette.get("_grids")[&"metallic"] as GridContainer).get_child(0)
	await _click(to_window * gold.get_global_rect().get_center())
	_expect(context.shine > 0.9, "a metallic swatch picks a shiny colour (shine %.2f)" % context.shine)
	# Dust: L, then brush across the front of the tier.
	_send_key(KEY_L, false)
	await get_tree().process_frame
	_expect(context.tool_id == &"dust", "L picks up the dust brush")
	var undo_before: int = context.commands.undo_count()
	var path: Array[Vector2] = []
	for i in range(40):
		path.append(_front_of(context, tier, 0.55, -0.35 + float(i) * 0.018))
	await _drag(path)
	_expect(model.tier_by_id(tier.id).has_shimmer(), "brushing dusts the tier")
	_expect(context.commands.undo_count() == undo_before + 1, "one brush stroke is one undo step")
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(not model.tier_by_id(tier.id).has_shimmer(), "undo brushes the dust away")
	# Two-tone bag: switch it on, pipe a line, the stroke keeps the stripe.
	_send_key(KEY_B, false)
	await get_tree().process_frame
	context.set_color((Content.palette(&"frosting") as SwatchPalette).colors[3])
	context.set_two_tone(true)
	context.set_color_slot(0)
	var strokes: int = model.strokes.size()
	var line: Array[Vector2] = []
	for i in range(30):
		line.append(_front_of(context, tier, 0.3, -0.3 + float(i) * 0.02))
	await _drag(line)
	_expect(model.strokes.size() == strokes + 1 and model.strokes[model.strokes.size() - 1].stripe.a > 0.0, "a two-tone bag pipes a striped line")
	context.set_two_tone(false)


## Techniques: choosing one, guided piping, a full ring from one click.
## Swags, waves and repeats, with the bar above the shelf.
func _input_test_swags(context: EditorContext, tier: TierData, to_window: Transform2D) -> void:
	var model: CakeModel = context.model
	var bar: RouteBar = (main.get("hud") as Hud).get_node("Root/RouteBar")
	_expect(bar.is_visible_in_tree(), "the line bar is there while piping")
	await _click(to_window * (bar.get("_courses") as Array)[1].get_global_rect().get_center())
	_expect(context.route.course == PipingGuides.Course.SWAGS, "clicking swags picks them")
	_send_key(KEY_EQUAL, false)
	await _wait_frames(2)
	_expect(context.route.count == 9, "= makes it nine (%d)" % context.route.count)
	context.set_route_count(8)
	context.set_guide(PipingGuides.Mode.RING)
	var before: int = model.strokes.size()
	await _click(_front_of(context, tier, 0.8))
	for i in range(600):
		await get_tree().process_frame
		if model.strokes.size() > before:
			break
	_expect(model.strokes.size() == before + 1, "one click pipes all the swags")
	if model.strokes.size() > before:
		var low: float = INF
		var high: float = -INF
		for p in model.strokes[model.strokes.size() - 1].points:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		_expect(high - low > 0.08, "and they really hang (%.2f)" % (high - low))
	_send_key(KEY_Z, true)
	await _wait_frames(2)
	context.set_guide(PipingGuides.Mode.GUIDED)
	var path: Array[Vector2] = []
	for i in range(20):
		path.append(_front_of(context, tier, 0.7, -0.3 + float(i) * 0.03))
	await _drag(path)
	_expect(model.strokes.size() == before + 1, "a swag by hand is one stroke")
	_send_key(KEY_Z, true)
	context.set_course(PipingGuides.Course.STRAIGHT)
	context.set_guide(PipingGuides.Mode.FREE)
	_send_key(KEY_X, false)
	await _wait_frames(2)
	_expect(context.repeat_around, "X turns repeat on")
	var undo_before: int = context.commands.undo_count()
	path.clear()
	for i in range(10):
		path.append(_front_of(context, tier, 0.4 + float(i) * 0.02, -0.1 + float(i) * 0.02))
	await _drag(path)
	_expect(model.strokes.size() == before + 8, "a repeated stroke appears eight times (%d)" % (model.strokes.size() - before))
	_expect(context.commands.undo_count() == undo_before + 1, "and is one step")
	_send_key(KEY_Z, true)
	await _wait_frames(2)
	_expect(model.strokes.size() == before, "undo takes all eight off")
	context.set_repeat_around(false)
	context.set_guide(PipingGuides.Mode.RING)


## The simple shelf, hearts, and the walk through a first cake, all by mouse.
func _input_test_looks(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var hud: Hud = main.get("hud")
	var tools: ToolController = main.get("tools")
	var shelf: LookShelf = hud.looks_shelf()
	var to_window: Transform2D = get_viewport().get_final_transform()
	context.turntable.stop()
	context.favourites.looks.clear()
	context.favourites.recent_looks.clear()
	context.favourites.pieces.clear()
	context.favourites.recent_pieces.clear()
	tools.select_tool(&"pipe")
	hud.show_all_tips(true)
	await _wait_frames(4)
	_expect(await _press_button("Simple") and shelf.is_visible_in_tree(), "Simple opens the ready-made shelf")
	await get_tree().create_timer(0.4).timeout
	_expect(await _press_button("Borders"), "the Borders tab opens")
	await _click(to_window * shelf.card_of(&"rope").get_global_rect().get_center())
	_expect(context.tip.id == &"open_star" and context.technique.id == &"rope", "one click on Rope sets tip and technique")
	_send_key(KEY_TAB, false)
	await _wait_frames(2)
	_expect(context.technique.id == &"reverse_shell", "Tab goes to the next look (%s)" % context.technique_id())
	_expect(not (hud.get("_route_bar") as Control).visible, "no line bar for a plain border")
	_expect(await _press_button("Swags & frills"), "the swags tab opens")
	await _click(to_window * shelf.card_of(&"garland_swags").get_global_rect().get_center())
	_expect(context.route.course == PipingGuides.Course.SWAGS and (hud.get("_route_bar") as Control).visible, "swags bring their line bar")
	# A heart does not choose the card.
	var rose_before: StringName = context.technique.id
	_expect(await _press_button("Flowers & leaves"), "the flowers tab opens")
	var rose: TipCard = shelf.card_of(&"rose")
	await _click(to_window * (rose.global_position + rose.heart_rect().get_center()))
	_expect(context.favourites.likes_look(Content.look(&"rose")) and context.technique.id == rose_before, "a heart keeps the rose without choosing it")
	_expect(await _press_button("Favourites"), "the Favourites tab opens")
	var shown: Array[TipCard] = shelf.call("_shown")
	_expect(shown.size() == 1, "the rose is there")
	await _click(to_window * shown[0].get_global_rect().get_center())
	_expect(context.technique.id == &"rose", "and can be picked")
	_expect(await _press_button("+") and context.bag_colors == 2, "+ puts a second colour in the bag")
	_expect(await _press_button("\u2212") and context.bag_colors == 1, "and - takes it out")
	_expect(await _press_button("All tips") and not shelf.visible, "All tips opens the full shelf")
	await get_tree().create_timer(0.4).timeout
	context.set_tip(Content.tip(&"french_star"))
	context.set_technique(Content.technique(&"heart"))
	await _wait_frames(4)
	await _click(to_window * (hud.find_child("Keep", true, false) as Control).get_global_rect().get_center())
	_expect(context.favourites.looks.size() == 2, "your own mix can be kept")
	tools.select_tool(&"decorate")
	await get_tree().create_timer(0.4).timeout
	var deco: Shelves.DecorationShelf = (hud.get("_shelves") as Dictionary)[&"decorate"]
	context.set_decoration(Content.decoration(&"strawberry"))
	await _wait_frames(3)
	var berry: TipCard = (deco.get("_cards") as Dictionary)[&"strawberry"]
	await _click(to_window * (berry.global_position + berry.heart_rect().get_center()))
	_expect(context.favourites.likes_piece(&"strawberry"), "decorations have hearts too")

	# The walk: started from the help card, done by hand. (Something is on the
	# cake, so a fresh one has to come first.)
	tools.select_tool(&"pipe")
	context.set_guide(PipingGuides.Mode.FREE)
	await _click(_front_of(context, model.tiers[0], 0.5))
	await _wait_frames(4)
	_expect(not model.is_bare(), "a cake with a dot on it")
	hud.toggle_help()
	await get_tree().create_timer(0.4).timeout
	_expect(await _press_button("Show me a first cake"), "the help card offers a first cake")
	for i in range(240):
		await get_tree().process_frame
		if hud.first_cake.is_running():
			break
	await get_tree().create_timer(0.8).timeout
	var walk: FirstCake = hud.first_cake
	_expect(walk.is_running() and walk.step == FirstCake.Step.LOOK and model.is_bare(), "it starts on a fresh cake")
	context.camera.orbit(Vector2(-160.0, 0.0))
	await _until_step(walk, FirstCake.Step.COAT)
	context.camera.orbit(Vector2(160.0, 0.0))
	await _click(to_window * hud.tool_button(&"coat").get_global_rect().get_center())
	await get_tree().create_timer(0.8).timeout
	var tier: TierData = model.tiers[0]
	context.set_color(Color("f3b6c3"))
	await _click(_front_of(context, tier, 0.6))
	await _until_step(walk, FirstCake.Step.BORDER)
	await _click(to_window * hud.tool_button(&"pipe").get_global_rect().get_center())
	await get_tree().create_timer(0.4).timeout
	_expect(context.technique.id == &"shell" and shelf.visible, "a shell border is ready in the bag")
	_expect(not context.color.is_equal_approx(tier.coat_color), "in a colour that shows on the cake")
	var path: Array[Vector2] = []
	for i in range(24):
		path.append(_front_of(context, tier, 0.1, -0.3 + float(i) * 0.025))
	await _drag(path)
	await _until_step(walk, FirstCake.Step.RING)
	_expect(await _press_button("Full ring") and context.guide == PipingGuides.Mode.RING, "the Full ring button")
	await _click(_front_of(context, tier, 0.93))
	await _until_step(walk, FirstCake.Step.DECORATE)
	await _click(to_window * hud.tool_button(&"decorate").get_global_rect().get_center())
	await get_tree().create_timer(0.4).timeout
	await _click(_screen_of(context, Vector3(0.0, tier.height, 0.0)))
	await _until_step(walk, FirstCake.Step.PHOTO)
	await _click(to_window * hud.photo_button().get_global_rect().get_center())
	await get_tree().create_timer(0.8).timeout
	var photo: PhotoMode = main.get("photo_mode")
	_expect(photo.is_open(), "the camera button opens photo mode")
	await _click(to_window * (photo.find_child("Shutter", true, false) as Control).get_global_rect().get_center())
	await get_tree().create_timer(1.6).timeout
	_expect(walk.step == FirstCake.Step.PHOTO, "the walk waits while the photo is looked at")
	photo.close()
	await _until_step(walk, FirstCake.Step.DONE)
	await get_tree().create_timer(0.4).timeout
	if args.has("shots"):
		_save_shot(args["shots"], "first_done")
	_expect(await _press_button("Lovely!"), "the last card closes")
	await get_tree().create_timer(0.4).timeout
	_expect(not walk.is_running(), "and is gone")
	# Later parts know the full shelf.
	hud.show_all_tips(true)
	context.set_guide(PipingGuides.Mode.GUIDED)
	tools.select_tool(&"pipe")


func _until_step(walk: FirstCake, step: int) -> void:
	var start: int = Time.get_ticks_msec()
	while walk.step != step and Time.get_ticks_msec() - start < 9000:
		await get_tree().process_frame
	_expect(walk.step == step, "the walk goes on to step %d (%d)" % [step, walk.step])
	await get_tree().create_timer(0.3).timeout


func _input_test_techniques(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[model.tiers.size() - 1]
	var to_window: Transform2D = get_viewport().get_final_transform()
	context.turntable.stop()
	_send_key(KEY_B, false)
	await get_tree().process_frame
	context.set_tip(Content.tip(&"open_star"))
	context.set_technique(Content.technique(&"line"))
	_send_key(KEY_Q, false)
	await get_tree().process_frame
	_expect(context.technique.id == &"bead", "Q goes to the next technique (%s)" % context.technique_id())
	var hud: Hud = main.get("hud")
	var shelf: Shelves.PipeShelf = (hud.get("_shelves") as Dictionary)[&"pipe"]
	var card: TipCard = (shelf.get("_technique_cards") as Dictionary)[&"shell"]
	_expect(card.is_visible_in_tree(), "the shell technique is on the shelf")
	await _click(to_window * card.get_global_rect().get_center())
	_expect(context.technique.id == &"shell", "clicking its card picks it")
	var dial: Control = hud.get_node("Root/TurntableDial")
	_expect(not (hud.get("_shelf_panel") as Control).get_global_rect().intersects(dial.get_global_rect()), "the shelf leaves room for the turntable ring")
	context.set_tip(Content.tip(&"round"))
	_expect(context.technique.id == &"shell", "a tip that can do it keeps the technique")
	context.set_tip(Content.tip(&"leaf"))
	_expect(context.technique.id == &"leaf", "a tip that cannot brings its own")
	context.set_tip(Content.tip(&"open_star"))
	context.set_technique(Content.technique(&"shell"))
	context.set_size_index(0)
	# Guided: a wobbly line near the top edge comes out level.
	context.set_guide(PipingGuides.Mode.GUIDED)
	var goal: PipingGuides.Line = PipingGuides.lines_for(tier, context.recipe(), context.size, context.spacing)[1]
	var path: Array[Vector2] = []
	for i in range(30):
		path.append(_front_of(context, tier, (goal.height + sin(float(i) * 0.7) * 0.02) / tier.height, -0.3 + float(i) * 0.02))
	var before: int = model.strokes.size()
	await _drag(path)
	_expect(model.strokes.size() == before + 1, "a guided line is one stroke")
	if model.strokes.size() > before:
		var stroke: StrokeData = model.strokes[model.strokes.size() - 1]
		var low: float = INF
		var high: float = -INF
		for p in stroke.points:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		_expect(high - low < 0.002, "guided piping holds the edge (height varies %.4f)" % (high - low))
		_expect(stroke.technique_id == &"shell" and stroke.tip_id == &"open_star", "the stroke remembers tip and technique")
	# Full ring: one click, the whole circle, one undo.
	context.set_guide(PipingGuides.Mode.RING)
	before = model.strokes.size()
	var undo_before: int = context.commands.undo_count()
	await _click(_front_of(context, tier, 0.45))
	_expect(model.strokes.size() == before, "the ring is piped, not just dropped in")
	for i in range(600):
		await get_tree().process_frame
		if model.strokes.size() > before:
			break
	_expect(model.strokes.size() == before + 1 and context.commands.undo_count() == undo_before + 1, "one click makes one ring")
	if model.strokes.size() > before:
		var ring: StrokeData = model.strokes[model.strokes.size() - 1]
		_expect(ring.length() > TAU * tier.radius * 0.93, "it goes all the way round (%.1f of %.1f)" % [ring.length(), TAU * tier.radius])
	_send_key(KEY_Z, true)
	await get_tree().process_frame
	_expect(model.strokes.size() == before, "undo takes the whole ring off")
	# Undo half way through a ring takes off that ring, nothing else.
	await _click(_front_of(context, tier, 0.45))
	await _wait_frames(8)
	_send_key(KEY_Z, true)
	await _wait_frames(4)
	_expect(model.strokes.size() == before, "undo during a ring takes off just that ring")
	await _input_test_swags(context, tier, to_window)
	# Three colours in the bag.
	context.set_bag_colors(3)
	await _click(_front_of(context, tier, 0.45))
	for i in range(600):
		await get_tree().process_frame
		if model.strokes.size() > before:
			break
	_expect(model.strokes[model.strokes.size() - 1].stripe2.a > 0.0, "a three-colour bag pipes three colours")
	context.set_bag_colors(1)
	context.set_guide(PipingGuides.Mode.GUIDED)


## Juice caught mid-air: a sugar puff where a coat lands, the sparkle of a
## silky-smooth coat, glitter falling off the dust brush, and a cherry
## mid-pop. Saves its own pictures (`--shots=<folder>`).
func _fx_shots(context: EditorContext) -> void:
	var folder: String = args.get("shots", OS.get_user_data_dir())
	DirAccess.make_dir_recursive_absolute(folder)
	var juice: Juice = main.get_node("Juice")
	var tools: ToolController = main.get("tools")
	tools.set_enabled(false)
	(main.get("hud") as Hud).set_interface_visible(false)
	var camera: OrbitCamera = context.camera
	camera.yaw_goal = 0.6
	camera.pitch_goal = 0.3
	camera.distance_goal = 4.2
	await get_tree().create_timer(1.2).timeout
	var tier: TierData = context.model.tiers[0]
	var front: float = _front_angle(context)
	var spot: Vector3 = context.picker.to_world(Vector3(cos(front) * tier.radius, tier.height * 0.6, sin(front) * tier.radius))
	juice.puff(spot, Color(0.98, 0.86, 0.87).lightened(0.35))
	await get_tree().create_timer(0.16).timeout
	_save_shot(folder, "fx_puff")
	await get_tree().create_timer(1.2).timeout
	juice.sparkle(spot + Vector3(0.0, 0.2, 0.0), Color(1.0, 0.98, 0.94))
	await get_tree().create_timer(0.25).timeout
	_save_shot(folder, "fx_sparkle")
	await get_tree().create_timer(1.0).timeout
	context.set_color(Color(1.0, 0.8, 0.42), 1.0)
	var dust: DustTool = tools.tools[&"dust"]
	for i in range(30):
		var a: float = front - 0.3 + float(i) * 0.02
		dust.dusting.emit(context.picker.to_world(Vector3(cos(a) * tier.radius, tier.height * 0.5, sin(a) * tier.radius)))
		await get_tree().process_frame
	_save_shot(folder, "fx_dust_trail")
	var deco: DecorationTool = tools.tools[&"decorate"]
	context.set_color(Color(1.0, 0.97, 0.92))
	deco.place_one(Content.decoration(&"sugar_bunny"), tier.id, Vector3(cos(front) * 0.5, tier.height, sin(front) * 0.5), Vector3.UP)
	await get_tree().create_timer(0.05).timeout
	_save_shot(folder, "fx_pop")


func _save_shot(folder: String, shot_name: String) -> void:
	var path: String = folder.path_join(shot_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	var camera: Camera3D = get_viewport().get_camera_3d()
	print("SHOT ", path, "  camera ", camera.global_position.snappedf(0.01) if camera != null else Vector3.ZERO)


## The sound panel: the speaker button opens it, a slider changes the
## Effects bus at once.
func _input_test_sound(_context: EditorContext) -> void:
	var to_window: Transform2D = get_viewport().get_final_transform()
	var hud: Hud = main.get("hud")
	var sound_button: Control = null
	for node in hud.get_node("Root/TopBar").find_children("*", "IconButton", true, false):
		if (node as IconButton).icon_id == &"settings":
			sound_button = node
	_expect(sound_button != null, "the top bar has a sound button")
	for i in range(10):
		await get_tree().process_frame
	if sound_button == null:
		return
	await _click(to_window * sound_button.get_global_rect().get_center())
	var panel: Control = hud.get_node("Root/Settings")
	_expect(panel.visible, "the sound button opens the volume panel")
	var slider: HSlider = panel.find_child("Effects", true, false)
	var before: float = Settings.effects
	slider.value = 0.25
	var bus: int = AudioServer.get_bus_index(AudioManager.BUS_EFFECTS)
	_expect(absf(db_to_linear(AudioServer.get_bus_volume_db(bus)) - 0.25) < 0.01, "the Effects slider sets the Effects volume")
	slider.value = before
	await _click(to_window * sound_button.get_global_rect().get_center())
	_expect(not panel.visible, "clicking again closes it")


## Very fast hand movements, with several mouse events per frame like a real
## mouse. Prints how closely the piping follows the hand, how many pieces the
## line broke into and what it cost per frame.
func _fast_strokes(context: EditorContext) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	var front: float = _front_angle(context)
	for frames: int in [24, 10, 5, 3]:
		var wanted := PackedVector3Array()
		var screen: Array[Vector2] = []
		var events: int = frames * 16
		for i in range(events + 1):
			var t: float = float(i) / float(events)
			var a: float = front - 0.95 + 1.9 * t
			var p := Vector3(cos(a) * tier.radius, tier.height * (0.5 + 0.22 * sin(t * TAU * 2.0)), sin(a) * tier.radius)
			wanted.append(p)
			screen.append(_screen_of(context, p))
		var before: int = model.strokes.size()
		_send_motion(screen[0], Vector2.ZERO, 0)
		await get_tree().process_frame
		_send_button(screen[0], true)
		await get_tree().process_frame
		for f in range(frames):
			for k in range(16):
				var i: int = f * 16 + k + 1
				_send_motion(screen[i], screen[i] - screen[i - 1], MOUSE_BUTTON_MASK_LEFT)
			await get_tree().process_frame
		_send_button(screen[events], false)
		await get_tree().process_frame
		await get_tree().process_frame
		var pieces: int = model.strokes.size() - before
		var worst: float = 0.0
		var total: float = 0.0
		var sunk: float = 0.0
		for p in wanted:
			var best: float = 1e9
			for s in range(before, model.strokes.size()):
				var points: PackedVector3Array = model.strokes[s].points
				for j in range(points.size() - 1):
					best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, points[j], points[j + 1])))
			worst = maxf(worst, best)
			total += best
		for s in range(before, model.strokes.size()):
			var points: PackedVector3Array = model.strokes[s].points
			for j in range(points.size() - 1):
				var mid: Vector3 = (points[j] + points[j + 1]) * 0.5
				sunk = maxf(sunk, tier.radius - Vector2(mid.x, mid.z).length())
		print("FAST %2d frames: %d stroke(s), off the path avg %.1f mm, worst %.1f mm; sunk into the cake %.1f mm" % [frames, pieces, total / float(wanted.size()) * 100.0, worst * 100.0, sunk * 100.0])
		if frames == 5 and args.has("shots"):
			DirAccess.make_dir_recursive_absolute(args["shots"])
			await get_tree().create_timer(0.4).timeout
			get_viewport().get_texture().get_image().save_png(String(args["shots"]).path_join("fast_stroke.png"))
		while model.strokes.size() > before:
			context.commands.undo()
	if args.get("part", "all") == "fast":
		return
	# One very long line: the cake spins fast under a hand that waves up and
	# down, for each kind of tip. Then the button is let go.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	for tip_id: StringName in [&"open_star", &"shell", &"triple_line"]:
		context.set_tip(Content.tip(tip_id))
		var centre: Vector2 = _front_of(context, tier, 0.5)
		_send_motion(centre, Vector2.ZERO, 0)
		await get_tree().process_frame
		_send_button(centre, true)
		var last: Vector2 = centre
		var frame: Array[int] = [0]
		var result: Dictionary = await _measure(context, 9.0, func(t: float) -> void:
			context.turntable.velocity = 5.0
			frame[0] += 1
			var at: Vector2 = centre + Vector2(sin(t * 7.0) * 190.0, cos(t * 9.0) * 45.0)
			_send_motion(at, at - last, MOUSE_BUTTON_MASK_LEFT))
		_send_button(_front_of(context, tier, 0.5), false)
		var after: Dictionary = await _measure(context, 1.5, func(_t: float) -> void: pass)
		context.turntable.stop()
		var length: float = 0.0
		var stroke: StrokeData = model.strokes[model.strokes.size() - 1]
		for j in range(1, stroke.points.size()):
			length += stroke.points[j].distance_to(stroke.points[j - 1])
		print("LONG %-12s %d stroke(s), last %.1f m, %d samples" % [tip_id, model.strokes.size(), length * 0.1, stroke.points.size()])
		print("LONG   piping:    %s" % _describe(result))
		print("LONG   let go:    %s" % _describe(after))
		context.commands.undo()
		var undone: Dictionary = await _measure(context, 0.5, func(_t: float) -> void: pass)
		context.commands.redo()
		var redone: Dictionary = await _measure(context, 1.0, func(_t: float) -> void: pass)
		print("LONG   undo: worst frame %.1f ms, redo: worst frame %.1f ms" % [undone["worst_ms"], redone["worst_ms"]])
		while not model.strokes.is_empty():
			context.commands.undo()


## The models the new standard is judged on, always from the same cameras:
## a hand-frosted tier, strawberries, and the piping bag with a star nozzle,
## each close up and from where you play.
func _proof(context: EditorContext) -> void:
	var folder: String = args.get("shots", OS.get_user_data_dir())
	DirAccess.make_dir_recursive_absolute(folder)
	var model: CakeModel = context.model
	var tools: ToolController = main.get("tools")
	var deco: DecorationTool = tools.tools[&"decorate"]
	var tier: TierData = model.tiers[0]
	var pink := Color(0.97, 0.78, 0.82)
	(main.get("hud") as Hud).set_interface_visible(false)
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, pink, true, 0.45, false))
	tools.set_enabled(false)
	await _proof_shot(context, folder, "cake_play", [0.35, 0.36, 7.2, 0.0])
	await _proof_shot(context, folder, "cake_close", [0.35, 0.5, 2.9, 0.42])
	_add(context, DemoCake.side_ring(model, tier, 0.05, &"open_star", 1, Color(1.0, 0.97, 0.92), 0.0, 0, 1.03))
	await _wait_for_cake(context)
	var front: float = _front_angle(context)
	await _proof_shot(context, folder, "frosting_close", [-0.2, 0.3, 2.9, -0.12])
	seed(4)
	for i in range(7):
		var a: float = front + (float(i) - 3.0) * 0.27
		var r: float = tier.radius - 0.24
		deco.place_one(Content.decoration(&"strawberry"), tier.id, Vector3(cos(a) * r, tier.height, sin(a) * r), Vector3.UP)
	await _proof_shot(context, folder, "strawberry_play", [0.35, 0.36, 7.2, 0.0])
	await _proof_shot(context, folder, "strawberry_close", [0.35, 0.42, 2.7, 0.62])
	while not model.decorations.is_empty():
		context.commands.undo()
	context.set_tip(Content.tip(&"open_star"))
	context.set_size_index(2)
	context.set_color(Color(0.93, 0.56, 0.66))
	tools.set_enabled(true)
	for shot: Array in [["bag_play", [0.35, 0.36, 7.2, 0.0], true], ["bag_close", [0.35, 0.42, 3.2, 0.95], false]]:
		var spot := Vector3(cos(front - 0.1) * 0.7, tier.height, sin(front - 0.1) * 0.7)
		if shot[2]:
			spot = Vector3(cos(front - 0.15) * tier.radius, tier.height * 0.62, sin(front - 0.15) * tier.radius)
		await _proof_shot(context, folder, shot[0], shot[1], spot)
	if context.camera.has_method("toggle_top_view"):
		await _proof_shot(context, folder, "bag_overhead", [0.35, PI * 0.5, 6.0, 0.0], Vector3(cos(front) * 0.8, tier.height, sin(front) * 0.8))


func _proof_shot(context: EditorContext, folder: String, shot_name: String, angle: Array, pointer: Variant = null) -> void:
	var camera: OrbitCamera = context.camera
	camera.yaw = angle[0]
	camera.yaw_goal = angle[0]
	camera.pitch = angle[1]
	camera.pitch_goal = angle[1]
	camera.distance = angle[2]
	camera.distance_goal = angle[2]
	camera.pan = angle[3]
	camera.pan_goal = angle[3]
	await get_tree().create_timer(0.5).timeout
	if pointer != null:
		_send_motion(_screen_of(context, pointer), Vector2.ZERO, 0)
		await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
	print("SHOT ", shot_name)


## Hunts for bright outlines: the same close-up with one effect off at a time,
## cropped to a berry's edge and enlarged.
func _fringe(context: EditorContext) -> void:
	var folder: String = args.get("shots", OS.get_user_data_dir())
	DirAccess.make_dir_recursive_absolute(folder)
	(main.get("hud") as Hud).set_interface_visible(false)
	(main.get("tools") as ToolController).set_enabled(false)
	var tier: TierData = context.model.tiers[0]
	var deco: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	context.commands.run(TierCommands.CoatTier.new(context.model, tier.id, Color(0.97, 0.78, 0.82), true, 0.45, false))
	var front: float = _front_angle(context)
	deco.place_one(Content.decoration(&"strawberry"), tier.id, Vector3(cos(front) * 1.1, tier.height, sin(front) * 1.1), Vector3.UP)
	_add(context, DemoCake.top_ring(context.model, tier, 0.6, &"round", 2, Color(1.0, 0.97, 0.92)))
	var env: Environment = (main.get("lighting") as StudioLighting).environment
	var view: Viewport = get_viewport()
	var probe: ReflectionProbe = (main.get("lighting") as Node).get_node("RoomReflections")
	var steps: Array = [
		["0_all_on", func(_on: bool) -> void: pass],
		["1_no_dof", func(on: bool) -> void: context.camera.attributes = context.camera.dof if on else null],
		["2_no_ssao", func(on: bool) -> void: env.ssao_enabled = on],
		["3_no_glow", func(on: bool) -> void: env.glow_enabled = on],
		["4_no_msaa", func(on: bool) -> void: view.msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_DISABLED],
		["5_no_smaa", func(on: bool) -> void: view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		["6_no_sss", func(on: bool) -> void: RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM if on else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED)],
		["7_no_probe", func(on: bool) -> void: probe.visible = on],
	]
	for step: Array in steps:
		(step[1] as Callable).call(false)
		await _proof_shot(context, folder, step[0], [0.35, 0.42, 2.7, 0.62])
		var image: Image = get_viewport().get_texture().get_image()
		var at: Vector2 = _screen_of(context, Vector3(cos(front) * 1.1, tier.height + 0.17, sin(front) * 1.1))
		var crop: Image = image.get_region(Rect2i(int(at.x) - 150, int(at.y) - 130, 260, 200))
		crop.resize(1040, 800, Image.INTERPOLATE_NEAREST)
		crop.save_png(folder.path_join(String(step[0]) + ".png"))
		(step[1] as Callable).call(true)


## Photographs every model in the game on its own, in the game's own light, and
## lays them out on numbered sheets: --shots=<folder>. One small .jpg each too.
func _catalog(context: EditorContext) -> void:
	var folder: String = args.get("shots", OS.get_user_data_dir())
	DirAccess.make_dir_recursive_absolute(folder)
	(main.get("hud") as Hud).set_interface_visible(false)
	var tools: ToolController = main.get("tools")
	tools.set_enabled(false)
	var deco: DecorationTool = tools.tools[&"decorate"]
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	context.commands.run(TierCommands.CoatTier.new(model, tier.id, Color(0.99, 0.95, 0.88), true, 0.8, false))
	var camera := Camera3D.new()
	camera.fov = 30.0
	main.add_child(camera)
	camera.make_current()
	# --off=sss,probe shows the models without an effect, to find what draws a flaw.
	var off: PackedStringArray = String(args.get("off", "")).split(",", false)
	if off.has("sss"):
		RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED)
	if off.has("probe"):
		((main.get("lighting") as Node).get_node("RoomReflections") as Node3D).visible = false
	var top: Vector3 = context.picker.to_world(Vector3(0.0, tier.height, 0.0))
	var sheets: Dictionary = {}
	var only: PackedStringArray = String(args.get("only", "")).split(",", false)
	var wanted: Callable = func(group: String) -> bool: return only.is_empty() or only.has(group)
	var shoot: Callable = func(group: String, id: String, at: Vector3, reach: float, tilt: float) -> void:
		camera.position = at + Vector3(sin(0.35) * cos(tilt), sin(tilt), cos(0.35) * cos(tilt)) * reach
		camera.look_at(at)
		for i in range(5):
			await get_tree().process_frame
		var image: Image = get_viewport().get_texture().get_image()
		var w: int = image.get_height() * 4 / 3
		image = image.get_region(Rect2i((image.get_width() - w) / 2, 0, w, image.get_height()))
		image.convert(Image.FORMAT_RGB8)
		if group == "borders" or args.get("big", "") == "true":
			var big: Image = image.duplicate()
			big.resize(960, 720, Image.INTERPOLATE_LANCZOS)
			big.save_png(folder.path_join("%s_big.png" % id))
		image.resize(320, 240, Image.INTERPOLATE_LANCZOS)
		image.save_jpg(folder.path_join("%s_%s.jpg" % [group, id]), 0.88)
		if not sheets.has(group):
			sheets[group] = []
		(sheets[group] as Array).append([id, image])
	if wanted.call("borders"):
		await _catalog_borders(context, shoot, top)
	if wanted.call("cake"):
		await shoot.call("cake", "tier", top + Vector3(0.0, -0.5, 0.0), 6.5, 0.4)
		await shoot.call("cake", "stand", top + Vector3(0.0, -1.3, 0.0), 10.0, 0.25)
	for tip in Content.tips() if wanted.call("tips") else []:
		var definition := tip as TipDefinition
		var stroke := StrokeData.new()
		stroke.id = model.new_id()
		stroke.tier_id = tier.id
		stroke.tip_id = definition.id
		stroke.radius = definition.preset_size(1)
		stroke.color = Color(0.97, 0.76, 0.8)
		for i in range(60):
			var t: float = float(i) / 59.0
			stroke.add_sample(Vector3(lerpf(-0.42, 0.42, t), tier.height, 0.08 * sin(t * TAU)), Vector3.UP, 1.0)
		_add(context, stroke)
		# And one click, in front of the line.
		var click := StrokeData.new()
		click.id = model.new_id()
		click.tier_id = tier.id
		click.tip_id = definition.id
		click.radius = stroke.radius
		click.color = stroke.color
		click.forward = Vector3.RIGHT
		click.add_sample(Vector3(-0.08, tier.height, 0.36), Vector3.UP, 1.0)
		_add(context, click)
		await _wait_for_cake(context)
		await shoot.call("tips", String(definition.id), top + Vector3(0.0, 0.0, 0.15), 2.1, 0.75)
		context.commands.undo()
		context.commands.undo()
	context.set_color(Color(0.97, 0.72, 0.78))
	context.decoration_text = "LOVE"
	for item in Content.decorations():
		var def := item as DecorationDefinition
		if not wanted.call(String(def.category)) and not only.has(String(def.id)):
			continue
		var before: int = model.decorations.size()
		var reach: float = clampf(def.radius() * 9.0, 0.8, 4.5)
		var at: Vector3 = top + Vector3(0.0, minf(def.radius() * 0.6, 0.3), 0.0)
		match def.placement:
			DecorationDefinition.Placement.BAND:
				deco.wrap_ribbon(def, tier.id, 0.35, 0.0, TAU)
				reach = 5.5
				at = top + Vector3(0.0, -0.5, 0.0)
			DecorationDefinition.Placement.RIM:
				deco.pour_drip(def, tier.id, 0.0, TAU)
				reach = 5.5
				at = top + Vector3(0.0, -0.4, 0.0)
			DecorationDefinition.Placement.SCATTER:
				for k in range(22):
					var spot: Vector2 = Vector2.from_angle(float(k) * 2.4) * sqrt(float(k) / 22.0) * def.radius() * 6.0
					deco.place_one(def, tier.id, Vector3(spot.x, tier.height, spot.y), Vector3.UP)
				reach = clampf(def.radius() * 24.0, 0.7, 4.0)
			_:
				deco.place_one(def, tier.id, Vector3(0.0, tier.height, 0.0), Vector3.UP)
				# Tall things (candle, wafer roll, lavender) need the camera further back.
				if not def.is_unique():
					var tall: float = def.mesh(0).get_aabb().end.y * def.preset_size(1)
					at.y = top.y + tall * 0.5
					reach = maxf(reach if tall < def.radius() * 4.0 else 0.0, tall * 2.6)
		await shoot.call(String(def.category), String(def.id), at, reach * float(args.get("near", "1")), float(args.get("tilt", "0.6")))
		while model.decorations.size() > before:
			context.commands.undo()
	context.turntable.visible = false
	var places: Array = [
		["counter", Vector3(0.0, 0.0, 0.5), 7.0, 0.5], ["cloth", Vector3(0.0, 0.0, 0.0), 11.0, 0.7],
		["wall_tiles", Vector3(-2.0, 1.5, -5.5), 6.0, 0.1], ["window_and_view", Vector3(0.0, 7.5, -5.5), 22.0, 0.0],
		["window_sill", Vector3(-1.5, 2.8, -5.5), 7.0, 0.2], ["curtain", Vector3(-4.0, 8.0, -5.2), 17.0, 0.0],
		["herb_pot", Vector3(3.0, 3.7, -5.8), 6.0, 0.15], ["shelf", Vector3(10.2, 7.8, -4.9), 11.0, 0.05],
		["storage_jars", Vector3(9.7, 8.3, -4.9), 6.5, 0.1], ["sprinkle_jar", Vector3(-5.4, 1.4, -2.6), 7.5, 0.2],
		["flower_jug", Vector3(-8.2, 3.0, -3.4), 12.0, 0.15], ["mixing_bowl", Vector3(6.2, 0.7, -3.0), 7.5, 0.4],
		["plates", Vector3(5.2, 0.15, 1.6), 6.5, 0.5],
	]
	for place: Array in places if wanted.call("kitchen") else []:
		await shoot.call("kitchen", place[0], place[1], place[2], place[3])
	for group: String in sheets:
		var items: Array = sheets[group]
		var rows: int = ceili(float(items.size()) / 5.0)
		var sheet := Image.create_empty(5 * 326, rows * 246, false, Image.FORMAT_RGB8)
		sheet.fill(Color.WHITE)
		var order := PackedStringArray()
		for i in range(items.size()):
			sheet.blit_rect(items[i][1], Rect2i(0, 0, 320, 240), Vector2i(i % 5 * 326, i / 5 * 246))
			order.append(items[i][0])
		sheet.save_jpg(folder.path_join("sheet_%s.jpg" % group), 0.88)
		print("SHEET %s: %s" % [group, ", ".join(order)])


## A few dressed cakes at play distance and close by: borders are what the
## player sees most, and a tip alone on a plain cake hides how it reads.
func _catalog_borders(context: EditorContext, shoot: Callable, top: Vector3) -> void:
	var model: CakeModel = context.model
	var tier: TierData = model.tiers[0]
	var deco: DecorationTool = (main.get("tools") as ToolController).tools[&"decorate"]
	var pink := Color(0.97, 0.76, 0.8)
	var white := Color(1.0, 0.98, 0.95)
	# [tip, colour, where (0 = base, 1 = top edge, between = up the side), size preset]
	var cakes: Dictionary = {
		"shell_and_ruffle": [["shell", pink, 0.0, 1], ["ruffle", white, 0.5, 1], ["shell", white, 1.0, 1]],
		"stars": [["closed_star", pink, 0.0, 2], ["petal", pink, 0.55, 1], ["open_star", white, 1.0, 1]],
		"flowers": [["grass", Color(0.62, 0.78, 0.5), 0.0, 1], ["basketweave_comb", white, 0.5, 1], ["tulip", pink, 1.0, 1]],
	}
	for id: String in cakes:
		var strokes: int = 0
		for spec: Array in cakes[id]:
			var definition: TipDefinition = Content.tip(StringName(spec[0]))
			var stroke := StrokeData.new()
			stroke.id = model.new_id()
			stroke.tier_id = tier.id
			stroke.tip_id = definition.id
			stroke.radius = definition.preset_size(spec[3])
			stroke.color = spec[1]
			var where: float = spec[2]
			for i in range(181):
				var a: float = TAU * float(i) / 180.0
				var out := Vector3(cos(a), 0.0, sin(a))
				if where >= 1.0:
					stroke.add_sample(out * (tier.radius - 0.13) + Vector3(0.0, tier.height, 0.0), Vector3.UP, 1.0)
				else:
					stroke.add_sample(out * tier.radius + Vector3(0.0, maxf(where * tier.height, stroke.radius * 0.6), 0.0), out, 1.0)
			_add(context, stroke)
			strokes += 1
		await _wait_for_cake(context)
		await shoot.call("borders", id + "_play", top + Vector3(0.0, -0.4, 0.0), 6.5, 0.4)
		await shoot.call("borders", id + "_close", top + Vector3(0.2, -0.35, 1.0), 2.6, 0.45)
		for k in range(strokes):
			context.commands.undo()
	context.set_color(Color(0.45, 0.28, 0.2))
	deco.pour_drip(Content.decoration(&"ganache_drip"), tier.id, 0.0, TAU)
	context.set_color(pink)
	for k in range(5):
		deco.place_one(Content.decoration(&"candle"), tier.id, Vector3(cos(k * TAU / 5.0) * 0.4, tier.height, sin(k * TAU / 5.0) * 0.4), Vector3.UP)
	for k in range(160):
		var spot: Vector2 = Vector2.from_angle(float(k) * 2.4) * sqrt(float(k) / 160.0) * (tier.radius - 0.1)
		deco.place_one(Content.decoration(&"rainbow_sprinkles"), tier.id, Vector3(spot.x, tier.height + 0.03, spot.y), Vector3.UP)
	await _wait_for_cake(context)
	await shoot.call("borders", "party_play", top + Vector3(0.0, -0.3, 0.0), 6.5, 0.4)
	await shoot.call("borders", "party_close", top + Vector3(0.2, -0.15, 0.9), 2.6, 0.45)
	while not model.decorations.is_empty():
		context.commands.undo()


## Saves the start screen without its dots as the picture the engine shows first.
func _draw_start_picture() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(1920, 1080)
	stage.msaa_2d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var paper := ColorRect.new()
	paper.color = UiTheme.PANEL_SOLID
	paper.size = Vector2(stage.size)
	stage.add_child(paper)
	var picture := StartPicture.new()
	picture.still = true
	picture.size = Vector2(stage.size)
	stage.add_child(picture)
	add_child(stage)
	await _wait_frames(4)
	stage.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://art/ui/start.png"))
	print("Saved art/ui/start.png")
