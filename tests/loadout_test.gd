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
	Network.send_loadout({"mouse": Perks.Perk.TEAMWORK, "cat": Perks.Perk.BULLDOZER, "item": Rules.Item.TOOLBOX})
	await _seconds(0.2)
	var mine: Dictionary = Network.players[1]["loadout"]
	_check("chosen: %s" % mine, mine["mouse"] == Perks.Perk.TEAMWORK and mine["cat"] == Perks.Perk.BULLDOZER and mine["item"] == Rules.Item.TOOLBOX)
	_check("the lobby offers it", lobby._loadout.visible and lobby._loadout._items[Rules.Item.TOOLBOX].button_pressed and lobby._loadout._perks[Perks.Perk.TEAMWORK].button_pressed)
	_check("only a mouse's perks for a mouse", lobby._loadout._perks.keys() == Perks.LISTS[Rules.Role.MOUSE])
	await _shot("lobby")
	_who_sees_what()
	Network.send_role(Rules.Role.CAT)
	await _seconds(0.2)
	_check("the cat has the cat's, and no item", lobby._loadout._perks.keys() == Perks.LISTS[Rules.Role.CAT] and lobby._loadout._items.is_empty()
		and lobby._loadout._perks[Perks.Perk.BULLDOZER].button_pressed)
	_check("it sees nothing of the mice", Network.players.keys().all(func(id: int) -> bool: return id == 1 or Network.loadout_seen(id).is_empty()))
	await _shot("lobby_cat")
	Network.send_role(Rules.Role.MOUSE)
	await _seconds(0.1)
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
	_check("in a match both", me.perk == Perks.Perk.TEAMWORK and me.item == Rules.Item.TOOLBOX and me.item_quality == Rules.Quality.COMMON and me.item_charge == 1.0)
	var game := get_tree().current_scene
	for c: PlayerCharacter in game._characters.get_children():
		if c != me:
			_check("%s has a perk of its own, no item" % c.display_name, c.perk == Network.players[c.peer_id]["loadout"]["cat" if c.role == Rules.Role.CAT else "mouse"] and c.perk in Perks.LISTS[c.role] and c.item == Rules.Item.NONE)
	while Network.loading.is_open():
		await get_tree().process_frame
	await _seconds(1.0)
	await _shot("match")
	me.did.emit("vault")
	game._rules.stats.add(1, "way", 1234.0)
	game._end_match.rpc(Rules.Role.MOUSE, "The test ends it.", 75.0, game._rules.final_scores())
	var all := PlayerStats.all()
	_check("counted: %s" % all, all.keys() == ["mouse"] and all["mouse"]["matches"] == 1.0 and all["mouse"]["won"] == 1.0 and all["mouse"]["vault"] >= 1.0
		and all["mouse"]["with Teamwork"] == 1.0 and all["mouse"]["seconds"] == 75.0 and all["mouse"]["way"] >= 1234.0)
	PlayerStats.record("mouse", {"best chase": 12.0, "vault": 3})
	PlayerStats.record("mouse", {"best chase": 7.0, "vault": 3})
	all = PlayerStats.all()
	_check("sums and bests", all["mouse"]["best chase"] == 12.0 and all["mouse"]["matches"] == 3.0 and all["mouse"]["vault"] >= 7.0)
	Network.setup["sandbox"] = true
	Network.setup["cheats"] = true
	_check("not with cheats", not PlayerStats.counts())
	Network.leave()
	var menu := await _scene("MainMenu")
	_check("no statistics in the menu for now", not menu.has_node("%StatsButton"))
	var window := DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)
	var copied := DisplayServer.clipboard_get() if window else ""
	if window:
		DisplayServer.clipboard_set("MICE-abc_-123def")
	menu.get_node("%JoinPageButton").pressed.emit()
	_check("nothing is filled in by itself", menu._address_edit.text == "")
	if window:
		DisplayServer.clipboard_set(copied)
	var page := StatsPage.new()
	menu.add_child(page)
	_check("the page has its chapters", page._pages().keys() == ["All in all", "As a mouse"] and page._text.get_parsed_text().contains("%d m" % roundi(all["mouse"]["way"] / StatsPage.CELLS)))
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
	_check("the rule book tells of the perks", not book._text.text.contains("{") and book._text.text.contains(Perks.text(Perks.Perk.SPRINT)))
	await _shot("rules")
	Settings.loadout = kept
	Settings.save_settings()
	DirAccess.remove_absolute(PlayerStats.path)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


## The mice see what each mouse brings; the server does not even send it to the other side.
func _who_sees_what() -> void:
	for id: int in Network.players:
		var seen := Network.loadout_seen(id)
		_check("%s: %s" % [Network.players[id]["name"], seen], seen.is_empty() == (Network.players[id]["role"] == Rules.Role.CAT))
	Network.players[77] = Network.players[1].duplicate(true)
	Network.players[78] = Network.players[1].duplicate(true)
	Network.players[78]["role"] = Rules.Role.CAT
	var for_mouse := Network._players_for(77)
	var for_cat := Network._players_for(78)
	_check("a mouse elsewhere is sent the mice's, the cat its own", for_mouse[1]["loadout"]["item"] == Rules.Item.TOOLBOX and for_mouse[78]["loadout"].is_empty()
		and for_cat[1]["loadout"].is_empty() and for_cat[77]["loadout"].is_empty() and not for_cat[78]["loadout"].is_empty())
	Network.players.erase(77)
	Network.players.erase(78)


func _rules_of_choice() -> void:
	_check("nothing chosen: the plain one", Perks.checked({}) == Perks.plain())
	var greedy := Perks.checked({"mouse": Perks.Perk.CLAWS, "cat": "all of them", "item": Rules.Item.MEDKIT, "quality": Rules.Quality.EPIC})
	_check("no perk of the other side, no quality: %s" % greedy, greedy == {"mouse": Perks.Perk.SELF_CARE, "cat": Perks.Perk.CLAWS, "item": Rules.Item.MEDKIT})
	for role: Rules.Role in Perks.LISTS:
		_check("four perks to choose from", Perks.LISTS[role].size() == 4)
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
