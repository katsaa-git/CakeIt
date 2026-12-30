class_name StoryContent
extends RefCounted
## Finds everything the Story is made of in data/: customers, orders, recipes,
## ingredients, kitchen equipment and unlock sets. A new .tres file in the right folder is all it
## takes to add one.

const FOLDERS: Dictionary = {
	&"customers": "res://data/customers/",
	&"orders": "res://data/orders/",
	&"recipes": "res://data/recipes/",
	&"ingredients": "res://data/ingredients/",
	&"unlocks": "res://data/unlocks/",
	&"kitchen": "res://data/kitchen/",
}

static var _found: Dictionary = {}


static func all(kind: StringName) -> Array[Resource]:
	if not _found.has(kind):
		var list: Array[Resource] = Content._load_all(FOLDERS[kind])
		if kind in [&"orders", &"unlocks", &"kitchen", &"recipes"]:
			list.sort_custom(func(a: Resource, b: Resource) -> bool: return a.get("sort_order") < b.get("sort_order"))
		_found[kind] = list
	return _found[kind]


static func _one(kind: StringName, id: StringName) -> Resource:
	for each in all(kind):
		if each.get("id") == id:
			return each
	return null


static func customer(id: StringName) -> CustomerDefinition:
	return _one(&"customers", id) as CustomerDefinition


static func recipe(id: StringName) -> RecipeDefinition:
	return _one(&"recipes", id) as RecipeDefinition


## The recipes that may be baked while these seasons are open, in the book's order.
static func recipes_in(seasons: Array[StringName]) -> Array[RecipeDefinition]:
	var out: Array[RecipeDefinition] = []
	for each: RecipeDefinition in all(&"recipes"):
		if seasons.has(each.season):
			out.append(each)
	return out


static func ingredient(id: StringName) -> IngredientDefinition:
	return _one(&"ingredients", id) as IngredientDefinition


static func unlock_set(id: StringName) -> UnlockSet:
	return _one(&"unlocks", id) as UnlockSet


static func equipment(id: StringName) -> EquipmentDefinition:
	return _one(&"kitchen", id) as EquipmentDefinition


## The order with this place in the Story, or null after the last one.
static func order(index: int) -> OrderDefinition:
	var orders: Array[Resource] = all(&"orders")
	return orders[index] as OrderDefinition if index >= 0 and index < orders.size() else null


static func clear_cache() -> void:
	_found.clear()
