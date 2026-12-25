class_name MatchEnd
extends CenterContainer
## The end of the match: first the end game screen (who won, and what became of this
## player), then the score screen with everyone's points, or for a chase the times.
## The second one comes by itself after a while, or with the button. When everyone has
## seen the first, all are back in the lobby (Network.return_to_lobby()), with the
## scores still open there (open_scores()): from them one goes on to the lobby itself
## or to the main menu. Beside the scores is the chat of the session (ChatBox).

const CAT_WIN_PICTURE := preload("res://assets/textures/cat_win.png")
const MICE_WIN_PICTURE := preload("res://assets/textures/mice_win.webp")
const SCORES_AFTER := 8.0

var _result_page: VBoxContainer
var _score_page: VBoxContainer
var _until_scores := -1.0
var _row: BoxContainer
var _chat: PanelContainer # null: nobody to talk to


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)


func _process(delta: float) -> void:
	if _until_scores > 0.0:
		_until_scores -= delta
		if _until_scores <= 0.0:
			show_scores()
			if multiplayer.is_server() and not Network.test_mode:
				Network.return_to_lobby()


## `winner`: a Rules.Role, or -1 for a draw. `table`: MatchStats.results().
func open(winner: int, summary: String, seconds: float, table: Array) -> void:
	_build(_build_result(winner, summary, seconds, table), _build_scores(table, seconds))


## The end of a chase: how long it took. `role`: this player's.
func open_chase(caught: bool, seconds: float, role: int) -> void:
	var page := VBoxContainer.new()
	page.add_child(UITheme.title("The chase is off" if not caught else "You caught it!" if role == Rules.Role.CAT else "Caught!"))
	var time := _label(precise(seconds) if caught else "The other player left.", &"SectionLabel")
	time.add_theme_font_size_override("font_size", 40 if caught else 18)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(time)
	_build(page, _build_times(MapGenerator.layout_name, caught))


## The end of Infection Tag. `held_out`: the winners were never caught. `table`: MatchStats.infection_results().
func open_infection(held_out: bool, seconds: float, table: Array) -> void:
	var winners := table.filter(func(row: Dictionary) -> bool: return row["winner"])
	var names := ", ".join(winners.map(func(row: Dictionary) -> String: return row["name"]))
	var mine: Array = table.filter(func(row: Dictionary) -> bool: return row["id"] == Network.local_character_id())
	var page := VBoxContainer.new()
	page.add_child(UITheme.title("The hunt is over" if mine.is_empty() or not mine[0]["winner"] else "You held out!" if held_out else "You win!"))
	var picture := TextureRect.new()
	picture.texture = MICE_WIN_PICTURE if held_out else CAT_WIN_PICTURE
	picture.custom_minimum_size = Vector2(340, 340)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	page.add_child(picture)
	for line: Array in [["Winner%s: %s" % ["s" if winners.size() > 1 else "", names], &"SectionLabel"],
			["Never caught." if held_out else "Everyone was caught, this one last.", &""], ["Match time: %s" % MatchHUD.clock(seconds), &"HintLabel"]]:
		var label := _label(line[0], line[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(label)
	_build(page, _build_infection_scores(table, seconds))


func _build_infection_scores(table: Array, seconds: float) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_child(UITheme.title("Scores"))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	page.add_child(grid)
	for heading: String in ["Player", "", "As a mouse", "As a cat", "Total"]:
		_cell(grid, heading, &"SectionLabel", grid.get_child_count() >= 2)
	for row: Dictionary in table:
		var mine: bool = row["id"] == Network.local_character_id()
		_cell(grid, row["name"] + ("  (you)" if mine else ""), &"SectionLabel" if mine else &"", false)
		_cell(grid, _infection_fate(row), &"HintLabel", false)
		for number: String in ["mouse", "cat"]:
			_cell(grid, str(row[number]), &"", true)
		_cell(grid, str(row["total"]), &"SectionLabel", true)
	var time := _label("Match time: %s" % MatchHUD.clock(seconds), &"HintLabel")
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(time)
	return page


## "winner", "first cat", "caught at 1:20" (the last one caught is a winner as well), or "left".
static func _infection_fate(row: Dictionary) -> String:
	var parts: Array[String] = []
	if row["winner"]:
		parts.append("winner")
	if row["first"]:
		parts.append("first cat")
	elif row["caught"] >= 0.0:
		parts.append("caught at %s" % MatchHUD.clock(row["caught"]))
	return "left" if parts.is_empty() else ", ".join(parts)


## In the lobby: the scores of the match just played (Network.last_match).
func open_scores(result: Dictionary) -> void:
	_build(VBoxContainer.new(), _build_times(result["map"], result["caught"]) if result["chase"] \
		else _build_infection_scores(result["table"], result["seconds"]) if result.has("infection") \
		else _build_scores(result["table"], result["seconds"]), true)
	show_scores()


func _build(result: VBoxContainer, scores: VBoxContainer, in_lobby := false) -> void:
	for child in get_children():
		child.queue_free()
	_row = BoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	var panel := PanelContainer.new()
	_row.add_child(panel)
	_chat = null
	if ChatBox.has_company():
		_chat = PanelContainer.new()
		_chat.custom_minimum_size.x = 300
		_chat.add_child(ChatBox.new())
		_row.add_child(_chat)
		_chat.hide()
	var pages := VBoxContainer.new()
	panel.add_child(pages)
	_result_page = result
	_result_page.custom_minimum_size.x = 320
	pages.add_child(_result_page)
	var next := _button("Continue")
	next.pressed.connect(func() -> void:
		show_scores()
		if not Network.test_mode:
			Network.done_watching())
	_result_page.add_child(next)
	_score_page = scores
	_score_page.custom_minimum_size.x = 320
	_score_page.add_child(_build_buttons(in_lobby))
	pages.add_child(_score_page)
	_score_page.hide()
	_until_scores = SCORES_AFTER
	show()


## The chases of this session on this map, the longest first; `mark` the last one.
func _build_times(map: String, mark: bool) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_child(UITheme.title("Best chases"))
	var place := _label(map, &"HintLabel")
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(place)
	var rows := Network.chases.filter(func(chase: Dictionary) -> bool: return chase["map"] == map)
	var last: Dictionary = rows[-1] if mark and not rows.is_empty() else {}
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seconds"] > b["seconds"])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	page.add_child(grid)
	for heading: String in ["Mouse", "Cat", "Time"]:
		_cell(grid, heading, &"SectionLabel", heading == "Time")
	for chase: Dictionary in rows.slice(0, 8):
		var variation := &"SectionLabel" if is_same(chase, last) else &""
		_cell(grid, chase["mouse"], variation, false)
		_cell(grid, chase["cat"], variation, false)
		_cell(grid, precise(chase["seconds"]), variation, true)
	return page


## "1:07.4"
static func precise(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(seconds, 60.0)]


func show_scores() -> void:
	_until_scores = -1.0
	_result_page.hide()
	_score_page.show()
	if _chat:
		_chat.show()
		_fit()


## The chat goes under the scores where there is no room beside them.
func _fit() -> void:
	if _chat == null:
		return
	_row.vertical = size.x < _score_page.get_combined_minimum_size().x + 380.0
	_chat.custom_minimum_size.y = 170.0 if _row.vertical else 300.0


func scores_shown() -> bool:
	return visible and _score_page.visible


## What the end was for the player with entry `mine`.
static func headline(mine: Dictionary, winner: int) -> String:
	if mine.is_empty():
		return "The match is over"
	if mine["role"] == Rules.Role.CAT:
		return "A draw" if winner == -1 else "The hunt was a success!" if winner == Rules.Role.CAT else "The mice got away..."
	return {"Escaped": "You escaped!", "Died": "You died"}.get(mine["fate"], "The match is over")


func _build_result(winner: int, summary: String, seconds: float, table: Array) -> VBoxContainer:
	var page := VBoxContainer.new()
	var mine := {}
	for entry: Dictionary in table:
		if entry["id"] == Network.local_character_id():
			mine = entry
	page.add_child(UITheme.title(headline(mine, winner)))
	if winner != -1:
		var picture := TextureRect.new()
		picture.texture = CAT_WIN_PICTURE if winner == Rules.Role.CAT else MICE_WIN_PICTURE
		picture.custom_minimum_size = Vector2(380, 380)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		page.add_child(picture)
		var result := _label("The cat wins!" if winner == Rules.Role.CAT else "The mice win!", &"SectionLabel")
		result.add_theme_font_size_override("font_size", 26)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(result)
	var details := _label("%s  Match time: %s" % [summary, MatchHUD.clock(seconds)])
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(details)
	return page


## One table for the cat, one for the mice: their categories differ.
func _build_scores(table: Array, seconds: float) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_child(UITheme.title("Scores"))
	for role: int in [Rules.Role.CAT, Rules.Role.MOUSE]:
		var rows := table.filter(func(entry: Dictionary) -> bool: return entry["role"] == role)
		if rows.is_empty():
			continue
		var categories: Array = Rules.SCORE_CATEGORIES[role]
		var grid := GridContainer.new()
		grid.columns = categories.size() + 3
		grid.add_theme_constant_override("h_separation", 18)
		page.add_child(grid)
		for heading: String in [Rules.role_name(role), ""] + categories + ["Total"]:
			_cell(grid, heading, &"SectionLabel", grid.get_child_count() >= 2)
		for entry: Dictionary in rows:
			var mine: bool = entry["id"] == Network.local_character_id()
			_cell(grid, entry["name"] + ("  (you)" if mine else ""), &"SectionLabel" if mine else &"", false)
			_cell(grid, entry["fate"], &"HintLabel", false)
			for category: String in categories:
				_cell(grid, str(entry["points"][category]), &"", true)
			_cell(grid, str(entry["total"]), &"SectionLabel", true)
		page.add_child(HSeparator.new())
	var time := _label("Match time: %s" % MatchHUD.clock(seconds), &"HintLabel")
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(time)
	return page


func _build_buttons(in_lobby: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if Network.test_mode:
		var close := _button("Close") # a dev test goes on
		close.pressed.connect(func() -> void:
			_until_scores = -1.0
			hide())
		row.add_child(close)
	elif in_lobby:
		var lobby := _button("Back to lobby")
		lobby.pressed.connect(hide)
		row.add_child(lobby)
	else: # (soon; see Network.done_watching())
		row.add_child(_label("Waiting for the others...", &"HintLabel"))
	var leave := _button("Main menu")
	leave.pressed.connect(func() -> void: Network.leave())
	row.add_child(leave)
	return row


func _cell(grid: GridContainer, text: String, variation: StringName, number: bool) -> void:
	var label := _label(text, variation)
	label.custom_minimum_size.x = 84.0 if number else 60.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if number else HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(label)


static func _label(text: String, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


## No keyboard focus: Space may still be held down from the game.
static func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	return button
