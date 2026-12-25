class_name ControlsPage
extends VBoxContainer
## The Controls page of the settings: what is on which key, and changing it: click a key, then
## press the new one (Esc: leave it as it was). Kept at once.

const SIDES := {KeyBinds.Side.BOTH: "both", KeyBinds.Side.MOUSE: "mouse", KeyBinds.Side.CAT: "cat"}

const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]

var _buttons := {} # action -> its two buttons
var _note := Label.new()
var _waiting := [] # [action, place] that gets the next key


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	scroll.add_child(grid)
	for action: String in KeyBinds.ACTIONS:
		var what := Label.new()
		what.text = KeyBinds.ACTIONS[action][0]
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(what)
		var who := Label.new()
		who.text = SIDES[KeyBinds.ACTIONS[action][1]]
		who.theme_type_variation = &"HintLabel"
		grid.add_child(who)
		_buttons[action] = []
		for place in KeyBinds.PLACES:
			var button := Button.new()
			button.custom_minimum_size.x = 130
			button.focus_mode = FOCUS_NONE # (Space and Enter may be the new key)
			button.pressed.connect(_wait_for.bind(action, place))
			grid.add_child(button)
			_buttons[action].append(button)
	_note.theme_type_variation = &"HintLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.pressed.connect(func() -> void:
		KeyBinds.reset()
		_done("Every key is back where it was at first."))
	add_child(reset)
	visibility_changed.connect(_stop)
	_stop()


func _wait_for(action: String, place: int) -> void:
	_stop()
	_waiting = [action, place]
	_buttons[action][place].text = "..."
	_note.text = "Press the new key or mouse button for \"%s\". Esc: leave it as it is." % KeyBinds.ACTIONS[action][0]


func _stop() -> void:
	_waiting = []
	_note.text = "Click a key to change it. Every action may have two."
	refresh()


func refresh() -> void:
	for action: String in _buttons:
		var codes := KeyBinds.codes(action)
		for place in KeyBinds.PLACES:
			_buttons[action][place].text = KeyBinds.code_name(codes[place])


func _done(note: String) -> void:
	_stop()
	_note.text = note
	Settings.save_settings()


func _input(event: InputEvent) -> void:
	if _waiting.is_empty() or not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton and event.button_index in WHEEL:
		return
	var code := KeyBinds.code_of(event)
	if code == "":
		return
	get_viewport().set_input_as_handled()
	if code == "key:%d" % KEY_ESCAPE:
		_stop()
		return
	var action: String = _waiting[0]
	var swapped := KeyBinds.bind(action, _waiting[1], code)
	var note := "%s is now \"%s\"." % [KeyBinds.code_name(code), KeyBinds.ACTIONS[action][0]]
	if swapped != "":
		note += " It was \"%s\" before." % KeyBinds.ACTIONS[swapped][0]
	var without_key: Array[String] = []
	for other: String in KeyBinds.ACTIONS:
		if KeyBinds.codes(other).all(func(one: String) -> bool: return one == ""):
			without_key.append(KeyBinds.ACTIONS[other][0])
	if not without_key.is_empty():
		note += " No key left for: %s!" % ", ".join(without_key)
	_done(note)
