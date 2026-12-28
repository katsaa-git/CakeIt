class_name SparkleField
extends MultiMeshInstance3D
## The star-shaped glints over a tier's edible glitter: here and there one
## flares up for a moment and fades, more of them where more glitter lies.
## Fixed spots all over the tier are kept where there is glitter; everything
## else (which one flares when, facing the camera) happens in sparkle.gdshader,
## so it costs nothing per frame.

## Spots looked at per tier.
const SPOTS: int = 620
## Least glitter for a glint.
const LEAST: float = 0.1

static var _material: ShaderMaterial
static var _quad: QuadMesh

var _size: Vector2 = Vector2.ZERO
var _outline: TierOutline
var _pixels: Array[Vector2i] = []


func _init() -> void:
	name = "Sparkles"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _quad == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://art/shaders/sparkle.gdshader")
		_quad = QuadMesh.new()
		_quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad
	multimesh.instance_count = SPOTS
	visible = false


## Puts the glints where the glitter is now. `rect` is the part of the mask
## that changed (empty = all): while brushing only the spots under the brush
## are looked at, so it stays cheap.
func refresh(mask: ShimmerMask, radius: float, height: float, rect: Rect2i = Rect2i(), outline: TierOutline = TierOutline.of(&"round")) -> void:
	if mask == null or mask.is_empty():
		visible = false
		_size = Vector2.ZERO
		return
	var all: bool = not rect.has_area()
	if _size != Vector2(radius, height) or _outline != outline:
		_outline = outline
		_size = Vector2(radius, height)
		_place(radius, height)
		all = true
	for i in range(SPOTS):
		var at: Vector2i = _pixels[i]
		if not all and not rect.has_point(at):
			continue
		var pixel: Color = mask.image.get_pixelv(at)
		# A pinch gives few glints, a covering gives them all. A spot without
		# one is see-through: the shader gives it no size.
		if pixel.a < LEAST or fposmod(float(i) * 0.618034, 1.0) > pixel.a * 1.1:
			multimesh.set_instance_color(i, Color(0.0, 0.0, 0.0, 0.0))
			continue
		var tint := Color(pixel.r / pixel.a, pixel.g / pixel.a, pixel.b / pixel.a)
		tint = tint.lerp(Color.from_hsv(fposmod(float(i) * 0.38197, 1.0), 0.55, 1.0), mask.kinds.get_pixelv(at).b * 0.8)
		multimesh.set_instance_color(i, tint)
	visible = true


## Spreads the spots over a tier of this size.
func _place(radius: float, height: float) -> void:
	_pixels.resize(SPOTS)
	var side: float = 2.0 * height / (2.0 * height + radius)
	for i in range(SPOTS):
		# Evenly spread, but never in rows: steps of irrational size.
		var across: float = fposmod(float(i) * 0.7548777, 1.0)
		var along: float = fposmod(float(i) * 0.5698403, 1.0)
		var v: float
		if along < side:
			v = along / side * 0.5
		else:
			v = 1.0 - 0.5 * sqrt((along - side) / (1.0 - side))
		_pixels[i] = Vector2i(mini(int(across * float(ShimmerMask.WIDTH)), ShimmerMask.WIDTH - 1), mini(int(v * float(ShimmerMask.HEIGHT)), ShimmerMask.HEIGHT - 1))
		var at: Vector3 = ShimmerMask.surface_point(Vector2(across, v), radius, height, _outline)
		var up: Vector3 = _outline.outward((across - 0.5) * TAU) if v < 0.5 else Vector3.UP
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + up * 0.012))
		multimesh.set_instance_custom_data(i, Color(fposmod(float(i) * 0.8191725, 1.0), fposmod(float(i) * 0.6710436, 1.0), up.x * 0.5 + 0.5, up.z * 0.5 + 0.5))
	radius *= _outline.reach
	custom_aabb = AABB(Vector3(-radius, 0.0, -radius), Vector3(radius * 2.0, height, radius * 2.0)).grow(0.1)
