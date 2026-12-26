extends Node
## Infection Tag in training: the lobby, the head start, a hooked mouse turning into a cat, the
## time a catch adds, the squeak, and both ends. With `-- --shot=PATH.png` (not headless) pictures.

var _failed := 0
var _game: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root) # (the scenes change under it)
	get_tree().current_scene = null
	_check("the bonus shrinks", roundi(Rules.infection_bonus(1)) == 60 and Rules.infection_bonus(6) < 16.0)
	Network.start_training("Ann", MatchSetup.Mode.INFECTION)
	await _scene("Lobby")
	_lobby()
	await _shot("lobby")
	var bots: Array = Network.players.keys().filter(Network.is_bot)
	Network.change_setup("cat", bots[0])
	Network.start_match()
	await _begin(bots[0])
	await _catch(bots[0])
	await _squeak()
	await _caught_myself()
	await _time_up()
	Network.change_setup("mode", MatchSetup.Mode.MATCH)
	_check("back to a match: one cat, four mice", MatchSetup.count(Network.players, Rules.Role.CAT) == 1
		and Network.players.size() == 5 and Network.can_start())
	Network.change_setup("mode", MatchSetup.Mode.INFECTION)
	Network.send_role(Rules.Role.CAT)
	_check("the host may take the cat", Network.setup["cat"] == 1)
	Network.start_match()
	await _all_caught()
	Network.leave()
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _lobby() -> void:
	_check("everyone is a mouse in the lobby, %d of them" % Network.players.size(), Network.players.size() == MatchSetup.TRAINING_INFECTION
		and MatchSetup.count(Network.players, Rules.Role.CAT) == 0 and Network.can_start())
	while Network.add_bot(Rules.Role.MOUSE):
		pass
	_check("twelve at most", Network.players.size() == MatchSetup.MAX_INFECTION)
	while Network.players.size() > MatchSetup.TRAINING_INFECTION:
		Network.remove_bot(Network.players.keys()[-1])
	var before := Network.players.duplicate(true)
	Network.players[900] = Network._new_entry("Bob", Rules.Role.MOUSE)
	Network.players[900]["swap"] = true
	Network.change_setup("cat", 900)
	_check("the host grants it", Network.setup["cat"] == 900 and not Network.players[900]["swap"])
	Network._forget_cat(900)
	_check("gone: chance again", Network.setup["cat"] == 0)
	Network.players = before
	Network._sync_players(before)


func _begin(cat_id: int) -> void:
	_game = await _scene("Game")
	for k in 600:
		if _game._characters.get_child_count() >= MatchSetup.TRAINING_INFECTION:
			break
		await get_tree().process_frame
	_stop_bots()
	var cats: Array = _game._rules._cats()
	_check("one cat, the one chosen", cats.size() == 1 and cats[0].peer_id == cat_id)
	_check("nothing to repair", _game._objects.generators.is_empty() and not _game._objects.hooks.is_empty())
	_check("no toolbox or map to find", not MatchRules._items_to_find().has(Rules.Item.TOOLBOX) and MatchRules._items_to_find().has(Rules.Item.MEDKIT))
	Engine.time_scale = 4.0
	await _seconds(Rules.START_COUNTDOWN + 1.0)
	_check("the mice are off, the cat still waits", _me().start_wait <= 0.0 and cats[0].start_wait > 0.0)
	await _seconds(Rules.INFECTION_HEAD_START)
	_check("now the cat, too", cats[0].start_wait <= 0.0)
	Engine.time_scale = 1.0


## (The test decides what happens.)
func _stop_bots() -> void:
	for c: PlayerCharacter in _game._characters.get_children():
		var input := c.get_node("Input") as PlayerInput
		input.set_process(false)
		input.set_physics_process(false)
		input.direction = Vector2.ZERO


func _me() -> PlayerCharacter:
	return _game._characters.get_node("1")


func _infection() -> Infection:
	return _game.infection


func _bring_to_hook(cat: PlayerCharacter, mouse: PlayerCharacter, hook: int) -> void:
	mouse.health = Rules.Health.DYING
	cat.pick_up(mouse)
	_game._rules._hook(cat, hook)


func _catch(cat_id: int) -> void:
	var cat: PlayerCharacter = _game._characters.get_node(str(cat_id))
	var mouse: PlayerCharacter = _infection().free_mice().filter(func(c: PlayerCharacter) -> bool: return c.peer_id != 1)[0]
	mouse.item = Rules.Item.MEDKIT
	_game._rules.stats.add(mouse.peer_id, "heal")
	var left := _infection().time_left
	_bring_to_hook(cat, mouse, 0)
	_check("on the hook, the time grew by 60 s", mouse.health == Rules.Health.HOOKED and absf(_infection().time_left - left - 60.0) < 0.5)
	_check("said to all: %s" % _infection().news, _infection().news.contains(mouse.display_name))
	if _me().role == Rules.Role.MOUSE:
		_me().position = mouse.position + Vector2(48, 32)
	await _seconds(Rules.TRANSFORM_AFTER + Rules.TRANSFORM_TIME * 0.45)
	_check("a cat now, and held still while it turns", mouse.role == Rules.Role.CAT and mouse.action_name == "turn into a cat" and mouse.health == Rules.Health.HEALTHY)
	_check("the hook is free, the medkit gone", _game._objects.hooks[0]["occupant"] == 0 and mouse.item == Rules.Item.NONE)
	await _shot("turning")
	var at := mouse.position
	var input := mouse.get_node("Input") as PlayerInput
	input.direction = Vector2.RIGHT
	await _seconds(0.3)
	_check("it can't walk yet", mouse.position.distance_to(at) < 1.0)
	input.direction = Vector2.ZERO
	await _seconds(Rules.TRANSFORM_TIME)
	_check("then it can do as it likes", mouse.action_name == "")
	await _shot("turned")
	# It catches the next one itself, and that brings less.
	var prey: PlayerCharacter = _infection().free_mice().filter(func(c: PlayerCharacter) -> bool: return c.peer_id != 1)[0]
	left = _infection().time_left
	_bring_to_hook(mouse, prey, 1)
	_check("the second brings 45 s", absf(_infection().time_left - left - 45.0) < 0.5)
	# One bleeds out.
	var third: PlayerCharacter = _infection().free_mice().filter(func(c: PlayerCharacter) -> bool: return c.peer_id != 1)[0]
	third.die("bled out")
	await _seconds(Rules.TRANSFORM_AFTER + 0.5)
	_check("two more cats, one that bled out", prey.role == Rules.Role.CAT and third.role == Rules.Role.CAT and _infection().caught.size() == 3)


func _squeak() -> void:
	_infection().until_squeak = 0.05
	await _seconds(0.3)
	var squeaks: Array = _game._markers.recent_squeaks()
	_check("all %d mice squeak" % squeaks.size(), squeaks.size() == _infection().free_mice().size())
	_check("a mouse is told only of itself", _game._markers.squeaks_for(_me()).size() == 1)
	var cat: PlayerCharacter = _game._rules._cats()[0]
	_check("a cat of all", _game._markers.squeaks_for(cat).size() == squeaks.size())
	var mine: Array = _game._markers.squeaks_for(_me())[0]
	var was: Vector2 = mine[0]
	_me().position += Vector2(64, 0)
	await _seconds(0.2)
	_check("it stays where it was", mine[0] == was)
	await _shot("squeak")
	await _seconds(Rules.SQUEAK_SHOW_TIME)
	_check("and goes", _game._markers.recent_squeaks().is_empty() and _infection().until_squeak > 15.0)


## This player turns: it sees as a cat from then on.
func _caught_myself() -> void:
	_bring_to_hook(_game._rules._cats()[0], _me(), 2)
	await _seconds(Rules.TRANSFORM_AFTER + 1.2)
	await _shot("me_turning")
	await _seconds(Rules.TRANSFORM_TIME)
	_check("this player is a cat, too", _me().role == Rules.Role.CAT and _me().action_name == "" and _game._markers.squeaks_for(_me()).size() == _game._markers.recent_squeaks().size())
	var input := _me().get_node("Input") as PlayerInput
	var from := _me().position
	var furthest := 0.0 # (at the end it may be back where it began)
	for way: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		input.direction = way
		await _seconds(0.3)
		furthest = maxf(furthest, from.distance_to(_me().position))
	input.direction = Vector2.ZERO
	_check("and walks as fast as one", furthest > 1.0 and _me().max_speed() >= Rules.CAT_SPEED - 0.01 if _me().has_method("max_speed") else furthest > 1.0)
	await _shot("me_cat")


func _time_up() -> void:
	var left := _infection().free_mice().size()
	_infection().time_left = 0.05
	await _seconds(0.3)
	var result := Network.last_match
	_check("the time is up", _game._match_end.visible and result.has("infection"))
	var table: Array = result["table"]
	_check("all %d mice left win" % left, table.filter(func(row: Dictionary) -> bool: return row["winner"]).size() == left and left > 1)
	var both := table.filter(func(row: Dictionary) -> bool: return row["mouse"] > 0 and row["cat"] > 0)
	_check("points of both sides are kept and added: %s" % [both], not both.is_empty() and both[0]["total"] == both[0]["mouse"] + both[0]["cat"])
	await _shot("end")
	Network.done_watching()
	var lobby := await _scene("Lobby")
	_check("the scores in the lobby", lobby._scores.scores_shown())
	await _shot("scores")
	lobby._scores.hide()


func _all_caught() -> void:
	_game = await _scene("Game")
	for k in 600:
		if _game._characters.get_child_count() >= MatchSetup.TRAINING_INFECTION:
			break
		await get_tree().process_frame
	_stop_bots()
	_check("the host is the cat", _me().role == Rules.Role.CAT)
	Engine.time_scale = 4.0
	await _seconds(Rules.START_COUNTDOWN + 0.5)
	Engine.time_scale = 1.0
	var last := 0
	var hook := 0
	while not _infection().free_mice().is_empty():
		var mouse := _infection().free_mice()[0]
		last = mouse.peer_id
		_bring_to_hook(_me(), mouse, hook % _game._objects.hooks.size())
		hook += 1
		await get_tree().physics_frame
	await _seconds(0.3)
	var winners: Array = Network.last_match["table"].filter(func(row: Dictionary) -> bool: return row["winner"])
	_check("all caught: the last one wins", winners.size() == 1 and winners[0]["id"] == last)
	await _shot("end_caught")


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


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _shot(part: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(0.1).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
