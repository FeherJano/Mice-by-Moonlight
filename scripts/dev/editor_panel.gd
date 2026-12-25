class_name EditorPanel
extends PanelContainer
## The map editor's panel, on the left: palette, tool, brush size, diagonal walls,
## stairs' length, levels (go to, remove), new empty map, save and load, play test, back to the
## menu. See MapEditor.

const WIDTH := 250.0

var editor: MapEditor

var _palette: ItemList
var _status: Label
var _load_option: OptionButton
var _level_option: OptionButton
var _name_edit: LineEdit


func _ready() -> void:
	theme = UITheme.compact()
	theme_type_variation = &"HudPanel"
	position = Vector2(12.0, 48.0)
	custom_minimum_size = Vector2(WIDTH, 0.0)

	var column := VBoxContainer.new()
	add_child(column)
	_label(column, "MAP EDITOR", true)
	_label(column, "Left: paint, place   Right: erase", false)
	_palette = ItemList.new()
	_palette.custom_minimum_size = Vector2(WIDTH, 130.0)
	_palette.focus_mode = Control.FOCUS_NONE
	_palette.add_item("(erase)")
	_palette.set_item_metadata(0, WallKind.EMPTY)
	for entry: Array in [["indoor floor", MapEditor.INDOOR_FLOOR], ["outdoor floor", MapEditor.OUTDOOR_FLOOR],
			["open air (upper floors)", WallKind.AIR]]:
		var index := _palette.add_item(entry[0])
		_palette.set_item_metadata(index, entry[1])
	for kind in range(1, WallKind._DATA.size()):
		if not WallKind._DATA.has(kind) or kind in [WallKind.AIR, WallKind.STAIRS]:
			continue
		var index := _palette.add_item(WallKind.name_of(kind))
		_palette.set_item_metadata(index, kind)
		_palette.set_item_icon(index, _swatch(WallKind.color(kind)))
		if kind == editor.paint:
			_palette.select(index)
	_palette.item_selected.connect(func(index: int) -> void: editor.paint = _palette.get_item_metadata(index))
	column.add_child(_palette)

	var tools := OptionButton.new()
	for name: String in MapEditor.TOOL_NAMES:
		tools.add_item(name)
	tools.focus_mode = Control.FOCUS_NONE
	tools.item_selected.connect(func(index: int) -> void: editor.tool = index as MapEditor.Tool)
	_row(column, "Tool", tools)
	var size := SpinBox.new()
	size.min_value = 1
	size.max_value = 9
	size.value = editor.brush
	size.value_changed.connect(func(value: float) -> void: editor.brush = int(value))
	_row(column, "Brush", size)
	var diagonal := CheckBox.new()
	diagonal.text = "Diagonal walls"
	diagonal.focus_mode = Control.FOCUS_NONE
	diagonal.toggled.connect(func(on: bool) -> void: editor.diagonal = on)
	column.add_child(diagonal)

	var length := SpinBox.new()
	length.min_value = 4
	length.max_value = 12
	length.value = editor.stairs_length
	length.value_changed.connect(func(value: float) -> void: editor.stairs_length = int(value))
	_row(column, "Stairs", length)

	_level_option = OptionButton.new()
	_level_option.focus_mode = Control.FOCUS_NONE
	_level_option.item_selected.connect(func(index: int) -> void: editor.game.go_to_level(index))
	_row(column, "Level", _level_option)
	_button(_level_option.get_parent(), "Remove", func() -> void: editor.remove_level(_level_option.selected))

	_label(column, "Map", true)
	var width := SpinBox.new()
	width.min_value = 40
	width.max_value = 400
	width.step = 10
	width.value = 120
	var height := SpinBox.new()
	height.min_value = 40
	height.max_value = 400
	height.step = 10
	height.value = 100
	var size_row := HBoxContainer.new()
	size_row.add_child(width)
	size_row.add_child(height)
	column.add_child(size_row)
	_button(column, "New empty map", func() -> void:
		editor.game.new_empty_map(Vector2i(int(width.value), int(height.value)))
		_status.text = "A new empty map.")
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "map name"
	_name_edit.text = Network.custom_map.get("name", "")
	column.add_child(_name_edit)
	_button(column, "Save", func() -> void:
		_status.text = editor.save_map(_name_edit.text)
		_refresh_saved())
	_load_option = OptionButton.new()
	_load_option.focus_mode = Control.FOCUS_NONE
	_load_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var load_row := HBoxContainer.new()
	load_row.add_child(_load_option)
	column.add_child(load_row)
	_button(load_row, "Load", func() -> void:
		if _load_option.selected >= 0:
			var map_name := _load_option.get_item_text(_load_option.selected)
			_status.text = editor.load_map(map_name)
			_name_edit.text = map_name)
	var play_row := HBoxContainer.new()
	column.add_child(play_row)
	_button(play_row, "Play test", func() -> void: editor.game.play_test())
	_button(play_row, "Menu", func() -> void: Network.leave())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = WIDTH
	column.add_child(_status)
	editor.said.connect(func(text: String) -> void: _status.text = text)
	_refresh_saved()
	refresh_levels()


func refresh_levels() -> void:
	var levels: Array = editor.game.map_data().get("levels", [])
	var chosen := clampi(_level_option.selected, 0, maxi(levels.size() - 1, 0))
	_level_option.clear()
	for level: Dictionary in levels:
		_level_option.add_item(level["name"])
	if not levels.is_empty():
		_level_option.select(chosen)


func _refresh_saved() -> void:
	_load_option.clear()
	for map_name: String in MapEditor.saved_maps():
		_load_option.add_item(map_name)


## A small square of a kind's colour, framed, for the palette.
static func _swatch(color: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(UITheme.INK)
	image.fill_rect(Rect2i(2, 2, 10, 10), Color(color, 1.0))
	return ImageTexture.create_from_image(image)


func _label(parent: Control, text: String, title: bool) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel" if title else &"HintLabel"
	parent.add_child(label)


func _row(parent: Control, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 60.0
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	parent.add_child(row)


func _button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
