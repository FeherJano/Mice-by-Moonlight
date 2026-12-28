extends Node
## The way from the main menu into a match and back, in training: the line-up of the
## lobby, bots playing, the end, the scores, the lobby again. With `-- --shot=PATH.png`
## (not headless) also pictures of the screens.

var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root) # (the scenes change under it)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	await _scene("MainMenu")
	await _shot("main")
	var menu := get_tree().current_scene
	_check("the menu has music", Network.menu_music.wanted() and Network.menu_music.is_playing())
	menu.get_node("%PlayButton").pressed.emit()
	await _shot("play")
	menu.get_node("%TrainingPageButton").pressed.emit()
	_check("training is one of the pages", menu.get_node("%TrainingPage").visible and not menu.get_node("%PlayPage").visible)
	await _shot("training")
	menu.get_node("%TrainMatchButton").pressed.emit()
	await _scene("Lobby")
	_names()
	_line_up()
	await _match()
	await _chase()
	await _sandbox()
	await _chat()
	Network.leave()
	await _scene("MainMenu")
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


## Nobody has the name of another.
func _names() -> void:
	var before := Network.players.duplicate(true)
	Network.players = {}
	var given: Array = []
	for wanted: String in ["Player", "player", "Player", " ", "Player 1", "A name of twenty let", "A name of twenty let", "Bob"]:
		var free := Network._free_name(wanted)
		given.append(free)
		Network.players[given.size()] = Network._new_entry(free, Rules.Role.MOUSE)
	_check("every name once: %s" % [given], given == ["Player", "player 1", "Player 2", "Player 3", "Player 4",
		"A name of twenty let", "A name of twenty l 1", "Bob"])
	Network.players = before


func _count(role: int) -> int:
	return MatchSetup.count(Network.players, role)


func _line_up() -> void:
	_check("one cat, four mice, all but one bots", _count(Rules.Role.CAT) == 1 and _count(Rules.Role.MOUSE) == 4
		and Network._humans() == [1])
	_check("ready to go", Network.can_start())
	var before: int = Network.players[1]["role"]
	Network.send_role(Rules.Role.CAT)
	_check("changed sides with the bot cat", before == Rules.Role.MOUSE and Network.players[1]["role"] == Rules.Role.CAT
		and _count(Rules.Role.CAT) == 1 and _count(Rules.Role.MOUSE) == 4)
	Network.send_role(Rules.Role.MOUSE)
	_check("and back", Network.players[1]["role"] == Rules.Role.MOUSE and _count(Rules.Role.CAT) == 1)
	_check("no second cat", not Network.add_bot(Rules.Role.CAT))
	var bot: int = Network.players.keys().filter(Network.is_bot)[0]
	Network.remove_bot(bot)
	_check("a bot can go", Network.players.size() == 4)
	Network.change_setup("sandbox", true)
	for k in 6:
		Network.add_bot(Rules.Role.CAT)
	_check("sandbox: many cats, eight in all", _count(Rules.Role.CAT) > 3 and Network.players.size() == MatchSetup.MAX_PLAYERS)
	Network.change_setup("sandbox", false)
	_check("without it only one stays", _count(Rules.Role.CAT) == 1)
	Network.change_setup("mode", MatchSetup.Mode.CHASE)
	_check("a chase is one against one", _count(Rules.Role.CAT) == 1 and _count(Rules.Role.MOUSE) == 1 and Network.can_start())
	Network.change_setup("mode", MatchSetup.Mode.MATCH)
	_check("a match is full again", Network.players.size() == 5 and Network.players.has(1))
	# Two humans who want to change places.
	var kept := Network.players.duplicate(true)
	Network.players = {1: Network._new_entry("A", Rules.Role.MOUSE), 900: Network._new_entry("B", Rules.Role.CAT)}
	_check("waits for the other one to be ready", not Network.can_start())
	Network.send_role(Rules.Role.CAT)
	_check("the cat's place is taken: asks for it", Network.players[1]["role"] == Rules.Role.MOUSE and Network.players[1]["swap"])
	Network.players[1]["swap"] = false
	Network.players[900]["swap"] = true
	Network.send_role(Rules.Role.CAT)
	_check("both want it: changed", Network.players[1]["role"] == Rules.Role.CAT and Network.players[900]["role"] == Rules.Role.MOUSE
		and not Network.players[900]["swap"])
	_check("someone new without a wish gets what is missing", Network._side_for(-1) == Rules.Role.MOUSE)
	Network.players = kept
	Network._sync_players(kept)


func _match() -> void:
	var lobby := get_tree().current_scene
	lobby.get_node("%AdvancedCheck").button_pressed = true
	Network.change_setup("generators", 3)
	Network.change_setup("size", 0)
	bot_levels()
	await _shot("lobby")
	Network.start_match()
	var game := await _scene("Game")
	await _players(game, 5)
	_check("three generators to repair, as chosen", game._objects.required_generators == 3)
	var bots: Array = game._characters.get_children().filter(func(c: PlayerCharacter) -> bool: return c.is_bot)
	_check("four bots, the server plays them", bots.size() == 4
		and bots.all(func(c: PlayerCharacter) -> bool: return (c.get_node("Input") as PlayerInput).is_ai()))
	_check("each as good as chosen", bots.all(func(c: PlayerCharacter) -> bool:
		return (c.get_node("Input") as PlayerInput).bot_level == Network.players[c.peer_id]["level"]))
	_check("nobody moves during the countdown", bots.all(func(c: PlayerCharacter) -> bool: return c.start_wait > 0.0))
	var from := {}
	for c: PlayerCharacter in bots:
		from[c] = c.position
	Engine.time_scale = 4.0
	await _seconds(Rules.START_COUNTDOWN + 6.0)
	Engine.time_scale = 1.0
	var moved := bots.filter(func(c: PlayerCharacter) -> bool: return c.position.distance_to(from[c]) > 32.0).size()
	_check("then the bots go (%d of 4)" % moved, moved >= 3)
	game._pause_menu.open()
	_check("Esc stops a training match", get_tree().paused)
	await _shot("pause")
	var saved := Settings.music
	game._pause_menu.open_settings()
	await _frames(3)
	var settings: Control = game._pause_menu._settings
	_check("the settings over the match", settings.is_visible_in_tree() and not game._pause_menu.visible and get_tree().paused and PauseMenu.is_open)
	var heard: Array[float] = []
	for volume: int in [10, 4]:
		Settings.music = volume
		for which: String in game._music._share:
			game._music._share[which] = 1.0
		await get_tree().process_frame
		await get_tree().process_frame
		heard.append(game._music._players[game._music.wanted()].volume_db)
	_check("the music gets quieter right away (%.0f, then %.0f dB)" % heard, heard[1] < heard[0] - 5.0)
	Settings.music = saved
	await _shot("pause_settings")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	await _frames(3)
	_check("Esc leads back to the menu", game._pause_menu.visible and not is_instance_valid(settings) and get_tree().paused)
	game._pause_menu.open_settings()
	game._pause_menu.close()
	await _frames(3)
	_check("and both close", not game._pause_menu.visible and not is_instance_valid(game._pause_menu._settings) and not get_tree().paused)
	for c: PlayerCharacter in game._characters.get_children():
		if c.role == Rules.Role.MOUSE:
			c.die("the test wants it")
	await _frames(5)
	_check("the end game screen", game._match_end.visible and not game._match_end.scores_shown())
	await _shot("end")
	Network.done_watching()
	lobby = await _scene("Lobby")
	_check("the scores in the lobby", lobby._scores and lobby._scores.scores_shown() and not lobby.get_node("Center").visible)
	await _shot("scores")
	lobby._scores.hide()
	_check("behind them the lobby, everyone still there", lobby.get_node("Center").visible and Network.players.size() == 5)


func bot_levels() -> void:
	var level := 0
	for id: int in Network.players:
		if Network.is_bot(id):
			Network.change_bot(id, "level", level % 3)
			Network.change_bot(id, "style", level % 4)
			level += 1


func _chase() -> void:
	Network.change_setup("mode", MatchSetup.Mode.CHASE)
	Network.change_setup("layout", MapLayouts.CHASE_RANDOM)
	await _shot("lobby_chase")
	Network.start_match()
	var game := await _scene("Game")
	await _players(game, 2)
	_check("a random chase map: nothing on it but loops, %d pallets" % game._objects.pallets.size(), Network.is_chase()
		and game._objects.generators.is_empty() and game._objects.hooks.is_empty() and game._objects.pallets.size() >= 2) # (four tiles; two of the pieces have none)
	for c: PlayerCharacter in game._characters.get_children():
		if c.role == Rules.Role.MOUSE:
			c.take_hit()
			await _seconds(3.0)
			c.take_hit()
	await _frames(5)
	_check("caught", game._match_end.visible)
	await _shot("chase_end")
	Engine.time_scale = 10.0
	var lobby := await _scene("Lobby") # by itself, after a while
	Engine.time_scale = 1.0
	_check("the times in the lobby", lobby._scores.scores_shown())
	await _shot("chase_scores")
	lobby._scores.hide()


## The conversation of a hosted game: the same in the lobby, at the scores and back again.
func _chat() -> void:
	_check("no chat with bots only", _box(get_tree().current_scene) == null)
	Network.leave()
	await _scene("MainMenu")
	if Network.host_game("Ann", 18085) != OK:
		_check("could host", false)
		return
	var lobby := await _scene("Lobby")
	var box := _box(lobby)
	_check("a chat in the lobby, empty", box != null and Network.chat.is_empty())
	await _layout(lobby, box)
	Network.say("  hello [b]you[/b]\nthere ")
	Network.say("   ")
	_check("said: %s" % [Network.chat], Network.chat == [{"name": "Ann", "text": "hello [b]you[/b] there"}])
	Network.say("x".repeat(500))
	_check("not longer than it may be", Network.chat[-1]["text"].length() == Network.CHAT_LENGTH)
	for k in 10:
		Network.say("spam %d" % k)
	_check("and not too much at once (%d lines)" % Network.chat.size(), Network.chat.size() == Network.CHAT_BURST[0])
	_check("the box shows it as it is", box._lines.get_parsed_text().begins_with("Ann: hello [b]you[/b] there\nAnn: xxx"))
	Network.chat[1]["text"] = "ready when you are"
	Network.chat_changed.emit()
	box._line.grab_focus()
	box._line.text = "half a li"
	box._line.text_changed.emit("half a li")
	await _shot("chat")
	Network.change_setup("sandbox", true)
	Network.send_role(Rules.Role.MOUSE)
	Network.start_match()
	var game := await _scene("Game")
	await _players(game, 1)
	Network._add_chat({"name": "", "text": "Bob left"})
	for c: PlayerCharacter in game._characters.get_children():
		c.die("the test wants it")
	await _frames(5)
	_check("the end first without it", game._match_end.visible and not game._match_end._chat.visible)
	game._match_end.show_scores()
	_check("the scores with it, what was said before too", game._match_end._chat.visible
		and _box(game)._lines.get_parsed_text().contains("ready when you are") and _box(game)._lines.get_parsed_text().contains("Bob left"))
	_check("and the line half written", _box(game)._line.text == "half a li")
	await _shot("chat_end")
	Network.done_watching()
	lobby = await _scene("Lobby")
	Network._add_chat({"name": "Bob", "text": "good game!"})
	var boxes := lobby.find_children("*", "VBoxContainer", true, false).filter(func(node: Node) -> bool: return node is ChatBox)
	_check("in the lobby both, behind the scores and beside them", boxes.size() == 2
		and boxes.all(func(one: ChatBox) -> bool: return one._lines.get_parsed_text().contains("Bob: good game!")))
	await _shot("chat_scores")
	lobby._scores.hide()
	await _shot("chat_back")
	Network.leave()
	await _scene("MainMenu")
	_check("a new session, a new conversation", Network.chat.is_empty())
	Network.start_training("Ann", MatchSetup.Mode.MATCH)
	await _scene("Lobby")


## The main settings show without scrolling, above the chat in the corner; what one brings is
## left of it. Opened, the advanced ones scroll, with a bar one can see.
func _layout(lobby: Node, box: ChatBox) -> void:
	await get_tree().process_frame
	var scroll: ScrollContainer = lobby.get_node("%Side").get_node("SetupScroll")
	var shown := scroll.get_global_rect()
	_check("mode, map, sandbox and advanced settings all show", [lobby._options["mode"], lobby._options["layout"], lobby._sandbox_check,
		lobby._advanced_check].all(func(one: Control) -> bool: return one.is_visible_in_tree() and shown.encloses(one.get_global_rect())))
	var chat := box.get_global_rect()
	_check("the chat is below them, in the corner", chat.position.y >= shown.end.y
		and chat.end.distance_to(lobby._panel.get_global_rect().end) < 40.0)
	_check("the loadout ends before the chat", lobby._loadout.get_global_rect().end.x <= chat.position.x
		and lobby._looks.get_global_rect().end.x <= chat.position.x and lobby._loadout.get_global_rect().position.y > chat.position.y)
	lobby._advanced_check.button_pressed = true
	for k in 3:
		await get_tree().process_frame
	var bar := scroll.get_v_scroll_bar()
	_check("the advanced settings scroll, by a bar %.0f wide" % bar.size.x, bar.visible and bar.size.x >= 14.0)
	lobby._advanced_check.button_pressed = false


func _box(scene: Node) -> ChatBox:
	for node in scene.find_children("*", "VBoxContainer", true, false):
		if node is ChatBox:
			return node
	return null


## Only cats, more than one: nothing to win, but it runs, and one can stop it.
func _sandbox() -> void:
	Network.change_setup("mode", MatchSetup.Mode.MATCH)
	Network.change_setup("sandbox", true)
	for id: int in Network.players.keys():
		if id != 1:
			Network.remove_bot(id)
	Network.send_role(Rules.Role.CAT)
	Network.add_bot(Rules.Role.CAT)
	Network.change_setup("cheats", true)
	_check("cheats to choose with sandbox", get_tree().current_scene.get_node("%CheatsCheck").visible)
	await _shot("sandbox")
	_check("only cats may start", Network.can_start())
	Network.start_match()
	var game := await _scene("Game")
	await _players(game, 2)
	await _seconds(1.0)
	_check("it does not end at once", not game._game_over)
	await _use_cheats(game)
	Network.return_to_lobby()
	var lobby := await _scene("Lobby")
	_check("stopped: no scores", lobby._scores == null)
	Network.remove_bot(Network.players.keys().filter(Network.is_bot)[0])
	for role: int in [Rules.Role.MOUSE, Rules.Role.CAT, Rules.Role.CAT]:
		Network.add_bot(role)
	Network.start_match()
	game = await _scene("Game")
	await _players(game, 4)
	Engine.time_scale = 4.0
	await _seconds(12.0)
	Engine.time_scale = 1.0
	_check("three cats and a mouse play", not game._game_over or game._match_end.visible)
	Network.return_to_lobby()
	await _scene("Lobby")


func _use_cheats(game: Node) -> void:
	var me: PlayerCharacter = game._characters.get_node("1")
	var panel: CheatPanel = game.get_node("HUD/CheatPanel")
	_check("the match has cheats, and their panel", Cheats.allowed() and panel != null)
	game.set_overview(true)
	game.set_fog(false)
	_check("the whole map, no fog", game._overview_camera.enabled and not game._fog.enabled)
	await _shot("cheats_overview")
	game.set_overview(false)
	game.set_fog(true)
	game.cheats.ask("ghost", 0, true)
	var bot: int = Network.players.keys().filter(Network.is_bot)[0]
	game.cheats.ask("put", 0, Rules.Item.MAP, 2)
	await _frames(3)
	_check("a ghost, and a map on the ground", me.ghost and game._ground_items.items.size() == 1)
	panel._set_open(true)
	await _seconds(0.3)
	await _shot("cheats")
	_check("both cats to choose from", panel._who.item_count == 2 and panel._ids == [1, bot])
	panel._set_open(false)
	game.cheats.ask("ghost", 0, false)
	Network.change_setup("cheats", false)


## Waits for the scene with root node `scene_name`.
func _scene(scene_name: String) -> Node:
	for k in 3000:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene and scene.name == scene_name and scene.is_node_ready():
			return scene
	_check("scene %s opens" % scene_name, false)
	print("%d checks failed" % _failed)
	get_tree().quit(1)
	await get_tree().create_timer(60.0).timeout
	return null


func _players(game: Node, count: int) -> void:
	for k in 600:
		if game._characters.get_child_count() >= count:
			break
		await get_tree().process_frame
	_check("%d characters" % count, game._characters.get_child_count() == count)


func _frames(count: int) -> void:
	for k in count:
		await get_tree().physics_frame


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _shot(part: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
