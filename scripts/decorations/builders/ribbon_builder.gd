@tool
class_name RibbonBuilder
extends DecorationBuilder
## A ribbon wrapped round the side of a tier at one height: smooth satin
## (optionally finished with a bow where the drag began) or sugar lace with
## a scalloped lower edge. Built per piece to fit its tier:
##   DecorationData.path              start and end round the tier (turns, see TierOutline)
##   DecorationData.transform.origin  y = the height of the ribbon's middle
##   DecorationData.transform.basis   scale = the chosen size
## A ribbon at the base stays at the base when the tier is resized, one at
## the top edge stays at the top, and one in between keeps its place.

enum Style { SATIN, LACE }

@export var style: Style = Style.SATIN
## Width of the ribbon, in game units (0.2 = 2 cm).
@export_range(0.03, 0.6) var width: float = 0.2
@export_range(0.003, 0.04) var thickness: float = 0.01
## A bow where the ribbon starts.
@export var bow: bool = false
## Lace: depth of the scallops along the lower edge, as a fraction of the width.
@export_range(0.0, 0.6) var scallop: float = 0.24
## Lace: length of one scallop, in game units.
@export_range(0.05, 0.6) var scallop_length: float = 0.16


func is_unique() -> bool:
	return true


func radius() -> float:
	return width * 0.5


## The ribbon is built in its tier's frame.
func piece_transform(_decoration: DecorationData) -> Transform3D:
	return Transform3D.IDENTITY


## How far the ribbon reaches above and below its middle line, at `size`.
func half_height(size: float) -> float:
	return width * size * 0.5


## A short straight piece, for previews.
func build() -> MeshArrays:
	var decoration := DecorationData.new()
	decoration.path = PackedFloat32Array([PI * 0.5 - 0.6, PI * 0.5 + 0.6])
	decoration.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, width, 0.0))
	decoration.color = Color.WHITE
	var tier := TierData.new()
	tier.radius = 2.0
	tier.height = width * 2.0
	return build_unique(decoration, tier)


func shape_key(decoration: DecorationData, tier: TierData) -> Array:
	return [decoration.color, decoration.path.duplicate(), decoration.transform.origin.y, decoration.transform.basis.get_scale().y, tier.id if tier != null else 0, tier.shape_id if tier != null else &"round"]


func build_unique(decoration: DecorationData, tier: TierData) -> MeshArrays:
	var out := MeshArrays.new()
	if tier == null:
		return out
	var size: float = maxf(decoration.transform.basis.get_scale().y, 0.05)
	var w: float = width * size
	var y: float = decoration.transform.origin.y
	var angles: Vector2 = DripBuilder.span(decoration.path)
	var full: bool = angles.y - angles.x >= TAU - 0.001
	if full:
		# A full wrap overlaps itself a little where it starts (under the bow).
		angles.y = angles.x + TAU + 0.05
	var color := Color(decoration.color.r, decoration.color.g, decoration.color.b, 0.0)
	var outline := TierOutline.of_tier(tier)
	var r: float = thickness * 0.5 + 0.003
	if style == Style.LACE:
		_build_lace(out, tier, outline, angles, r, y, w, color)
	else:
		_build_satin(out, tier, outline, angles, r, y, w, color)
	if bow:
		var a: float = outline.angle_of(angles.x)
		var outward: Vector3 = outline.outward(a)
		var basis := Basis(outward.cross(Vector3.UP).normalized(), outward, Vector3.UP)
		var knot: MeshArrays = BowBuilder.make(w * 3.0, w * 0.95, thickness, color)
		add_transformed(out, knot, Transform3D(basis, outline.point(tier.radius + r + thickness * 0.5, a, y - w * 0.15, tier.radius)))
	return out


func _build_satin(out: MeshArrays, tier: TierData, outline: TierOutline, angles: Vector2, r: float, y: float, w: float, color: Color) -> void:
	var profile: ProfileShape = _satin_profile(thickness / (w * 0.5))
	var colors: PackedColorArray = TubeBuilder.shaded_colors(profile, color, 0.0)
	var segments: int = maxi(int((angles.y - angles.x) * tier.radius * outline.girth / 0.03), 6)
	var centers := PackedVector3Array()
	var ups := PackedVector3Array()
	var scales := PackedFloat32Array()
	for i in range(segments + 1):
		var a: float = outline.angle_of(lerpf(angles.x, angles.y, float(i) / float(segments)))
		var outward: Vector3 = outline.outward(a)
		centers.append(outline.point(tier.radius + r, a, y, tier.radius))
		ups.append(outward)
		scales.append(w * 0.5)
	TubeBuilder.sweep(out, profile, colors, centers, ups, scales, PackedFloat32Array(), true, true)


## A satin band's cross-section: gently domed, with a woven cord along each
## edge that catches the light.
static func _satin_profile(ratio: float) -> ProfileShape:
	var loop := PackedVector2Array()
	for x: float in [-1.0, -0.985, -0.955, -0.92, -0.895, -0.87, -0.5, 0.0, 0.5, 0.87, 0.895, 0.92, 0.955, 0.985, 1.0]:
		var cord: float = sqrt(maxf(1.0 - pow((absf(x) - 0.945) / 0.058, 2.0), 0.0)) if absf(x) > 0.89 else 0.0
		loop.append(Vector2(x, ratio * maxf(0.75 + 0.35 * (1.0 - x * x), 0.45 + 1.0 * cord) if absf(x) < 1.0 else 0.0))
	loop.append(Vector2(0.9, -ratio))
	loop.append(Vector2(-0.9, -ratio))
	return ProfileShape.from_points(TipProfile.counter_clockwise(loop))


## Sugar lace: a thin sheet hugging the side, scalloped along its lower edge.
## The holes are cut by the lace shader from the texture coordinates
## (u = distance along in scallops, v = 0 at the top edge, 1 at the bottom).
func _build_lace(out: MeshArrays, tier: TierData, outline: TierOutline, angles: Vector2, r: float, y: float, w: float, color: Color) -> void:
	var length: float = (angles.y - angles.x) * (tier.radius + r) * outline.girth
	var count: int = maxi(int(round(length / scallop_length)), 1)
	var per_scallop: int = 8
	var columns: int = count * per_scallop
	var rows: int = 6
	var depth: float = scallop * w
	var start: int = out.vertex_count()
	for i in range(columns + 1):
		var t: float = float(i) / float(columns)
		var a: float = outline.angle_of(lerpf(angles.x, angles.y, t))
		var outward: Vector3 = outline.outward(a)
		var phase: float = fmod(t * float(count), 1.0)
		var dip: float = depth * pow(sin(phase * PI), 0.7)
		var top: float = y + w * 0.5
		var bottom: float = y - w * 0.5 - dip
		for k in range(rows + 1):
			var v: float = float(k) / float(rows)
			var h: float = lerpf(top, bottom, v)
			# The top edge curls in to meet the cake.
			var lift: float = thickness * (1.0 - 0.6 * pow(1.0 - v, 6.0))
			out.add_vertex(outline.point(tier.radius + r - thickness * 0.5 + lift, a, h, tier.radius), outward, color, Vector2(t * float(count), v))
	for i in range(columns):
		for k in range(rows):
			var a: int = start + i * (rows + 1) + k
			var b: int = a + rows + 1
			out.add_triangle(a, a + 1, b)
			out.add_triangle(b, a + 1, b + 1)


func remap_unique(decoration: DecorationData, old_tier: TierData, new_tier: TierData) -> DecorationData:
	var copy: DecorationData = decoration.duplicate_data()
	var y: float = copy.transform.origin.y
	var reach: float = half_height(copy.transform.basis.get_scale().y) * 1.6
	if y <= reach:
		pass
	elif y >= old_tier.height - reach:
		y = new_tier.height - (old_tier.height - y)
	else:
		y *= new_tier.height / maxf(old_tier.height, 0.001)
	copy.transform.origin.y = y
	return copy
