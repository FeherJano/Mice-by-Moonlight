class_name LookPicker
extends HBoxContainer
## The furs to choose from (Skins), in the lobby: those for the side the player is on. In Infection
## Tag both, since a mouse there may become a cat.

const SIDE := 48.0

var _buttons := {} # role -> its buttons
var _parts := {} # role -> its row
var _labels := {}


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	for role: int in [Rules.Role.MOUSE, Rules.Role.CAT]:
		var part := HBoxContainer.new()
		part.add_theme_constant_override("separation", 6)
		add_child(part)
		_parts[role] = part
		var label := Label.new()
		label.theme_type_variation = &"SectionLabel"
		part.add_child(label)
		_labels[role] = label
		_buttons[role] = []
		var group := ButtonGroup.new()
		for look: int in Skins.LOOKS[role].size():
			var button := Button.new()
			button.toggle_mode = true
			button.button_group = group
			button.tooltip_text = Skins.LOOKS[role][look][0]
			button.custom_minimum_size = Vector2.ONE * (SIDE + 6.0)
			var picture := portrait(role, look, SIDE)
			picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			button.add_child(picture)
			button.pressed.connect(func() -> void: Network.send_look(role as Rules.Role, look))
			part.add_child(button)
			_buttons[role].append(button)
	refresh()


func refresh() -> void:
	var mine: Dictionary = Network.players.get(multiplayer.get_unique_id(), {})
	if mine.is_empty() or _buttons.is_empty():
		return
	var both := Network.is_infection()
	for role: int in _buttons:
		_parts[role].visible = both or role == mine["role"]
		_labels[role].text = ("Your look as a mouse" if role == Rules.Role.MOUSE else "   as a cat") if both else "Your look"
		for look: int in _buttons[role].size(): # (the others are paler)
			var button: Button = _buttons[role][look]
			button.set_pressed_no_signal(look == mine["looks"][role])
			button.get_child(0).modulate.a = 1.0 if button.button_pressed else 0.6


static func portrait(role: int, look: int, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = Skins.portrait(role, look)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2.ONE * side
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
