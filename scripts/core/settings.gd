class_name Settings
extends RefCounted
## Player settings kept between sessions in user://settings.cfg:
## sound volumes (0..1), the window and the last cake. Read once at start-up; saved whenever they change.

const PATH: String = "user://settings.cfg"
const MIN_UI_SCALE: float = 0.8
const MAX_UI_SCALE: float = 1.2

## Defaults: effects fairly present, the seaside ambience barely there.
static var master: float = 0.8
static var effects: float = 0.8
static var ambience: float = 0.45
static var fullscreen: bool = false
## Size of the interface (1 = normal).
static var ui_scale: float = 1.0
## The cake that was on the stand when the game closed.
static var last_cake: String = ""

## The piping shelf shows every tip and technique instead of ready-made looks.
static var all_tips: bool = false
## The walk through a first cake was finished or waved away.
static var first_cake_done: bool = false

## Started by a developer tool: nothing of the player's is written.
static var hands_off: bool = false

static var _loaded: bool = false


static func load_settings(path: String = PATH) -> void:
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	master = clampf(float(file.get_value("sound", "master", master)), 0.0, 1.0)
	effects = clampf(float(file.get_value("sound", "effects", effects)), 0.0, 1.0)
	ambience = clampf(float(file.get_value("sound", "ambience", ambience)), 0.0, 1.0)
	fullscreen = bool(file.get_value("window", "fullscreen", fullscreen))
	ui_scale = clampf(float(file.get_value("window", "ui_scale", ui_scale)), MIN_UI_SCALE, MAX_UI_SCALE)
	all_tips = bool(file.get_value("piping", "all_tips", all_tips))
	first_cake_done = bool(file.get_value("cakes", "first_done", first_cake_done))
	last_cake = String(file.get_value("cakes", "last", last_cake))


static func save_settings(path: String = PATH) -> void:
	if hands_off and path == PATH:
		return
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("sound", "master", snappedf(master, 0.01))
	file.set_value("sound", "effects", snappedf(effects, 0.01))
	file.set_value("sound", "ambience", snappedf(ambience, 0.01))
	file.set_value("window", "fullscreen", fullscreen)
	file.set_value("window", "ui_scale", snappedf(ui_scale, 0.01))
	file.set_value("cakes", "last", last_cake)
	file.set_value("cakes", "first_done", first_cake_done)
	file.set_value("piping", "all_tips", all_tips)
	file.save(path)


## Puts the window settings into effect.
static func apply_window(window: Window) -> void:
	ensure_loaded()
	var wanted: Window.Mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if fullscreen != (window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN):
		window.mode = wanted
	window.content_scale_factor = ui_scale


static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()


## A volume by name ("master", "effects" or "ambience").
static func volume(key: String) -> float:
	ensure_loaded()
	match key:
		"master":
			return master
		"effects":
			return effects
		"ambience":
			return ambience
	return 0.0


static func set_volume(key: String, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match key:
		"master":
			master = value
		"effects":
			effects = value
		"ambience":
			ambience = value
