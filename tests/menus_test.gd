extends Node
## The Controls page of the settings (changing keys, swapping, the reset), the rule book and the
## looks. With `-- --shot=PATH.png` (not headless) pictures. It has a settings file of its own.

var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root) # (the scenes change under it)
	get_tree().current_scene = null
	Settings.file_path = "user://menus_test.cfg"
	KeyBinds.reset()
	await _controls()
	await _rule_book()
	await _looks()
	KeyBinds.reset()
	DirAccess.remove_absolute(Settings.file_path)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _controls() -> void:
	get_tree().change_scene_to_file("res://scenes/settings_menu.tscn")
	for k in 60:
		await get_tree().process_frame
	var menu := get_tree().current_scene
	var page: ControlsPage = menu.find_child("Controls", true, false)
	var tabs: Array = menu.find_child("Tabs", true, false).get_children()
	_check("two pages, the settings first", tabs.size() == 2 and not page.visible)
	var slider: HSlider = menu.find_child("ZoomSlider", true, false)
	slider.value = 1.25
	var kept := ConfigFile.new()
	kept.load(Settings.file_path)
	_check("the camera's zoom is kept: %s" % menu.find_child("ZoomValue", true, false).text, kept.get_value("display", "view_zoom", 0.0) == 1.25 and Settings.view_zoom == 1.25)
	slider.value = 1.0
	for key: String in ["World sounds", "Music"]:
		var volume: HSlider = menu.find_child(key.capitalize().replace(" ", "") + "Slider", true, false)
		volume.value = 3
		kept.load(Settings.file_path)
		_check("%s from 0 to %d, kept" % [key, Settings.LOUDEST], volume.min_value == 0 and volume.max_value == Settings.LOUDEST
			and kept.get_value("sound", key.get_slice(" ", 0).to_lower() + "_volume", 0) == 3)
	_check("both are set", Settings.music == 3 and Settings.world_sounds == 3)
	var older := ConfigFile.new()
	older.set_value("sound", "music", 1)
	older.set_value("sound", "world", 0)
	_check("an older file: quiet is the middle, off is off", Settings._volume_in(older, "music", 10) == 5 and Settings._volume_in(older, "world", 10) == 0)
	_check("the louder the higher", Settings.strength(0) == 0.0 and Settings.strength(5) > 0.3 and Settings.strength(5) < 0.4 and Settings.strength(10) == 1.0)
	await _shot("settings")
	tabs[1].button_pressed = true
	tabs[1].pressed.emit()
	_check("the keys", page.visible and page._buttons["vault"][0].text == "Space")
	await _shot("controls")
	for action: String in KeyBinds.ACTIONS:
		_check("%s has a key" % action, KeyBinds.codes(action)[0] != "")
	page._buttons["vault"][0].pressed.emit()
	_check("waits for a key", page._buttons["vault"][0].text == "...")
	await _shot("waiting")
	_press(KEY_ESCAPE)
	_check("Esc leaves it", KeyBinds.codes("vault")[0] == "key:%d" % KEY_SPACE and page._waiting.is_empty())
	page._buttons["vault"][0].pressed.emit()
	_press(KEY_E)
	_check("Space and E change places", KeyBinds.codes("vault")[0] == "key:%d" % KEY_E and KeyBinds.codes("interact")[0] == "key:%d" % KEY_SPACE)
	_check("the hints say so", InteractionHints.key_name("vault") == "E" and InteractionHints.key_name("interact") == "Space")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	_check("and the game goes by it", event.is_action("vault") and not event.is_action("interact"))
	KeyBinds.bind("crouch", 0, "key:%d" % KEY_C)
	KeyBinds.bind("drop_item", 1, "mouse:3")
	Settings.save_settings()
	var config := ConfigFile.new()
	config.load(Settings.file_path)
	KeyBinds.reset()
	_check("the reset", KeyBinds.codes("vault")[0] == "key:%d" % KEY_SPACE and KeyBinds.codes("drop_item")[1] == "")
	KeyBinds.load_from(config)
	_check("kept in the file", KeyBinds.codes("vault")[0] == "key:%d" % KEY_E and KeyBinds.codes("drop_item")[1] == "mouse:3"
		and KeyBinds.codes("crouch")[0] == "key:%d" % KEY_C)
	for button: Node in page.find_children("*", "Button", true, false):
		if button.text == "Reset to defaults":
			button.pressed.emit()
	_check("the reset button", page._buttons["vault"][0].text == "Space" and KeyBinds.codes("crouch")[0] != "key:%d" % KEY_C)
	var before := KeyBinds.codes("crouch")
	var both := KeyBinds.codes("attack")
	KeyBinds.bind("attack", 1, before[0])
	_check("the cat's and the mouse's keys may be the same", KeyBinds.codes("crouch") == before and KeyBinds.codes("attack")[1] == before[0])
	KeyBinds.reset()
	_check("as before", KeyBinds.codes("attack") == both)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)


func _rule_book() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	for k in 60:
		await get_tree().process_frame
	var menu := get_tree().current_scene
	menu.get_node("%TutorialButton").pressed.emit()
	await _shot("tutorial_page")
	menu.get_node("%RulesButton").pressed.emit()
	await get_tree().process_frame
	var book: RuleBook = menu.get_child(-1)
	_check("nearly as large as the window", book.get_child(1).size.x > get_viewport().get_visible_rect().size.x * 0.9)
	var left := RegEx.create_from_string("\\{\\w+\\}")
	for title: String in RuleBook.chapters():
		var gap := left.search(RuleBook.chapters()[title])
		_check("chapter %s: every key and number is there%s" % [title, " but " + gap.get_string() if gap else ""], gap == null)
	await get_tree().process_frame
	await _shot("rules")
	for button: Button in book._chapters.get_children():
		if button.text in ["Windows", "Injured, down, hooked", "Infection Tag"]:
			button.button_pressed = true
			button.pressed.emit()
			await _shot("rules_%s" % button.text.left(4).to_lower())
	_press(KEY_ESCAPE)
	await get_tree().process_frame
	_check("Esc closes it", not is_instance_valid(book))


func _looks() -> void:
	for role: int in Skins.LOOKS:
		for look: int in Skins.LOOKS[role].size():
			var plain := "characters/%s_" % ("cat" if role == Rules.Role.CAT else "mouse")
			for animation: String in ["walk", "run", "crouch"]:
				var name_of := "cat" if role == Rules.Role.CAT else "mouse"
				_check("%s %s, %s: as large as the first one" % [name_of, Skins.LOOKS[role][look][0], animation],
					SpriteBank.character(name_of, animation, Skins.folder(role, look)).get_size() == SpriteBank.texture(plain + animation + ".png").get_size())
	_check("nonsense from others is dropped", Skins.checked({Rules.Role.MOUSE: 99, 7: "x", Rules.Role.CAT: "y"}) == {Rules.Role.MOUSE: 3, Rules.Role.CAT: 0})
	Network.start_training("Ann", MatchSetup.Mode.MATCH)
	for k in 3000:
		await get_tree().process_frame
		if get_tree().current_scene and get_tree().current_scene.name == "Lobby":
			break
	var lobby := get_tree().current_scene
	var worn := {}
	for entry: Dictionary in Network.players.values():
		worn[entry["looks"][Rules.Role.MOUSE]] = true
	_check("the bots wear all sorts (%d)" % worn.size(), worn.size() == 4)
	_check("as many furs for a cat as for a mouse", Skins.LOOKS[Rules.Role.CAT].size() == Skins.LOOKS[Rules.Role.MOUSE].size())
	for role: Rules.Role in [Rules.Role.CAT, Rules.Role.MOUSE]:
		Network.send_role(role)
		await get_tree().create_timer(0.2).timeout
		_check("only the furs of its side", lobby._looks._parts[role].visible and not lobby._looks._parts[1 - role].visible)
		await _shot("looks_%d" % role)
	lobby._looks._buttons[Rules.Role.MOUSE][3].pressed.emit()
	lobby._looks._buttons[Rules.Role.CAT][1].pressed.emit()
	_check("chosen, and remembered", Network.players[1]["looks"] == {Rules.Role.MOUSE: 3, Rules.Role.CAT: 1} and Settings.looks[Rules.Role.CAT] == 1)
	_check("the modes, maps and bots are explained", lobby._options["mode"].tooltip_text.contains("three times") and lobby._options["layout"].get_item_tooltip(2).contains("forest"))
	var maps: OptionButton = lobby._options["layout"]
	var headings := range(maps.item_count).filter(func(i: int) -> bool: return maps.is_item_separator(i)).map(func(i: int) -> String: return maps.get_item_text(i))
	_check("the maps are in two groups: %s" % [headings], headings == ["Outdoor", "Indoor"])
	var before: int = Network.setup["layout"]
	var right := true
	for i in maps.item_count:
		if not maps.is_item_separator(i):
			maps.select(i)
			maps.item_selected.emit(i)
			var layout: int = Network.setup["layout"]
			right = right and maps.selected == i and maps.get_item_text(i) == ("Random" if layout < 0 else MapLayouts.LAYOUTS[layout]["name"])
	_check("each picks the map it names", right)
	Network.change_setup("layout", before)
	await _shot("lobby")
	Network.start_match()
	for k in 3000:
		await get_tree().process_frame
		if get_tree().current_scene and get_tree().current_scene.name == "Game" and get_tree().current_scene._characters.get_child_count() == 5:
			break
	_check("worn in the match", get_tree().current_scene._characters.get_node("1").looks[Rules.Role.MOUSE] == 3)
	Network.leave()


func _shot(part: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(0.2).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
