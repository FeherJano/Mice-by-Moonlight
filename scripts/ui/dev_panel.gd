class_name DevPanel
extends MenuPanel
## The dev test menu in the top right corner: a "DEV" button (or F1) opens it.
## View and rule switches (DevSettings), the characters (control, bot, health,
## item, add, remove, bring here) and the map's objects (reset, finish a
## generator, power the gates, open the hatch, new map). It calls the game
## scene's dev functions (game.gd, "Dev test" section).

const WIDTH := 330.0
const SPEEDS := [0.25, 0.5, 1.0, 2.0, 4.0]
const HEALTHS := [Rules.Health.HEALTHY, Rules.Health.INJURED, Rules.Health.DYING]
const ITEMS := [Rules.Item.NONE, Rules.Item.MEDKIT, Rules.Item.TOOLBOX, Rules.Item.MAP, Rules.Item.TOY, Rules.Item.BINOCULARS, Rules.Item.FLASHLIGHT]

## The game scene (game.gd).
var game: Node

var _toggle: Button
var _scroll: ScrollContainer
var _fog_box: CheckBox
var _overview_box: CheckBox
var _ghost_box: CheckBox
var _characters_box: VBoxContainer
var _selected_box: VBoxContainer
var _map_label: Label
var _signature := ""


func _ready() -> void:
	dress()
	var column := VBoxContainer.new()
	add_child(column)
	_toggle = _button(column, "", func() -> void: _set_open(not DevSettings.panel_open))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH, 0.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)
	_build(body)
	_set_open(DevSettings.panel_open)


func _build(body: VBoxContainer) -> void:
	_title(body, "View")
	_fog_box = _check(body, "Fog of war  (F)", DevSettings.fog, func(on: bool) -> void: game.set_fog(on))
	_overview_box = _check(body, "Whole map  (Tab)", DevSettings.overview, func(on: bool) -> void: game.set_overview(on))
	_check(body, "Show every object through the fog", DevSettings.reveal_objects,
		func(on: bool) -> void: DevSettings.reveal_objects = on)
	_check(body, "Show what the bots think (paths, goals)", DevSettings.show_ai,
		func(on: bool) -> void: DevSettings.show_ai = on)
	_check(body, "Show the hitboxes (collision over the sprites)", DevSettings.show_hitboxes,
		func(on: bool) -> void: DevSettings.show_hitboxes = on)
	var zoom_row := _row(body, "Zoom")
	var zoom_value := Label.new()
	var zoom := HSlider.new()
	zoom.min_value = 0.5
	zoom.max_value = 4.0
	zoom.step = 0.25
	zoom.value = DevSettings.zoom if DevSettings.zoom > 0.0 else 1.0
	zoom.focus_mode = Control.FOCUS_NONE
	zoom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zoom_value.text = "%.2fx" % DevSettings.zoom if DevSettings.zoom > 0.0 else "game"
	zoom.value_changed.connect(func(value: float) -> void:
		zoom_value.text = "%.2fx" % value
		game.set_zoom(value))
	zoom_row.add_child(zoom)
	zoom_row.add_child(zoom_value)
	_option(_row(body, "Game speed"), SPEEDS.map(func(speed: float) -> String: return "%sx" % speed),
		SPEEDS.find(DevSettings.time_scale), func(index: int) -> void: game.set_time_scale(SPEEDS[index]))

	_title(body, "Rules")
	_check(body, "Skill checks answer themselves", DevSettings.auto_skill_checks,
		func(on: bool) -> void: DevSettings.auto_skill_checks = on)
	_check(body, "Mice can't be hit", DevSettings.mice_invulnerable,
		func(on: bool) -> void: DevSettings.mice_invulnerable = on)
	_ghost_box = _check(body, "The controlled one is a ghost  (V)", false, func(on: bool) -> void: game.cheats.ask("ghost", 0, on))
	_check(body, "Items never run out", DevSettings.endless_items,
		func(on: bool) -> void: DevSettings.endless_items = on)

	_title(body, "Characters  (Q: next, middle mouse: teleport)")
	_characters_box = VBoxContainer.new()
	body.add_child(_characters_box)
	var add_row := HBoxContainer.new()
	body.add_child(add_row)
	_button(add_row, "+ Mouse", func() -> void: game.add_character(Rules.Role.MOUSE))
	_button(add_row, "+ Cat", func() -> void: game.add_character(Rules.Role.CAT))
	_button(add_row, "Bring all here", func() -> void: game.bring_all_here())
	_selected_box = VBoxContainer.new()
	body.add_child(_selected_box)

	_title(body, "Objects")
	var grid := GridContainer.new()
	grid.columns = 3
	body.add_child(grid)
	for what: String in ["pallets", "generators", "gates", "hooks", "lockers", "chests", "hatch", "tracks"]:
		_button(grid, "Reset " + what, func() -> void: game.reset_objects(what))
	_button(grid, "Reset ALL", func() -> void: game.reset_objects("all"))
	var actions := GridContainer.new()
	actions.columns = 2
	body.add_child(actions)
	_button(actions, "Finish a generator", func() -> void: game.finish_generator())
	_button(actions, "Power the gates", func() -> void: game.power_gates())
	_button(actions, "Open the hatch", func() -> void: game.open_hatch())
	_button(actions, "Start the collapse", func() -> void: game.start_collapse())
	_button(actions, "Show the match end", func() -> void: game.show_match_end())

	_title(body, "Map")
	_button(body, "Edit this map", func() -> void: game.open_in_editor())
	_map_label = Label.new()
	body.add_child(_map_label)
	var maps := MapLayouts.choices() + [[MapLayouts.TEST_LAYOUT["name"], MapLayouts.TEST]]
	var names := maps.map(func(choice: Array) -> String: return choice[0])
	var current := maxi(maps.map(func(choice: Array) -> int: return choice[1]).find(Network.test_layout), 0)
	var layout_row := _row(body, "Preset")
	var layouts := _option(layout_row, names, current, func(_index: int) -> void: pass)
	_button(layout_row, "New map  (R)", func() -> void:
		game.new_map(maps[layouts.selected][1]))


func _process(_delta: float) -> void:
	DevSettings.panel_rect = get_global_rect()
	if not DevSettings.panel_open:
		return
	_scroll.custom_minimum_size.y = minf(get_viewport_rect().size.y - 70.0, 760.0)
	_fog_box.set_pressed_no_signal(DevSettings.fog)
	_overview_box.set_pressed_no_signal(DevSettings.overview)
	var controlled: PlayerCharacter = game.dev_character(Network.controlled_id)
	_ghost_box.set_pressed_no_signal(controlled != null and controlled.ghost)
	_map_label.text = "%s, %d x %d cells, %d levels, seed %d" % [MapGenerator.layout_name, MapGenerator.ground_size.x,
		MapGenerator.ground_size.y, MapGenerator.levels.size(), Network.match_seed]
	# The character rows are rebuilt only when something they show changed.
	var signature := str(Network.controlled_id)
	for c: PlayerCharacter in game.dev_characters():
		var c_input := c.get_node("Input") as PlayerInput
		signature += "|%d %d %d %d %d %s %d %d %d" % [c.peer_id, c.health, c.item, c.item_quality, c.hook_count,
			c_input.bot, c_input.mouse_style, c_input.cat_style, c_input.bot_level]
	if signature != _signature:
		_signature = signature
		_rebuild_characters()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_set_open(not DevSettings.panel_open)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		var me: PlayerCharacter = game.dev_character(Network.controlled_id)
		game.cheats.ask("ghost", 0, me != null and not me.ghost)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	DevSettings.panel_open = open
	_scroll.visible = open
	_toggle.text = "DEV menu  [-]" if open else "DEV menu  [+]  (F1)"
	_signature = ""
	settle()


func _rebuild_characters() -> void:
	for box in [_characters_box, _selected_box]:
		for child in box.get_children():
			child.queue_free()
	for c: PlayerCharacter in game.dev_characters():
		var row := HBoxContainer.new()
		_characters_box.add_child(row)
		var mine := c.peer_id == Network.controlled_id
		var label := Label.new()
		label.text = "%s%s  %s" % ["> " if mine else "", c.display_name, Rules.health_name(c.health)]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		if mine:
			label.theme_type_variation = &"SectionLabel"
		row.add_child(label)
		var play := _button(row, "Play", func() -> void: game.control(c.peer_id))
		play.disabled = mine
		var input := c.get_node("Input") as PlayerInput
		var bot := _check(row, "Bot", input.bot, func(on: bool) -> void: game.set_bot(c.peer_id, on))
		bot.disabled = mine
		_button(row, "Del", func() -> void: game.remove_character(c.peer_id))
		var style_row := _row(_characters_box, "    AI style")
		var as_cat := c.role == Rules.Role.CAT
		_option(style_row, CatBrain.STYLE_NAMES if as_cat else MouseBrain.STYLE_NAMES,
			input.cat_style if as_cat else input.mouse_style, func(index: int) -> void: game.set_bot_style(c.peer_id, index))
		_option(style_row, BotSkill.NAMES, input.bot_level, func(index: int) -> void: input.bot_level = index as BotSkill.Level)

	var me: PlayerCharacter = game.dev_character(Network.controlled_id)
	if me == null:
		return
	var heading := Label.new()
	heading.text = "Controlled: %s" % me.display_name
	heading.theme_type_variation = &"SectionLabel"
	_selected_box.add_child(heading)
	if me.role == Rules.Role.MOUSE:
		_option(_row(_selected_box, "Health"), HEALTHS.map(func(health: int) -> String: return Rules.health_name(health)),
			HEALTHS.find(me.health), func(index: int) -> void: game.set_health(me.peer_id, HEALTHS[index]))
		_option(_row(_selected_box, "Item"), ITEMS.map(func(item: int) -> String: return Rules.item_name(item)),
			ITEMS.find(me.item), func(index: int) -> void: game.set_item(me.peer_id, ITEMS[index], me.item_quality))
		_option(_row(_selected_box, "Quality"), Rules.QUALITY_NAMES.map(func(quality: String) -> String: return quality.capitalize()),
			me.item_quality, func(index: int) -> void: game.set_item(me.peer_id, me.item, index))
	_button(_selected_box, "Full reset (healthy, no hooks, bloodlust, item)", func() -> void: game.reset_character(me.peer_id))
