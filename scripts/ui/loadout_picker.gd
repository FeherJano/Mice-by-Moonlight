class_name LoadoutPicker
extends HBoxContainer
## What this player brings into a match (Perks), in the lobby: a perk and an item as a mouse,
## a perk as a cat. Nobody else sees it.

const SIDE := 36.0

var _buttons := {} # "mouse" or "cat" -> its buttons
var _items := OptionButton.new()
var _choices: Array = [[Rules.Item.NONE, Rules.Quality.COMMON]] # what the entries of _items stand for


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_add_perks("mouse", Rules.Role.MOUSE, "Your perk as a mouse")
	_add_items()
	_add_perks("cat", Rules.Role.CAT, "   as the cat")
	refresh()


func _add_perks(key: String, role: Rules.Role, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel"
	add_child(label)
	_buttons[key] = []
	var group := ButtonGroup.new()
	for perk: Perks.Perk in Perks.LISTS[role]:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = "%s (%s)\n%s" % [Perks.title(perk), Perks.ABOUT[perk][1], Tips.broken(Perks.text(perk))]
		button.custom_minimum_size = Vector2.ONE * (SIDE + 10.0)
		var picture := TextureRect.new()
		picture.texture = Perks.icon(perk)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		button.add_child(picture)
		button.pressed.connect(func() -> void: Network.send_loadout({key: perk}))
		add_child(button)
		_buttons[key].append(button)


func _add_items() -> void:
	var label := Label.new()
	label.text = "  with"
	label.theme_type_variation = &"SectionLabel"
	add_child(label)
	_items.add_item("No item")
	for item: int in GroundItems.SPRITES:
		for quality: int in Perks.BEST_QUALITY + 1:
			_choices.append([item, quality])
			_items.add_icon_item(_item_picture(item), Rules.item_label(item, quality).capitalize())
	_items.custom_minimum_size.x = 250
	_items.fit_to_longest_item = false
	_items.clip_text = true
	_items.tooltip_text = Tips.broken(Tips.LOADOUT_ITEM)
	_items.item_selected.connect(func(index: int) -> void:
		Network.send_loadout({"item": _choices[index][0], "quality": _choices[index][1]}))
	add_child(_items)


static func _item_picture(item: int) -> Texture2D:
	var sheet := SpriteBank.texture("objects/%s.png" % GroundItems.SPRITES[item])
	var picture := AtlasTexture.new()
	picture.atlas = sheet
	picture.region = Rect2(0, 0, sheet.get_height(), sheet.get_height())
	return picture


func refresh() -> void:
	visible = Network.setup["mode"] == MatchSetup.Mode.MATCH
	var mine: Dictionary = Network.players.get(multiplayer.get_unique_id(), {})
	if mine.is_empty() or _buttons.is_empty():
		return
	for key: String in _buttons:
		var role := Rules.Role.MOUSE if key == "mouse" else Rules.Role.CAT
		for k: int in _buttons[key].size():
			var button: Button = _buttons[key][k]
			button.set_pressed_no_signal(Perks.LISTS[role][k] == mine["loadout"][key])
			button.get_child(0).modulate.a = 1.0 if button.button_pressed else 0.55
	_items.select(maxi(_choices.find([mine["loadout"]["item"], mine["loadout"]["quality"]]), 0))
