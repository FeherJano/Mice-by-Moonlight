class_name LoadoutPicker
extends HFlowContainer
## What this player brings into a match (Perks), in the lobby, for the side it is on: a perk, and
## as a mouse a common item, too. The others of its side see it in the line-up.

const SIDE := 36.0

var _role := -1 # whose buttons are here
var _perks := {} # perk -> its button
var _items := {} # item -> its button
var _row: HBoxContainer # the one being filled


func _ready() -> void:
	add_theme_constant_override("h_separation", 18)
	add_theme_constant_override("v_separation", 6)
	refresh()


func refresh() -> void:
	var mine: Dictionary = Network.players.get(multiplayer.get_unique_id(), {})
	visible = Network.setup["mode"] == MatchSetup.Mode.MATCH and not mine.is_empty()
	if not visible or mine["loadout"].is_empty():
		return
	if _role != mine["role"]:
		_role = mine["role"]
		_fill()
	_mark(_perks, mine["loadout"]["cat" if _role == Rules.Role.CAT else "mouse"])
	_mark(_items, mine["loadout"]["item"])


func _fill() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_perks.clear()
	_items.clear()
	_part("Your perk")
	var group := ButtonGroup.new()
	for perk: Perks.Perk in Perks.LISTS[_role]:
		_perks[perk] = _button(Perks.icon(perk), perk_tip(perk), group, {"cat" if _role == Rules.Role.CAT else "mouse": perk})
	if _role == Rules.Role.CAT:
		return
	_part("Your item")
	group = ButtonGroup.new()
	for item: int in Rules.Item.values():
		_items[item] = _button(item_icon(item), item_tip(item), group, {"item": item})


## A row of buttons begins; where there is no room for both beside each other they stand in two lines.
func _part(text: String) -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel"
	_row.add_child(label)


func _button(texture: Texture2D, tip: String, group: ButtonGroup, choice: Dictionary) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2.ONE * (SIDE + 10.0)
	if texture:
		var shown := picture(texture)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shown.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		button.add_child(shown)
	else:
		button.text = "-"
	button.pressed.connect(func() -> void: Network.send_loadout(choice))
	_row.add_child(button)
	return button


## The chosen one is pressed, the others are paler.
static func _mark(buttons: Dictionary, chosen: int) -> void:
	for key: int in buttons:
		var button: Button = buttons[key]
		button.set_pressed_no_signal(key == chosen)
		if button.get_child_count() > 0:
			button.get_child(0).modulate.a = 1.0 if key == chosen else 0.55


static func picture(texture: Texture2D, tip := "", side := 24.0) -> TextureRect:
	var shown := TextureRect.new()
	shown.texture = texture
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shown.custom_minimum_size = Vector2.ONE * side
	shown.tooltip_text = tip
	shown.mouse_filter = Control.MOUSE_FILTER_PASS
	return shown


## A small frame with `texture` in it, or empty, for the line-up.
static func slot(texture: Texture2D, tip: String) -> Control:
	var frame := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(UITheme.BROWN, 0.16)
	look.border_color = Color(UITheme.BROWN, 0.6)
	look.set_border_width_all(1)
	look.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", look)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size = Vector2.ONE * 30.0
	frame.tooltip_text = tip
	if texture:
		var shown := picture(texture, "", 26.0)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(shown)
	return frame


static func perk_tip(perk: Perks.Perk) -> String:
	return "%s (%s)\n%s" % [Perks.title(perk), Perks.ABOUT[perk][1], Tips.broken(Perks.text(perk))]


static func item_tip(item: int) -> String:
	return "%s\n%s" % [Rules.item_name(item).capitalize(), Tips.broken(Perks.ITEMS[item])]


## Its picture, or null for no item.
static func item_icon(item: int) -> Texture2D:
	if item == Rules.Item.NONE:
		return null
	var sheet := SpriteBank.texture("objects/%s.png" % GroundItems.SPRITES[item])
	var icon := AtlasTexture.new()
	icon.atlas = sheet
	icon.region = Rect2(0, 0, sheet.get_height(), sheet.get_height())
	return icon
