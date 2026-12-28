class_name Content
extends RefCounted
## Finds and caches all content Resources in data/: piping tips, decorations,
## tier presets and colour palettes. New content is picked up automatically
## just by dropping a .tres file into the right folder.

const TIPS_DIR: String = "res://data/tips/"
const TECHNIQUES_DIR: String = "res://data/techniques/"
const LOOKS_DIR: String = "res://data/looks/"
const DECORATIONS_DIR: String = "res://data/decorations/"
const TIER_PRESETS_DIR: String = "res://data/tiers/"
const TEXTURES_DIR: String = "res://data/textures/"
const STANDS_DIR: String = "res://data/stands/"
const PALETTES_DIR: String = "res://data/palettes/"

static var _tips: Array[TipDefinition] = []
static var _tips_by_id: Dictionary = {}
static var _techniques: Array[TechniqueDefinition] = []
static var _looks: Array[PipingLook] = []
## "tip/technique" -> the two put together.
static var _recipes: Dictionary = {}
static var _decorations: Array[Resource] = []
static var _decorations_by_id: Dictionary = {}
static var _tier_presets: Array[Resource] = []
static var _stands: Array[StandDefinition] = []
static var _palettes: Dictionary = {}
static var _textures: Array[FrostTexture] = []


static func tips() -> Array[TipDefinition]:
	if _tips.is_empty():
		for res in _load_all(TIPS_DIR):
			if res is TipDefinition:
				_tips.append(res)
		_tips.sort_custom(func(a: TipDefinition, b: TipDefinition) -> bool: return a.sort_order < b.sort_order)
		for tip in _tips:
			_tips_by_id[tip.id] = tip
	return _tips


static func tip(id: StringName) -> TipDefinition:
	tips()
	var found: TipDefinition = _tips_by_id.get(id)
	if found == null and not _tips.is_empty():
		push_warning("Unknown tip '%s', using '%s' instead" % [id, _tips[0].id])
		return _tips[0]
	return found


## The tips on the shelf (without retired ones, which only older cakes use).
static func shelf_tips() -> Array[TipDefinition]:
	return tips().filter(func(each: TipDefinition) -> bool: return not each.retired)


## The patterns the spatula can comb into frosting.
static func textures() -> Array[FrostTexture]:
	if _textures.is_empty():
		for res in _load_all(TEXTURES_DIR):
			if res is FrostTexture:
				_textures.append(res)
		_textures.sort_custom(func(a: FrostTexture, b: FrostTexture) -> bool: return a.sort_order < b.sort_order)
	return _textures


static func texture(id: StringName) -> FrostTexture:
	for each in textures():
		if each.id == id:
			return each
	return textures()[0]


static func techniques() -> Array[TechniqueDefinition]:
	if _techniques.is_empty():
		for res in _load_all(TECHNIQUES_DIR):
			if res is TechniqueDefinition:
				_techniques.append(res)
		_techniques.sort_custom(func(a: TechniqueDefinition, b: TechniqueDefinition) -> bool: return a.sort_order < b.sort_order)
	return _techniques


## The technique with this id, or null.
static func technique(id: StringName) -> TechniqueDefinition:
	for each in techniques():
		if each.id == id:
			return each
	return null


## Everything that can be piped with `for_tip`, in shelf order.
static func techniques_for(for_tip: TipDefinition) -> Array[TechniqueDefinition]:
	return techniques().filter(func(each: TechniqueDefinition) -> bool: return each.suits(for_tip))


## The ready-made things to pipe, tab by tab in shelf order.
static func looks() -> Array[PipingLook]:
	if _looks.is_empty():
		for res in _load_all(LOOKS_DIR):
			if res is PipingLook:
				_looks.append(res)
		_looks.sort_custom(func(a: PipingLook, b: PipingLook) -> bool: return a.sort_order < b.sort_order)
	return _looks


static func look(id: StringName) -> PipingLook:
	for each in looks():
		if each.id == id:
			return each
	return null


## The ready-made look with this `PipingLook.key()`, or null.
static func look_like(key: String) -> PipingLook:
	for each in looks():
		if each.key() == key:
			return each
	return null


## A tip used with a technique, as the stroke builder wants it. Without a
## technique (cakes from before they existed) it is the tip by itself.
static func recipe(tip_id: StringName, technique_id: StringName) -> TipDefinition:
	var base: TipDefinition = tip(tip_id)
	if technique_id == &"" or base == null:
		return base
	var key: String = "%s/%s" % [base.id, technique_id]
	if not _recipes.has(key):
		var how: TechniqueDefinition = technique(technique_id)
		if how == null:
			push_warning("Unknown technique '%s', using the %s tip by itself" % [technique_id, base.id])
			return base
		_recipes[key] = how.recipe(base)
	return _recipes[key]


## Decoration definitions, sorted by category (shelf tab order) then order.
static func decorations() -> Array[Resource]:
	if _decorations.is_empty():
		for res in _load_all(DECORATIONS_DIR):
			if res.has_method("validate") and "category" in res:
				_decorations.append(res)
		_decorations.sort_custom(func(a: Resource, b: Resource) -> bool:
			var rank_a: int = _category_rank(a.get("category"))
			var rank_b: int = _category_rank(b.get("category"))
			if rank_a != rank_b:
				return rank_a < rank_b
			return a.get("sort_order") < b.get("sort_order"))
		for deco in _decorations:
			_decorations_by_id[deco.get("id")] = deco
	return _decorations


static func _category_rank(category: StringName) -> int:
	for i in range(DecorationDefinition.CATEGORIES.size()):
		if DecorationDefinition.CATEGORIES[i][0] == category:
			return i
	return DecorationDefinition.CATEGORIES.size()


static func decoration(id: StringName) -> Resource:
	decorations()
	return _decorations_by_id.get(id)


static func tier_presets() -> Array[Resource]:
	if _tier_presets.is_empty():
		_tier_presets = _load_all(TIER_PRESETS_DIR)
		_tier_presets.sort_custom(func(a: Resource, b: Resource) -> bool: return a.get("sort_order") < b.get("sort_order"))
	return _tier_presets


## Every cake stand, in the order they are shown.
static func stands() -> Array[StandDefinition]:
	if _stands.is_empty():
		for res in _load_all(STANDS_DIR):
			if res is StandDefinition:
				_stands.append(res)
		_stands.sort_custom(func(a: StandDefinition, b: StandDefinition) -> bool: return a.sort_order < b.sort_order)
	return _stands


## The stand with this id, or the first one.
static func stand(id: StringName) -> StandDefinition:
	for each in stands():
		if each.id == id:
			return each
	return stands()[0]


## Every colour palette, in colour-panel tab order.
static func palettes() -> Array[Resource]:
	palette(&"")
	var out: Array[Resource] = []
	for res: Resource in _palettes.values():
		out.append(res)
	out.sort_custom(func(a: Resource, b: Resource) -> bool: return a.get("sort_order") < b.get("sort_order"))
	return out


static func palette(id: StringName) -> Resource:
	if _palettes.is_empty():
		for res in _load_all(PALETTES_DIR):
			_palettes[res.get("id")] = res
	return _palettes.get(id)


## Forgets everything loaded (used by tests and before quitting).
static func clear_cache() -> void:
	_tips.clear()
	_tips_by_id.clear()
	_techniques.clear()
	_looks.clear()
	_recipes.clear()
	_decorations.clear()
	_decorations_by_id.clear()
	_tier_presets.clear()
	_stands.clear()
	_palettes.clear()


## Loads every .tres in a folder (works in exported builds too).
static func _load_all(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var files: PackedStringArray = ResourceLoader.list_directory(dir)
	var sorted: Array = Array(files)
	sorted.sort()
	for file: String in sorted:
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var res: Resource = load(dir + file)
		if res != null:
			out.append(res)
		else:
			push_warning("Could not load content file " + dir + file)
	return out
