extends Control
## Lobby, for hosted games and for training: who plays the cat and who the mice (humans
## and bots), and the match settings (MatchSetup). Everyone sees it all; the host changes
## the settings and the bots, everyone their own side. The host starts once the line-up
## is right and every other human is ready. After a match its scores open here first. The settings
## are on the right and the chat (ChatBox) in the corner below them; on the left, beside the chat,
## each chooses under the line-up its look (LookPicker) and what it brings into a match (LoadoutPicker). In Infection Tag there is one list, and the host may say who begins as the cat.

const MOST_SIZE := Vector2(1200, 680)

var _options := {} # setup key -> OptionButton
var _advanced_labels := {} # setup key -> Label
var _shown_line_up := "" # what the rows show now (they are only made again when it changes)
var _scores: MatchEnd
var _copy_button: Button # (only for the host of a game others can join)
var _copied := false
var _looks := LookPicker.new()
var _loadout := LoadoutPicker.new()
var _cat_choices: Array = [0] # what the entries of the option "First cat" stand for

@onready var _panel: PanelContainer = %Panel
@onready var _lists := {Rules.Role.CAT: %CatList, Rules.Role.MOUSE: %MouseList}
@onready var _titles := {Rules.Role.CAT: %CatTitle, Rules.Role.MOUSE: %MouseTitle}
@onready var _add_buttons := {Rules.Role.CAT: %CatAddButton, Rules.Role.MOUSE: %MouseAddButton}
@onready var _sandbox_check: CheckBox = %SandboxCheck
@onready var _cheats_check: CheckBox = %CheatsCheck
@onready var _advanced_check: CheckBox = %AdvancedCheck
@onready var _advanced_grid: GridContainer = %AdvancedGrid
@onready var _ready_button: Button = %ReadyButton
@onready var _start_button: Button = %StartButton
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	%Title.text = "Training" if Network.training else "Lobby"
	_add_codes()
	%LeaveButton.pressed.connect(func() -> void: Network.leave())
	_ready_button.toggled.connect(Network.send_ready)
	_start_button.pressed.connect(Network.start_match)
	_ready_button.visible = not multiplayer.is_server()
	_start_button.visible = multiplayer.is_server()
	for role: int in _add_buttons:
		_add_buttons[role].visible = multiplayer.is_server()
		_add_buttons[role].pressed.connect(func() -> void: Network.add_bot(role as Rules.Role))
	_make_option(%Grid, "mode", "Mode", MatchSetup.MODE_NAMES)
	_make_option(%Grid, "layout", "Map", [])
	_make_option(%Grid, "cat", "First cat", [])
	for key: String in MatchSetup.OPTIONS:
		_make_option(_advanced_grid, key, MatchSetup.OPTIONS[key]["label"], MatchSetup.OPTIONS[key]["names"])
	_sandbox_check.disabled = not multiplayer.is_server()
	_sandbox_check.toggled.connect(func(on: bool) -> void: Network.change_setup("sandbox", on))
	_cheats_check.disabled = not multiplayer.is_server()
	_cheats_check.toggled.connect(func(on: bool) -> void: Network.change_setup("cheats", on))
	_advanced_check.toggled.connect(func(_on: bool) -> void: _refresh_setup())
	var footer := %LeaveButton.get_parent()
	for picker: Control in [_looks, _loadout]:
		footer.get_parent().add_child(picker)
		footer.get_parent().move_child(picker, footer.get_index())
	if ChatBox.has_company():
		var chat := ChatBox.new()
		chat.custom_minimum_size.y = 250 # (what is left shows the main settings without scrolling)
		%Side.add_child(chat)
	Network.players_changed.connect(_refresh)
	resized.connect(_fit)
	_fit()
	_refresh()
	if not Network.last_match.is_empty():
		_scores = MatchEnd.new()
		add_child(_scores)
		_scores.open_scores(Network.last_match)
		_scores.visibility_changed.connect(func() -> void: $Center.visible = not _scores.visible)
		$Center.hide()
		Network.last_match = {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _scores and _scores.visible:
		_scores.hide()
		get_viewport().set_input_as_handled()


## Host: the code for players anywhere, with a button that copies it, and the short one for
## those on the same network.
func _add_codes() -> void:
	%CodeLabel.text = "On this network:  %s" % Network.join_code if Network.join_code != "" else ""
	%CodeLabel.add_theme_font_size_override("font_size", 18)
	%CodeLabel.tooltip_text = Tips.broken(Tips.LAN_CODE)
	%CodeLabel.mouse_filter = MOUSE_FILTER_STOP
	if Network.join_code == "" and Network.online_code == "" or Network.training or not multiplayer.is_server():
		return
	_copy_button = Button.new()
	_copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Network.online_code)
		_copied = true
		_refresh_code()
		await get_tree().create_timer(2.0).timeout
		_copied = false
		_refresh_code())
	_copy_button.custom_minimum_size.x = 300
	%CodeLabel.get_parent().add_child(_copy_button)
	_refresh_code()


func _refresh_code() -> void:
	if _copy_button == null:
		return
	_copy_button.disabled = Network.online_code == ""
	_copy_button.text = "Copied! Send it to the others" if _copied else "Copy the code for friends" if Network.online_code != "" \
		else "Getting a code..." if Network.is_looking_for_online_code() else "No code for the internet"
	_copy_button.tooltip_text = Tips.broken(Tips.ONLINE_CODE if Network.online_code != "" or Network.is_looking_for_online_code() else Tips.NO_ONLINE_CODE)


## Also fits a small window or a large interface scale (the two halves scroll).
func _fit() -> void:
	_panel.custom_minimum_size = MOST_SIZE.min(size - Vector2(24, 24))


func _make_option(grid: GridContainer, key: String, title: String, names: Array) -> void:
	var label := Label.new()
	label.text = title
	grid.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.fit_to_longest_item = false
	option.clip_text = true
	option.disabled = not multiplayer.is_server() # (the others only see it)
	for text: String in names:
		option.add_item(text)
	grid.add_child(option)
	option.item_selected.connect(func(index: int) -> void:
		Network.change_setup(key, option.get_item_metadata(index) if key == "layout" \
			else _cat_choices[index] if key == "cat" else index))
	_options[key] = option
	_advanced_labels[key] = label


func _refresh() -> void:
	_refresh_code()
	_looks.refresh()
	_loadout.refresh()
	_refresh_setup()
	_refresh_line_up()
	var mine: Dictionary = Network.players.get(multiplayer.get_unique_id(), {})
	if not mine.is_empty():
		_ready_button.set_pressed_no_signal(mine["ready"])
	var problem := MatchSetup.problem(Network.setup, Network.players)
	_start_button.disabled = problem != ""
	if multiplayer.is_server():
		_status_label.text = problem if problem != "" else "" if Network.training else "Everyone is ready."
	else:
		_status_label.text = "Waiting for the host to start." if not mine.is_empty() and mine["ready"] else "Press Ready when you are."


func _refresh_setup() -> void:
	var setup := Network.setup
	_options["mode"].select(setup["mode"])
	Tips.explain(_options["mode"], Tips.MODES.values())
	_refresh_first_cat()
	var map: OptionButton = _options["layout"]
	map.clear()
	var tips: Array = []
	var group := ""
	for choice: Array in MatchSetup.layouts(setup["mode"]):
		if MatchSetup.map_group(choice[1]) != group: # (a thin line with "Outdoor" or "Indoor" in it)
			group = MatchSetup.map_group(choice[1])
			map.add_separator(group)
			tips.append("")
		map.add_item(choice[0])
		map.set_item_metadata(map.item_count - 1, choice[1])
		tips.append(Tips.MAPS.get(choice[0], ""))
		if choice[1] == setup["layout"]:
			map.select(map.item_count - 1)
	Tips.explain(map, tips)
	_sandbox_check.set_pressed_no_signal(setup["sandbox"])
	_cheats_check.set_pressed_no_signal(setup["cheats"])
	_cheats_check.visible = setup["sandbox"]
	var shown := MatchSetup.options_of(setup)
	_advanced_check.visible = not shown.is_empty()
	_advanced_grid.visible = _advanced_check.button_pressed and not shown.is_empty()
	for key: String in MatchSetup.OPTIONS:
		_options[key].select(setup[key])
		_options[key].visible = key in shown
		_advanced_labels[key].visible = key in shown
	for key: String in ["outdoor_style", "indoor_style"]:
		Tips.explain(_options[key], MatchSetup.OPTIONS[key]["names"].map(func(style: String) -> String: return Tips.STYLES[style]))


## Infection Tag: chance, or one of the players.
func _refresh_first_cat() -> void:
	var option: OptionButton = _options["cat"]
	option.visible = Network.setup["mode"] == MatchSetup.Mode.INFECTION
	_advanced_labels["cat"].visible = option.visible
	_cat_choices = [0] + Network.players.keys()
	option.clear()
	for id: int in _cat_choices:
		option.add_item("Random" if id == 0 else Network.players[id]["name"])
	option.select(maxi(_cat_choices.find(Network.setup["cat"]), 0))
	option.tooltip_text = Tips.broken(Tips.FIRST_CAT)


func _refresh_line_up() -> void:
	var infection: bool = Network.setup["mode"] == MatchSetup.Mode.INFECTION
	%CatList.visible = not infection
	%CatTitle.get_parent().visible = not infection
	var line_up := var_to_str([Network.players, Network.setup["mode"], Network.setup["sandbox"], Network.setup["cat"]])
	if line_up == _shown_line_up:
		return
	_shown_line_up = line_up
	for role: int in _lists:
		var many := MatchSetup.count(Network.players, role)
		var most := MatchSetup.most(Network.setup, role)
		_titles[role].text = ("Cats" if role == Rules.Role.CAT and most > 1 else "Cat" if role == Rules.Role.CAT \
			else "Players" if infection else "Mice" if most > 1 else "Mouse") + ("   %d" % many if Network.setup["sandbox"] else "   %d / %d" % [many, most])
		_add_buttons[role].disabled = many >= most or Network.players.size() >= MatchSetup.most_players(Network.setup)
		for row: Node in _lists[role].get_children():
			_lists[role].remove_child(row)
			row.queue_free()
		var ids := Network.players.keys().filter(func(id: int) -> bool: return Network.players[id]["role"] == role)
		ids.sort_custom(func(a: int, b: int) -> bool: # humans first
			return a < b if Network.is_bot(a) == Network.is_bot(b) else Network.is_bot(b))
		for id: int in ids:
			_lists[role].add_child(_make_row(id, Network.players[id]))
		if ids.is_empty():
			var nobody := Label.new()
			nobody.text = "Nobody yet"
			nobody.theme_type_variation = &"HintLabel"
			_lists[role].add_child(nobody)


func _make_row(id: int, entry: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "ItemList"))
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	box.add_child(row)
	row.add_child(LookPicker.portrait(entry["role"], entry["looks"][entry["role"]], 34.0))
	var player := Label.new()
	player.text = entry["name"]
	player.clip_text = true
	player.custom_minimum_size.x = 110
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(player)
	var infection: bool = Network.setup["mode"] == MatchSetup.Mode.INFECTION
	var first: bool = infection and Network.setup["cat"] == id
	if entry["bot"]:
		_add_loadout(row, id)
		if first:
			_hint(row, "begins as the cat")
		_fill_bot_row(row, id, entry)
		return box
	var mine := id == multiplayer.get_unique_id()
	if mine:
		player.theme_type_variation = &"SectionLabel"
	_add_loadout(row, id)
	var tags: Array[String] = []
	if mine:
		tags.append("you")
	if id == 1 and not Network.training:
		tags.append("host")
	elif entry["ready"]:
		tags.append("ready")
	if first:
		tags.append("begins as the cat")
	if entry["swap"]:
		tags.append("wants to be the cat" if infection else "wants to change sides")
	_hint(row, ", ".join(tags))
	if infection:
		_add_cat_button(row, id, entry, first)
	elif mine:
		var other := Rules.Role.MOUSE if entry["role"] == Rules.Role.CAT else Rules.Role.CAT
		var change := Button.new()
		change.text = "Stay" if entry["swap"] else "Play as %s" % Rules.role_name(other).to_lower()
		change.pressed.connect(func() -> void: Network.send_role(entry["role"] if entry["swap"] else other))
		row.add_child(change)
	return box


## What those of one's own side bring, for all of them to see: the perk, and beside it a mouse's
## item (an empty slot if it brings none, as a bot does).
func _add_loadout(row: HBoxContainer, id: int) -> void:
	var seen := Network.loadout_seen(id)
	if seen.is_empty():
		return
	row.add_child(LoadoutPicker.slot(Perks.icon(seen["perk"]), LoadoutPicker.perk_tip(seen["perk"])))
	if Network.players[id]["role"] == Rules.Role.MOUSE:
		var item: int = seen["item"]
		row.add_child(LoadoutPicker.slot(LoadoutPicker.item_icon(item), "Brings no item" if item == Rules.Item.NONE else LoadoutPicker.item_tip(item)))


## Infection Tag: the host is the cat if it likes, the others ask, and the host lets them.
func _add_cat_button(row: HBoxContainer, id: int, entry: Dictionary, first: bool) -> void:
	var button := Button.new()
	if id == multiplayer.get_unique_id():
		var wants: bool = first or entry["swap"]
		button.text = ("Leave it to chance" if first else "Don't ask") if wants else "Be the cat" if id == 1 else "Ask to be the cat"
		button.tooltip_text = Tips.broken(Tips.FIRST_CAT)
		button.pressed.connect(func() -> void: Network.send_role(Rules.Role.MOUSE if wants else Rules.Role.CAT))
	elif multiplayer.is_server() and entry["swap"]:
		button.text = "Let them"
		button.tooltip_text = Tips.GRANT
		button.pressed.connect(func() -> void: Network.change_setup("cat", id))
	else:
		return
	row.add_child(button)


func _fill_bot_row(row: HBoxContainer, id: int, entry: Dictionary) -> void:
	var styles: Array = CatBrain.STYLE_NAMES if entry["role"] == Rules.Role.CAT else MouseBrain.STYLE_NAMES
	if not multiplayer.is_server():
		_hint(row, "bot, %s, %s" % [BotSkill.NAMES[entry["level"]].to_lower(), styles[entry["style"]].to_lower()])
		return
	_hint(row, "bot")
	for choice: Array in [["level", BotSkill.NAMES, "How good it is.", 105, Tips.LEVELS.values()],
			["style", styles, "Its strategy.", 130, (Tips.CAT_STYLES if entry["role"] == Rules.Role.CAT else Tips.MOUSE_STYLES).values()]]:
		var option := OptionButton.new()
		for text: String in choice[1]:
			option.add_item(text)
		option.select(entry[choice[0]])
		Tips.explain(option, choice[4], choice[2])
		option.custom_minimum_size.x = choice[3]
		option.item_selected.connect(func(index: int) -> void: Network.change_bot(id, choice[0], index))
		row.add_child(option)
	var out := Button.new()
	out.text = "X"
	out.tooltip_text = "Remove this bot"
	out.pressed.connect(func() -> void: Network.remove_bot(id))
	row.add_child(out)


func _hint(row: HBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HintLabel"
	row.add_child(label)
