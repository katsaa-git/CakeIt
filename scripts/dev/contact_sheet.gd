extends SceneTree
## Puts pictures side by side for judging, one row per name, one column per
## folder (before | after). Run headless:
##   ... --headless --path . --script res://scripts/dev/contact_sheet.gd -- <out.jpg> <name,name,...> <folder> [<folder>...] [--width=960]


func _initialize() -> void:
	var width: int = 960
	var plain: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--width="):
			width = int(arg.trim_prefix("--width="))
		else:
			plain.append(arg)
	var names: PackedStringArray = plain[1].split(",")
	var folders: PackedStringArray = plain.slice(2)
	const GAP: int = 8
	var sheet: Image
	var height: int = 0
	for row in range(names.size()):
		for column in range(folders.size()):
			var path: String = folders[column].path_join(names[row] + ".png")
			if not FileAccess.file_exists(path):
				continue
			var picture := Image.load_from_file(path)
			if sheet == null:
				height = picture.get_height() * width / picture.get_width()
				sheet = Image.create_empty(folders.size() * (width + GAP) - GAP, names.size() * (height + GAP) - GAP, false, Image.FORMAT_RGB8)
				sheet.fill(Color.WHITE)
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(width, height, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, width, height), Vector2i(column * (width + GAP), row * (height + GAP)))
	if sheet == null:
		printerr("No pictures found")
		quit(1)
		return
	sheet.save_jpg(plain[0], 0.92)
	quit()
