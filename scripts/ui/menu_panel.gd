class_name MenuPanel
extends PanelContainer
## What the menus in the top right corner of a match are made of (DevPanel, CheatPanel).
## Nothing in them takes the keyboard: Space, Tab and the arrows stay the game's.

func _exit_tree() -> void:
	DevSettings.panel_rect = Rect2()


## Looks and place, at the start.
func dress() -> void:
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	theme = UITheme.compact()
	theme_type_variation = &"HudPanel"


## Back into the corner after its size changed.
func settle() -> void:
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)


func _hint(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _title(parent: Control, text: String) -> void:
	var gap := HSeparator.new()
	parent.add_child(gap)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel"
	parent.add_child(label)


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 80.0
	row.add_child(label)
	return row


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _check(parent: Control, text: String, on: bool, action: Callable) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.focus_mode = Control.FOCUS_NONE
	box.toggled.connect(action)
	parent.add_child(box)
	return box


func _option(parent: Control, items: Array, selected: int, action: Callable) -> OptionButton:
	var option := OptionButton.new()
	for item: String in items:
		option.add_item(item)
	if not items.is_empty():
		option.select(maxi(selected, 0))
	option.focus_mode = Control.FOCUS_NONE
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.item_selected.connect(action)
	parent.add_child(option)
	return option
