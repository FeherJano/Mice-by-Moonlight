class_name CheatPanel
extends MenuPanel
## The cheats of a sandbox match (Cheats) in the top right corner: a button (or F1) opens it.
## One's own view and ghost mode, the thing one stands at, items, and the health of anyone.

const HEALTHS := [Rules.Health.HEALTHY, Rules.Health.INJURED, Rules.Health.DYING]

var cheats: Cheats

var _toggle: Button
var _body: VBoxContainer
var _open := false
var _fog_box: CheckBox
var _overview_box: CheckBox
var _ghost_box: CheckBox
var _thing_label: Label
var _fill: Button
var _reset: Button
var _who: OptionButton
var _state_label: Label
var _health_row: Control
var _give: Button
var _ids: Array = [] # of the characters in _who


func _ready() -> void:
	dress()
	var column := VBoxContainer.new()
	add_child(column)
	_toggle = _button(column, "", func() -> void: _set_open(not _open))
	_body = VBoxContainer.new()
	_body.custom_minimum_size.x = 300.0
	column.add_child(_body)
	_title(_body, "You")
	_overview_box = _check(_body, "Whole map  (Tab)", false, func(on: bool) -> void: cheats.game.set_overview(on))
	_fog_box = _check(_body, "Fog of war  (F)", true, func(on: bool) -> void: cheats.game.set_fog(on))
	_ghost_box = _check(_body, "Ghost: through walls, can't be hit  (V)", false, func(on: bool) -> void: cheats.ask("ghost", 0, on))
	_hint(_body, "Middle mouse button: teleport")
	_title(_body, "What you stand at")
	_thing_label = _hint(_body, "")
	var things := HBoxContainer.new()
	_body.add_child(things)
	_fill = _button(things, "Fill", func() -> void: cheats.ask("fill"))
	_reset = _button(things, "Reset", func() -> void: cheats.ask("reset"))
	for button: Button in [_fill, _reset]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title(_body, "Character")
	_who = _option(_row(_body, "Who"), [], 0, func(_index: int) -> void: pass)
	_state_label = _hint(_body, "")
	_health_row = _row(_body, "Health")
	for health: int in HEALTHS:
		_button(_health_row, Rules.health_name(health), func() -> void: cheats.ask("health", _chosen(), health))
	_button(_body, "Reset (healthy, no hooks, no item)", func() -> void: cheats.ask("reset character", _chosen()))
	_title(_body, "Items")
	var kinds := GroundItems.SPRITES.keys()
	var item := _option(_row(_body, "Item"), kinds.map(func(kind: int) -> String: return Rules.item_name(kind).capitalize()), 0, func(_index: int) -> void: pass)
	var quality := _option(_row(_body, "Quality"), Rules.QUALITY_NAMES.map(func(text: String) -> String: return text.capitalize()), 0, func(_index: int) -> void: pass)
	var buttons := HBoxContainer.new()
	_body.add_child(buttons)
	_give = _button(buttons, "Give it", func() -> void: cheats.ask("give", _chosen(), kinds[item.selected], quality.selected))
	_button(buttons, "Put it down here", func() -> void: cheats.ask("put", 0, kinds[item.selected], quality.selected))
	_set_open(false)


func _process(_delta: float) -> void:
	DevSettings.panel_rect = get_global_rect()
	if not _open:
		return
	var me := cheats.characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter
	_overview_box.set_pressed_no_signal(Cheats.overview)
	_fog_box.set_pressed_no_signal(Cheats.fog)
	_ghost_box.set_pressed_no_signal(me != null and me.ghost)
	var thing := cheats.thing_at(me.position) if me else []
	_thing_label.text = "Nothing here" if thing.is_empty() else "%s: %s" % [String(thing[0]).capitalize(), thing[2]]
	_fill.disabled = thing.is_empty()
	_reset.disabled = thing.is_empty()
	if not thing.is_empty():
		_fill.text = Cheats.FILL_NAMES[thing[0]]
		_reset.text = Cheats.RESET_NAMES[thing[0]]
	_list_characters(me)
	var who := cheats.characters.get_node_or_null(str(_chosen())) as PlayerCharacter
	var mouse := who != null and who.role == Rules.Role.MOUSE
	_state_label.text = "" if who == null else "%s, %s" % [Rules.health_name(who.health), Rules.item_label(who.item, who.item_quality)] if mouse else "Cat"
	_health_row.visible = mouse
	_give.disabled = not mouse


## Oneself first. Only made again when others are there.
func _list_characters(me: PlayerCharacter) -> void:
	var all := cheats.characters.get_children()
	all.sort_custom(func(a: PlayerCharacter, b: PlayerCharacter) -> bool:
		return a == me if (a == me) != (b == me) else a.peer_id < b.peer_id)
	var ids := all.map(func(c: PlayerCharacter) -> int: return c.peer_id)
	if ids == _ids:
		return
	var before := _chosen()
	_ids = ids
	_who.clear()
	for c: PlayerCharacter in all:
		_who.add_item(c.display_name + (" (you)" if c == me else ""))
	_who.select(maxi(ids.find(before), 0) if not ids.is_empty() else -1)


func _chosen() -> int:
	return _ids[_who.selected] if _who.selected >= 0 and _who.selected < _ids.size() else 0


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1:
			_set_open(not _open)
		elif event.physical_keycode == KEY_V:
			var me := cheats.characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter
			cheats.ask("ghost", 0, me != null and not me.ghost)
		else:
			return
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	_open = open
	_body.visible = open
	_toggle.text = "Cheats  [-]" if open else "Cheats  [+]  (F1)"
	settle()
