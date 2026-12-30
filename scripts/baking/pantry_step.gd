extends BakeStep
## The pantry: a tall painted cupboard whose doors swing open once for each
## cake. Take what the recipe needs; it goes onto the tray and stands on the
## counter afterwards. Flour, sugar, butter, eggs, milk, cocoa and vanilla are
## always on the counter, so a cake that needs nothing else never comes here.
##
## What no open recipe uses yet is simply not on the shelves.

const ELSEWHERE: bool = true
const CARE: float = 1.0
const TOP: float = 6.25
const HALF: float = 4.25
const DEEP: float = 1.85
## Shelf boards, by the height of their upper side.
const SHELVES: Array[float] = [0.0, 2.15, 4.2]
## Vessel -> where it stands, how it is turned, how far up it reaches and how
## wide it is to the pointer (as in KitchenCounter.PLACES).
const PLACES: Dictionary = {
	"sprinkle_jar": [Vector3(0.55, 2.15, -0.75), -0.1, 0.9, 0.38],
	"black_cocoa_tin": [Vector3(-0.65, 2.15, -0.95), 0.14, 1.0, 0.42],
	"colour_bottle": [Vector3(1.4, 2.15, -0.7), -0.15, 0.7, 0.26],
	"flour_bag": [Vector3(2.5, 2.15, -0.95), -0.08, 1.35, 0.55],
	"lemons": [Vector3(-1.85, 0.0, -0.85), 0.2, 0.8, 0.62],
	"punnet": [Vector3(0.1, 0.0, -0.95), -0.12, 0.5, 0.55],
	"carrots": [Vector3(2.35, 0.0, -0.8), -0.2, 0.65, 0.8],
}
const TRAY := Vector3(0.0, 0.0, 0.95)

const PAINT := Color(0.6, 0.66, 0.55)
const INSIDE := Color(0.87, 0.82, 0.7)

var shelves: ItemPlace

var _doors: Array[Node3D] = []
var _taken: int = 0
var _open: bool = false


func hint() -> String:
	var names := PackedStringArray()
	for id in recipe.from_pantry():
		names.append(StoryContent.ingredient(id).display_name.to_lower())
	return "From the pantry: %s" % " and ".join([", ".join(names.slice(0, -1)), names[-1]] if names.size() > 1 else names)


func build() -> void:
	shelves = ItemPlace.new()
	shelves.stage = stage
	shelves.top = shelves
	add_child(shelves)
	_build_cupboard()
	_build_company()
	var needed: Array[StringName] = recipe.from_pantry()
	for ingredient in _in_stock():
		if not PLACES.has(ingredient.vessel):
			continue
		var at: Array = (PLACES[ingredient.vessel] as Array).duplicate()
		var wanted: bool = needed.has(ingredient.id)
		if wanted:
			# A hand's width forward, where the light falls on it.
			at[0] = (at[0] as Vector3) + Vector3(0.0, 0.0, 0.4)
		var item: CounterItem = shelves.place(ingredient, at)
		item.needed = wanted
		if wanted:
			_light(item)
	shelves.make_tag()
	stage.look(Vector3(0.0, 2.75, 0.0), 0.1, 14.5)
	_open_doors()


## Everything from the pantry that some recipe in the book uses.
func _in_stock() -> Array[IngredientDefinition]:
	var out: Array[IngredientDefinition] = []
	var known: Array[RecipeDefinition] = stage.open_recipes.duplicate()
	if not known.has(recipe):
		known.append(recipe)
	for each in known:
		for id in each.from_pantry():
			var one: IngredientDefinition = StoryContent.ingredient(id)
			if not out.has(one):
				out.append(one)
	return out


## Soft and warm, as if the window just reached it.
func _light(item: CounterItem) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.62)
	# (Pale paper needs less of it. It comes up as the doors open, or it would shine through them.)
	lamp.light_energy = 0.0
	create_tween().tween_property(lamp, "light_energy", 4.5 if item.ingredient.vessel == "flour_bag" else 9.0, 0.6).set_delay(0.75)
	lamp.spot_range = 5.0
	lamp.spot_angle = 15.0
	lamp.spot_angle_attenuation = 1.6
	lamp.position = item.place + Vector3(-0.9, 1.5, 3.0)
	add_child(lamp)
	lamp.look_at_from_position(lamp.position, item.place + Vector3(0.0, 0.35, 0.0))
	lamp.name = "Warm_%s" % item.ingredient.id


func _open_doors() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(0.5)
	tween.tween_callback(stage.play.bind(&"tok", -8.0, 0.7))
	for k in range(2):
		var side: float = -1.0 if k == 0 else 1.0
		var swing: PropertyTweener = tween.tween_property(_doors[k], "rotation:y", side * 1.92, 0.95) if k == 0 else tween.parallel().tween_property(_doors[k], "rotation:y", side * 1.98, 1.05)
		swing.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_callback(stage.play.bind(&"swish", -12.0, 0.6))
	tween.tween_callback(func() -> void:
		_open = true
		shelves.choosing = true)


# --- Taking things ----------------------------------------------------------------------------

func press() -> void:
	if not _open:
		return
	var item: CounterItem = shelves.pointed_at()
	if item == null:
		return
	if not item.needed:
		shelves.shake(item)
		stage.play(&"tock", -12.0, 1.1)
		stage.hint_changed.emit("No %s in this one" % item.ingredient.display_name.to_lower())
		return
	stage.begun()
	item.taken = true
	item.used = true
	var count: int = recipe.from_pantry().size()
	var goal: Vector3 = TRAY + Vector3((float(_taken) - float(count - 1) * 0.5) * 1.05, 0.09, 0.0)
	_taken += 1
	stage.play(&"tok", -8.0, 1.1)
	var from: Vector3 = item.node.position
	var tween: Tween = item.node.create_tween()
	tween.tween_property(item.node, "position", from + Vector3(0.0, 0.22, 0.5), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var out: Vector3 = from + Vector3(0.0, 0.22, 0.5)
	tween.tween_method(func(t: float) -> void:
		item.node.position = out.lerp(goal, t) + Vector3(0.0, sin(t * PI) * 0.35, sin(t * PI) * 0.7), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(item.node, "rotation", Vector3(0.0, 0.12, 0.0), 0.5)
	tween.tween_callback(func() -> void:
		stage.play(&"tock", -7.0, 1.0)
		if _taken >= count:
			stage.finish(CARE, 0.55))
	var lamp := get_node_or_null("Warm_%s" % item.ingredient.id) as SpotLight3D
	if lamp != null:
		lamp.create_tween().tween_property(lamp, "light_energy", 0.0, 0.5)


# --- The cupboard --------------------------------------------------------------------------------

func _build_cupboard() -> void:
	var paint: StandardMaterial3D = Materials.standard(PAINT, 0.62)
	var inside: StandardMaterial3D = Materials.standard(INSIDE, 0.85)
	var plaster: StandardMaterial3D = Materials.standard(Color(0.95, 0.88, 0.81), 0.92)
	var board: ShaderMaterial = Pantry.wood("pantry", Color(0.74, 0.57, 0.4), Color(0.55, 0.38, 0.25), 0)
	# The wall it is built into.
	for each: Array in [[Vector3(20.0, 16.0, 0.3), Vector3(-HALF - 10.25, 3.0, -0.25)], [Vector3(20.0, 16.0, 0.3), Vector3(HALF + 10.25, 3.0, -0.25)], [Vector3(10.0, 6.0, 0.3), Vector3(0.0, TOP + 3.3, -0.25)]]:
		var wall := _box(each[0], each[1], plaster)
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Boarded inside.
	_box(Vector3(HALF * 2.0 + 0.4, TOP + 0.6, 0.1), Vector3(0.0, TOP * 0.5, -DEEP - 0.05), inside)
	var groove: StandardMaterial3D = Materials.standard(INSIDE.darkened(0.22), 0.9)
	for k in range(13):
		_box(Vector3(0.022, TOP, 0.012), Vector3(-HALF + HALF * 2.0 * (float(k) + 0.5) / 13.0, TOP * 0.5, -DEEP + 0.004), groove)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.12, TOP + 0.4, DEEP), Vector3(side * (HALF + 0.04), TOP * 0.5, -DEEP * 0.5), inside)
		add_child(Pantry.node(BakeProps.rounded_box(Vector3(0.42, TOP + 0.5, 0.26), 0.05), paint, Vector3(side * (HALF + 0.17), TOP * 0.5, 0.0)))
	add_child(Pantry.node(BakeProps.rounded_box(Vector3(HALF * 2.0 + 0.8, 0.46, 0.28), 0.05), paint, Vector3(0.0, TOP + 0.12, 0.0)))
	add_child(Pantry.node(BakeProps.rounded_box(Vector3(HALF * 2.0 + 1.1, 0.16, 0.5), 0.06), paint, Vector3(0.0, TOP + 0.42, 0.08)))
	# The two upper shelves, each with a paper edge cut in scallops.
	for y in SHELVES.slice(1):
		add_child(Pantry.node(BakeProps.rounded_box(Vector3(HALF * 2.0, 0.13, DEEP - 0.12), 0.03), board, Vector3(0.0, y - 0.065, -DEEP * 0.5 - 0.04)))
		var edge := Pantry.node(Pantry.kept("shelf_paper", _paper_edge), Materials.standard(Color(0.94, 0.9, 0.81), 0.95), Vector3(0.0, y - 0.01, -0.085))
		add_child(edge)
	# A deep board below, where the tray waits.
	add_child(Pantry.node(BakeProps.rounded_box(Vector3(HALF * 2.0 + 1.6, 0.2, DEEP + 1.9), 0.06), board, Vector3(0.0, -0.1, 0.0)))
	_box(Vector3(HALF * 2.0 + 1.3, 5.0, 1.4), Vector3(0.0, -2.7, 0.75), paint)
	var tray: Node3D = Pantry.tray(Vector2(2.5, 1.2))
	tray.position = TRAY
	add_child(tray)
	for k in range(2):
		add_child(_door(-1.0 if k == 0 else 1.0, paint))


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var out: MeshInstance3D = Pantry.node(box, material, at)
	add_child(out)
	return out


static func _paper_edge() -> ArrayMesh:
	var out := MeshArrays.new()
	var count: int = 22
	DecorationBuilder.add_surface(out, 4, count * 10, func(u: float, v: float) -> Vector3:
		var x: float = (u - 0.5) * HALF * 2.0
		var low: float = 0.13 + 0.1 * absf(sin(u * PI * float(count)))
		return Vector3(x, -low * (1.0 - v), 0.03 + 0.012 * sin(u * 40.0) * (1.0 - v)),
		func(_u: float, _v: float) -> Color: return Color.WHITE, Callable(), true)
	return out.to_mesh()


## A door with two panels and a wooden knob, hung at its outer edge.
func _door(side: float, paint: Material) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = Vector3(side * (HALF + 0.02), 0.06, 0.16)
	var wide: float = HALF
	var tall: float = TOP - 0.16
	var middle := Vector3(-side * wide * 0.5, tall * 0.5, 0.0)
	hinge.add_child(Pantry.node(BakeProps.rounded_box(Vector3(wide - 0.05, tall, 0.12), 0.03), paint, middle))
	for face: float in [1.0, -1.0]:
		for part: Array in [[tall * 0.27, tall * 0.42], [tall * 0.745, tall * 0.42]]:
			var frame := Pantry.node(KitchenProps.frame(Vector2(wide - 0.6, float(part[1])), Vector2(wide - 0.95, float(part[1]) - 0.35), 0.06, 0.04, 0.05, 0.02), paint, Vector3(middle.x, part[0], face * 0.06))
			frame.rotation.y = 0.0 if face > 0.0 else PI
			hinge.add_child(frame)
	var knob := Pantry.node(Props._lathe([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.06, 0.08), Vector2(0.13, 0.15), Vector2(0.1, 0.24), Vector2(0.0, 0.26)], 28), Pantry.beech(1), Vector3(-side * (wide - 0.3), tall * 0.46, 0.06))
	knob.rotation.x = PI * 0.5
	hinge.add_child(knob)
	_doors.append(hinge)
	return hinge


## What has always been in there. It only keeps the ingredients company.
func _build_company() -> void:
	# (A smaller one than on the counter: its spoons have to fit under the shelf.)
	var crock: Node3D = Pantry.tool_crock()
	crock.scale = Vector3.ONE * 0.74
	var pile: Array = [
		[ShelfThings.tins(), Vector3(-2.9, 4.2, -0.95), 0.2],
		[ShelfThings.books(), Vector3(-1.2, 4.2, -1.0), 0.0],
		[Pantry.bowl_stack(), Vector3(1.35, 4.2, -0.95), 0.4],
		[Pantry.tea_mug(), Vector3(2.85, 4.2, -0.85), 0.7],
		[Pantry.tea_mug(), Vector3(3.6, 4.2, -1.05), 0.2],
		[ShelfThings.jam_jar(Color(0.55, 0.1, 0.13), Color(0.86, 0.79, 0.66), "plum"), Vector3(-3.55, 2.15, -0.95), 0.12],
		[ShelfThings.jam_jar(Color(0.85, 0.42, 0.1), Color(0.6, 0.66, 0.68), "apricot"), Vector3(-2.65, 2.15, -0.7), -0.16],
		[ShelfThings.jam_jar(Color(0.35, 0.08, 0.2), Color(0.78, 0.56, 0.48), "currant"), Vector3(-1.85, 2.15, -1.15), 0.05],
		[ShelfThings.jam_jar(Color(0.86, 0.55, 0.12), Color(0.68, 0.71, 0.6), "honey"), Vector3(3.6, 2.15, -1.0), -0.1],
		[crock, Vector3(-3.4, 0.0, -0.7), 0.6],
	]
	# (Where fruit will lie once its season has come.)
	var vessels: Array = _in_stock().map(func(each: IngredientDefinition) -> String: return each.vessel)
	if not vessels.has("lemons"):
		pile.append([Pantry.scrap_bowl(), Vector3(-1.95, 0.0, -0.75), 0.0])
	if not vessels.has("carrots"):
		pile.append([Pantry.rolling_pin(), Vector3(2.5, 0.0, -0.6), 0.14])
	for each: Array in pile:
		var thing: Node3D = each[0]
		thing.position = each[1]
		thing.rotation.y = each[2]
		add_child(thing)
