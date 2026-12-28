extends RefCounted
## Ready-made things to pipe, and the player's favourites.

const FILE: String = "user://test_favourites.cfg"

var runner: Object


func check(condition: bool, message: String) -> void:
	runner.check(condition, message)


func test_all_looks_are_valid() -> void:
	var ids: Dictionary = {}
	var keys: Dictionary = {}
	var tabs: Array = PipingLook.CATEGORIES.map(func(entry: Array) -> StringName: return entry[0])
	check(Content.looks().size() >= 30, "a good choice of looks (%d)" % Content.looks().size())
	for look in Content.looks():
		check(look.validate().is_empty(), "%s is valid %s" % [look.id, look.validate()])
		check(not ids.has(look.id), "look id %s is unique" % look.id)
		check(not keys.has(look.key()), "%s is not the same as %s" % [look.id, keys.get(look.key())])
		check(tabs.has(look.category), "%s is on a tab" % look.id)
		check(not look.description.is_empty(), "%s says what it does" % look.id)
		ids[look.id] = true
		keys[look.key()] = look.id


## No tip is left out of the simple shelf's reach by accident: whatever has no
## look must be a mere variation.
func test_looks_cover_every_family() -> void:
	var families: Dictionary = {}
	for look in Content.looks():
		families[Content.tip(look.tip).family] = true
	for tip in Content.shelf_tips():
		if tip.family != &"multi":
			check(families.has(tip.family), "there is a look for %s tips" % tip.family)


func _context() -> EditorContext:
	var context := EditorContext.new()
	context.tip = Content.tips()[0]
	context.technique = Content.technique(&"line")
	return context


func test_a_look_sets_everything_and_reads_back() -> void:
	var context: EditorContext = _context()
	for look in Content.looks():
		look.apply(context)
		var now: PipingLook = PipingLook.of(context)
		check(now.key() == look.key() and now.display_name == look.display_name, "%s is in the hand" % look.id)
		check(context.size_index == look.size_index, "%s has its size" % look.id)
	Content.look(&"line").apply(context)
	check(not context.repeat_around and not context.route.is_curved(), "nothing lingers from the look before")


func test_full_ring_stays_for_borders_only() -> void:
	var context: EditorContext = _context()
	Content.look(&"shell_border").apply(context)
	context.set_guide(PipingGuides.Mode.RING)
	Content.look(&"pearls").apply(context)
	check(context.guide == PipingGuides.Mode.RING, "another border keeps the full ring")
	Content.look(&"rose").apply(context)
	check(context.guide == PipingGuides.Mode.GUIDED, "a rose lands where it is clicked")


func test_tab_goes_through_the_looks() -> void:
	var context: EditorContext = _context()
	context.looks_at_hand.assign([Content.look(&"pearls"), Content.look(&"rope")])
	context.cycle_tip(1)
	check(PipingLook.of(context).key() == Content.look(&"pearls").key(), "from something else to the first")
	context.cycle_tip(1)
	check(PipingLook.of(context).key() == Content.look(&"rope").key(), "then the next")
	context.cycle_tip(1)
	check(PipingLook.of(context).key() == Content.look(&"pearls").key(), "and round again")


func test_favourites_are_kept() -> void:
	DirAccess.remove_absolute(FILE)
	var mine := Favourites.new()
	mine.load_from(FILE)
	check(mine.looks.is_empty() and mine.pieces.is_empty(), "nothing at first")
	mine.toggle_look(Content.look(&"rope"))
	var context: EditorContext = _context()
	context.set_tip(Content.tip(&"french_star"))
	context.set_technique(Content.technique(&"heart"))
	context.adjust_size(1.13)
	context.set_course(PipingGuides.Course.WAVES)
	mine.toggle_look(PipingLook.of(context))
	mine.toggle_piece(&"strawberry")
	for i in range(12):
		mine.used_look(Content.looks()[i])
		mine.used_piece((Content.decorations()[i] as DecorationDefinition).id)
	check(mine.recent_looks.size() == Favourites.RECENT and mine.recent_pieces.size() == Favourites.RECENT, "only the last few are remembered")
	var again := Favourites.new()
	again.load_from(FILE)
	check(again.looks.size() == 2 and again.pieces == mine.pieces, "hearts are still there next time")
	check(again.recent_pieces == mine.recent_pieces, "and the last used, in order")
	if again.looks.size() == 2:
		var other: EditorContext = _context()
		again.looks[1].apply(other)
		check(is_equal_approx(other.size, context.size) and other.route.course == PipingGuides.Course.WAVES and other.tip.id == &"french_star", "your own mix comes back exactly")
	check(again.looks_to_show()[0].key() == Content.look(&"rope").key(), "hearts come first")
	again.toggle_look(Content.look(&"rope"))
	check(not again.likes_look(Content.look(&"rope")) and again.looks.size() == 1, "a second click takes the heart away")
	DirAccess.remove_absolute(FILE)


func test_a_damaged_file_does_no_harm() -> void:
	var file := ConfigFile.new()
	file.set_value("piping", "hearts", ["nonsense", {"tip": "no_such_tip", "technique": "line", "name": "x"}, {"tip": "leaf", "technique": "shell", "name": "x"}, Content.look(&"rope").to_data()])
	file.set_value("decorations", "hearts", ["no_such_piece", "strawberry", 7])
	file.save(FILE)
	var mine := Favourites.new()
	mine.load_from(FILE)
	check(mine.looks.size() == 1 and mine.pieces.size() == 1, "only what the game still knows is kept")
	DirAccess.remove_absolute(FILE)
