class_name ThumbnailRenderer
extends Node
## Renders small 3D pictures for the shelf cards, once each, in a hidden mini
## scene with its own light: what each piping tip makes (a short wavy line, a
## few stamps, or a click shape) and what each decoration looks like.
## Anything taking the picked colour is rendered white so the cards can tint
## it without rendering again. Requests are queued and done one after
## another, a couple of frames each.

## A picture is ready. `key` is what was asked for (a tip, a look or a decoration).
signal rendered(key: Resource, texture: Texture2D)
## The same for a decoration in the colour asked for with `render_colored`.
signal rendered_colored(definition: DecorationDefinition, texture: Texture2D)

const SIZE: int = 160
const RADIUS: float = 0.07

var _viewport: SubViewport
var _holder: MeshInstance3D
var _camera: Camera3D
var _queue: Array = []
var _working: bool = false
## Decorations waiting for a picture in a colour, and that colour.
var _colored: Dictionary = {}


## Queues a picture of each tip (or tip and technique together), ahead of
## everything still waiting if `first`.
func render_tips(tips: Array[TipDefinition], first: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(tips.size()):
		var job: Array = [tips[i], _sample_mesh(tips[i])]
		if first:
			_queue.insert(mini(i, _queue.size()), job)
		else:
			_queue.append(job)
	_work()


## Queues a picture of each ready-made look, first in line. Swags hang and
## waves wave, so the card shows what will be on the cake.
func render_looks(looks: Array[PipingLook]) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(looks.size()):
		var look: PipingLook = looks[i]
		var curved: bool = look.course != PipingGuides.Course.STRAIGHT
		_queue.insert(mini(i, _queue.size()), [look, _curved_mesh(look) if curved else _sample_mesh(look.recipe())])
	_work()


## Two swags side by side, or one whole wave.
func _curved_mesh(look: PipingLook) -> ArrayMesh:
	var recipe: TipDefinition = look.recipe()
	var builder := StrokeBuilder.new(recipe, RADIUS, Color.WHITE, 3)
	builder.fallback_forward = Vector3.RIGHT
	var swags: bool = look.course == PipingGuides.Course.SWAGS
	var length: float = RADIUS * 15.0
	var steps: int = 96
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var within: float = fposmod(t * 2.0, 1.0)
		var hang: float = 4.0 * within * (1.0 - within)
		var z: float = hang * RADIUS * 4.2 if swags else sin(t * TAU) * RADIUS * 2.2
		builder.add_sample(Vector3((t - 0.5) * length, 0.0, z), Vector3.UP, 1.0)
	builder.finish()
	var all := MeshArrays.new()
	for piece in builder.pieces:
		all.append(piece)
	return all.to_mesh(Materials.buttercream())


## Queues a picture of every decoration. Each model is built when its turn
## comes, so a big catalogue never holds up the start of the game.
func render_decorations(definitions: Array[Resource]) -> void:
	for definition: Resource in definitions:
		_queue.append([definition, null])
	_work()


## Queues a picture of a decoration in its real colours, ahead of the rest: a
## pink macaron with a cream filling, not a macaron tinted pink all over.
func render_colored(definition: DecorationDefinition, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _colored.has(definition):
		_queue.push_front([definition, null, true])
	_colored[definition] = color
	_work()


## Moves one shelf tab's decorations to the front of what is still waiting.
func hurry(category: StringName) -> void:
	var here: Array = []
	var rest: Array = []
	for job: Array in _queue:
		var definition := job[0] as DecorationDefinition
		if definition != null and definition.category == category:
			here.append(job)
		else:
			rest.append(job)
	_queue = here + rest


## Renders the queue, emitting `rendered` as each picture is done. Does
## nothing without a real renderer (headless tests).
func _work() -> void:
	if _working or DisplayServer.get_name() == "headless":
		return
	_working = true
	_build_stage()
	while not _queue.is_empty():
		var job: Array = _queue.pop_front()
		var colored: bool = job.size() > 2
		if colored:
			_holder.mesh = (job[0] as DecorationDefinition).preview_mesh(_colored[job[0]])
			_colored.erase(job[0])
		else:
			_holder.mesh = job[1] if job[1] != null else (job[0] as DecorationDefinition).preview_mesh()
		_frame(_holder.get_aabb())
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image: Image = _viewport.get_texture().get_image()
		# (Without this, the see-through black round the picture greys its edges.)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var picture := ImageTexture.create_from_image(image)
		if colored:
			rendered_colored.emit(job[0], picture)
		else:
			rendered.emit(job[0], picture)
	_viewport.queue_free()
	_viewport = null
	_working = false


func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ThumbnailStage"
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var environment := Environment.new()
	# A warm, bright surround for metal to reflect; the viewport stays
	# see-through, so the cards show only the decoration.
	environment.background_mode = Environment.BG_SKY
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(1.0, 0.96, 0.9)
	sky_material.sky_horizon_color = Color(1.0, 0.93, 0.85)
	sky_material.ground_bottom_color = Color(0.7, 0.62, 0.56)
	sky_material.ground_horizon_color = Color(0.95, 0.88, 0.8)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.95, 0.9)
	environment.ambient_light_energy = 0.4
	# Metal (gold dragees, glitter) needs something bright to reflect.
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world := WorldEnvironment.new()
	world.environment = environment
	_viewport.add_child(world)
	var key := DirectionalLight3D.new()
	key.basis = Basis.looking_at(Vector3(0.5, -0.8, -0.4).normalized(), Vector3.UP)
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.96, 0.9)
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.basis = Basis.looking_at(Vector3(-0.4, -0.3, 0.8).normalized(), Vector3.UP)
	rim.light_energy = 0.5
	_viewport.add_child(rim)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_viewport.add_child(_camera)
	_holder = MeshInstance3D.new()
	_viewport.add_child(_holder)


## What the tip is for, small and in white: one drop flower, a short row of
## shells or grass tufts, a single leaf, petal or basketweave bar, and a tight
## S-curve for lines (ruffles too, so the frill shows).
func _sample_mesh(tip: TipDefinition) -> ArrayMesh:
	var builder := StrokeBuilder.new(tip, RADIUS, Color.WHITE, 3)
	builder.fallback_forward = Vector3.RIGHT
	var is_stamp: bool = tip.behavior == TipDefinition.Behavior.STAMP
	if (is_stamp and tip.stamp.shows_alone()) or (not is_stamp and tip.click_length > 0.0 and tip.wave_amplitude == 0.0):
		builder.add_sample(Vector3.ZERO, Vector3.UP, 1.3)
	elif is_stamp:
		var row: float = maxf(tip.stamp_spacing * 2.0, 4.0) * RADIUS
		for i in range(13):
			builder.add_sample(Vector3((float(i) / 12.0 - 0.5) * row, 0.0, 0.0), Vector3.UP, 1.0)
	elif tip.pattern != null:
		var length: float = tip.pattern.wave_length * RADIUS * 2.0
		for i in range(41):
			builder.add_sample(Vector3((float(i) / 40.0 - 0.5) * length, 0.0, 0.0), Vector3.UP, 1.0)
	else:
		var length: float = RADIUS * 5.0
		for i in range(25):
			var t: float = float(i) / 24.0
			builder.add_sample(Vector3((t - 0.5) * length, 0.0, sin(t * TAU) * RADIUS * 1.1), Vector3.UP, 1.0)
	builder.finish()
	var all := MeshArrays.new()
	for piece in builder.pieces:
		all.append(piece)
	return all.to_mesh(Materials.buttercream())


## Points the camera at the sample from the front and above, filling the frame.
func _frame(box: AABB) -> void:
	var center: Vector3 = box.get_center()
	var reach: float = maxf(box.size.length() * 0.5, 0.05)
	var direction := Vector3(0.0, 1.5, 1.0).normalized()
	var distance: float = reach / tan(deg_to_rad(_camera.fov * 0.5)) * 0.92
	_camera.position = center + direction * distance
	_camera.look_at(center, Vector3.UP)
	_camera.near = distance * 0.1
	_camera.far = distance * 4.0
