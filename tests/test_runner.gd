extends SceneTree
## Headless checks for the decorating core. Run from the project folder:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_runner.gd
## Every file in tests/ ending in "_tests.gd" is a suite; every method in it
## starting with "test_" is run. Exits with code 0 when everything passes.
## Add `-- --only=decoration,shimmer` to run some suites, or `--skip=` to leave
## some out. `-- --share=1/4` runs every fourth test: start four runs with
## 1/4 to 4/4 side by side and together they cover everything, much sooner.

var _failures: int = 0
var _checks: int = 0
var _current: String = ""


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	var files: Array = Array(DirAccess.get_files_at("res://tests/"))
	files.sort()
	var only := PackedStringArray()
	var skip := PackedStringArray()
	var share := Vector2i(1, 1)
	var test_index: int = 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",", false)
		elif argument.begins_with("--skip="):
			skip = argument.trim_prefix("--skip=").split(",", false)
		elif argument.begins_with("--share="):
			var parts: PackedStringArray = argument.trim_prefix("--share=").split("/")
			share = Vector2i(int(parts[0]), int(parts[1]))
	for file: String in files:
		if not file.ends_with("_tests.gd"):
			continue
		var suite_name: String = file.trim_suffix("_tests.gd")
		if skip.has(suite_name) or (not only.is_empty() and not only.has(suite_name)):
			continue
		var suite_started: int = Time.get_ticks_msec()
		var suite: Object = load("res://tests/" + file).new()
		suite.set("runner", self)
		print("- " + file.get_basename())
		for method in suite.get_method_list():
			var name: String = method["name"]
			if name.begins_with("test_"):
				test_index += 1
				if test_index % share.y != share.x % share.y:
					continue
				_current = "%s.%s" % [file.get_basename(), name]
				suite.call(name)
		print("  %d ms" % (Time.get_ticks_msec() - suite_started))
	var ms: int = Time.get_ticks_msec() - started
	Content.clear_cache()
	StoryContent.clear_cache()
	if _failures == 0:
		print("ALL TESTS PASSED (%d checks in %d ms)" % [_checks, ms])
	else:
		printerr("%d CHECK(S) FAILED out of %d" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL [%s] %s" % [_current, message])
