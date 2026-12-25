extends SceneTree
## Writes the licences that have to go with the exe: Godot's own, those of the
## libraries in it, the font's and where the recorded sounds are from.
## Godot --headless --path . --script tools/licenses.gd -- OUT.txt


func _init() -> void:
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	_heading(out, "MICE BY MOONLIGHT - LICENCES OF WHAT IT IS MADE WITH")
	_heading(out, "Godot Engine (https://godotengine.org)")
	out.store_line(Engine.get_license_text())
	_heading(out, "The Raleway font")
	out.store_line(FileAccess.get_file_as_string("res://assets/fonts/OFL.txt"))
	_heading(out, "Recorded sounds and music")
	out.store_line("All CC0 (public domain):")
	for line in FileAccess.get_file_as_string("res://assets/sounds/CREDITS.md").split("\n"):
		if "https://" in line and line.begins_with("|"):
			var cells := line.split("|")
			out.store_line("- %s, %s" % [cells[2].strip_edges(), cells[3].strip_edges()])
	_heading(out, "Libraries in Godot Engine")
	for library: Dictionary in Engine.get_copyright_info():
		out.store_line(library["name"])
		for part: Dictionary in library["parts"]:
			for owner: String in part["copyright"]:
				out.store_line("    (c) " + owner)
			out.store_line("    Licence: " + part["license"])
	var texts := Engine.get_license_info()
	for title: String in texts:
		_heading(out, title)
		out.store_line(texts[title])
	quit()


func _heading(out: FileAccess, title: String) -> void:
	out.store_line("\n%s\n%s\n" % [title, "-".repeat(title.length())])
