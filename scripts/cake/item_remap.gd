class_name ItemRemap
extends RefCounted
## Moves piping and decorations when their tier changes size, so they stay
## stuck to the frosting instead of floating or sinking.
##
## Points on the top move with the top (and spread with the radius); points on
## the side keep their distance from the surface and scale with the height.
## The surface normal decides how "top" or "side" a point is, so items on the
## rounded edge blend smoothly between the two.


static func remap_point(p: Vector3, normal: Vector3, old_tier: TierData, new_tier: TierData) -> Vector3:
	return remap_place(Transform3D(Basis.IDENTITY, p), normal, old_tier, new_tier).origin


## A place on the old tier as it is on the new one. With another outline it
## keeps its distance from the edge and its place along it, and turns with it.
static func remap_place(place: Transform3D, normal: Vector3, old_tier: TierData, new_tier: TierData) -> Transform3D:
	var from := TierOutline.of_tier(old_tier)
	var to := TierOutline.of_tier(new_tier)
	var p: Vector3 = from.to_round(place.origin, old_tier.radius)
	var radial := Vector2(p.x, p.z)
	var dist: float = radial.length()
	var dir: Vector2 = radial / dist if dist > 0.0001 else Vector2.ZERO
	var radius_ratio: float = new_tier.radius / maxf(old_tier.radius, 0.001)
	var height_ratio: float = new_tier.height / maxf(old_tier.height, 0.001)

	var top_radial: Vector2 = radial * radius_ratio
	var top := Vector3(top_radial.x, p.y + new_tier.height - old_tier.height, top_radial.y)

	var side_radial: Vector2 = dir * maxf(dist + new_tier.radius - old_tier.radius, 0.0)
	var side := Vector3(side_radial.x, p.y * height_ratio, side_radial.y)

	var top_weight: float = smoothstep(0.3, 0.8, normal.y)
	var out: Vector3 = side.lerp(top, top_weight)
	if (from.is_round and to.is_round) or dist <= 0.0001:
		return Transform3D(place.basis, out)
	var angle: float = dir.angle()
	var r: float = Vector2(out.x, out.z).length()
	var share: float = lerpf(1.0, smoothstep(0.15, 0.6, r / new_tier.radius), top_weight)
	var to_angle: float = angle
	var yaw: float = 0.0
	if from != to:
		to_angle += wrapf(to.angle_of(from.turn_of(angle)) - angle, -PI, PI) * share
		var a: Vector3 = from.outward(angle)
		var b: Vector3 = to.outward(to_angle)
		yaw = wrapf(atan2(a.z, a.x) - atan2(b.z, b.x), -PI, PI) * share
	return Transform3D(Basis(Vector3.UP, yaw) * place.basis, to.point(r, to_angle, out.y, new_tier.radius))


static func remap_stroke(stroke: StrokeData, old_tier: TierData, new_tier: TierData) -> StrokeData:
	var copy: StrokeData = stroke.duplicate_data()
	for i in range(copy.points.size()):
		var place: Transform3D = remap_place(Transform3D(Basis.IDENTITY, copy.points[i]), copy.normals[i], old_tier, new_tier)
		copy.points[i] = place.origin
		if old_tier.shape_id != new_tier.shape_id:
			copy.normals[i] = place.basis * copy.normals[i]
			if i == 0:
				copy.forward = place.basis * copy.forward
	return copy


static func remap_decoration(decoration: DecorationData, old_tier: TierData, new_tier: TierData) -> DecorationData:
	# Some pieces know best how to move themselves (a ribbon keeps hugging the
	# base or the middle of the side).
	var definition := Content.decoration(decoration.def_id) as DecorationDefinition
	if definition != null and definition.builder != null:
		var moved: DecorationData = definition.builder.remap_unique(decoration, old_tier, new_tier)
		if moved != null:
			return moved
	var copy: DecorationData = decoration.duplicate_data()
	# Path decorations (drips) are stored as rim angles, so they adapt by themselves.
	if copy.path.is_empty():
		var normal: Vector3 = copy.transform.basis.y.normalized()
		copy.transform = remap_place(copy.transform, normal, old_tier, new_tier)
	return copy
