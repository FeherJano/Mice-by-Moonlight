class_name KeyBinds
extends RefCounted
## Which key or mouse button does what. The defaults are the project's input map; what a player
## changes (Settings menu, Controls) is written over it and kept in the settings file.
## Every action has two places. A key is written as "key:87" (its place on the keyboard) or
## "mouse:1", an empty place as "".

enum Side { MOUSE = 1, CAT = 2, BOTH = 3 }
## action -> [what it does, who uses it]
const ACTIONS := {
	"move_up": ["Move up", Side.BOTH], "move_down": ["Move down", Side.BOTH],
	"move_left": ["Move left", Side.BOTH], "move_right": ["Move right", Side.BOTH],
	"vault": ["Vault, pallet, locker, pick up, hook", Side.BOTH],
	"interact": ["Repair, heal, search, take (hold)", Side.MOUSE],
	"run": ["Run (hold)", Side.MOUSE], "crouch": ["Crouch (hold)", Side.MOUSE],
	"use_item": ["Use the item", Side.MOUSE], "drop_item": ["Put the item down", Side.MOUSE],
	"attack": ["Swipe, hold to lunge", Side.CAT],
	"toggle_fullscreen": ["Full screen", Side.BOTH],
}
const PLACES := 2

static var _defaults := {}


## action -> its two codes, as they are now.
static func codes(action: String) -> Array:
	var list: Array = InputMap.action_get_events(action).map(code_of).filter(func(code: String) -> bool: return code != "").slice(0, PLACES)
	while list.size() < PLACES:
		list.append("")
	return list


static func code_of(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key:%d" % (event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	return "mouse:%d" % event.button_index if event is InputEventMouseButton else ""


static func event_of(code: String) -> InputEvent:
	var number := code.get_slice(":", 1).to_int()
	if code.begins_with("key:") and number > 0:
		var key := InputEventKey.new()
		key.physical_keycode = number as Key
		return key
	if code.begins_with("mouse:") and number > 0:
		var button := InputEventMouseButton.new()
		button.button_index = number as MouseButton
		return button
	return null


## What is written on the key.
static func code_name(code: String) -> String:
	var number := code.get_slice(":", 1).to_int()
	if code.begins_with("mouse:"):
		return {MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse"}.get(number, "Mouse %d" % number)
	if not code.begins_with("key:"):
		return "-"
	var label := number
	if number < KEY_SPECIAL and DisplayServer.get_name() != "headless": # (a letter is elsewhere on some keyboards)
		label = DisplayServer.keyboard_get_label_from_physical(number as Key)
	return OS.get_keycode_string((label if label != 0 else number) as Key)


## Puts `code` on `place` (0 or 1) of `action`. If something the same side uses had it, that one
## gets the key that was here before; returns that action, or "".
static func bind(action: String, place: int, code: String) -> String:
	var mine := codes(action)
	var before: String = mine[place]
	if code == before:
		return ""
	var swapped := ""
	for other: String in ACTIONS:
		if ACTIONS[other][1] & ACTIONS[action][1] == 0:
			continue
		var theirs: Array = mine if other == action else codes(other)
		var at := theirs.find(code)
		if at >= 0:
			theirs[at] = before
			if other != action:
				_set_codes(other, theirs)
				swapped = other
	mine[place] = code
	_set_codes(action, mine)
	return swapped


static func _set_codes(action: String, list: Array) -> void:
	_remember_defaults()
	InputMap.action_erase_events(action)
	for code: String in list:
		var event := event_of(code)
		if event:
			InputMap.action_add_event(action, event)
	InteractionHints.forget_names()


static func _remember_defaults() -> void:
	if _defaults.is_empty():
		for action: String in ACTIONS:
			_defaults[action] = codes(action)


static func reset() -> void:
	_remember_defaults()
	for action: String in ACTIONS:
		_set_codes(action, _defaults[action])


static func save_to(config: ConfigFile) -> void:
	_remember_defaults()
	for action: String in ACTIONS:
		if codes(action) != _defaults[action]:
			config.set_value("keys", action, codes(action))


static func load_from(config: ConfigFile) -> void:
	for action: String in ACTIONS:
		var list: Variant = config.get_value("keys", action) if config.has_section_key("keys", action) else null
		if list is Array and list.size() == PLACES and list.all(func(code: Variant) -> bool: return code is String):
			_set_codes(action, list)
