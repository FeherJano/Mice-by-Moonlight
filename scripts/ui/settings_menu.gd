extends Control
## Settings screen: display, the skill check minigame, the interaction hints, the sounds of the map
## and the music. Every change applies
## right away and is saved. On a second page the keys (ControlsPage).

@onready var _mode_option: OptionButton = %ModeOption
@onready var _size_option: OptionButton = %SizeOption
@onready var _scale_option: OptionButton = %ScaleOption
@onready var _skill_check_option: OptionButton = %SkillCheckOption
@onready var _hints_option: OptionButton = %HintsOption
@onready var _world_sounds_option: OptionButton = %WorldSoundsOption
@onready var _music_option: OptionButton = %MusicOption
@onready var _note_label: Label = %NoteLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_add_pages()
	for mode_name in Settings.DISPLAY_MODE_NAMES:
		_mode_option.add_item(mode_name)
	for window_size in Settings.WINDOW_SIZES:
		_size_option.add_item("%d x %d" % [window_size.x, window_size.y])
	for ui_scale in Settings.UI_SCALES:
		_scale_option.add_item("%d%%" % roundi(ui_scale * 100.0))

	for skill_check_name in Settings.SKILL_CHECK_NAMES:
		_skill_check_option.add_item(skill_check_name)
	_skill_check_option.select(Settings.skill_check)
	_skill_check_option.item_selected.connect(func(index: int) -> void:
		Settings.skill_check = index
		Settings.save_settings())
	for choice in ["Hidden", "Shown"]:
		_hints_option.add_item(choice)
	_hints_option.select(int(Settings.interaction_hints))
	_hints_option.item_selected.connect(func(index: int) -> void:
		Settings.interaction_hints = index == 1
		Settings.save_settings())
	for sound_name in Settings.WORLD_SOUND_NAMES:
		_world_sounds_option.add_item(sound_name)
	_world_sounds_option.select(Settings.world_sounds)
	_world_sounds_option.item_selected.connect(func(index: int) -> void:
		Settings.world_sounds = index
		Settings.save_settings())
	for music_name in Settings.MUSIC_NAMES:
		_music_option.add_item(music_name)
	_music_option.select(Settings.music)
	_music_option.item_selected.connect(func(index: int) -> void:
		Settings.music = index
		Settings.save_settings())
	_mode_option.select(Settings.display_mode)
	_size_option.select(Settings.window_size_index)
	_scale_option.select(Settings.ui_scale_index)
	_update_size_enabled()

	_mode_option.item_selected.connect(func(index: int) -> void:
		Settings.display_mode = index as Settings.DisplayMode
		_update_size_enabled()
		_apply())
	_size_option.item_selected.connect(func(index: int) -> void:
		Settings.window_size_index = index
		_apply())
	_scale_option.item_selected.connect(func(index: int) -> void:
		Settings.ui_scale_index = index
		_apply())
	_back_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))

	_note_label.text = "Everything scales with the window. F11 toggles fullscreen."
	if not Settings.can_change_window():
		_note_label.text += "\nRunning inside the editor's Game view: window mode and size are" \
			+ " controlled by the editor here. Run it in its own window to try them."


## Two buttons under the title, for the settings and for the keys.
func _add_pages() -> void:
	var box: VBoxContainer = %BackButton.get_parent()
	var controls := ControlsPage.new()
	controls.name = "Controls"
	controls.custom_minimum_size = Vector2(640, 400)
	box.add_child(controls)
	box.move_child(controls, %BackButton.get_index())
	controls.hide()
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	box.add_child(tabs)
	box.move_child(tabs, 1)
	var group := ButtonGroup.new()
	for page: Array in [["General", false], ["Controls", true]]:
		var tab := Button.new()
		tab.text = page[0]
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = not page[1]
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void:
			controls.visible = page[1]
			$Center/Panel/VBox/Grid.visible = not page[1]
			_note_label.visible = not page[1])
		tabs.add_child(tab)


func _update_size_enabled() -> void:
	_size_option.disabled = Settings.display_mode != Settings.DisplayMode.WINDOWED


func _apply() -> void:
	Settings.apply_display()
	Settings.save_settings()
