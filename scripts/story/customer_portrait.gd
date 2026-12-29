class_name CustomerPortrait
extends SubViewportContainer
## A customer's bust, lit softly from the window side, on a clear background.

var figure: CustomerFigure

var _view: SubViewport


func setup(pixels: Vector2i) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = false
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.size = pixels
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.9, 0.84, 0.8)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.93, 0.9)
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 0.85
	sun.rotation = Vector3(-0.6, -0.75, 0.0)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.directional_shadow_max_distance = 8.0
	_view.add_child(sun)
	var back := DirectionalLight3D.new()
	back.light_color = Color(0.85, 0.93, 1.0)
	back.light_energy = 0.4
	back.rotation = Vector3(-0.3, 2.5, 0.0)
	_view.add_child(back)
	var camera := Camera3D.new()
	camera.fov = 24.0
	camera.position = Vector3(0.0, -0.22, 5.3)
	_view.add_child(camera)


func show_customer(who: CustomerDefinition) -> void:
	if figure != null:
		figure.queue_free()
	figure = CustomerFigure.new()
	_view.add_child(figure)
	figure.setup(who)
