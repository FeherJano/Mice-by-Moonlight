class_name PauseMenu
extends CenterContainer
## Esc during a match: go on, or stop. A training match stands still meanwhile; with
## others in it the match goes on behind the menu.

const SETTINGS := preload("res://scenes/settings_menu.tscn")

static var is_open := false

var _settings: Control # the settings over the match, while they are open


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var panel := PanelContainer.new()
	add_child(panel)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 260
	panel.add_child(list)
	list.add_child(UITheme.title("Paused" if Network.training else "Menu"))
	_button(list, "Resume", close)
	_button(list, "Settings", open_settings)
	if multiplayer.is_server() and not Network.tutorial: # (the others come along)
		_button(list, "Back to lobby", Network.return_to_lobby)
	_button(list, "Main menu", func() -> void: Network.leave())


func open() -> void:
	show()
	is_open = true
	get_tree().paused = Network.training


## The settings in place of this menu, the match behind them; from there back to here.
func open_settings() -> void:
	hide()
	_settings = SETTINGS.instantiate()
	_settings.in_match = true
	_settings.process_mode = PROCESS_MODE_ALWAYS
	_settings.closed.connect(show)
	add_sibling(_settings)
	_settings.get_parent().move_child(_settings, -1) # (over everything)


func close() -> void:
	if is_instance_valid(_settings):
		_settings.queue_free()
	hide()
	is_open = false
	get_tree().paused = false


func _exit_tree() -> void:
	is_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## No keyboard focus: the game's keys (Space) must not press it.
func _button(list: Control, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	list.add_child(button)
