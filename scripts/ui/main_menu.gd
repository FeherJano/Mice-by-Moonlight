extends Control
## Main menu: Play, Tutorial, Settings, Exit. Play leads on to hosting a lobby, joining one by
## its code (on the same network) or by address, and to training against bots; whatever
## one can set about a match is in the lobby. Tutorial asks for which side. In the corner the
## dev test (an offline run with a cat and a mouse on the Test map) and the map editor.

@onready var _pages: Array = [%MainPage, %PlayPage, %JoinPage, %TrainingPage, %TutorialPage]
@onready var _name_edit: LineEdit = %NameEdit
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _join_button: Button = %JoinButton
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	_name_edit.text = Network.local_name
	_status_label.text = Network.consume_status_message()
	%PlayButton.pressed.connect(_open.bind(%PlayPage))
	%SettingsButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/settings_menu.tscn"))
	%ExitButton.pressed.connect(get_tree().quit)
	%HostButton.pressed.connect(_on_host_pressed)
	%JoinPageButton.pressed.connect(func() -> void:
		_open(%JoinPage)
		if OnlineFinder.is_code(DisplayServer.clipboard_get().strip_edges()): # (just copied from a message)
			_address_edit.text = DisplayServer.clipboard_get().strip_edges()
		_address_edit.grab_focus())
	%TrainingPageButton.pressed.connect(_open.bind(%TrainingPage))
	%TutorialButton.pressed.connect(_open.bind(%TutorialPage))
	%TutorialMouseButton.pressed.connect(func() -> void: Network.start_tutorial(Rules.Role.MOUSE))
	%TutorialCatButton.pressed.connect(func() -> void: Network.start_tutorial(Rules.Role.CAT))
	%TrainMatchButton.tooltip_text = Tips.broken(Tips.MODES[MatchSetup.Mode.MATCH])
	%TrainChaseButton.tooltip_text = Tips.broken(Tips.MODES[MatchSetup.Mode.CHASE])
	%TrainInfectionButton.tooltip_text = Tips.broken(Tips.MODES[MatchSetup.Mode.INFECTION])
	%TrainInfectionButton.pressed.connect(func() -> void:
		Network.start_training(_player_name(), MatchSetup.Mode.INFECTION))
	%RulesButton.pressed.connect(func() -> void: add_child(RuleBook.new()))
	%StatsButton.pressed.connect(func() -> void: add_child(StatsPage.new()))
	%TutorialBackButton.pressed.connect(_back)
	%PlayBackButton.pressed.connect(_back)
	%JoinBackButton.pressed.connect(_back)
	%TrainingBackButton.pressed.connect(_back)
	_join_button.pressed.connect(_on_join_pressed)
	_address_edit.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	%TrainMatchButton.pressed.connect(func() -> void:
		Network.start_training(_player_name(), MatchSetup.Mode.MATCH))
	%TrainChaseButton.pressed.connect(func() -> void:
		Network.start_training(_player_name(), MatchSetup.Mode.CHASE))
	%DevTestButton.pressed.connect(_on_test_pressed)
	%EditorButton.pressed.connect(func() -> void:
		Network.custom_map = {}
		Network.open_editor())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not %MainPage.visible:
		_back()
		get_viewport().set_input_as_handled()


func _open(page: Control) -> void:
	for other: Control in _pages:
		other.visible = other == page
	_status_label.text = ""


## One page back; also gives up a search for a game that is still going on.
func _back() -> void:
	if %JoinPage.visible and _join_button.disabled:
		Network.stop_joining()
		_join_button.disabled = false
	_open(%MainPage if %PlayPage.visible or %TutorialPage.visible else %PlayPage)


## Reads the name field and remembers it for next time.
func _player_name() -> String:
	var player_name := _name_edit.text.strip_edges()
	if player_name.is_empty():
		player_name = "Player"
	Network.local_name = player_name
	if Settings.player_name != player_name:
		Settings.player_name = player_name
		Settings.save_settings()
	return player_name


func _on_host_pressed() -> void:
	var err := Network.host_game(_player_name())
	if err != OK:
		_status_label.text = "Could not host on port %d: %s" % [Network.DEFAULT_PORT, error_string(err)]


func _on_join_pressed() -> void:
	if _join_button.disabled:
		return
	var address := _address_edit.text.strip_edges()
	if address.is_empty():
		_status_label.text = "Paste the code the host sent you (or type the short one, or an IP address)."
		return
	var err := Network.join_game(_player_name(), address)
	if err != OK:
		_status_label.text = "Could not connect: %s" % error_string(err)
		return
	_join_button.disabled = true
	Network.loading.wait_for("Looking for the game..." if LanFinder.is_code(address) or OnlineFinder.is_code(address) else "Connecting...", func() -> void:
		Network.stop_joining()
		_join_button.disabled = false)


## Dev test: always on the Test map (one of everything, small); the dev menu can
## switch to any other map.
func _on_test_pressed() -> void:
	Network.custom_map = {}
	Network.test_layout = MapLayouts.TEST
	Network.start_test_match(Rules.Role.MOUSE if Network.controlled_id == Network.DEV_MOUSE_ID else Rules.Role.CAT)
