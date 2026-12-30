class_name KitchenCounter
extends ItemPlace
## The place where the batter is made: a floury butcher block with everything
## standing where it always stands. Dry things at the back left, eggs and
## dairy on the right, the small bottles on a tray, and the middle clear for
## the bowl. Measuring, mixing and filling the tin all happen here, so the
## counter is handed from one step to the next.
##
## Everything on it is a child of `top`, whose y = 0 is the wood's surface.

const WORKTOP: Shader = preload("res://art/shaders/worktop.gdshader")
const THICK: float = 0.16
## Vessel -> where it stands, how it is turned, how far up it reaches and how
## wide it is to the pointer. Placed by hand; always the same.
const PLACES: Dictionary = {
	"flour_tin": [Vector3(-3.55, 0.0, -2.35), 0.16, 1.45, 0.8],
	"sugar_jar": [Vector3(-2.2, 0.0, -1.62), -0.1, 1.35, 0.46],
	"cocoa_tin": [Vector3(-4.32, 0.09, -0.62), 0.34, 1.0, 0.4],
	"vanilla_bottle": [Vector3(-3.6, 0.09, -0.32), 0.1, 0.7, 0.22],
	"milk_bottle": [Vector3(2.2, 0.0, -2.5), -0.2, 1.75, 0.36],
	"egg_bowl": [Vector3(3.5, 0.0, -1.62), 0.1, 0.55, 0.8],
	"butter_dish": [Vector3(3.15, 0.0, 0.95), -0.13, 0.55, 0.9],
	# From the pantry, only when a cake needs them. (Two of them in one cake
	# must not stand in the same place.)
	"flour_bag": [Vector3(-3.6, 0.0, 2.1), 0.3, 1.35, 0.52],
	"black_cocoa_tin": [Vector3(-2.75, 0.0, 1.95), 0.3, 1.0, 0.4],
	"colour_bottle": [Vector3(-2.5, 0.0, 1.85), -0.1, 0.7, 0.22],
	"carrots": [Vector3(-2.75, 0.0, 1.95), 0.5, 0.6, 0.6],
	"lemons": [Vector3(-2.7, 0.0, 1.95), 0.1, 0.75, 0.6],
	"punnet": [Vector3(2.05, 0.0, 2.2), 0.25, 0.5, 0.55],
	"sprinkle_jar": [Vector3(-2.75, 0.0, 2.05), 0.12, 0.85, 0.36],
}
const TRAY := Vector3(-3.98, 0.0, -0.4)
const SCRAPS := Vector3(2.28, 0.0, -0.5)
const JUG := Vector3(-2.3, 0.0, 0.95)
const CUP := Vector3(-2.75, Pantry.CUP_DEEP, -0.55)
## The little bowl for the other half of a marble cake.
const SECOND := Vector3(1.6, 0.0, 2.25)
const SECOND_SIZE: float = 0.6
const CARD_AT := Vector3(0.62, 0.0, -3.05)

var recipe: RecipeDefinition
var bowl: MixingBowl
var second: MixingBowl
var jug: MeasuringJug
var card: Node3D
## The copper cup, once it has been used.
var cup: Node3D


## `done`: everything is in the bowl already.
func setup(new_stage: BakingStage, new_recipe: RecipeDefinition, done: bool) -> void:
	name = "Counter"
	stage = new_stage
	recipe = new_recipe
	top = Node3D.new()
	top.position.y = THICK
	add_child(top)
	_build_block()
	_build_company()
	for each: IngredientDefinition in StoryContent.all(&"ingredients"):
		_put(each)
	jug = MeasuringJug.new()
	top.add_child(jug)
	jug.setup()
	jug.position = JUG
	bowl = MixingBowl.new()
	top.add_child(bowl)
	bowl.setup(recipe)
	card = Pantry.recipe_card(recipe.display_name.get_slice(" with ", 0), _lines(), "bake at %d°" % recipe.oven)
	card.position = CARD_AT
	card.rotation.y = -0.09
	top.add_child(card)
	if done:
		for id in recipe.ingredients:
			var item: CounterItem = item_of(id)
			item.used = true
			bowl.hold(item.ingredient, item.mark, recipe.eggs)
			cross_off(id, true)
		empty_dishes()
		cup = Pantry.measuring_cup()
		cup.position = CUP
		cup.rotation.y = PI * 0.8
		top.add_child(cup)
	make_tag()


## The same counter tidied up for slicing and filling: only what stands along
## the back. Its wood is at y = 0, where the cake stand stands.
static func tidied() -> Node3D:
	var root := Node3D.new()
	root.name = "TidyCounter"
	var material := ShaderMaterial.new()
	material.shader = WORKTOP
	material.set_shader_parameter("dust", [Vector4(-3.6, -1.9, 1.1, 0.5), Vector4(3.9, 1.7, 0.9, 0.3), Vector4(0.0, 0.0, 0.01, 0.0), Vector4(0.0, 0.0, 0.01, 0.0), Vector4(0.0, 0.0, 0.01, 0.0), Vector4(0.0, 0.0, 0.01, 0.0), Vector4(0.0, 0.0, 0.01, 0.0)])
	material.set_shader_parameter("wet_ring", Vector3(4.6, -1.2, 0.36))
	# (A hair above the marble, which is there too.)
	root.add_child(Pantry.node(BakeProps.rounded_box(Vector3(17.0, THICK, 9.4), 0.05), material, Vector3(0.0, 0.004 - THICK * 0.5, 0.8)))
	var pile: Array = [
		[Pantry.tool_crock(), Vector3(-2.35, 0.0, -3.1), 0.3],
		[Pantry.bowl_stack(), Vector3(4.6, 0.0, -2.9), 0.0],
		[Pantry.rolling_pin(), Vector3(-5.7, 0.0, -2.1), 1.25],
		[Pantry.tea_mug(), Vector3(4.9, 0.0, -1.2), 0.5],
	]
	for each: IngredientDefinition in StoryContent.all(&"ingredients"):
		var at: Dictionary = {"flour_tin": [Vector3(-4.55, 0.0, -2.7), 0.3], "sugar_jar": [Vector3(-3.15, 0.0, -2.1), -0.1], "milk_bottle": [Vector3(3.0, 0.0, -2.9), -0.2]}
		if at.has(each.vessel):
			pile.append([Pantry.vessel(each), at[each.vessel][0], at[each.vessel][1]])
	for each: Array in pile:
		var thing: Node3D = each[0]
		thing.position = each[1]
		thing.rotation.y = each[2]
		root.add_child(thing)
	return root


func _build_block() -> void:
	var material := ShaderMaterial.new()
	material.shader = WORKTOP
	# Where flour has been: round its tin, before the bowl, a swept corner.
	material.set_shader_parameter("dust", [Vector4(-2.9, -1.5, 1.25, 0.75), Vector4(-0.9, 1.65, 1.5, 0.62), Vector4(1.0, 1.35, 0.85, 0.35), Vector4(-1.7, 0.3, 0.9, 0.4), Vector4(1.6, -1.75, 0.7, 0.28), Vector4(4.9, 1.9, 0.8, 0.2), Vector4(-4.6, 1.8, 0.9, 0.3)])
	material.set_shader_parameter("wet_ring", Vector3(4.55, 0.1 - 0.5, 0.36))
	top.add_child(Pantry.node(BakeProps.rounded_box(Vector3(14.6, THICK, 6.9), 0.05), material, Vector3(0.0, -THICK * 0.5, -0.45)))


## What makes it somebody's kitchen. (One mesh per material: it never moves.)
func _build_company() -> void:
	var group := Node3D.new()
	group.name = "Company"
	top.add_child(group)
	var towel: MeshInstance3D = Pantry.folded_towel(Vector2(1.9, 1.35), KitchenProps.BLUE)
	var pile: Array = [
		[Pantry.tray(Vector2(1.66, 1.06)), TRAY, 0.2],
		[Pantry.spoons(), TRAY + Vector3(0.12, 0.09, 0.14), 0.5],
		[Pantry.tool_crock(), Vector3(-1.02, 0.0, -3.0), 0.3],
		[Pantry.bowl_stack(), Vector3(4.95, 0.0, -3.0), 0.0],
		[towel, Vector3(4.95, 0.0, 1.5), -0.32],
		[Pantry.honey_saucer(), Vector3(-3.85, 0.0, 1.25), 0.4],
		[Pantry.scrap_bowl(), SCRAPS, 0.0],
		[Pantry.tea_mug(), Vector3(5.15, 0.0, -0.62), 0.5],
		[Pantry.rolling_pin(), Vector3(-5.6, 0.0, -2.2), 1.25],
	]
	for each: Array in pile:
		var thing: Node3D = each[0]
		thing.position = each[1]
		thing.rotation.y = each[2]
		group.add_child(thing)


func _put(ingredient: IngredientDefinition) -> void:
	# (Things from the pantry only come out for a cake that needs them.)
	if not PLACES.has(ingredient.vessel) or ingredient.home == IngredientDefinition.Home.PANTRY and not recipe.everything().has(ingredient.id):
		return
	var item: CounterItem = place(ingredient, PLACES[ingredient.vessel])
	var index: int = recipe.ingredients.find(ingredient.id)
	item.needed = index >= 0
	item.later = index < 0 and recipe.specials.has(ingredient.id)
	if item.needed:
		item.mark = recipe.marks[index]


func _lines() -> PackedStringArray:
	var out := PackedStringArray()
	for id in recipe.everything():
		var each: IngredientDefinition = StoryContent.ingredient(id)
		var words: String = each.display_name.to_lower()
		out.append("%d %s" % [recipe.eggs, words if recipe.eggs > 1 else words.trim_suffix("s")] if each.kind == IngredientDefinition.Kind.EGG else words)
	return out


func is_ready() -> bool:
	for item in items:
		if item.needed and not item.used:
			return false
	return true


## The second bowl, `full` of the pale batter.
func bring_second_bowl(full: float) -> MixingBowl:
	if second == null:
		second = MixingBowl.new()
		second.scale = Vector3.ONE * SECOND_SIZE
		top.add_child(second)
		second.setup(recipe, Pantry.mixing_bowl(true))
		second.smooth_out()
		second.position = SECOND
	second.show_left(full, 0.0)
	return second


## A pencil line through it on the card.
func cross_off(id: StringName, at_once: bool = false) -> void:
	var line := card.find_child("Line%d" % recipe.everything().find(id), true, false) as Node3D
	if line == null:
		return
	line.visible = true
	if not at_once:
		line.scale.x = 0.01
		line.create_tween().tween_property(line, "scale:x", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
		stage.play(&"pencil", -11.0)


## The butter that was cut and the eggs that were cracked are gone.
func empty_dishes() -> void:
	for item in items:
		if not item.used:
			continue
		if item.ingredient.kind == IngredientDefinition.Kind.EGG:
			for k in range(recipe.eggs):
				(item.node.get_node("Egg%d" % k) as Node3D).visible = false
		elif item.ingredient.kind == IngredientDefinition.Kind.BUTTER:
			var butter := item.node.get_node("Butter") as MeshInstance3D
			butter.mesh = KitchenProps.butter_piece(1.0 - item.mark)
			butter.position.x = Pantry.BUTTER_AT.x - KitchenProps.BLOCK.x * item.mark * 0.5


## The jug and the cup move over, for a mixer or the tin.
func make_room() -> void:
	for each: Array in [[jug, Vector3(-5.35, 0.0, 1.75)], [cup, Vector3(-5.4, Pantry.CUP_DEEP, 0.45)]]:
		var thing: Node3D = each[0]
		if thing != null and is_instance_valid(thing):
			thing.create_tween().tween_property(thing, "position", each[1], 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Back where it belongs.
func put_back(item: CounterItem, seconds: float = 0.45) -> void:
	var tween: Tween = item.node.create_tween().set_parallel(true)
	tween.tween_property(item.node, "position", item.place, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(item.node, "rotation", Vector3(0.0, item.turn, 0.0), seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_callback(func() -> void:
		item.taken = false
		item.lift = 0.0
		stage.play(&"tock", -11.0, 0.8))
