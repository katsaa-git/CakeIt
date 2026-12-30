class_name MixingBowl
extends Node3D
## The bowl in the middle of the counter and what has gone into it so far.
## Sugar and flour lie in heaps, milk in a pool, butter and eggs on top of
## whatever was there; stirring turns all of it into batter.

const SIZE: float = 1.1
const RIM: float = 1.42
const TALL: float = 1.08
const TRAIL: int = 26
## How full it still is when half has gone into another bowl.
const HALF: float = 0.62
## Where each new thing lands, so that nothing hides the one before.
const SPOTS: Array[Vector2] = [Vector2(-0.34, 0.22), Vector2(0.36, 0.26), Vector2(0.06, -0.4), Vector2(-0.42, -0.24), Vector2(0.46, -0.2), Vector2(0.0, 0.1)]

var recipe: RecipeDefinition
## How full it is, 0 to 1, and how smooth the batter is.
var filled: float = 0.0
var smoothed: float = 0.0
var swirl: float = 0.0
## Things lying in it: [node, where, how high it stands].
var lying: Array[Dictionary] = []

var _from: Color
var _to: Color
var _surface: MeshInstance3D
var _material: ShaderMaterial
var _trail := PackedVector3Array()
var _next: int = 0
var _things: int = 0
## What lies on the batter: a map of MAP x MAP places, turning with it.
const MAP: int = 48
var _lies := PackedFloat32Array()
var _lies_picture: ImageTexture


func setup(new_recipe: RecipeDefinition, shell: Node3D = Pantry.mixing_bowl()) -> void:
	recipe = new_recipe
	_from = recipe.plain_batter
	_to = recipe.batter
	shell.scale = Vector3.ONE * SIZE
	add_child(shell)
	_surface = MeshInstance3D.new()
	_surface.mesh = Pantry.kept("batterdisc", _disc)
	_material = ShaderMaterial.new()
	_material.shader = BakeProps.BATTER
	_material.set_shader_parameter("batter", recipe.plain_batter)
	BakeProps.put_bits(_material, recipe, 0.0)
	_trail.resize(TRAIL)
	_material.set_shader_parameter("trail", _trail)
	_surface.material_override = _material
	add_child(_surface)
	show_level()


static func _disc() -> ArrayMesh:
	var out := MeshArrays.new()
	DecorationBuilder.add_surface(out, 40, 96, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU) * (1.0 - v), 0.0, sin(u * TAU) * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE)
	var mesh: ArrayMesh = out.to_mesh()
	# The shader lifts it off its flat plane.
	mesh.custom_aabb = AABB(Vector3(-1.0, -0.3, -1.0), Vector3(2.0, 0.6, 2.0))
	return mesh


## How high the batter stands, from the bowl's foot.
func level() -> float:
	return lerpf(0.2, 0.56, filled) * SIZE


func wide() -> float:
	return (lerpf(0.62, 1.09, clampf((level() / SIZE + 0.04 - 0.2) / 0.44, 0.0, 1.0)) + 0.012) * SIZE


func show_level() -> void:
	# (Until something is stirred, what lies in it covers the bottom.)
	_surface.visible = filled > 0.02
	_surface.position.y = level()
	_surface.scale = Vector3(wide(), SIZE, wide())
	for each in lying:
		_seat(each)


func _part() -> float:
	return 1.0 / float(recipe.ingredients.size())


# --- Things go in ------------------------------------------------------------------------

## A place for the next thing, `r` wide.
func next_spot() -> Vector2:
	var spot: Vector2 = SPOTS[_things % SPOTS.size()]
	_things += 1
	return spot


## How high the heaps are here, above the batter.
func ground(at: Vector2) -> float:
	var high: float = 0.0
	for each in lying:
		if float(each["tall"]) > 0.0 and bool(each["heap"]):
			var d: float = at.distance_to(each["at"]) / float(each["wide"])
			high = maxf(high, float(each["tall"]) * maxf(1.0 - d * d, 0.0) * (each["node"] as Node3D).scale.y)
	return high


func _seat(each: Dictionary) -> void:
	var node: Node3D = each["node"]
	var at: Vector2 = each["at"]
	var left: float = 1.0 - smoothstep(0.03, 0.36, smoothed)
	node.visible = left > 0.01
	node.position = Vector3(at.x, level() + float(each["over"]) + float(each["on"]) - (0.14 + float(each["tall"]) * 0.6) * (1.0 - left), at.y)


## Flour, sugar or cocoa: a heap that grows while `amount` goes to 1. Milk and
## vanilla: a pool that spreads. Call it as it is poured; it starts at 0.
func pour_in(ingredient: IngredientDefinition) -> Callable:
	var liquid: bool = ingredient.kind == IngredientDefinition.Kind.LIQUID
	var spot: Vector2 = next_spot() * (0.5 if liquid else 0.85)
	var r: float = 0.86 if liquid else 0.74
	var node: MeshInstance3D
	if liquid:
		var pool := StandardMaterial3D.new()
		pool.albedo_color = Color(ingredient.color, 0.88)
		pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pool.roughness = 0.12
		node = Pantry.node(Pantry.kept("pool", func() -> ArrayMesh:
			var out := MeshArrays.new()
			DecorationBuilder.add_surface(out, 6, 48, func(u: float, v: float) -> Vector3:
				var a: float = u * TAU
				var reach: float = (0.86 + 0.07 * sin(a * 3.0 + 0.4) + 0.05 * sin(a * 5.0)) * (1.0 - v)
				return Vector3(cos(a) * reach, 0.035 * (1.0 - pow(1.0 - v, 5.0)), sin(a) * reach),
				func(_u: float, _v: float) -> Color: return Color.WHITE)
			return out.to_mesh()), pool)
	else:
		node = Pantry.node(Pantry.heap(r, 0.4, float(_things) * 1.7), Materials.standard(ingredient.color, 0.96))
	add_child(node)
	var each: Dictionary = {"node": node, "at": spot, "over": -0.02, "on": 0.0, "tall": 0.0 if liquid else 0.4, "wide": r, "heap": not liquid}
	lying.append(each)
	var from: float = filled
	var part: float = _part()
	return func(t: float) -> void:
		filled = from + part * t
		var s: float = sqrt(clampf(t, 0.0001, 1.0))
		node.scale = Vector3(s, clampf(t, 0.02, 1.0), s)
		show_level()


## Butter or an egg, given as it hangs in the air: it drops in with a plop.
func drop_in(node: Node3D, butter: bool, part_of_all: float) -> void:
	var spot: Vector2 = next_spot()
	node.reparent(self)
	var on: float = ground(spot)
	var each: Dictionary = {"node": node, "at": spot, "over": 0.15 if butter else 0.02, "on": on * 0.8, "tall": 0.0, "wide": 0.5, "heap": false}
	var from: Vector3 = node.position
	var start: Quaternion = node.quaternion
	var turn := Quaternion(Vector3.UP, 0.5) * Quaternion(Vector3.RIGHT, 0.3) if butter else Quaternion.IDENTITY
	var goal := Vector3(spot.x, level() + float(each["over"]) + float(each["on"]), spot.y)
	var before: float = filled
	var tween: Tween = node.create_tween()
	tween.tween_method(func(t: float) -> void:
		node.position = from.lerp(goal, t) + Vector3(0.0, (1.0 - t) * t * 0.5, 0.0)
		node.quaternion = start.slerp(turn, t), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: lying.append(each))
	tween.tween_property(node, "scale", Vector3(1.16, 0.72, 1.16), 0.07)
	tween.tween_property(node, "scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rise: Tween = create_tween()
	rise.tween_method(func(t: float) -> void:
		filled = before + _part() * part_of_all * t
		show_level(), 0.0, 1.0, 0.3).set_delay(0.26)


## Already in, for a step that starts later.
func hold(ingredient: IngredientDefinition, mark: float, eggs: int) -> void:
	match ingredient.kind:
		IngredientDefinition.Kind.BUTTER:
			_lay(KitchenProps.node(KitchenProps.butter_piece(mark), KitchenProps.butter_material()), true)
			filled += _part()
		IngredientDefinition.Kind.EGG:
			for k in range(eggs):
				_lay(KitchenProps.yolk(), false)
			filled += _part()
		_:
			pour_in(ingredient).call(1.0)
	show_level()


func _lay(node: Node3D, butter: bool) -> void:
	add_child(node)
	var spot: Vector2 = next_spot()
	lying.append({"node": node, "at": spot, "over": 0.15 if butter else 0.02, "on": ground(spot) * 0.8, "tall": 0.0, "wide": 0.5, "heap": false})
	if butter:
		node.quaternion = Quaternion(Vector3.UP, 0.5) * Quaternion(Vector3.RIGHT, 0.3)


# --- Stirring ----------------------------------------------------------------------------

## The batter has become `amount` smooth while it turned at `spin`.
func stir(amount: float, spin: float, delta: float) -> void:
	smoothed = amount
	swirl += spin * delta * 0.9
	for each in lying:
		each["at"] = (each["at"] as Vector2).rotated(spin * delta * 0.7)
		each["on"] = float(each["on"]) * exp(-0.8 * delta * minf(absf(spin), 3.0))
		var node: Node3D = each["node"]
		node.rotate_y(-spin * delta * 0.7)
		if bool(each["heap"]):
			# Heaps are pulled out into the batter.
			var out: float = smoothstep(0.0, 0.3, amount)
			node.scale = Vector3(1.0 + 0.25 * out, maxf(1.0 - out, 0.05), 1.0 + 0.25 * out)
		_seat(each)
	_material.set_shader_parameter("smoothed", smoothed)
	_material.set_shader_parameter("swirl", swirl)


func smooth_out() -> void:
	smoothed = 1.0
	filled = 1.0
	for each in lying:
		(each["node"] as Node3D).queue_free()
	lying.clear()
	_material.set_shader_parameter("smoothed", 1.0)
	show_level()


# --- The signature step ------------------------------------------------------------------

## How far the batter has turned into what the recipe is to be, 0 to 1.
func flavour(amount: float) -> void:
	# (Each colour is multiplied down, not faded: on the way from cream to
	# chocolate lies caramel, not grey.)
	_material.set_shader_parameter("batter", Color(_from.r * pow(_to.r / _from.r, amount), _from.g * pow(_to.g / _from.g, amount), _from.b * pow(_to.b / _from.b, amount)))


## Which colours the next part of the signature step leads from and to.
func turn_from(from: Color, to: Color) -> void:
	_from = from
	_to = to


## Berries folded in: how many are in the batter, and how far they have burst.
func show_berries(amount: float, burst: float) -> void:
	BakeProps.put_berries(_material, recipe, burst)
	_material.set_shader_parameter("berries", recipe.berries * amount * (1.0 - 0.85 * burst))


## The little pieces that are folded in, 0 to 1.
func show_bits(amount: float) -> void:
	_material.set_shader_parameter("bits", recipe.bits * amount)


## What is going to lie on the batter: `grain` 1 for powder, 0 for drops.
func expect_topping(color: Color, grain: float) -> void:
	_lies.resize(MAP * MAP)
	_lies.fill(0.0)
	_material.set_shader_parameter("topping_color", color)
	_material.set_shader_parameter("topping_grain", grain)
	_show_topping()


## Some of it lands at `spot` (from the bowl's middle), `r` wide.
func drop_topping(spot: Vector2, r: float, amount: float) -> void:
	var middle: Vector2 = ((spot / wide()).rotated(-swirl * 0.8) * 0.5 + Vector2(0.5, 0.5)) * float(MAP)
	var reach: float = r / wide() * 0.5 * float(MAP)
	for y in range(maxi(int(middle.y - reach), 0), mini(int(middle.y + reach) + 2, MAP)):
		for x in range(maxi(int(middle.x - reach), 0), mini(int(middle.x + reach) + 2, MAP)):
			var off: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(middle) / reach
			if off < 1.0:
				_lies[y * MAP + x] = minf(_lies[y * MAP + x] + amount * (1.0 - off * off), 1.0)


## The batter takes it in, and carries it round.
func take_in(share: float, spin: float, delta: float) -> void:
	swirl += spin * delta
	_material.set_shader_parameter("swirl", swirl)
	for i in range(_lies.size()):
		_lies[i] *= 1.0 - share
	_show_topping()


func _show_topping() -> void:
	var bytes := PackedByteArray()
	bytes.resize(_lies.size())
	for i in range(_lies.size()):
		bytes[i] = int(_lies[i] * 255.0)
	var image := Image.create_from_data(MAP, MAP, false, Image.FORMAT_R8, bytes)
	if _lies_picture == null:
		_lies_picture = ImageTexture.create_from_image(image)
		_material.set_shader_parameter("topping", _lies_picture)
	else:
		_lies_picture.update(image)


## New points where the batter is pushed (from the bowl's middle); the old
## ones close, in no hurry once it is smooth, and are carried along.
func furrow(touches: PackedVector2Array, spin: float, delta: float, close: float, deep: float = 1.0) -> void:
	for i in range(TRAIL):
		var each: Vector3 = _trail[i]
		if each.z <= 0.0:
			continue
		var p: Vector2 = Vector2(each.x, each.y).rotated(spin * delta * 0.35)
		_trail[i] = Vector3(p.x, p.y, maxf(each.z - close * delta, 0.0))
	for touch in touches:
		var p: Vector2 = touch / wide()
		var fresh: bool = true
		for each in _trail:
			if each.z > 0.85 and Vector2(each.x, each.y).distance_to(p) < 0.07:
				fresh = false
		if fresh:
			_trail[_next] = Vector3(p.x, p.y, deep)
			_next = (_next + 1) % TRAIL
	_material.set_shader_parameter("trail", _trail)


## In the hand: picked up as far as `up`, its lip `high` over `spot`, tipped as
## far as `tilt`.
func hold_over(spot: Vector2, high: float, tilt: float, up: float, home: Vector3) -> void:
	var turn: float = lerpf(-0.08, -1.28, tilt) * up
	var lip: Vector2 = (Vector2(RIM + 0.02, TALL) * scale.x).rotated(turn)
	var held := Vector3(spot.x - lip.x, high + 0.3 * (1.0 - tilt) - lip.y, spot.y)
	rotation = Vector3(0.0, rotation.y * (1.0 - up), turn)
	position = home.lerp(held, up)


## Tipped to pour (`turn`, over its +x side): how much batter is left. The
## batter stays level as well as it can, so it climbs to the lip.
func show_left(left: float, turn: float) -> void:
	filled = maxf(left, 0.03)
	show_level()
	_surface.visible = left > 0.01
	_surface.rotation.z = -turn * 0.36
	_surface.position.x = -0.08 * turn
