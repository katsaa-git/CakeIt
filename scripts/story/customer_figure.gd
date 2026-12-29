class_name CustomerFigure
extends Node3D
## A customer as a little clay bust, put together from a CustomerDefinition.
## Breathes, blinks, talks and beams.

var talking: bool = false
var happy: bool = false

var _head: Node3D
var _eyes: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _smile: MeshInstance3D
var _open: MeshInstance3D
var _time: float = 0.0
var _blink: float = 2.0
var _joy: float = 0.0


func setup(who: CustomerDefinition) -> void:
	var skin: StandardMaterial3D = _clay(who.skin)
	var hair: StandardMaterial3D = _clay(who.hair)
	var clothes: StandardMaterial3D = _clay(who.clothes)
	# Shoulders in a soft jumper, a collar and a neck.
	var body := MeshArrays.new()
	DecorationBuilder.add_surface(body, 26, 48, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var up: float = v
		var wide: float = lerpf(0.86, 0.9, up) if up < 0.45 else 0.9 * pow(cos((up - 0.45) / 0.55 * PI * 0.5), 0.55)
		wide = maxf(wide, 0.17)
		return Vector3(cos(a) * wide, -1.75 + up * 1.2, sin(a) * wide * 0.62),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	add_child(BakeProps.node(body.to_mesh(), clothes))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.17
	neck.bottom_radius = 0.2
	neck.height = 0.4
	add_child(BakeProps.node(neck, skin, Vector3(0.0, -0.5, 0.0)))
	var collar := TorusMesh.new()
	collar.inner_radius = 0.17
	collar.outer_radius = 0.33
	var ring := BakeProps.node(collar, _clay(who.collar), Vector3(0.0, -0.58, 0.01))
	ring.scale = Vector3(1.0, 0.72, 0.95)
	add_child(ring)

	_head = Node3D.new()
	add_child(_head)
	_blob(_head, Vector3.ZERO, 0.5, skin, Vector3(1.0, 1.06, 0.95))
	for side: float in [-1.0, 1.0]:
		_blob(_head, Vector3(side * 0.49, -0.04, 0.0), 0.1, skin, Vector3(0.6, 1.0, 0.8))
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.18, 0.02, 0.452)
		_head.add_child(eye)
		_blob(eye, Vector3.ZERO, 0.052, Props.glaze(Color(0.2, 0.13, 0.11), 0.15), Vector3(0.9, 1.25, 0.5))
		_blob(eye, Vector3(0.014, 0.024, 0.026), 0.013, _white(), Vector3.ONE)
		_eyes.append(eye)
		var brow := MeshArrays.new()
		DecorationBuilder.add_tube(brow, PackedVector3Array([Vector3(side * 0.1, 0.165, 0.468), Vector3(side * 0.17, 0.19, 0.45), Vector3(side * 0.255, 0.168, 0.415)]), PackedFloat32Array([0.013, 0.019, 0.011]), Color.WHITE, 8)
		var brow_node := BakeProps.node(brow.to_mesh(), _clay(who.hair.darkened(0.12)))
		_head.add_child(brow_node)
		_brows.append(brow_node)
		var cheek := StandardMaterial3D.new()
		cheek.albedo_color = who.skin.lerp(Color(0.95, 0.42, 0.42), 0.36)
		cheek.roughness = 0.8
		var spot := _blob(_head, Vector3(side * 0.275, -0.115, 0.385), 0.078, cheek, Vector3(1.1, 0.78, 0.26))
		spot.rotation.y = side * 0.62
	_blob(_head, Vector3(0.0, -0.06, 0.49), 0.055, skin, Vector3(1.0, 0.9, 0.8))
	var lips := _clay(Color(0.68, 0.3, 0.3))
	var curve := MeshArrays.new()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in range(11):
		var t: float = float(k) / 10.0 * 2.0 - 1.0
		points.append(Vector3(t * 0.115, -0.215 + t * t * 0.045, 0.452 - t * t * 0.02))
		radii.append(0.014 * (1.0 - 0.4 * absf(t)))
	DecorationBuilder.add_tube(curve, points, radii, Color.WHITE, 8)
	_smile = BakeProps.node(curve.to_mesh(), lips)
	_head.add_child(_smile)
	# Flat above and round below: open, it is still a smile.
	_open = _blob(_head, Vector3(0.0, -0.185, 0.437), 0.088, _clay(Color(0.6, 0.22, 0.25)), Vector3.ONE)
	var half := _open.mesh as SphereMesh
	half.is_hemisphere = true
	half.height = half.radius
	_open.rotation = Vector3(0.12, 0.0, PI)
	_open.scale = Vector3(1.05, 0.75, 0.4)
	_open.visible = false
	_build_hair(who.hair_style, hair)
	if who.glasses:
		_build_glasses()
	_build_extra(who)


static func _clay(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.62
	material.rim_enabled = true
	material.rim = 0.25
	material.rim_tint = 0.6
	return material


static func _white() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


static func _blob(parent: Node3D, at: Vector3, r: float, material: Material, squash: Vector3) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 2.0
	ball.radial_segments = 40
	ball.rings = 20
	var node: MeshInstance3D = BakeProps.node(ball, material, at)
	node.scale = squash
	parent.add_child(node)
	return node


## The hair is a cap over the head that leaves the face free.
func _build_hair(style: String, hair: StandardMaterial3D) -> void:
	if style == "bald":
		for side: float in [-1.0, 1.0]:
			_blob(_head, Vector3(side * 0.42, 0.02, -0.16), 0.17, hair, Vector3(0.7, 1.1, 1.2))
		return
	var low: float = -0.5 if style == "bob" else -0.1
	var cap := MeshArrays.new()
	DecorationBuilder.add_surface(cap, 24, 64, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		# In front it stops at the forehead, behind it goes down the neck.
		var front: float = pow(maxf(sin(a), 0.0), 0.6)
		var stop: float = lerpf(low, 0.27, smoothstep(0.1, 0.75, front))
		var y: float = lerpf(stop, 0.6, sin(v * PI * 0.5))
		var t: float = clampf(y / 0.6, -1.0, 1.0)
		var r: float = 0.56 * sqrt(maxf(1.0 - t * t, 0.0)) if y > 0.0 else 0.56 - 0.02 * absf(y)
		var strand: float = 1.0 + 0.012 * sin(a * 22.0) * (1.0 - v)
		return Vector3(cos(a) * r * strand, y, sin(a) * r * 0.97 * strand - 0.02),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var node: MeshInstance3D = BakeProps.node(cap.to_mesh(), hair)
	(node.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_head.add_child(node)
	# A soft fringe, swept to one side.
	for k in range(5):
		var t: float = float(k) / 4.0
		var lock: MeshInstance3D = _blob(_head, Vector3(lerpf(-0.36, 0.38, t), 0.3 + 0.075 * sin(t * PI), 0.35 + 0.09 * sin(t * PI)), 0.135, hair, Vector3(1.25, 0.72, 0.7))
		lock.rotation.z = lerpf(0.75, -0.5, t)
	match style:
		"bun":
			_blob(_head, Vector3(0.0, 0.68, -0.1), 0.235, hair, Vector3(1.05, 0.9, 1.0))
		"curly":
			for k in range(22):
				var a: float = TAU * float(k) * 0.381
				var y: float = lerpf(0.62, -0.1, float(k) / 21.0)
				var r: float = 0.56 * sqrt(maxf(1.0 - pow(y / 0.68, 2.0), 0.05))
				if sin(a) > 0.35 and y < 0.34:
					continue
				_blob(_head, Vector3(cos(a) * r, y, sin(a) * r * 0.95), 0.17, hair, Vector3.ONE)


func _build_glasses() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.82, 0.62, 0.36)
	gold.metallic = 0.5
	gold.roughness = 0.35
	for side: float in [-1.0, 1.0]:
		var rim := TorusMesh.new()
		rim.inner_radius = 0.118
		rim.outer_radius = 0.14
		var node: MeshInstance3D = BakeProps.node(rim, gold, Vector3(side * 0.185, 0.01, 0.51))
		node.rotation = Vector3(PI * 0.5, 0.0, side * -0.22)
		_head.add_child(node)
	var bridge := MeshArrays.new()
	DecorationBuilder.add_tube(bridge, PackedVector3Array([Vector3(-0.06, 0.02, 0.535), Vector3(0.0, 0.04, 0.55), Vector3(0.06, 0.02, 0.535)]), PackedFloat32Array([0.011, 0.011, 0.011]), Color.WHITE, 8)
	_head.add_child(BakeProps.node(bridge.to_mesh(), gold))


func _build_extra(who: CustomerDefinition) -> void:
	var color: StandardMaterial3D = _clay(who.extra_color)
	match who.extra:
		"flower":
			var flower := Node3D.new()
			flower.position = Vector3(0.455, 0.36, 0.33)
			flower.rotation = Vector3(-0.2, 0.75, 0.2)
			_head.add_child(flower)
			for k in range(5):
				var a: float = TAU * float(k) / 5.0
				_blob(flower, Vector3(cos(a) * 0.085, sin(a) * 0.085, 0.0), 0.075, color, Vector3(1.0, 1.0, 0.5))
			_blob(flower, Vector3(0.0, 0.0, 0.035), 0.045, _clay(Color(0.98, 0.8, 0.4)), Vector3(1.0, 1.0, 0.7))
		"scarf":
			var wrap := TorusMesh.new()
			wrap.inner_radius = 0.17
			wrap.outer_radius = 0.42
			add_child(BakeProps.node(wrap, color, Vector3(0.0, -0.56, 0.02)))
			_blob(self, Vector3(0.2, -0.88, 0.44), 0.15, color, Vector3(0.8, 2.0, 0.45))
		"cap":
			_blob(_head, Vector3(0.0, 0.36, -0.02), 0.56, color, Vector3(1.03, 0.62, 1.0))
			_blob(_head, Vector3(0.0, 0.34, 0.5), 0.28, color, Vector3(1.2, 0.18, 0.8))


func _process(delta: float) -> void:
	_time += delta
	_joy = move_toward(_joy, 1.0 if happy else 0.0, delta * 3.0)
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(2.2, 5.0)
	# Beaming squeezes the eyes a little.
	var lid: float = 0.12 if _blink < 0.0 else 1.0 - 0.12 * _joy
	for eye in _eyes:
		eye.scale.y = lerpf(eye.scale.y, lid, 1.0 - exp(-30.0 * delta))
	for brow in _brows:
		brow.position.y = 0.035 * _joy + (0.012 * maxf(sin(_time * 2.3), 0.0) if talking else 0.0)
	var mouth: float = 0.35 + 0.65 * absf(sin(_time * 11.0) * sin(_time * 4.3 + 1.0)) if talking else 0.8 * _joy
	_open.visible = mouth > 0.05
	_smile.visible = not _open.visible
	_open.scale.y = maxf(mouth, 0.05) * lerpf(0.75, 1.15, _joy)
	_open.scale.x = lerpf(0.85, 1.35, _joy)
	position.y = sin(_time * 1.7) * 0.012 + absf(sin(_time * 6.0)) * 0.05 * _joy
	_head.rotation = Vector3(sin(_time * 0.9) * 0.02 + (0.03 * sin(_time * 7.0) if talking else 0.0), 0.16 + sin(_time * 0.6) * 0.06, sin(_time * 0.75) * 0.03 + 0.05 * _joy * sin(_time * 3.0))
