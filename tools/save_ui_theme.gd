extends SceneTree
## Saves the UI theme (UITheme.build(), from the pieces of tools/make_ui.py) as
## assets/ui/theme.tres, the project's default theme (gui/theme/custom). Run after
## changing either:  godot --headless --path . --script res://tools/save_ui_theme.gd


func _init() -> void:
	var err := ResourceSaver.save(UITheme.build(), "res://assets/ui/theme.tres")
	print("ui theme saved: ", error_string(err))
	quit()
