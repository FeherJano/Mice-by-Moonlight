extends Control
## Settings screen: display, the skill check minigame, the interaction hints, the sounds of the map
## and the music. Every change applies
## right away and is saved. On a second page the keys (ControlsPage). It is a scene of its own
## in the main menu, and lies over the match when the menu there opened it (PauseMenu).

signal closed

const SAMPLE := preload("res://assets/sounds/amb_chirp.wav") ## Heard as one sets how loud the world is.

var in_match := false ## Set before it is added.

@onready var _mode_option: OptionButton = %ModeOption
@onready var _size_option: OptionButton = %SizeOption
@onready var _scale_option: OptionButton = %ScaleOption
@onready var _zoom_slider: HSlider = %ZoomSlider
@onready var _zoom_value: Label = %ZoomValue
@onready var _skill_check_option: OptionButton = %SkillCheckOption
@onready var _hints_option: OptionButton = %HintsOption
@onready var _note_label: Label = %NoteLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	$Background.visible = not in_match
	_add_pages()
	for mode_name in Settings.DISPLAY_MODE_NAMES:
		_mode_option.add_item(mode_name)
	for window_size in Settings.WINDOW_SIZES:
		_size_option.add_item("%d x %d" % [window_size.x, window_size.y])
	for ui_scale in Settings.UI_SCALES:
		_scale_option.add_item("%d%%" % roundi(ui_scale * 100.0))

	_zoom_slider.min_value = Settings.ZOOM_LEAST
	_zoom_slider.max_value = Settings.ZOOM_MOST
	_zoom_slider.step = Settings.ZOOM_STEP
	_zoom_slider.value = Settings.view_zoom
	_show_zoom()
	Settings.view_zoom_changed.connect(_show_zoom) # (the mouse wheel changes it too)
	_zoom_slider.value_changed.connect(func(value: float) -> void:
		Settings.view_zoom = value
		Settings.save_settings())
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
	var sample := AudioStreamPlayer.new()
	sample.stream = SAMPLE
	add_child(sample)
	_volume(%WorldSoundsSlider, %WorldSoundsValue, Settings.world_sounds, func(volume: int) -> void:
		Settings.world_sounds = volume
		sample.volume_db = Ambience.LOUDNESS["chirp"] + linear_to_db(maxf(Settings.strength(volume), 0.001))
		sample.play())
	_volume(%MusicSlider, %MusicValue, Settings.music, func(volume: int) -> void:
		Settings.music = volume)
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
	_back_button.pressed.connect(_close)
	if in_match: # (no keyboard focus: the game's keys must not press anything here)
		for control: Control in find_children("*", "BaseButton", true, false) + find_children("*", "Slider", true, false):
			control.focus_mode = FOCUS_NONE

	_note_label.text = "Everything scales with the window. F11 toggles fullscreen." \
		+ "\nCamera zoom: at 100% you just see as far as your character does. The mouse wheel changes it in a match."
	if not Settings.can_change_window():
		_note_label.text += "\nRunning inside the editor's Game view: window mode and size are" \
			+ " controlled by the editor here. Run it in its own window to try them."


func _close() -> void:
	if in_match:
		closed.emit()
		queue_free()
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


## A slider from 0 to the loudest, its number beside it.
func _volume(slider: HSlider, number: Label, now: int, changed: Callable) -> void:
	slider.max_value = Settings.LOUDEST
	slider.step = 1.0
	slider.value = now
	number.text = str(now)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = str(roundi(value))
		changed.call(roundi(value))
		Settings.save_settings())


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


func _show_zoom() -> void:
	_zoom_slider.set_value_no_signal(Settings.view_zoom)
	_zoom_value.text = "%d%%" % roundi(Settings.view_zoom * 100.0)


func _update_size_enabled() -> void:
	_size_option.disabled = Settings.display_mode != Settings.DisplayMode.WINDOWED


func _apply() -> void:
	Settings.apply_display()
	Settings.save_settings()
