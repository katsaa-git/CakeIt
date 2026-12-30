extends SceneTree
# Looks at models: --script view.gd -- what out.png [pitch] [distance] [x] [y] [z]
func _initialize() -> void:
	_go.call_deferred()
func _ing(id: String, v: String, c: Color) -> IngredientDefinition:
	var d := IngredientDefinition.new()
	d.id = StringName(id); d.display_name = id.capitalize(); d.set("vessel", v); d.color = c
	return d
func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var root3 := Node3D.new()
	root.add_child(root3)
	root3.add_child(StudioLighting.new())
	var light: StudioLighting = root3.get_child(0)
	light.sun.basis = Basis.looking_at(Vector3(0.74, -0.56, -0.12).normalized(), Vector3.UP)
	light.sun.light_energy = 1.25
	light.fill.light_energy = 0.55
	var top := BoxMesh.new(); top.size = Vector3(24, 0.3, 14)
	var m := ShaderMaterial.new(); m.shader = load("res://art/shaders/worktop.gdshader")
	m.set_shader_parameter("dust", [Vector4(-3, 0.5, 1.4, 0.8), Vector4(0, 1.5, 1.2, 0.5)])
	root3.add_child(Props._mesh(top, m, Vector3(0, -0.15, 0)))
	var things: Array = []
	match a[0]:
		"pantry":
			things = [[Pantry.flour_tin(_ing("flour", "", Color(0.97,0.95,0.9))), Vector3(-3.4,0,-1)], [Pantry.sugar_jar(_ing("sugar", "", Color(0.95,0.93,0.88))), Vector3(-1.9,0,-0.2)], [Pantry.milk_bottle(_ing("milk", "", Color(0.98,0.96,0.92))), Vector3(-0.8,0,-1)], [Pantry.cocoa_tin(_ing("cocoa", "", Color(0.4,0.25,0.2))), Vector3(0.3,0,-0.3)], [Pantry.vanilla_bottle(_ing("vanilla", "", Color.BROWN)), Vector3(1.0,0,0.5)], [Pantry.egg_bowl(), Vector3(1.9,0,-0.8)], [Pantry.butter_dish(), Vector3(3.6,0,0.3)]]
		"things":
			things = [[Pantry.mixing_bowl(), Vector3(-3.2,0,-0.5)], [Pantry.tool_crock(), Vector3(-1.2,0,-1)], [Pantry.bowl_stack(), Vector3(0.5,0,-1.2)], [Pantry.honey_saucer(), Vector3(-1.2,0,1.0)], [Pantry.scrap_bowl(), Vector3(0.2,0,0.8)], [Pantry.tea_mug(), Vector3(1.4,0,0.8)], [Pantry.spoons(), Vector3(2.4,0,0.5)], [Pantry.folded_towel(Vector2(1.7,1.1), KitchenProps.BLUE), Vector3(3.9,0,1.0)], [Pantry.recipe_card("Vanilla sponge", PackedStringArray(["butter","sugar","2 eggs","flour","milk"]), "bake at 180°"), Vector3(2.4,0,-1.2)], [Pantry.measuring_cup(), Vector3(-2.4,0.5,1.6)], [Pantry.rolling_pin(), Vector3(4.4,0,-1.0)]]
		"market":
			var M = load("res://scripts/baking/market_things.gd")
			things = [[M.carrots(), Vector3(-3.6,0,-1)], [M.lemons(), Vector3(-1.4,0,-1)], [M.punnet(), Vector3(0.3,0,-1)], [Pantry.vessel(_ing("a","flour_bag", Color(0.95,0.92,0.85))), Vector3(1.9,0,-1.2)], [Pantry.vessel(_ing("b","black_cocoa_tin", Color.BLACK)), Vector3(3.2,0,-1)], [Pantry.vessel(_ing("c","colour_bottle", Color.RED)), Vector3(4.1,0,-0.8)], [M.peeler(), Vector3(-3.4,0.1,1)], [M.box_grater(), Vector3(-1.8,0,1)], [M.rasp(), Vector3(0.6,0.2,1.2)], [Pantry.node(M.peel(1.9, 1.0), M.peel_material()), Vector3(3.2,0.1,1.2)], [M.carrot(false), Vector3(0.6,0.3,2.2)]]
		"mixers":
			var hand: Node3D = load("res://scripts/baking/hand_mixer.gd").call("model", [] as Array[Node3D])
			var stand: Node3D = load("res://scripts/baking/stand_mixer.gd").call("model")
			things = [[stand, Vector3(-1.2,0,0)], [hand, Vector3(3.2,0,0.3)]]
	for t: Array in things:
		root3.add_child(t[0]); t[0].position = t[1]
	var cam := Camera3D.new(); cam.fov = 34; cam.cull_mask &= ~StudioLighting.REFLECTED_LAYER
	root3.add_child(cam)
	var pitch: float = float(a[2]) if a.size() > 2 else 0.42
	var d: float = float(a[3]) if a.size() > 3 else 9.0
	var at := Vector3(float(a[4]), float(a[5]), float(a[6])) if a.size() > 6 else Vector3(0, 0.6, 0)
	cam.position = at + Vector3(0, sin(pitch), cos(pitch)) * d
	cam.look_at(at)
	cam.make_current()
	for k in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
