extends Node
## Perks and the item a mouse brings: chosen in the lobby, there in a match and in no other mode,
## nothing that is not allowed; and the statistics after the match. With `-- --shot=PATH.png`
## (not headless) pictures.

var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root) # (the scenes change under it)
	get_tree().current_scene = null
	var kept := Settings.loadout.duplicate()
	PlayerStats.path = "user://stats_test.cfg"
	PlayerStats.start_over()
	_rules_of_choice()
	Network.start_training("Ann", MatchSetup.Mode.MATCH)
	var lobby := await _scene("Lobby")
	Network.send_role(Rules.Role.MOUSE)
	Network.send_loadout({"mouse": Perks.Perk.TINKERER, "cat": Perks.Perk.BULLDOZER, "item": Rules.Item.TOOLBOX, "quality": Rules.Quality.UNCOMMON})
	await _seconds(0.2)
	var mine: Dictionary = Network.players[1]["loadout"]
	_check("chosen: %s" % mine, mine["mouse"] == Perks.Perk.TINKERER and mine["cat"] == Perks.Perk.BULLDOZER and mine["item"] == Rules.Item.TOOLBOX)
	_check("the lobby offers it", lobby._loadout.visible and lobby._loadout._items.selected > 0 and lobby._loadout._buttons["mouse"][1].button_pressed)
	await _shot("lobby")
	Network.change_setup("mode", MatchSetup.Mode.INFECTION)
	await _seconds(0.1)
	_check("not in Infection Tag", not lobby._loadout.visible)
	Network.start_match()
	var me := await _me()
	_check("no perk and no item there", me.perk == Perks.Perk.NONE and me.item == Rules.Item.NONE)
	Network.return_to_lobby()
	await _scene("Lobby")
	Network.change_setup("mode", MatchSetup.Mode.MATCH)
	Network.send_role(Rules.Role.MOUSE)
	Network.start_match()
	me = await _me()
	_check("in a match both", me.perk == Perks.Perk.TINKERER and me.item == Rules.Item.TOOLBOX and me.item_quality == Rules.Quality.UNCOMMON and me.item_charge == 1.0)
	var game := get_tree().current_scene
	for c: PlayerCharacter in game._characters.get_children():
		if c != me:
			_check("%s has the perk of its style, no item" % c.display_name, c.perk == Perks.LISTS[c.role][Network.players[c.peer_id]["style"]] and c.item == Rules.Item.NONE)
	while Network.loading.is_open():
		await get_tree().process_frame
	await _seconds(1.0)
	await _shot("match")
	me.did.emit("vault")
	game._rules.stats.add(1, "way", 1234.0)
	game._end_match.rpc(Rules.Role.MOUSE, "The test ends it.", 75.0, game._rules.final_scores())
	var all := PlayerStats.all()
	_check("counted: %s" % all, all.keys() == ["mouse"] and all["mouse"]["matches"] == 1.0 and all["mouse"]["won"] == 1.0 and all["mouse"]["vault"] >= 1.0
		and all["mouse"]["with Tinkerer"] == 1.0 and all["mouse"]["seconds"] == 75.0 and all["mouse"]["way"] >= 1234.0)
	PlayerStats.record("mouse", {"best chase": 12.0, "vault": 3})
	PlayerStats.record("mouse", {"best chase": 7.0, "vault": 3})
	all = PlayerStats.all()
	_check("sums and bests", all["mouse"]["best chase"] == 12.0 and all["mouse"]["matches"] == 3.0 and all["mouse"]["vault"] >= 7.0)
	Network.setup["sandbox"] = true
	Network.setup["cheats"] = true
	_check("not with cheats", not PlayerStats.counts())
	Network.leave()
	var menu := await _scene("MainMenu")
	await _shot("menu")
	menu.get_node("%StatsButton").pressed.emit()
	var page := menu.get_child(-1) as StatsPage
	_check("the page has its chapters", page._pages().keys() == ["All in all", "As a mouse"] and page._text.get_parsed_text().contains("1.2 km"))
	await _shot("overall")
	page._show("As a mouse", page._pages()["As a mouse"])
	await _shot("mouse")
	PlayerStats.start_over()
	page._fill()
	_check("started over", page._pages().size() == 1 and page._text.get_parsed_text().contains("Nothing here yet"))
	page.queue_free()
	var book := RuleBook.new()
	menu.add_child(book)
	book._show("Perks", book._pages()["Perks"])
	_check("the rule book tells of the perks", not book._text.text.contains("{") and book._text.text.contains(Perks.text(Perks.Perk.SPRING)))
	await _shot("rules")
	Settings.loadout = kept
	Settings.save_settings()
	DirAccess.remove_absolute(PlayerStats.path)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _rules_of_choice() -> void:
	_check("nothing chosen: the plain one", Perks.checked({}) == Perks.plain())
	var greedy := Perks.checked({"mouse": Perks.Perk.CLAWS, "cat": "all of them", "item": Rules.Item.MEDKIT, "quality": Rules.Quality.EPIC, "more": 1})
	_check("no perk of the other side, nothing too good: %s" % greedy, greedy == {"mouse": Perks.Perk.HANDY, "cat": Perks.Perk.CLAWS, "item": Rules.Item.MEDKIT, "quality": Rules.Quality.UNCOMMON})
	for role: Rules.Role in Perks.LISTS:
		_check("one perk for each style", Perks.LISTS[role].size() == 4)
		for perk: Perks.Perk in Perks.LISTS[role]:
			_check("%s: %s" % [Perks.title(perk), Perks.text(perk)], not Perks.text(perk).contains("{") and Perks.icon(perk) != null)


func _me() -> PlayerCharacter:
	var game := await _scene("Game")
	for k in 1200:
		if game._characters.get_child_count() >= Network.players.size():
			break
		await get_tree().process_frame
	return game._characters.get_node("1")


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
			await get_tree().create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
