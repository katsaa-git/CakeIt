class_name CakeCamera
extends Node
## Takes pictures of the cake in a hidden viewport that looks into the same
## room: no interface, no tools, any size. Used for the gallery's little
## pictures and for photo mode's big ones.

## Tools in the hand are put on this layer, which these pictures leave out.
const TOOL_LAYER: int = 1 << 15
const CARD_SIZE := Vector2i(480, 360)

var context: EditorContext
var tools_root: Node


func setup(new_context: EditorContext, new_tools_root: Node) -> void:
	name = "CakeCamera"
	context = new_context
	tools_root = new_tools_root


## The gallery picture: the whole cake from the front. Null without a
## real renderer. Await it.
func take_card() -> Image:
	var height: float = context.model.total_height()
	var widest: float = 0.0
	for tier in context.model.tiers:
		widest = maxf(widest, tier.radius)
	var middle: Vector3 = context.turntable.spin_root.global_position + Vector3(0.0, height * 0.47, 0.0)
	# Far enough for the tallest or the widest, with toppers in mind.
	var reach: float = maxf(height * 0.5 + 0.35, widest * 0.95)
	var camera := Camera3D.new()
	camera.fov = 30.0
	var away: float = reach / tan(deg_to_rad(15.0)) + widest * 0.6
	camera.basis = Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.32)
	camera.position = middle + camera.basis.z * away
	var blur := CameraAttributesPractical.new()
	blur.dof_blur_far_enabled = true
	blur.dof_blur_far_distance = away + 1.6
	blur.dof_blur_far_transition = 4.0
	blur.dof_blur_amount = 0.1
	camera.attributes = blur
	return await _take(camera, CARD_SIZE)


## What the player's own camera sees inside `window` (part of a `screen`
## sized view), drawn afresh at `size`. Await it.
func take_photo(view: Camera3D, window: Rect2, screen: Vector2, size: Vector2i) -> Image:
	var camera := Camera3D.new()
	camera.global_transform = view.global_transform
	camera.near = view.near
	camera.far = view.far
	camera.attributes = view.attributes
	# The same eye, cropped: a frustum through just that part of the screen.
	var full: float = 2.0 * view.near * tan(deg_to_rad(view.fov) * 0.5)
	var off: Vector2 = (window.get_center() - screen * 0.5) / screen.y * full
	camera.set_frustum(full * window.size.y / screen.y, Vector2(off.x, -off.y), view.near, view.far)
	return await _take(camera, size)


func _take(camera: Camera3D, size: Vector2i) -> Image:
	if DisplayServer.get_name() == "headless":
		camera.free()
		return null
	_hide_tools(tools_root)
	camera.cull_mask = 0xFFFFF & ~TOOL_LAYER
	var stage := SubViewport.new()
	stage.size = size
	stage.msaa_3d = get_viewport().msaa_3d
	stage.screen_space_aa = get_viewport().screen_space_aa
	stage.anisotropic_filtering_level = get_viewport().anisotropic_filtering_level
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	stage.add_child(camera)
	add_child(stage)
	camera.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = stage.get_texture().get_image()
	stage.queue_free()
	if image != null:
		image.convert(Image.FORMAT_RGB8)
	return image


func _hide_tools(node: Node) -> void:
	if node is VisualInstance3D and not node is Light3D:
		(node as VisualInstance3D).layers = TOOL_LAYER
	for child in node.get_children():
		_hide_tools(child)
