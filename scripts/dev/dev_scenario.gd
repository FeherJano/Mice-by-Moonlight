extends Node
## Scripted dev runs for checking the match rules in the real game scene:
##   godot --headless --path . -- --test=mouse --scenario=pallet|objectives|kick|hook|cues|aim|attack|extras|hooked|locker|items|sounds|indicators|reveal|stairs|falls
## and, to look at (without --headless): --scenario=skillchecks shows each minigame.
## The scenario takes over both characters' input (and teleports them), plays the
## situation through MatchRules, prints ok/FAIL lines and quits.

var scenario := ""

var _failures := 0
var _speeds := {} # "cat", "mouse" -> cells per second (_duel())
var _game: Node
var _characters: Node
var _objects: MatchObjects
var _rules: MatchRules
var _cat: PlayerCharacter
var _mouse: PlayerCharacter
var _pickup_offset := Vector2.RIGHT # where the cat stands next to a downed mouse


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _take_over()
	Network.bot_mode = true # skill checks answer themselves
	await _play_scenario()
	print("%d checks failed" % _failures)
	get_tree().quit()


## Waits for the match in play and takes both characters out of the player's hands.
func _take_over() -> void:
	while true:
		await get_tree().process_frame
		_game = get_tree().current_scene
		if _game and _game.name == "Game" and _game.get_node("Players").get_child_count() >= 2:
			break
	while Network.loading.is_open():
		await get_tree().process_frame
	_characters = _game.get_node("Players")
	_objects = _game.get_node("MatchObjects")
	_rules = _game.get_node("MatchRules")
	_cat = _characters.get_node(str(Network.DEV_CAT_ID))
	_mouse = _characters.get_node(str(Network.DEV_MOUSE_ID))
	for character in [_cat, _mouse]:
		character.get_node("Input").set_process(false)
		character.start_wait = 0.0
	_cat._hit_cooldown = INF # the cat only hits when the scenario says so (take_hit())


func _play_scenario() -> void:
	match scenario:
		"pallet":
			await _pallet()
		"objectives":
			await _objectives()
		"kick":
			await _kick()
		"perks":
			await _perks()
		"hook":
			await _hook()
		"hints":
			await _hints()
		"carry":
			await _carry()
		"auras":
			await _auras()
		"spectate":
			await _spectate()
		"news":
			await _news()
		"skillchecks":
			await _show_skill_checks()
		"cues":
			await _cues()
		"aim":
			await _aim()
		"attack":
			await _attack()
		"ledges":
			await _ledges()
		"extras":
			await _extras()
		"hooked":
			await _hooked()
		"slip":
			await _slip()
		"locker":
			await _locker()
		"items":
			await _items()
		"toy":
			await _toy()
		"binoculars":
			await _binoculars()
		"flashlight":
			await _flashlight()
		"edge":
			await _edge()
		"daze":
			await _daze()
		"itemrow":
			await _item_row()
		"sounds":
			await _sounds()
		"indicators":
			await _indicators()
		"reveal":
			await _reveal()
		"stairs":
			await _stairs()
		"devswitch":
			await _dev_switch()
		"devmenu":
			await _dev_menu()
		"dying":
			await _dying()
		"free":
			await _free_things()
		"aimatch":
			await _ai_match()
		"falls":
			await _falls()
		"lookdown":
			await _look_down()
		"editor":
			await _editor()
		"freemap":
			await _free_map()
		"hud":
			await _hud()
		"screens":
			await _screens()
		"flights":
			await _flights()
		"plunge":
			await _plunge()
		"overhead":
			await _overhead()
		"rollers":
			await _roller_doors()
		"generator":
			await _generator_works()
		"poses":
			await _poses()
		"motions":
			await _motions()
		"indoor":
			await _indoor()
		"ambience":
			await _ambience()
		"styles":
			await _styles()
		"sway":
			await _sway()
		"chase":
			await _chase()
		"duel":
			await _duel()
		"habits":
			await _habits()
		"wits":
			await _wits()
		"tactics":
			await _tactics()
		"start":
			await _start()
		"stain":
			await _stain()
		"showcase":
			await _showcase()
		"perf":
			await _perf()
		"snap":
			await _snap()
		"eightways":
			await _eight_ways()
		"heal":
			await _heal_held()
		"cheats":
			await _cheats()
		_:
			print("unknown scenario %s" % scenario)


# --- Dev mode -------------------------------------------------------------------------

func _key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(4) # (parsed a frame or two later when the machine is busy)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	await _frames(2)


## The overview (Tab) and fog (F) switches stay as they are when Q hands over control.
func _dev_switch() -> void:
	var overview: Camera2D = _game.get_node("OverviewCamera")
	var fog: FogOfWar = _game.get_node("FogOfWar")
	for step in ["dev_overview", "dev_switch_character", "dev_toggle_fog", "dev_switch_character",
			"dev_overview", "dev_switch_character", "dev_toggle_fog", "dev_switch_character", "dev_switch_character"]:
		var was_overview := overview.is_current()
		var was_fog := fog.enabled
		await _key(step)
		var current := get_viewport().get_camera_2d()
		print("%-22s overview %s -> %s, fog %s -> %s, controlled %d, camera %s" % [step, was_overview,
			overview.is_current(), was_fog, fog.enabled, Network.controlled_id, current.get_parent().name if current else "none"])
		if step == "dev_switch_character":
			_check("Q keeps the overview", overview.is_current() == was_overview)
			_check("Q keeps the fog", fog.enabled == was_fog)


## The dev menu's functions: characters added, controlled, removed; objects reset.
func _dev_menu() -> void:
	DevSettings.panel_open = true
	await _frames(3)
	var panel := _game.get_node("HUD").get_children().filter(func(node: Node) -> bool: return node is DevPanel)
	_check("the dev menu is there", panel.size() == 1)
	if not panel.is_empty():
		panel[0]._set_open(true)
	_game.add_character(Rules.Role.MOUSE)
	_game.add_character(Rules.Role.MOUSE)
	_game.add_character(Rules.Role.CAT)
	await _seconds(1.0)
	var all: Array = _game.dev_characters()
	_check("three added (%d characters)" % all.size(), all.size() == 5)
	_check("the new ones are bots", all.slice(2).all(func(c: PlayerCharacter) -> bool: return (c.get_node("Input") as PlayerInput).bot))
	_check("generators needed follow the mice (%d)" % _objects.required_generators,
		_objects.required_generators == Rules.required_generators(3))
	_game.control(all[3].peer_id)
	await _frames(2)
	_check("controlling a new one", Network.controlled_id == all[3].peer_id and get_viewport().get_camera_2d() == all[3].get_node("Camera2D"))
	_game._switch_character()
	await _frames(2)
	_check("Q goes on to the next one", Network.controlled_id == all[4].peer_id)
	_game.remove_character(all[4].peer_id)
	await _frames(2)
	_check("removing the controlled one hands control on", _game.dev_characters().size() == 4
		and _game.dev_character(Network.controlled_id) != null)
	_game.control(Network.DEV_MOUSE_ID)
	_game.set_health(Network.DEV_MOUSE_ID, Rules.Health.DYING)
	await _frames(2)
	_check("health set to dying", _mouse.health == Rules.Health.DYING)
	_game.set_item(Network.DEV_MOUSE_ID, Rules.Item.TOOLBOX)
	_check("item given", _mouse.item == Rules.Item.TOOLBOX and _mouse.item_charge == 1.0)
	_objects.set_pallet(0, MatchObjects.PalletState.BROKEN)
	_objects.dev_finish_generator()
	_objects.chests[0]["opened"] = true
	_mouse.dev_reset(Rules.Health.HEALTHY)
	_mouse.hang_on_hook(0, _objects.hook_spot(0))
	_objects.set_hook(0, _mouse.peer_id)
	await _frames(2)
	_game.reset_objects("all")
	await _frames(3)
	_check("pallet back up", _objects.pallets[0]["state"] == MatchObjects.PalletState.UP)
	_check("generators back to zero", _objects.done_generators() == 0 and not _objects.powered)
	_check("chest closed again", not _objects.chests[0]["opened"])
	_check("hook free, mouse off it and healthy", _objects.hooks[0]["occupant"] == 0 and _mouse.hook_index < 0
		and _mouse.health == Rules.Health.HEALTHY and _mouse.hook_count == 0)
	DevSettings.overview = false
	_game.apply_view()
	_game.bring_all_here()
	var own := Settings.view_zoom # (the player's, not saved here)
	Settings.view_zoom = 1.0
	_game.set_zoom(0.0) # (the game's own: all one may see is on the screen, up and down too)
	var seen := get_viewport().get_visible_rect().size / get_viewport().get_camera_2d().zoom.x / Rules.CELL_SIZE
	_check("the whole sight on the screen (%s cells)" % seen, minf(seen.x, seen.y) >= Rules.view_range((_game._my_character() as PlayerCharacter).role) * 2.0 - 0.1)
	_check("and not much more", get_viewport().get_camera_2d().zoom.x >= 2.0 or minf(seen.x, seen.y) < Rules.view_range((_game._my_character() as PlayerCharacter).role) * 2.0 + 0.1)
	Settings.view_zoom = 9.0
	_check("the player's own zoom, not without end: %.2f" % Settings.view_zoom, Settings.view_zoom == Settings.ZOOM_MOST
		and is_equal_approx(get_viewport().get_visible_rect().size.x / get_viewport().get_camera_2d().zoom.x / Rules.CELL_SIZE, seen.x / Settings.ZOOM_MOST))
	var file := Settings.file_path
	Settings.file_path = "user://wheel_test.cfg"
	Settings.view_zoom = 1.0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	_game._unhandled_input(wheel)
	_check("the wheel brings the camera nearer: %.2f" % Settings.view_zoom, Settings.view_zoom > 1.0)
	DirAccess.remove_absolute(Settings.file_path)
	Settings.file_path = file
	Settings.view_zoom = own
	_game.set_zoom(1.5)
	_check("zoom applied", get_viewport().get_camera_2d().zoom == Vector2(1.5, 1.5))
	await _seconds(1.0)
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		panel[0]._scroll.scroll_vertical = 10000 # the rest of the menu
		await _frames(5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_2.png"))


# --- Bots ------------------------------------------------------------------------------

## A match of bots: four mice (or --mice=N; levels: --cat-level=, --mouse-level=),
## against the bot cat, for --seconds of game time (default 300) at --speed
## (default 4). Prints what each mouse did.
func _ai_match() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	var seconds := String(options.get("seconds", "300")).to_float()
	Engine.time_scale = String(options.get("speed", "4")).to_float()
	if options.has("first"): # (tools/bot_match.py: every match another one, but the same every time)
		seed(String(options["first"]).to_int())
		_game.set_fog(false)
		for drawn: String in ["HUD", "WorldMap", "ObjectHighlights", "FogOfWar", "WorldMarkers"]:
			_game.get_node(drawn).visible = false
	for i in String(options.get("mice", "4")).to_int() - 1:
		_game.add_character(Rules.Role.MOUSE)
	await _frames(2)
	var mice: Array = _game.dev_characters().filter(func(c: PlayerCharacter) -> bool: return c.role == Rules.Role.MOUSE)
	for i in mice.size():
		var input := mice[i].get_node("Input") as PlayerInput
		mice[i].perk = Perks.LISTS[Rules.Role.MOUSE][i % 4]
		input.bot_level = BotSkill.by_name(options.get("mouse-level", "hard")) as BotSkill.Level
		input.bot = true
		input.set_process(true)
	var cat_input := _cat.get_node("Input") as PlayerInput
	_cat.perk = Perks.LISTS[Rules.Role.CAT][String(options.get("first", "0")).to_int() % 4]
	cat_input.bot_level = BotSkill.by_name(options.get("cat-level", "hard")) as BotSkill.Level
	cat_input.bot = true
	cat_input.set_process(true)
	_cat._hit_cooldown = 0.0
	Network.controlled_id = _cat.peer_id
	_game.control(_cat.peer_id)
	# Spread the mice over the map, like a real start.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + String(options.get("first", "0")).to_int()
	var cells := MapGenerator.pick_spawn_cells(_game._grid, mice.size() + 1, rng, Rules.MIN_SPAWN_DISTANCE)
	_cat.position = NavGrid.center_of(cells[0])
	for i in mice.size():
		mice[i].position = NavGrid.center_of(cells[i + 1])

	var stats := {}
	for c: PlayerCharacter in mice:
		stats[c.peer_id] = {"repair": 0.0, "heal": 0.0, "unhook": 0.0, "chase": 0.0, "hits": 0, "drops": 0,
			"stuns": 0, "vaults": 0, "hooked": 0, "alive": 0.0, "end": "", "health": c.health, "posture": c.posture,
			"action": ""}
	var cat_was_stunned := false
	var cat := {"downs": 0, "hooks": 0, "stunned": 0, "carry": 0.0, "camp": 0.0, "freed": 0}
	for c: PlayerCharacter in mice:
		c.did.connect(func(what: String, _amount := 1.0) -> void: cat["freed"] += 1 if what == "wiggle free" else 0)
	var time := 0.0
	var powered_at := -1.0
	var helped := {} # what mice did for each other, and the cat's tricks: name -> how often
	var doing := {}
	var spent := {}
	const FRAME_TIME := 1.0 / 60.0
	while time < seconds:
		var delta := get_physics_process_delta_time()
		await get_tree().physics_frame
		time += delta
		for mind: Object in [cat_input.cat_brain] + mice.map(func(c: PlayerCharacter) -> Object: return (c.get_node("Input") as PlayerInput).mouse_brain):
			if mind == null:
				continue
			var what: String = mind._trick if mind is CatBrain else mind._goal.get("kind", "") if mind._goal.get("kind", "") in MouseHelp.KINDS else mind._shake
			if what != doing.get(mind, "") and what != "":
				helped[what] = helped.get(what, 0) + 1
			doing[mind] = what
			# What their time goes by with, in seconds.
			var who: PlayerCharacter = mind.me
			var busy: String = who.action_name if who.action_name != "" else Rules.Health.keys()[who.health].to_lower() if who.health > Rules.Health.INJURED \
				else "carried" if who.carried_by else String(mind.reason).get_slice(" (", 0).get_slice(",", 0).get_slice(" for ", 0)
			if mind is CatBrain and who.action_name == "" and busy.begins_with("chase"):
				busy = "chase"
			busy = ("cat: " if mind is CatBrain else "") + busy
			spent[busy] = spent.get(busy, 0.0) + FRAME_TIME
		for c: PlayerCharacter in mice:
			var s: Dictionary = stats[c.peer_id]
			match c.action_name:
				"repair": s["repair"] += delta
				"heal": s["heal"] += delta
				"unhook": s["unhook"] += delta
			if c.in_chase:
				s["chase"] += delta
			if c.is_in_play():
				s["alive"] += delta
			if c.health < s["health"] or (s["health"] == Rules.Health.INJURED and c.health == Rules.Health.DYING):
				pass
			if c.health in [Rules.Health.INJURED, Rules.Health.DYING] and s["health"] in [Rules.Health.HEALTHY, Rules.Health.INJURED] \
					and c.health > s["health"]:
				s["hits"] += 1
			if c.health == Rules.Health.HOOKED and s["health"] != Rules.Health.HOOKED:
				s["hooked"] += 1
				cat["hooks"] += 1
			if c.health == Rules.Health.DYING and s["health"] != Rules.Health.DYING:
				cat["downs"] += 1
			if c.action_name == "drop pallet" and s["action"] != "drop pallet":
				s["drops"] += 1
				if _cat.position.distance_to(c.position) < 3.0 * Rules.CELL_SIZE:
					s["stuns"] += 0 # counted below, when the cat is stunned
			if c.posture == Rules.Posture.VAULT and s["posture"] != Rules.Posture.VAULT:
				s["vaults"] += 1
			s["health"] = c.health
			s["posture"] = c.posture
			s["action"] = c.action_name
		var stunned := _cat.posture == Rules.Posture.STUNNED
		if _cat.carrying:
			cat["carry"] += delta
		if cat_input.cat_brain and cat_input.cat_brain.reason == "camp the hook":
			cat["camp"] += delta
		if stunned and not cat_was_stunned:
			cat["stunned"] += 1
			var nearest: PlayerCharacter = null
			for c: PlayerCharacter in mice:
				if nearest == null or c.position.distance_to(_cat.position) < nearest.position.distance_to(_cat.position):
					nearest = c
			stats[nearest.peer_id]["stuns"] += 1
		cat_was_stunned = stunned
		if options.has("trace-chase") and cat_input.cat_brain and cat_input.cat_brain.reason.begins_with("chase") \
				and fmod(time, 0.5) < delta:
			var victim := cat_input.cat_brain._target
			print("  t=%5.1f %s d=%.1f cd=%.2f attacking=%s sees=%s | mouse %s %s" % [time, cat_input.cat_brain.reason,
				_cat.position.distance_to(victim.position) / Rules.CELL_SIZE, _cat._hit_cooldown, _cat.attacking,
				Sight.can_see(_cat, victim, _game._world_map, cat_input.aim), (victim.get_node("Input") as PlayerInput).brain.reason,
				Rules.health_name(victim.health)])
		if options.has("trace") and fmod(time, 5.0) < delta:
			var line := "t=%3.0f cat:%s |" % [time, cat_input.cat_brain.reason if cat_input.cat_brain else ""]
			for c: PlayerCharacter in mice:
				var input := c.get_node("Input") as PlayerInput
				line += " %s %s %s d%.0f [%s] |" % [str(c.peer_id), Rules.health_name(c.health),
					"%.0fs" % c.bleed_left if c.health == Rules.Health.DYING else "", c.position.distance_to(_cat.position) / Rules.CELL_SIZE,
					input.mouse_brain.reason if input.mouse_brain else ""]
			print(line)
		if _objects.powered and powered_at < 0.0:
			powered_at = time
		if mice.all(func(c: PlayerCharacter) -> bool: return not c.is_in_play()):
			break
	Engine.time_scale = 1.0
	print("--- bot match: %.0f s, generators %d/%d%s, map %s" % [time, _objects.done_generators(), _objects.required_generators,
		", gates powered at %.0f s" % powered_at if powered_at >= 0.0 else "", MapGenerator.layout_name])
	var escaped := mice.filter(func(c: PlayerCharacter) -> bool: return c.health == Rules.Health.ESCAPED).size()
	var dead := mice.filter(func(c: PlayerCharacter) -> bool: return c.health == Rules.Health.DEAD).size()
	print("cat %-9s downs %d, wiggled free %d, hooks %d, stunned %d, carrying %.0fs, camping %.0fs | mice escaped %d, dead %d" % [
		Perks.ABOUT[_cat.perk][0], cat["downs"], cat["freed"], cat["hooks"], cat["stunned"], cat["carry"], cat["camp"],
		escaped, dead])
	print("MATCH %d %d %d %d %d %.0f %s" % [escaped, dead, cat["hooks"], _objects.done_generators(), cat["freed"], time, JSON.stringify(helped)])
	print("SPENT %s" % [JSON.stringify(spent)])
	if cat_input.cat_brain:
		print("the cat's notes: %s" % [mice.map(func(c: PlayerCharacter) -> Dictionary: return cat_input.cat_brain._book.notes(c.peer_id))])
	print("%-10s %7s %6s %7s %6s %5s %5s %5s %6s %6s %6s  %s" % ["mouse", "repair", "heal", "unhook", "chase", "hits",
		"drops", "stuns", "vaults", "hooked", "alive", "end"])
	for c: PlayerCharacter in mice:
		var s: Dictionary = stats[c.peer_id]
		var input := c.get_node("Input") as PlayerInput
		print("%-10s %6.0fs %5.0fs %6.1fs %5.0fs %5d %5d %5d %6d %6d %5.0fs  %s" % [Perks.ABOUT[c.perk][0].left(10),
			s["repair"], s["heal"], s["unhook"], s["chase"], s["hits"], s["drops"], s["stuns"], s["vaults"], s["hooked"],
			s["alive"], Rules.health_name(c.health)])


# --- Pulled to the spot, real hitboxes -----------------------------------------------

## Interactions pull the character to a valid side: a generator's nearest free
## side (one mouse per side), a locker's front, a window's middle line. Hitboxes
## follow the sprites; one sees over a generator.
func _snap() -> void:
	var gen := -1
	for i in _objects.generators.size():
		if _objects.generators[i]["sides"].size() >= 2:
			gen = i
			break
	_check("a generator with two sides or more", gen >= 0)
	if gen < 0:
		return
	var generator: Dictionary = _objects.generators[gen]
	var rect: Rect2i = generator["rect"]
	var center := Vector2(rect.get_center()) * Rules.CELL_SIZE
	var input: PlayerInput = _mouse.get_node("Input")
	var first: Vector2i = generator["sides"][0]
	# Stand a little off to one side, then hold E: pulled to the middle of that side.
	_mouse.position = _objects.generator_spot(gen, first) + Vector2(first.y, first.x) * 6.0
	_cat.position = center + Vector2(40, 40) * Rules.CELL_SIZE
	await _frames(2)
	input.interact = true
	await _frames(3)
	_check("pulled to the side's middle, against the body (%.1f px off)" % _mouse.position.distance_to(_objects.generator_spot(gen, first)),
		_mouse.position.distance_to(_objects.generator_spot(gen, first)) < 1.0 and _mouse.action_name == "repair")
	_check("facing the generator", _mouse.facing.dot(_mouse.position.direction_to(center)) > 0.95)
	# A second mouse at the same side goes to another one.
	_game.add_character(Rules.Role.MOUSE)
	await _frames(2)
	var other: PlayerCharacter = _game.dev_characters()[-1]
	var other_input: PlayerInput = other.get_node("Input")
	other_input.bot = false
	other_input.set_process(false) # the scenario holds its keys
	other.position = _mouse.position + Vector2(first.y, first.x) * 4.0
	await _frames(1)
	other_input.interact = true
	await _frames(6)
	var other_side := Vector2i.ZERO
	for side: Vector2i in generator["sides"]:
		if other.position.distance_to(_objects.generator_spot(gen, side)) < 1.0:
			other_side = side
	_check("a second mouse takes another side (%s, not %s, %s)" % [other_side, first, other.action_name], other_side != Vector2i.ZERO and other_side != first
		and other.action_name == "repair")
	input.interact = false
	other_input.interact = false
	await _frames(2)
	_game.remove_character(other.peer_id)
	# One sees over a generator (it is low).
	var far := _objects.generator_spot(gen, -first) - Vector2(first) * 0.6 * Rules.CELL_SIZE
	_cat.position = _objects.generator_spot(gen, first) + Vector2(first) * 0.6 * Rules.CELL_SIZE
	_mouse.position = far
	_cat.get_node("Input").aim = _cat.position.direction_to(far)
	await _frames(2)
	if generator["sides"].has(-first) and _game._world_map.kind_at(NavGrid.cell_of(far)) == WallKind.EMPTY:
		_check("the cat sees the mouse over the generator", Sight.can_see(_cat, _mouse, _game._world_map, _cat.position.direction_to(far)))
	# Hitbox: walking into the generator stops at its body (its sprite), from a side
	# whose way in is clear.
	var world: WorldMap = _game._world_map
	var approach := Vector2i.ZERO
	for side: Vector2i in generator["sides"]:
		var spot := _objects.generator_spot(gen, side)
		if world.kind_at(NavGrid.cell_of(spot)) == WallKind.EMPTY \
				and world.kind_at(NavGrid.cell_of(spot + Vector2(side) * Rules.CELL_SIZE)) == WallKind.EMPTY \
				and world.has_room(spot + Vector2(side) * Rules.CELL_SIZE):
			approach = side
			break
	if approach != Vector2i.ZERO:
		_cat.position = center + Vector2(40, 40) * Rules.CELL_SIZE
		_mouse.position = _objects.generator_spot(gen, approach) + Vector2(approach) * Rules.CELL_SIZE
		input.direction = -Vector2(approach)
		await _seconds(0.6)
		input.direction = Vector2.ZERO
		var gap := absf((_mouse.position - center).dot(Vector2(approach))) / Rules.CELL_SIZE
		var body: Vector2 = WorldMap.OBJECT_HALF[WallKind.GENERATOR] / Rules.CELL_SIZE
		var facing: Vector2i = world.object_facing(rect.position)
		var half := (body.y if (approach.y != 0) == (facing.y != 0) else body.x)
		_check("stopped at the generator's body: %.2f cells from its middle (body %.2f + radius %.2f)" % [gap, half, Rules.PLAYER_RADIUS],
			absf(gap - half - Rules.PLAYER_RADIUS) < 0.15)
	# A locker: pulled in front of its door.
	if not _objects.lockers.is_empty():
		var front: Vector2i = _objects.lockers[0]["front"]
		var spot := MatchObjects.front_spot(_objects.lockers[0])
		_mouse.position = spot + Vector2(front.y, front.x) * 5.0
		await _frames(2)
		_press(_mouse)
		await _frames(3)
		_check("pulled in front of the locker's door", _mouse.position.distance_to(spot) < 1.0 or _mouse.posture == Rules.Posture.HIDING)
		await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
		_press(_mouse)
		await _seconds(Rules.LOCKER_EXIT_TIME + 0.2)
	# A window (two cells wide): lined up with the middle of the opening before the jump.
	for vault: Dictionary in _objects.vaults:
		var axis := Vector2(vault["axis"]).normalized()
		var opening := PlayerCharacter.window_cells(world, PlayerCharacter.window_key(world, vault["cell"]))
		var middle := Vector2.ZERO
		for cell: Vector2i in opening:
			middle += NavGrid.center_of(cell) / opening.size()
		var start := middle - axis * 1.1 * Rules.CELL_SIZE + Vector2(-axis.y, axis.x) * 5.0
		if _game._world_map.kind_at(NavGrid.cell_of(start)) != WallKind.EMPTY or not MapGenerator.same_level(start, middle):
			continue
		_mouse.position = start
		await _frames(2)
		_press(_mouse)
		await _frames(2)
		var lateral := absf((_mouse._vault_from - middle).dot(Vector2(-axis.y, axis.x)))
		_check("a vault starts on the middle line of the opening, %d cells wide (%.1f px off)" % [opening.size(), lateral],
			_mouse.posture == Rules.Posture.VAULT and lateral < 0.5)
		break


# --- Things placed freely ----------------------------------------------------------------

## The Test map's things turned and slanted and its terrain with free outlines: used
## from their own turned sides, bumped into where they show, walked around.
func _free_things() -> void:
	var world: WorldMap = _game._world_map
	var input: PlayerInput = _mouse.get_node("Input")
	var parked := Vector2.ONE * Rules.CELL_SIZE * 1.5
	var turned := func(thing: Dictionary) -> bool: return thing["turn"] != 0.0
	_cat.position = parked
	# A generator: from each of its turned sides, pulled against its body.
	var gen := _objects.generators.find_custom(turned)
	_check("a turned generator on the map", gen >= 0)
	if gen < 0:
		return
	var generator: Dictionary = _objects.generators[gen]
	_check("open on all four sides (%d)" % generator["sides"].size(), generator["sides"].size() == 4)
	for side: Vector2i in generator["sides"]:
		var spot := _objects.generator_spot(gen, side)
		_mouse.position = spot + (spot - generator["center"]).normalized() * 6.0
		await _frames(2)
		input.interact = true
		await _seconds(0.4)
		_check("repaired from side %s, %.1f px off its spot" % [side, _mouse.position.distance_to(spot)],
			_mouse.action_name == "repair" and _mouse.position.distance_to(spot) < 1.0)
		input.interact = false
		await _seconds(0.3)
	_check("its progress grew (%.3f)" % generator["progress"], generator["progress"] > 0.0)
	# A chest: only from its front.
	var chest: Dictionary = _objects.chests[_objects.chests.find_custom(turned)]
	var way := MatchObjects.front_way(chest)
	_check("a turned chest is searched from its front, not from behind", _objects.chest_near(MatchObjects.front_spot(chest))
		== _objects.chests.find(chest) and _objects.chest_near(chest["center"] - way * 14.0) != _objects.chests.find(chest))
	# A locker: in, looking out through its turned door, and out.
	var locker: Dictionary = _objects.lockers[_objects.lockers.find_custom(turned)]
	var door := MatchObjects.front_spot(locker)
	_mouse.position = door
	await _frames(2)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_check("hides in a turned locker", _mouse.posture == Rules.Posture.HIDING)
	way = MatchObjects.front_way(locker)
	_cat.position = door + way * 40.0
	await _frames(3)
	_check("sees the cat in front of its door", Sight.can_see(_mouse, _cat, world))
	_cat.position = door + way.rotated(PI / 2.0) * 60.0
	await _frames(3)
	_check("and off to the side of it", Sight.can_see(_mouse, _cat, world))
	_cat.position = parked
	_press(_mouse)
	await _seconds(Rules.LOCKER_EXIT_TIME + 0.2)
	_check("and gets out in front of the door", _mouse.position.distance_to(door) < 1.5)
	# A hook: the mouse hangs in front of its arm.
	var hook := _objects.hooks.find_custom(turned)
	var hang := _objects.hook_spot(hook)
	_check("a turned hook is used from its arm's side only", _objects.hook_near(hang, true) == hook
		and _objects.hook_near(_objects.hooks[hook]["center"] * 2.0 - hang, true) != hook)
	# Windows and fence gaps in slanted walls: over them from either side, by the
	# mouse and the cat, square to the wall and from the opening's middle.
	_check("openings in slanted walls (%d)" % world.openings.size(), world.openings.size() >= 4)
	for opening: Dictionary in world.openings:
		if opening["kind"] == WallKind.PALLET:
			continue
		var over: Vector2 = opening["across"]
		for who: PlayerCharacter in [_mouse, _cat]:
			for side in [1.0, -1.0]:
				(_cat if who == _mouse else _mouse).position = parked
				who.position = opening["center"] + over * side * 18.0 + over.orthogonal() * 9.0
				await _frames(3)
				_press(who)
				await _frames(3)
				var vaulting := who.posture == Rules.Posture.VAULT
				var off := absf((who._vault_from - opening["center"]).cross(over))
				await _seconds(Rules.VAULT_TIME_CAT + 0.2)
				var across_by: float = (who.position - opening["center"]).dot(over) * -side
				_check("%s over a turned %s from side %d (%.1f px off its middle, lands %.1f px beyond)" % [
					"mouse" if who == _mouse else "cat", WallKind.name_of(opening["kind"]), side, off, across_by],
					vaulting and off < 0.5 and across_by > 12.0)
	# A pallet in a slanted fence: dropped, stuns, vaulted, broken.
	var slanted := _objects.pallets.find_custom(turned)
	await _pallet_at(slanted)
	_objects.dev_reset("pallets")
	_cat.position = parked
	_mouse.position = parked * 2.0
	await _frames(3)
	# Terrain and pieces stop one, and hide, where they show.
	var space := world.get_world_2d().direct_space_state
	var pallet_bodies: Array[RID] = [] # (they lean on some of the rocks)
	for i in _objects.pallets.size():
		if _objects._bodies.has("pallet %d" % i):
			pallet_bodies.append(_objects._bodies["pallet %d" % i].get_rid())
	for area: Dictionary in MapGenerator.free_walls.filter(func(wall: Dictionary) -> bool: return wall.has("outline")):
		var outline: PackedVector2Array = area["outline"]
		var middle := Vector2.ZERO
		for point in outline:
			middle += point / outline.size()
		var worst := 0.0
		var blocks := WallKind.blocks_movement(area["kind"])
		for k in outline.size():
			var edge := (outline[k] + outline[(k + 1) % outline.size()]) / 2.0
			var out := (outline[(k + 1) % outline.size()] - outline[k]).normalized().orthogonal() * 4.0
			if Geometry2D.is_point_in_polygon(edge + out, outline):
				out = -out
			var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(edge + out, edge - out, 1, pallet_bodies))
			if blocks:
				worst = maxf(worst, INF if hit.is_empty() else hit["position"].distance_to(edge))
			elif not hit.is_empty():
				worst = INF
		_check("%s: %s its drawn outline (%.2f px off)" % [WallKind.name_of(area["kind"]), "stops one at" if blocks else "lets one through", worst], worst < 0.5)
	# The low walls one looks over, against every low shape there is, at the rims too.
	var low: Array = []
	for wall: Dictionary in world._walls:
		if WallKind.blocks_sight(wall["kind"]) and world._tall(wall) == 1:
			low.append_array(MapWalls.boxes(wall))
	for k in world._objects.size():
		if WallKind.blocks_sight(world._objects[k]["kind"]) and world._object_height(k) == 1:
			low.append_array(world._object_boxes[k])
	var wrong := 0
	var rays := 0
	for box: Array in low:
		for corner in WorldMap.box_polygon(box):
			for k in 8: # just past each corner, from all around
				var past := Vector2.from_angle(TAU * k / 8.0 + 0.1)
				var start := corner + past.orthogonal() * 0.6 - past * 40.0
				var hit := SightShapes.through(start, past, box)
				if hit.y - maxf(hit.x, 0.0) < 0.5 or hit.x < 0.0:
					continue
				rays += 1
				if not world.low_walls_between(start, start + past * 80.0, 2).any(func(wall: Array) -> bool:
						return wall[0] <= hit.x + 0.1 and wall[1] >= minf(hit.y, 80.0) - 0.1):
					wrong += 1
	_check("low shapes hide to their very corners (%d rays, %d wrong)" % [rays, wrong], rays > 50 and wrong == 0)
	# The bots go through the turned openings, pressing Space at their middle.
	var mesh := NavGrid.of(world)
	while not mesh.mesh_ready():
		await get_tree().process_frame
	for opening: Dictionary in world.openings:
		var from: Vector2 = opening["center"] - opening["across"] * 26.0
		var to: Vector2 = opening["center"] + opening["across"] * 26.0
		for down in [false, true] if opening["kind"] == WallKind.PALLET else [true]:
			if down and opening["kind"] == WallKind.PALLET:
				_objects.set_pallet(slanted, MatchObjects.PalletState.DOWN)
			await _frames(4)
			for as_cat in [false, true]:
				var over := mesh.path(from, to, as_cat)
				var presses := Array(over).filter(mesh.is_vault_point).size()
				# (Vaulting costs a link's length times its cost: round about may be shorter, or
				# about as long, as the server's paths are not exactly the cheapest.)
				var worth := 2.0 * (NavGrid.MOUSE_VAULT_COST if not as_cat else (NavGrid.CAT_PALLET_COST
					if opening["kind"] == WallKind.PALLET else NavGrid.CAT_VAULT_COST)) + 3.5
				_check("%s path through (or shorter around) a turned %s%s: %.1f cells, %d press" % ["cat" if as_cat else "mouse", WallKind.name_of(opening["kind"]),
					" (down)" if down and opening["kind"] == WallKind.PALLET else "", NavGrid.length_of(over), presses],
					NavGrid.length_of(over) < 4.5 and presses == (1 if down else 0) or down and presses == 0 and NavGrid.length_of(over) < worth)
	# And a bot's own steering takes the mouse over the first one.
	var first: Dictionary = world.openings[0]
	var follower := PathFollower.new()
	_mouse.position = first["center"] - first["across"] * 40.0
	var goal: Vector2 = first["center"] + first["across"] * 40.0
	var walked := 0.0
	while _mouse.position.distance_to(goal) > 12.0 and walked < 6.0:
		var steer := follower.steer(_mouse, goal, get_physics_process_delta_time(), world)
		input.direction = steer[0]
		if steer[1]:
			input.vault_presses += 1
		await get_tree().physics_frame
		walked += get_physics_process_delta_time()
	input.direction = Vector2.ZERO
	_check("a bot's steering takes it over a turned opening (%.1f s)" % walked, walked < 6.0)
	# The bots walk around the pond on the navmesh, never through it.
	var nav := NavGrid.of(world)
	while not nav.mesh_ready():
		await get_tree().process_frame
	await _frames(3)
	var pond: Dictionary = MapGenerator.free_walls.filter(func(wall: Dictionary) -> bool: return wall["kind"] == WallKind.WATER)[0]
	var bounds := Rect2(pond["outline"][0], Vector2.ZERO)
	for point: Vector2 in pond["outline"]:
		bounds = bounds.expand(point)
	var path := nav.path(Vector2(bounds.position.x - 24.0, bounds.get_center().y), Vector2(bounds.end.x + 24.0, bounds.get_center().y), false)
	var wet := 0
	for point in path:
		if Geometry2D.is_point_in_polygon(point, pond["outline"]):
			wet += 1
	_check("a path around the pond (%.1f cells, %d points in the water)" % [NavGrid.length_of(path), wet], path.size() > 2 and wet == 0)


# --- Showcase (screenshots of the sprites) -------------------------------------------

## Without fog, pictures of a few places: the main building, the shack, a
## generator, a car, a tree, lockers, a pallet; --shot=DIR/name.png gives the file
## names (name_1.png ...).
## How fast the game runs (needs a window): the frame time as the mouse walks to
## and fro at the busiest places of the map, for each: milliseconds a frame on
## average and at worst (95%), the script time of a frame and a physics step, and
## the draw calls. Run it alone: anything else on the machine shows in it.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_game.set_fog(true)
	var world: WorldMap = _game._world_map
	var places := {"soft walls": ["hedge", "tall hedge", "wheat", "laundry", "bush", "curtain"], "buildings": ["brick wall", "brick", "interior wall", "log wall", "picket fence", "wooden fence"]}
	var spots := {"middle": MapGenerator.ground_size / 2}
	for place: String in places:
		var best := 0
		for y in range(12, MapGenerator.ground_size.y - 12, 8):
			for x in range(20, MapGenerator.ground_size.x - 20, 8):
				var count := 0
				for dy in range(-10, 11, 2):
					for dx in range(-18, 19, 2):
						if WallKind.name_of(world.kind_at(Vector2i(x + dx, y + dy))) in places[place]:
							count += 1
				if count > best:
					best = count
					spots[place] = Vector2i(x, y)
	for level: Dictionary in MapGenerator.levels:
		if level["level"] == 1: # (upstairs the ground below is filmed as well, see LevelWindow)
			var middle: Vector2i = level["area"].get_center()
			var floor_there: Array = MapPieces.rect_cells(level["area"]).filter(func(cell: Vector2i) -> bool: return world.kind_at(cell) == WallKind.EMPTY)
			spots["upstairs"] = floor_there.reduce(func(best: Vector2i, cell: Vector2i) -> Vector2i: # (not over a yard or a hole)
				return cell if cell.distance_squared_to(middle) < best.distance_squared_to(middle) else best)
	for as_cat in [false, true]:
		var me: PlayerCharacter = _cat if as_cat else _mouse
		_game.control(me.peer_id)
		for place: String in spots:
			var at := NavGrid.center_of(spots[place])
			_cat.position = at
			_mouse.position = at + Vector2(24, 0)
			await _seconds(0.5)
			var times: Array[float] = []
			var process := 0.0
			var physics := 0.0
			var calls := 0.0
			var start := Time.get_ticks_usec()
			var last := start
			while Time.get_ticks_usec() - start < 2000000:
				me.position = at + Vector2(sin((last - start) / 300000.0) * 40.0, 0)
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
				process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
				calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			times.sort()
			var n := times.size()
			print("PERF %s %-10s %s: %.1f ms (95%%: %.1f), process %.1f, physics step %.1f, draw calls %d" % ["cat  " if as_cat else "mouse", place,
				spots[place], 2000.0 / n, times[int(n * 0.95)], process / n, physics / n, calls / n])
	# A whole match of bots, at its real speed, seen by the cat.
	for i in 3:
		_game.add_character(Rules.Role.MOUSE)
	await _frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bots: Array = _game.dev_characters()
	var cells := MapGenerator.pick_spawn_cells(_game._grid, bots.size(), rng, Rules.MIN_SPAWN_DISTANCE)
	for i in bots.size():
		var input := bots[i].get_node("Input") as PlayerInput
		input.bot = true
		input.set_process(true)
		bots[i].position = NavGrid.center_of(cells[i])
	_game.control(_cat.peer_id)
	await _seconds(1.0)
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 12000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if times[-1] > 40.0:
			print("PERF   a frame of %.0f ms, %.1f s into the match" % [times[-1], (now - start) / 1000000.0])
		last = now
	times.sort()
	print("PERF match of %d bots: %.1f ms (95%%: %.1f, 99%%: %.1f, worst %.1f)" % [bots.size(), 12000.0 / times.size(),
		times[int(times.size() * 0.95)], times[int(times.size() * 0.99)], times[-1]])


func _showcase() -> void:
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot == "":
		return
	_game.set_fog("--fog" in OS.get_cmdline_user_args())
	var zoom := 1.5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zoom="):
			zoom = float(arg.trim_prefix("--zoom="))
	_game.set_zoom(zoom)
	DevSettings.show_hitboxes = "--hitboxes" in OS.get_cmdline_user_args()
	if "--devmenu" in OS.get_cmdline_user_args():
		_game._dev_panel._set_open(true)
	var cat_view := "--cat" in OS.get_cmdline_user_args() # look as the cat (objects faint in the fog)
	_game.control(_cat.peer_id if cat_view else _mouse.peer_id)
	var world: WorldMap = _game._world_map
	if "--overview" in OS.get_cmdline_user_args(): # the whole map first, as shot 0
		_game.set_overview(true)
		await _seconds(0.4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_0.png"))
		_game.set_overview(false)
	var spots: Array = []
	if not MapGenerator.staircases.is_empty(): # a staircase first: the mouse beside its bottom end
		var shape: Dictionary = MapGenerator.staircases[0]["shape"]
		var open_cells: Array = shape["open_a"]
		var cell: Vector2i = open_cells[0] if not open_cells.is_empty() else shape["cells"][0]
		spots.append(cell + (cell - shape["half_a"][-1]).sign() - Vector2i(0, 3))
	for kind in [WallKind.GENERATOR, WallKind.CAR, WallKind.LOCKER, WallKind.CHEST, WallKind.TREE, WallKind.HOOK, WallKind.WINDOW,
			WallKind.LOG_WALL, WallKind.BRICK, WallKind.WATER, WallKind.PICKET_FENCE, WallKind.GLASS, WallKind.SHED,
			WallKind.CURTAIN, WallKind.FURNITURE]:
		for y in range(0, MapGenerator.ground_size.y, 3):
			var found := false
			for x in range(0, MapGenerator.ground_size.x, 3):
				if world.kind_at(Vector2i(x, y)) == kind or kind == WallKind.FURNITURE and world.is_diagonal(Vector2i(x, y)):
					spots.append(Vector2i(x, y))
					found = true
					break
			if found:
				break
	for i in mini(_objects.pallets.size(), 3): # the first one dropped, the others standing
		spots.push_front(_objects.pallets[i]["cells"][1])
	for arg in OS.get_cmdline_user_args(): # --spots=x,y;x,y: just these cells
		if arg.begins_with("--spots="):
			spots.clear()
			for pair in arg.trim_prefix("--spots=").split(";"):
				spots.append(Vector2i(int(pair.get_slice(",", 0)), int(pair.get_slice(",", 1))))
	_objects.set_pallet(0, MatchObjects.PalletState.DOWN) if _objects.pallets.size() > 1 else null
	for arg in OS.get_cmdline_user_args(): # --hatch=open or closed: the hatch, so
		if arg.begins_with("--hatch="):
			spots = [_objects.hatch_cell]
			_objects.set_hatch(MatchObjects.HatchState.OPEN if arg == "--hatch=open" else MatchObjects.HatchState.CLOSED)
	var other := Vector2i(3, 0) # where the cat stands from the mouse
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--other="):
			other = Vector2i(int(arg.trim_prefix("--other=").get_slice(",", 0)), int(arg.get_slice(",", 1)))
	var k := 0
	for spot: Vector2i in spots:
		k += 1
		_mouse.position = NavGrid.center_of(spot + Vector2i(0, 3))
		_cat.position = NavGrid.center_of(spot + Vector2i(0, 3) + other)
		_mouse.facing = Vector2(1, 1).normalized()
		if cat_view: # looking away, to the right: what is behind it is in the fog
			_cat.get_node("Input").aim = Vector2.RIGHT
			_cat.facing = Vector2.RIGHT
			_cat._fit_camera()
		else:
			_mouse._fit_camera()
		await _seconds(0.9) # (the lights nearby are made)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%d.png" % k))


# --- Map editor -------------------------------------------------------------------

## The map editor (its own scene): an empty map, a room built with its tools
## (walls, a window, a pallet in the doorway, a generator, a locker, a hook),
## painting speed, save and load; then a play test on it.
func _editor() -> void:
	Network.custom_map = {}
	Network.open_editor()
	var scene: Node = null
	while scene == null or scene.name != "MapEditorScene" or scene.editor == null:
		await get_tree().process_frame
		scene = get_tree().current_scene
	var editor: MapEditor = scene.editor
	scene.new_empty_map(Vector2i(80, 60))
	await get_tree().process_frame
	_check("an empty 80 x 60 map", MapGenerator.width == 80 and scene.map_grid().count(0) == 80 * 60)
	editor.paint = WallKind.BRICK
	editor.tool = MapEditor.Tool.RECT
	editor._apply(editor._shape_cells(Vector2i(20, 20), Vector2i(40, 34)), false)
	editor.tool = MapEditor.Tool.BRUSH
	editor.brush = 1
	for entry: Array in [[WallKind.WINDOW, Vector2i(20, 27)], [WallKind.PALLET, Vector2i(30, 34)], [WallKind.PALLET, Vector2i(31, 34)],
			[WallKind.GENERATOR, Vector2i(28, 26)], [WallKind.LOCKER, Vector2i(21, 21)], [WallKind.HOOK, Vector2i(39, 21)]]:
		editor.paint = entry[0]
		editor._apply(editor._brush_cells(entry[1]), false)
	editor.paint = MapEditor.INDOOR_FLOOR
	editor.tool = MapEditor.Tool.FILL
	editor._apply(editor._shape_cells(Vector2i(21, 21), Vector2i(39, 33)), false)
	editor._apply([Vector2i(30, 20), Vector2i(31, 20)], true) # a door, erased
	# Painting speed: a long stroke with a big brush, then one frame drawn.
	editor.tool = MapEditor.Tool.BRUSH
	editor.brush = 5
	editor.paint = WallKind.HEDGE
	var started := Time.get_ticks_usec()
	for x in range(2, 78):
		editor._apply(editor._brush_cells(Vector2i(x, 50)), false)
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame # nothing is drawn headless
	else:
		await RenderingServer.frame_post_draw
	var took := (Time.get_ticks_usec() - started) / 1000.0
	_check("a 76-step stroke with a 5 x 5 brush, drawn: %.0f ms" % took, took < 250.0)
	var before: PackedByteArray = scene.map_grid().duplicate()
	_check(editor.save_map("dev_scenario_test"), MapEditor.saved_maps().has("dev_scenario_test"))
	scene.new_empty_map(Vector2i(60, 50))
	_check(editor.load_map("dev_scenario_test"), true)
	_check("loaded the same map", scene.map_grid() == before and MapGenerator.width == 80)
	DirAccess.remove_absolute("%s/dev_scenario_test.json" % MapEditor.SAVE_DIR)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))

	await _play_test(scene)
	_check("playing on it: %s, %d x %d" % [MapGenerator.layout_name, MapGenerator.width, MapGenerator.height],
		MapGenerator.width == 80 and _game._world_map.kind_at(Vector2i(25, 20)) == WallKind.BRICK)
	# Played, the one cell window is widened to two cells, the locker gets its second cell.
	_check("objects found: generator %d, pallet %d, locker %d (%d cells), hook sides %d, window cells %d" % [
		_objects.generators.size(), _objects.pallets.size(), _objects.lockers.size(),
		_objects.lockers[0]["rect"].get_area() if not _objects.lockers.is_empty() else 0, _objects.hooks.size(),
		_objects.vaults.size()],
		_objects.generators.size() == 1 and _objects.pallets.size() == 1 and _objects.lockers.size() == 1
		and _objects.lockers[0]["rect"].get_area() == 2 and _objects.hooks.size() >= 1 and _objects.vaults.size() == 2)
	var input: PlayerInput = _mouse.get_node("Input")
	_cat.position = NavGrid.center_of(Vector2i(5, 5))
	_mouse.position = NavGrid.center_of(Vector2i(25, 14))
	input.direction = Vector2.DOWN
	await _seconds(1.2)
	input.direction = Vector2.ZERO
	_check("the wall stops the mouse (at row %d)" % NavGrid.cell_of(_mouse.position).y, NavGrid.cell_of(_mouse.position).y < 20)
	_mouse.position = NavGrid.center_of(Vector2i(30, 14)) + Vector2(Rules.CELL_SIZE * 0.5, 0)
	input.direction = Vector2.DOWN
	await _seconds(1.2)
	input.direction = Vector2.ZERO
	_check("through the door (at row %d)" % NavGrid.cell_of(_mouse.position).y, NavGrid.cell_of(_mouse.position).y > 20)
	Network.custom_map = {}


## True if every edge of `points` (round to the first one if `closed`) runs in one of
## the 8 compass directions.
static func _in_eight(points: PackedVector2Array, closed: bool) -> bool:
	for k in points.size() - (0 if closed else 1):
		var edge := points[(k + 1) % points.size()] - points[k]
		if edge.length() > 1.0 and absf(angle_difference(edge.angle(), snappedf(edge.angle(), PI / 4.0))) > 0.02:
			return false
	return true


## The game on the map open in the editor `scene`.
func _play_test(scene: Node) -> void:
	scene.play_test()
	while true:
		await get_tree().process_frame
		var game := get_tree().current_scene
		if game and game.name == "Game" and game.get_node("Players").get_child_count() >= 2:
			_game = game
			break
	_characters = _game.get_node("Players")
	_objects = _game.get_node("MatchObjects")
	_mouse = _characters.get_node(str(Network.DEV_MOUSE_ID))
	_cat = _characters.get_node(str(Network.DEV_CAT_ID))
	_cat.get_node("Input").set_process(false)
	_mouse.get_node("Input").set_process(false)
	await _frames(3)


## The editor's free tools and levels, with the mouse as one would use it: a
## slanted wall with a window, terrain, a turned generator, an upper floor and a
## basement with turned stairs; moved, turned, undone, saved and loaded. Then
## played: over the stairs and back, through the window. Last, the map in play
## (--map=) opened in the editor keeps everything.
func _free_map() -> void:
	var in_play := MapFile.capture(_game._grid)
	Network.custom_map = {}
	Network.open_editor()
	var scene: Node = null
	while scene == null or scene.name != "MapEditorScene" or scene.editor == null:
		await get_tree().process_frame
		scene = get_tree().current_scene
	await get_tree().process_frame
	var editor: MapEditor = scene.editor
	var size := float(Rules.CELL_SIZE)
	var click := func(at: Vector2, to := Vector2.INF) -> void:
		editor.press(at * size)
		if to != Vector2.INF:
			editor.drag(to * size)
		editor.release((to if to != Vector2.INF else at) * size)
	scene.new_empty_map(Vector2i(100, 80))
	var data: Dictionary = scene.map_data()
	editor.tool = MapEditor.Tool.WALL
	editor.paint = WallKind.BRICK
	click.call(Vector2(10, 16), Vector2(21, 26)) # (not quite diagonal: it becomes so)
	editor.tool = MapEditor.Tool.PLACE
	editor.paint = WallKind.WINDOW
	click.call(Vector2(15.8, 21.4))
	_check("a wall and a window in it, both diagonal", data["walls"].size() == 1 and data["pieces"].size() == 1
		and absf(angle_difference(data["pieces"][0]["rotation"], PI / 4.0)) < 0.001)
	editor.paint = WallKind.GENERATOR
	editor.turn_by(MapEditor.EIGHTH)
	click.call(Vector2(14, 35))
	editor.paint = WallKind.ROCK
	editor.tool = MapEditor.Tool.AREA
	for corner in [Vector2(30, 30), Vector2(35, 29.6), Vector2(37, 32.4), Vector2(32, 32), Vector2(30, 30)]:
		click.call(corner)
	_check("terrain closed at its first corner", data["walls"].size() == 2 and data["walls"][1]["outline"].size() >= 4)
	_check("its edges in the 8 directions", _in_eight(data["walls"][1]["outline"], true))
	editor.paint = WallKind.BRICK
	click.call(Vector2(5, 5))
	_check("a wall kind is no terrain", editor.corners.is_empty())
	# Pick, move, turn, undo.
	editor.tool = MapEditor.Tool.SELECT
	click.call(Vector2(33, 32), Vector2(43, 32))
	_check("moved by ten cells", (data["walls"][1]["outline"][0] / size).is_equal_approx(Vector2(40, 30)))
	editor.turn_by(PI / 2.0)
	editor.undo()
	editor.undo()
	data = scene.map_data()
	_check("undone twice", (data["walls"][1]["outline"][0] / size).is_equal_approx(Vector2(30, 30)))
	click.call(Vector2(33, 32))
	editor.remove_selected()
	_check("removed", data["walls"].size() == 1)
	editor.undo()
	data = scene.map_data()
	# Levels.
	editor.tool = MapEditor.Tool.STAIRS
	click.call(Vector2(60, 60))
	_check("no stairs to nowhere", data["stairs"].is_empty())
	editor.tool = MapEditor.Tool.UPPER
	click.call(Vector2(50.5, 45.5), Vector2(75.5, 65.5))
	editor.tool = MapEditor.Tool.BASEMENT
	click.call(Vector2(50.5, 10.5), Vector2(75.5, 30.5))
	_check("an upper floor and a basement (%d x %d cells in all)" % [data["width"], data["height"]], data["levels"].size() == 3)
	editor.tool = MapEditor.Tool.STAIRS
	editor.angle = deg_to_rad(45.0)
	click.call(Vector2(60, 60))
	editor.angle = deg_to_rad(-135.0)
	click.call(Vector2(66, 20))
	_check("stairs to both", data["stairs"].map(func(stairs: Dictionary) -> int: return stairs["level"]) == [1, 2])
	editor.tool = MapEditor.Tool.BASEMENT
	click.call(Vector2(20.5, 50.5), Vector2(35.5, 65.5))
	editor.remove_level(3)
	_check("a level added and removed", scene.map_data()["levels"].size() == 3 and scene.map_data()["stairs"].size() == 2)
	var before := MapFile.to_text(data)
	var saved_as := "dev_scenario_free_%d" % OS.get_process_id() # (several run at the same time)
	_check(editor.save_map(saved_as), MapEditor.saved_maps().has(saved_as))
	scene.new_empty_map(Vector2i(60, 50))
	_check(editor.load_map(saved_as), true)
	scene.map_data()["name"] = data["name"]
	_check("loaded the same map", MapFile.to_text(scene.map_data()) == before.replace("Custom map", saved_as))
	DirAccess.remove_absolute("%s/%s.json" % [MapEditor.SAVE_DIR, saved_as])
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot != "":
		editor.tool = MapEditor.Tool.SELECT
		for k in 3:
			scene._camera.position = [Vector2(28, 28), Vector2(63, 55), Vector2(MapGenerator.levels[1]["area"].get_center())][k] * size
			scene._camera.zoom = Vector2.ONE * 1.4
			scene.queue_redraw()
			await _seconds(0.2)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_edit%d.png" % k))

	await _play_test(scene)
	_check("played: %d levels, %d generator" % [MapGenerator.levels.size(), _objects.generators.size()],
		MapGenerator.levels.size() == 3 and _objects.generators.size() == 1)
	_cat.position = Vector2.ONE * size * 2.0
	for stairs: Dictionary in MapGenerator.staircases:
		var name: String = MapGenerator.level_at(stairs["b_area"].position)["name"]
		var shape: Dictionary = stairs["shape"]
		var route: Array = []
		for k in range(-2, int(shape["length"]) + 3):
			route.append(shape["at"] + shape["dir_a"] * (k + 0.5) * size)
		var switched_at := await _walk_route(route, stairs)
		_check("%s: over turned stairs, the level changes in the middle (step %d of %d)" % [name, switched_at, route.size()],
			stairs["b_area"].has_point(NavGrid.cell_of(_mouse.position)) and absi(switched_at - route.size() / 2) <= 1)
		if shot != "":
			_mouse._fit_camera()
			await _seconds(0.5)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%s_b.png" % name.to_lower().replace(" ", "_")))
		route.reverse()
		await _walk_route(route, stairs)
		_check("%s: and back" % name, stairs["a_area"].has_point(NavGrid.cell_of(_mouse.position)))
		if shot != "":
			_mouse._fit_camera()
			await _seconds(0.5)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%s_a.png" % name.to_lower().replace(" ", "_")))
		# From the side the railing stops one.
		var middle: Vector2 = shape["at"] + shape["dir_a"] * size * 1.5
		var side: Vector2 = shape["dir_a"].orthogonal()
		_mouse.position = middle + side * size * 3.0
		var input: PlayerInput = _mouse.get_node("Input")
		input.direction = -side
		await _seconds(0.8)
		input.direction = Vector2.ZERO
		_check("%s: no way on from the side (%.1f cells off)" % [name, (_mouse.position - middle).dot(side) / size],
			(_mouse.position - middle).dot(side) > size * 1.2)
		# The bots find the way over it.
		var nav := NavGrid.of(_game._world_map)
		while not nav.mesh_ready():
			await get_tree().process_frame
		var path := nav.path(_mouse.position, Vector2(stairs["b_area"].get_center()) * size, false)
		_check("%s: a bot's way leads over the middle" % name, not path.is_empty() and MapGenerator.in_half(path[-1], stairs, "b"))
	# Over the window in the slanted wall.
	var opening: Dictionary = _game._world_map.openings[0]
	_mouse.position = opening["center"] - opening["across"] * 18.0
	await _frames(3)
	_press(_mouse)
	await _seconds(1.5)
	_check("over the window", (_mouse.position - opening["center"]).dot(opening["across"]) > 10.0)

	# The map that was in play, through the editor.
	Network.custom_map = in_play
	Network.open_editor()
	scene = null
	while scene == null or scene.name != "MapEditorScene" or scene.editor == null:
		await get_tree().process_frame
		scene = get_tree().current_scene
	await get_tree().process_frame
	if shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_map.png"))
	await _play_test(scene)
	_check("%s played from the editor: the same map" % MapGenerator.layout_name,
		MapFile.to_text(MapFile.capture(_game._grid)) == MapFile.to_text(in_play))
	Network.custom_map = {}


# --- Looking down from an upper floor ----------------------------------------------

## A mouse upstairs at a window sees the cat on the ground outside below, but not
## the cat under the building's floor; nobody downstairs sees the mouse upstairs.
func _look_down() -> void:
	var world: WorldMap = _game._world_map
	var spot := {}
	for level: Dictionary in MapGenerator.levels:
		if level["level"] != 1 or not spot.is_empty():
			continue
		var area: Rect2i = level["area"]
		var offset: Vector2i = area.position - level["anchor"]
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				if world.kind_at(cell) != WallKind.GLASS or not spot.is_empty():
					continue
				for outward in MapCanvas.DIRECTIONS:
					if world.kind_at(cell + outward) != WallKind.AIR or world.kind_at(cell - outward) != WallKind.EMPTY:
						continue
					var clear := func(way: int) -> bool: return world.kind_at(cell - offset + outward * way) == WallKind.EMPTY
					var outside: Array = [4, 3, 5, 6].filter(clear) # (a tree may stand below)
					var inside: Array = [-3, -2, -4, -5].filter(func(way: int) -> bool: # (not under a hole in the floor)
						return clear.call(way) and world.kind_at(cell + outward * way) != WallKind.AIR)
					if not outside.is_empty() and not inside.is_empty():
						spot = {"window": cell, "outward": outward, "offset": offset, "outside": outside[0], "inside": inside[0]}
						break
	_check("an upper floor with a window", not spot.is_empty() or MapGenerator.building != "" \
		or MapGenerator.levels.all(func(level: Dictionary) -> bool: return level["level"] < 1)) # (not every map has one)
	if spot.is_empty():
		return
	var window: Vector2i = spot["window"]
	var outward: Vector2i = spot["outward"]
	var offset: Vector2i = spot["offset"]
	_mouse.position = NavGrid.center_of(window - outward)
	_cat.position = NavGrid.center_of(window - offset + outward * int(spot["outside"]))
	await _frames(3)
	_check("from the window the mouse sees the cat on the ground outside", Sight.can_see(_mouse, _cat, world))
	_check("seen at the right spot (%s)" % MapGenerator.view_position(_cat.position, _mouse.position, world),
		MapGenerator.view_position(_cat.position, _mouse.position, world).distance_to(NavGrid.center_of(window + outward * int(spot["outside"]))) < 1.0)
	_check("the cat below doesn't see the mouse upstairs", not Sight.can_see(_cat, _mouse, world))
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot != "":
		_game.control(_mouse.peer_id)
		_mouse._fit_camera()
		await _seconds(0.8)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	_cat.position = NavGrid.center_of(window - offset + outward * int(spot["inside"]))
	await _frames(3)
	_check("the cat under the floor is hidden", not Sight.can_see(_mouse, _cat, world))

	# Through a hole in the wall (or out of a window): down to the ground.
	var hole := Vector2i(-1, -1)
	var out_of := Vector2i.ZERO
	for level: Dictionary in MapGenerator.levels:
		if level["level"] != 1 or hole.x >= 0:
			continue
		var area: Rect2i = level["area"]
		for y in range(area.position.y + 1, area.end.y - 1):
			for x in range(area.position.x + 1, area.end.x - 1):
				var cell := Vector2i(x, y)
				for direction in MapCanvas.DIRECTIONS:
					if hole.x < 0 and world.kind_at(cell) == WallKind.EMPTY and world.kind_at(cell + direction) == WallKind.AIR \
							and world.kind_at(cell - direction) == WallKind.EMPTY and world.is_indoor(cell - direction):
						hole = cell
						out_of = direction
	if hole.x < 0 and Network.match_layout in [-1, 1]: # (not every house has one)
		return
	_check("an upper floor with a hole in the wall", hole.x >= 0)
	if hole.x >= 0:
		var input: PlayerInput = _mouse.get_node("Input")
		_mouse.position = NavGrid.center_of(hole - out_of)
		input.direction = Vector2(out_of)
		await _seconds(0.8)
		input.direction = Vector2.ZERO
		var level: Dictionary = MapGenerator.level_at(NavGrid.cell_of(_mouse.position))
		_check("walked out of the hole and fell to the ground (%s)" % level["name"], level["level"] == 0)


# --- Falling ---------------------------------------------------------------------------

## Every way out of every upper floor (holes in the walls, windows), as the mouse and
## as the cat: down on the ground, on a free spot, able to go on, and nowhere stuck.
func _falls() -> void:
	Engine.time_scale = 4.0
	var world: WorldMap = _game._world_map
	var exits: Array = [] # [cell, way out, a window or fence gap]
	for level: Dictionary in MapGenerator.levels:
		if level["level"] != 1:
			continue
		var area: Rect2i = level["area"]
		for y in range(area.position.y + 1, area.end.y - 1):
			for x in range(area.position.x + 1, area.end.x - 1):
				var cell := Vector2i(x, y)
				var kind := world.kind_at(cell)
				if kind == WallKind.AIR or not (WallKind.is_passable(kind) or WallKind.is_vault(kind)):
					continue
				if not world.stairs_at(NavGrid.center_of(cell)).is_empty():
					continue # (off the side of the steps one drops by their height: scenario "stairs")
				for way in MapCanvas.DIRECTIONS:
					if world.kind_at(cell + way) == WallKind.AIR:
						exits.append([cell, way, WallKind.is_vault(kind)])
	_check("%d ways out of the upper floors" % exits.size(), not exits.is_empty() or MapGenerator.levels.all(func(level: Dictionary) -> bool: return level["level"] < 1))
	# (--part=2/4: only every fourth of them, for tools/test.py, which runs the parts side by side)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			var part := arg.trim_prefix("--part=").split("/")
			exits = range(int(part[0]) - 1, exits.size(), int(part[1])).map(func(k: int) -> Array: return exits[k])
	for character: PlayerCharacter in [_mouse, _cat]:
		var who := "mouse" if character == _mouse else "cat"
		_game.control(character.peer_id)
		var input: PlayerInput = character.get_node("Input")
		for exit: Array in exits:
			var way := Vector2(exit[1])
			character.position = NavGrid.center_of(exit[0] - exit[1] * (1 if exit[2] else 0))
			character._fit_camera()
			input.direction = way
			await _frames(3)
			if exit[2]:
				input.vault_presses += 1
			var waited := 0
			while MapGenerator.level_at(NavGrid.cell_of(character.position))["level"] != 0 and waited < 150:
				waited += 1
				await _frames(1)
			input.direction = Vector2.ZERO
			var what := "%s out of %s to %s%s" % [who, exit[0], exit[1], ", a window" if exit[2] else ""]
			var at := character.position
			if MapGenerator.level_at(NavGrid.cell_of(at))["level"] != 0 or not Rect2(Vector2.ZERO, Vector2(MapGenerator.ground_size) * 16.0).has_point(at):
				_check("%s: down on the ground (at %s)" % [what, at / 16.0], false)
				continue
			var staggered := 0.0
			while character.posture == Rules.Posture.ACTION or character.action_name in ["fall", "land"]:
				staggered += get_physics_process_delta_time()
				await get_tree().physics_frame
			var expected := Rules.FALL_TIME + Rules.fall_time(character.role, Rules.FLOOR_DROP)
			if absf(staggered - expected) > 0.15:
				_check("%s: a stagger of %.2f s (%.2f expected)" % [what, staggered, expected], false)
			var moved := 0.0
			for direction in [way, -way, way.orthogonal(), -way.orthogonal()]:
				var start := character.position
				input.direction = direction
				await _frames(20)
				moved = maxf(moved, character.position.distance_to(start))
			input.direction = Vector2.ZERO
			if moved < 16.0 or not character.visible:
				_check("%s: goes on from %s (%.1f px, visible %s, %s)" % [what, at / 16.0, moved, character.visible, character.posture], false)
	_check("tried them all", true)
	Engine.time_scale = 1.0


# --- Dying ----------------------------------------------------------------------------

## A dying mouse crawls slowly; its bleed-out timer pauses while carried and goes
## on from where it stopped when it is downed again.
func _dying() -> void:
	await _recovering()
	Engine.time_scale = 4.0
	var input: PlayerInput = _mouse.get_node("Input")
	_mouse.position = _open_strip(-6, 6)
	_cat.position = _mouse.position + Vector2(0, 30 * Rules.CELL_SIZE)
	_mouse.take_hit()
	_mouse.take_hit()
	_check("downed", _mouse.health == Rules.Health.DYING)
	var start := _mouse.position
	input.direction = Vector2.RIGHT
	input.run = true
	var waited := await _seconds(1.0)
	input.direction = Vector2.ZERO
	var speed := (_mouse.position.x - start.x) / Rules.CELL_SIZE / waited
	_check("crawls at %.2f cells/s (%.2f expected)" % [speed, Rules.CRAWL_SPEED], absf(speed - Rules.CRAWL_SPEED) < 0.3)
	await _seconds(4.0)
	var left := _mouse.bleed_left
	_check("bleeding out: %.1f s of %.0f left" % [left, Rules.DYING_TIME], left < Rules.DYING_TIME - 4.0)
	_cat.position = _mouse.position + Vector2(1.0 * Rules.CELL_SIZE, 0)
	_cat.pick_up(_mouse)
	await _seconds(3.0)
	_check("the timer pauses while carried", is_equal_approx(_mouse.bleed_left, left))
	_cat.release_carried() # wriggled free: injured again
	_check("free and injured", _mouse.health == Rules.Health.INJURED)
	_mouse.take_hit()
	await _frames(2)
	_check("downed again: the timer goes on from %.1f s (not %.0f)" % [_mouse.bleed_left, Rules.DYING_TIME],
		_mouse.bleed_left <= left and _mouse.bleed_left > left - 1.0)
	_mouse.bleed_left = Rules.DYING_TIME * 0.2 # late: it crawls faster
	start = _mouse.position
	input.direction = Vector2.LEFT
	waited = await _seconds(1.0)
	input.direction = Vector2.ZERO
	speed = (start.x - _mouse.position.x) / Rules.CELL_SIZE / waited
	_check("crawls faster late (%.2f cells/s)" % speed, speed > Rules.CRAWL_SPEED + 0.4)
	_mouse.bleed_left = 0.5
	await _seconds(1.0)
	_check("dies when the time runs out", _mouse.health == Rules.Health.DEAD)
	Engine.time_scale = 1.0


# --- Levels ---------------------------------------------------------------------------

## The basement (always one, always the same layout) and walking down and up its stairs.
func _stairs() -> void:
	var basements := MapGenerator.levels.filter(func(level: Dictionary) -> bool: return level["name"] == "Basement")
	_check("exactly one basement", basements.size() == 1)
	if basements.is_empty():
		return
	var area: Rect2i = basements[0]["area"]
	var sides := _objects.hooks.filter(func(hook: Dictionary) -> bool: return area.has_point(hook["cell"]))
	_check("a four-sided hook down there (%d sides)" % sides.size(), sides.size() == 4)
	var lockers := _objects.lockers.filter(func(locker: Dictionary) -> bool: return area.has_point(locker["cell"]))
	_check("four lockers (%d)" % lockers.size(), lockers.size() == 4)
	var chests := _objects.chests.filter(func(chest: Dictionary) -> bool: return area.has_point(chest["cell"]))
	_check("a chest (%d)" % chests.size(), chests.size() == 1)
	var down: Dictionary = {}
	for stairs: Dictionary in MapGenerator.staircases:
		if stairs["b_area"] == area:
			down = stairs
	_check("stairs down to it", not down.is_empty())
	if down.is_empty():
		return
	var input: PlayerInput = _mouse.get_node("Input")
	_cat.position = _far_corner(NavGrid.center_of(down["shape"]["cells"][0])) # (not on a staircase in a corner)

	# Every staircase: down (or up) and back, switching level in the middle.
	for stairs: Dictionary in MapGenerator.staircases:
		var name: String = MapGenerator.level_at(stairs["b_area"].position)["name"]
		var route := _stairs_route(stairs["shape"])
		var switched_at := await _walk_route(route, stairs)
		var at := NavGrid.cell_of(_mouse.position)
		_check("%s: walked over, ending on it" % name, stairs["b_area"].has_point(at))
		_check("%s: the level changed past the middle (step %d of %d)" % [name, switched_at, route.size()],
			switched_at > 1 and switched_at < route.size() - 1)
		route.reverse()
		await _walk_route(route, stairs)
		_check("%s: and back" % name, stairs["a_area"].has_point(NavGrid.cell_of(_mouse.position)))

	# The basement: the sides are closed, only the top end lets one in.
	var shape: Dictionary = down["shape"]
	var side_cell := Vector2i(-1, -1)
	for rail: Vector2i in shape["rails"]:
		if _game._world_map.kind_at(rail) != WallKind.RAILING:
			continue
		for direction in MapCanvas.DIRECTIONS:
			var outside: Vector2i = rail + direction
			if _game._world_map.kind_at(outside) == WallKind.EMPTY and not shape["cells"].has(outside) \
					and shape["cells"].has(rail - direction):
				side_cell = outside
	if side_cell.x >= 0:
		_mouse.position = NavGrid.center_of(side_cell)
		input.direction = (NavGrid.center_of(shape["cells"][0]) - _mouse.position).normalized()
		await _seconds(1.2)
		input.direction = Vector2.ZERO
		var cell := NavGrid.cell_of(_mouse.position)
		_check("no way onto the stairs from the side", not shape["cells"].has(cell) and stairs_level_is_ground(cell))
	# Down again, then the cat right above at the top of the stairs: the heartbeat
	# counts it as near.
	await _walk_route(_stairs_route(shape), down)
	_cat.position = NavGrid.center_of(shape["open_a"][0])
	await _frames(3)
	_check("terror radius reaches down the stairs (%.2f)" % _mouse.terror, _mouse.terror > 0.5)
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	_check("it says so on the screen", MapGenerator.level_at(NavGrid.cell_of(_mouse.position))["name"] == "Basement")
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	if shot != "": # a look at the stairs from above and from below
		_game.control(_mouse.peer_id)
		for on_b in [false, true]:
			var landing := NavGrid.center_of(shape["open_b"][0] if on_b else shape["open_a"][0])
			_mouse.position = landing + (Vector2(down["offset"]) * Rules.CELL_SIZE if on_b else Vector2.ZERO)
			_mouse._fit_camera()
			await _seconds(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%s.png" % ("b" if on_b else "a")))
	var floors := MapGenerator.levels.filter(func(level: Dictionary) -> bool: return level["level"] != 0)
	print("levels: %s" % ", ".join(floors.map(func(level: Dictionary) -> String: return level["name"])))


func stairs_level_is_ground(cell: Vector2i) -> bool:
	return MapGenerator.level_at(cell)["level"] == 0


## The middle line of a staircase from the landing at its A end to the one at its
## B end (cells as on level A).
func _stairs_route(shape: Dictionary) -> Array:
	if shape.has("at"): # placed freely
		return range(-2, int(shape["length"]) + 2).map(func(k: int) -> Vector2:
			return shape["at"] + shape["dir_a"] * (k + 0.5) * Rules.CELL_SIZE)
	var rows: Array = [] # (the middle of every other step)
	var steps := StairShapes.steps(shape)
	for k in range(0, steps.size(), 2):
		var middle := Vector2.ZERO
		for point: Vector2 in steps[k]["outline"]:
			middle += point / steps[k]["outline"].size()
		rows.append(middle)
	var mouth := func(cells: Array) -> Vector2: return (NavGrid.center_of(cells[0]) + NavGrid.center_of(cells[-1])) / 2.0
	var start: Vector2 = mouth.call(shape["open_a"])
	var end: Vector2 = mouth.call(shape["open_b"])
	# Off the top: straight on, or through the door beside it (a fire escape).
	var beyond := end + Vector2(shape["dir_b"]) * Rules.CELL_SIZE
	if not shape["door_b"].is_empty():
		beyond = NavGrid.center_of(shape["door_b"][0])
		end = NavGrid.center_of(shape["open_b"][0]) if NavGrid.center_of(shape["open_b"][0]).distance_to(beyond) \
			< NavGrid.center_of(shape["open_b"][1]).distance_to(beyond) else NavGrid.center_of(shape["open_b"][1])
	return [start - Vector2(shape["dir_a"]) * Rules.CELL_SIZE, start] + rows + [end, beyond]


## Walks the mouse along `route` (points as on level A; on level B it aims at the
## same points moved there). Starts at the first point. Returns the index of the
## point it was heading for when the level changed (-1 if it never did).
func _walk_route(route: Array, stairs: Dictionary) -> int:
	var input: PlayerInput = _mouse.get_node("Input")
	var offset := Vector2(stairs["offset"]) * Rules.CELL_SIZE
	var on_b: bool = stairs["b_area"].has_point(NavGrid.cell_of(_mouse.position))
	var start: Vector2 = route[0]
	_mouse.position = start + (offset if on_b else Vector2.ZERO)
	await _frames(2)
	var switched_at := -1
	var index := 1
	var waited := 0.0
	while index < route.size() and waited < 8.0:
		var now_b: bool = stairs["b_area"].has_point(NavGrid.cell_of(_mouse.position))
		if now_b != on_b and switched_at < 0:
			switched_at = index
		var target: Vector2 = route[index] + (offset if now_b else Vector2.ZERO)
		if _mouse.position.distance_to(target) < 0.35 * Rules.CELL_SIZE:
			index += 1
			continue
		input.direction = (target - _mouse.position).normalized()
		input.run = false
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	input.direction = Vector2.ZERO
	await _frames(2)
	return switched_at


# --- Pallets --------------------------------------------------------------------------

func _pallet() -> void:
	await _pallet_at(0)


func _pallet_at(index: int) -> void:
	var pallet: Dictionary = _objects.pallets[index]
	var center: Vector2 = pallet["center"]
	var across: Vector2 = pallet["across"]
	_mouse.position = center - across * 1.3 * Rules.CELL_SIZE
	_cat.position = center # standing in the gap
	await _frames(5)
	_press(_mouse)
	await _seconds(Rules.PALLET_DROP_TIME + 0.2)
	_check("pallet dropped", pallet["state"] == MatchObjects.PalletState.DOWN)
	_check("cat stunned", _cat.posture == Rules.Posture.STUNNED)
	_check("cat pushed to the far side", (_cat.position - center).dot(across) > 0.0)
	_check("mouse stays on its side", (_mouse.position - center).dot(across) < 0.0)
	var odd := _objects.pallets.filter(func(p: Dictionary) -> bool: return p["half"] * 2.0 != Rules.PALLET_LENGTH * Rules.CELL_SIZE)
	_check("every pallet gap is %d cells%s" % [Rules.PALLET_LENGTH,
		"" if odd.is_empty() else " (not: %s)" % [odd.map(func(p: Dictionary) -> Array: return p["cells"])]], odd.is_empty())
	# Step up to the dropped pallet near one end of it: the vault starts from its middle.
	var along := across.orthogonal()
	_mouse.position = center - across * 1.1 * Rules.CELL_SIZE + along * 1.0 * Rules.CELL_SIZE
	await _frames(2)
	_press(_mouse)
	await _frames(2)
	var off_middle := absf((_mouse._vault_from - center).dot(along))
	_check("pulled to the pallet's middle for the vault (%.1f px off)" % off_middle,
		_mouse.posture == Rules.Posture.VAULT and off_middle < 0.5)
	await _seconds(1.2)
	_check("mouse vaulted the dropped pallet (%s)" % _mouse._last_vault, (_mouse.position - center).dot(across) > 0.0)
	await _seconds(Rules.PALLET_STUN_TIME)
	_mouse.position = _cat.position + Vector2(0, 30 * Rules.CELL_SIZE) # out of the cat's way
	await get_tree().physics_frame # (its body moves with it in the next physics step)
	await get_tree().physics_frame
	_cat.snap_to(center + across * 1.3 * Rules.CELL_SIZE, center) # standing still (no push left over)
	await _frames(3)
	_press(_cat)
	await _seconds(0.3)
	_check("cat breaks the pallet instead of vaulting (pulled to the gap's middle, its own side)", _cat.action_name == "break pallet"
		and _cat.posture != Rules.Posture.VAULT and (_cat.position - center).dot(across) > 0.0)
	await _seconds(Rules.PALLET_BREAK_TIME)
	_check("pallet broken", pallet["state"] == MatchObjects.PalletState.BROKEN)


# --- Kicking generators -------------------------------------------------------------

## The cat kicks a generator that is begun but not done: 5% off at once, then it loses
## progress until a mouse touches it. Not an untouched one, a done one, or twice.
## What each perk does, against the same without it.
func _perks() -> void:
	var corner := Vector2.ONE * Rules.CELL_SIZE * 1.5
	var gen: Dictionary = _objects.generators[0]
	_cat.position = corner
	var helper := _spawn_helper_mouse()
	var pair: Array[PlayerCharacter] = [_mouse, helper]
	# Repairing alone and together.
	var speeds := []
	for case: Array in [[Perks.Perk.NONE, false], [Perks.Perk.NONE, true], [Perks.Perk.TEAMWORK, false], [Perks.Perk.TEAMWORK, true]]:
		helper.perk = case[0]
		for k in 2:
			pair[k].position = _objects.generator_spot(0, gen["sides"][k]) if k == 0 or case[1] else corner
			pair[k].get_node("Input").interact = k == 0 or case[1]
		if not case[1]: # (alone, but the one with the perk)
			_mouse.perk = case[0]
		await _frames(3)
		_rules._jobs.clear()
		_rules._next_check = {_mouse.peer_id: 99.0, helper.peer_id: 99.0}
		_objects._reset_state.rpc("generator", 0)
		var waited := await _seconds(1.5)
		speeds.append(gen["progress"] / waited * Rules.GENERATOR_TIME)
		_mouse.perk = Perks.Perk.NONE
		for mouse in pair:
			mouse.get_node("Input").interact = false
		await _seconds(0.2)
	_check("repairing: alone %.2f, two %.2f; with teamwork alone %.2f, two %.2f" % speeds, absf(speeds[0] - 1.0) < 0.03
		and absf(speeds[1] - 2.0 * Rules.REPAIR_TOGETHER[1]) < 0.05 and absf(speeds[2] - 1.0) < 0.03 and absf(speeds[3] - 2.0 * (1.0 + Rules.PERK_TEAMWORK)) < 0.05)
	await _gone_checks(gen)
	helper.perk = Perks.Perk.NONE
	# The kick.
	_mouse.position = corner
	helper.position = corner
	var losses := []
	for perk: Perks.Perk in [Perks.Perk.NONE, Perks.Perk.PAWS]:
		_cat.perk = perk
		_objects._reset_state.rpc("generator", 0)
		_objects.add_generator_progress(0, 0.5)
		_rules._kick_generator(_cat, 0)
		losses.append(0.5 - gen["progress"])
		var before: float = gen["progress"]
		var waited := await _seconds(1.0)
		losses.append((before - gen["progress"]) / waited / Rules.GENERATOR_REGRESS)
	_check("a kick takes %.2f, regressing %.1f times; with heavy paws %.2f, %.1f times" % losses, absf(losses[0] - Rules.GENERATOR_KICK_LOSS) < 0.002
		and absf(losses[1] - 1.0) < 0.1 and absf(losses[2] - Rules.PERK_PAWS_LOSS) < 0.002 and absf(losses[3] - Rules.PERK_PAWS_REGRESS) < 0.1)
	# The cat's claws and windows.
	_cat.perk = Perks.Perk.CLAWS
	_cat._end_attack(Rules.ATTACK_HIT_COOLDOWN, 1.0)
	_check("sharp claws: %.2f s after a hit" % _cat._hit_cooldown, is_equal_approx(_cat._hit_cooldown, Rules.ATTACK_HIT_COOLDOWN * Rules.PERK_CLAWS))
	_cat._hit_cooldown = INF
	_cat.perk = Perks.Perk.BULLDOZER
	_check("bulldozer: a window in %.2f s" % _cat._vault_duration_for(Vector2.RIGHT), is_equal_approx(_cat._vault_duration_for(Vector2.RIGHT), Rules.VAULT_TIME_CAT * Rules.PERK_BULLDOZER))
	_cat.perk = Perks.Perk.NONE
	await _self_care()
	await _sprint_burst()
	await _insidious()
	await _kindred(helper)


## A skill check whose job is done before it is answered goes away and does no harm.
func _gone_checks(gen: Dictionary) -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	_objects._reset_state.rpc("generator", 0)
	_objects.add_generator_progress(0, 1.0 - 0.7 / Rules.GENERATOR_TIME)
	_mouse.position = _objects.generator_spot(0, gen["sides"][0])
	_mouse.health = Rules.Health.INJURED
	_mouse.perk = Perks.Perk.SELF_CARE # (it goes straight on to healing itself)
	_rules._next_check = {_mouse.peer_id: 0.3}
	input.interact = true
	await _seconds(0.5)
	var there := SkillCheckUI.active
	for k in 90:
		await _frames(1)
		if gen["done"] and not SkillCheckUI.active:
			break
	var guarded := SkillCheckUI.just_dropped()
	await _frames(3)
	_check("a skill check came, and went when the generator was done", there and gen["done"] and not SkillCheckUI.active and not _rules._pending.has(_mouse.peer_id))
	_check("the press meant for it is no vault", guarded and _mouse.action_name == "medkit")
	_rules._next_check = {_mouse.peer_id: 0.0}
	await _seconds(0.2)
	there = SkillCheckUI.active
	input.interact = false
	await _seconds(0.2)
	_check("so it does when the job is given up (%s, %s, %s)" % [there, _mouse.action_name, SkillCheckUI.active], there and not SkillCheckUI.active)
	_objects._reset_state.rpc("generator", 0)
	_mouse.perk = Perks.Perk.NONE
	_mouse.health = Rules.Health.HEALTHY
	_mouse.heal_progress = 0.0


## Healing itself without a medkit, at half the speed; a medkit in the hand costs nothing by it.
func _self_care() -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	_game._ground_items.clear() # (one lying there would be offered for a swap instead)
	_mouse.position = _open_strip(-3, 8)
	_mouse.health = Rules.Health.INJURED
	input.interact = true
	await _seconds(0.5)
	_check("without the perk nothing", _mouse.heal_progress == 0.0 and _mouse.action_name == "")
	_mouse.perk = Perks.Perk.SELF_CARE
	_give(Rules.Item.MEDKIT)
	_rules._next_check = {_mouse.peer_id: 99.0}
	var offer: Array = _rules.hints(_mouse).filter(func(hint: Array) -> bool: return hint[0] == "interact")
	var waited := await _seconds(2.0)
	_check("it heals itself at %.2f of the speed, from the key it is offered (%s)" % [_mouse.heal_progress / waited * Rules.HEAL_TIME, offer],
		absf(_mouse.heal_progress / waited * Rules.HEAL_TIME - Rules.PERK_SELF_CARE) < 0.03 and _mouse.item_charge == 1.0)
	_mouse.heal_progress = 0.99
	await _seconds(0.5)
	_check("healthy, and the medkit still full", _mouse.health == Rules.Health.HEALTHY and _mouse.item_charge == 1.0)
	input.interact = false
	_mouse.perk = Perks.Perk.NONE
	_give(Rules.Item.NONE)


## Sprint burst: faster than the cat for three seconds, ready again only after enough time without running.
func _sprint_burst() -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	var start := _open_strip(-2, 14)
	_mouse.position = start
	_mouse.perk = Perks.Perk.SPRINT
	input.direction = Vector2.RIGHT
	await _seconds(0.2)
	_check("ready, and walking does not use it", _mouse.perk_rest == 0 and not _mouse.perk_active)
	_mouse.position = start
	input.run = true
	await _seconds(0.5)
	_check("%.1f cells a second, the cat %.1f" % [_mouse._walking_speed(), Rules.CAT_SPEED], _mouse.perk_active
		and is_equal_approx(_mouse._walking_speed(), Rules.MOUSE_RUN_SPEED * Rules.PERK_SPRINT_SPEED) and _mouse._walking_speed() > Rules.CAT_SPEED)
	await _hud_shot("sprint", 0.1)
	await _seconds(Rules.PERK_SPRINT_TIME)
	_check("then as fast as ever", not _mouse.perk_active and is_equal_approx(_mouse._walking_speed(), Rules.MOUSE_RUN_SPEED))
	await _seconds(1.5)
	_check("running does not bring it back (%d)" % _mouse.perk_rest, _mouse.perk_rest == roundi(Rules.PERK_SPRINT_REST))
	input.run = false
	await _seconds(2.1)
	_check("walking does (%d)" % _mouse.perk_rest, _mouse.perk_rest == roundi(Rules.PERK_SPRINT_REST) - 2)
	_mouse._perk_rest_left = 0.1
	await _seconds(0.3)
	input.run = true
	await _frames(3)
	_check("ready again, off again", _mouse.perk_active)
	input.run = false
	input.direction = Vector2.ZERO
	_mouse.perk = Perks.Perk.NONE
	_mouse.perk_active = false
	_mouse._perk_left = 0.0


## Insidious: a cat that has stood still for two seconds gives no sign of itself.
func _insidious() -> void:
	var at := _open_strip(-3, 8)
	var world: WorldMap = _game._world_map
	_mouse.position = at + Vector2(6 * Rules.CELL_SIZE, 0)
	_cat.perk = Perks.Perk.INSIDIOUS
	_cat.position = at
	_cat.facing = Vector2.RIGHT
	_cat.get_node("Input").aim = Vector2.RIGHT
	await _seconds(0.5)
	_check("a cat that has just stopped: heartbeat %.2f, red light" % _mouse.terror, _mouse.terror > 0.5 and RedStain.visible_to(_mouse, _cat, world))
	await _seconds(Rules.PERK_INSIDIOUS_AFTER)
	_check("after a while: neither", _mouse.terror == 0.0 and not RedStain.visible_to(_mouse, _cat, world))
	_cat.get_node("Input").direction = Vector2.RIGHT
	await _seconds(0.2)
	_check("a step, and both are back", _mouse.terror > 0.5 and RedStain.visible_to(_mouse, _cat, world))
	_cat.get_node("Input").direction = Vector2.ZERO


## Kindred: who shows to whom while somebody is on a hook.
func _kindred(helper: PlayerCharacter) -> void:
	var third: PlayerCharacter = _game.get_node("PlayerSpawner").spawn({"peer_id": 4, "role": Rules.Role.MOUSE, "name": "third",
		"cell": Vector2i((_mouse.position / Rules.CELL_SIZE).floor())})
	third.get_node("Input").set_process(false)
	await _frames(3)
	var spot := _objects.hook_spot(0)
	_cat.perk = Perks.Perk.NONE
	_cat.position = spot + Vector2(3, 0) * Rules.CELL_SIZE
	_mouse.perk = Perks.Perk.KINDRED
	_check("nobody on a hook: nobody shows", Auras.shown_to(_mouse, _characters).is_empty())
	helper.hang_on_hook(0, spot)
	_objects.set_hook(0, helper.peer_id)
	_check("on a hook: the one with it sees the others and the cat", Auras.shows(_mouse, third) and Auras.shows(_mouse, helper) and Auras.shows(_mouse, _cat))
	_check("another sees the hooked one and the cat only", not Auras.shows(third, _mouse) and Auras.shows(third, helper) and Auras.shows(third, _cat))
	_check("the cat nobody", Auras.shown_to(_cat, _characters).is_empty())
	await _hud_shot("kindred", 0.2)
	_cat.position = spot + Vector2(1 if spot.x < 60 * Rules.CELL_SIZE else -1, 0) * (Rules.PERK_KINDRED_RANGE + 3.0) * Rules.CELL_SIZE
	_check("the cat far from the hook does not show", not Auras.shows(_mouse, _cat))
	_cat.position = spot + Vector2(3, 0) * Rules.CELL_SIZE
	_cat.perk = Perks.Perk.INSIDIOUS
	_cat.perk_active = true
	_check("nor one lying in wait", not Auras.shows(_mouse, _cat))
	_mouse.perk = Perks.Perk.NONE
	_check("without the perk only the hooked one", Auras.shown_to(_mouse, _characters) == [helper])
	helper.perk = Perks.Perk.KINDRED
	_check("on the hook itself: all see each other", Auras.shows(third, _mouse) and Auras.shows(_mouse, third))


func _kick() -> void:
	var gen := 0
	var generator: Dictionary = _objects.generators[gen]
	var side: Vector2i = generator["sides"][0]
	var other: Vector2i = generator["sides"][-1]
	var spot := _objects.generator_spot(gen, side)
	var parked := Vector2.ONE * Rules.CELL_SIZE * 1.5
	var input: PlayerInput = _mouse.get_node("Input")
	_mouse.position = parked
	_cat.position = spot + Vector2(side) * 5.0
	await _frames(3)
	_press(_cat)
	await _frames(4)
	_check("an untouched generator can't be kicked", _cat.action_name != "kick generator" and generator["progress"] == 0.0)
	await _seconds(1.5)
	_objects.add_generator_progress(gen, 0.5)
	_cat.position = spot + Vector2(side) * 5.0
	await _frames(3)
	_press(_cat)
	await _frames(4)
	_check("the cat kicks a half done one, from its side (%.1f px off)" % _cat.position.distance_to(spot),
		_cat.action_name == "kick generator" and _cat.posture == Rules.Posture.ACTION and _cat.position.distance_to(spot) < 1.0)
	(_cat.get_node("Input") as PlayerInput).direction = Vector2(side)
	await _seconds(Rules.GENERATOR_KICK_TIME - 0.3)
	_check("held in place meanwhile, nothing lost yet", _cat.position.distance_to(spot) < 1.0 and is_equal_approx(generator["progress"], 0.5))
	(_cat.get_node("Input") as PlayerInput).direction = Vector2.ZERO
	await _seconds(0.4)
	_check("5%% of the whole lost (%.4f), regressing" % generator["progress"], generator["regressing"] and absf(generator["progress"] - 0.45) < 0.003)
	_press(_cat)
	await _frames(4)
	_check("one already regressing can't be kicked again", _cat.action_name != "kick generator")
	await _seconds(1.0)
	var before: float = generator["progress"]
	await _seconds(10.0)
	var lost: float = before - generator["progress"]
	_check("loses %.2f%% in 10 s (%.2f%% expected)" % [lost * 100.0, Rules.GENERATOR_REGRESS * 1000.0], absf(lost - Rules.GENERATOR_REGRESS * 10.0) < 0.002)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await _shoot_sparks(_objects.generator_spot(gen, other), arg.trim_prefix("--shot="))
	_cat.position = parked + Vector2(60, 0)
	_mouse.position = _objects.generator_spot(gen, other)
	await _frames(3)
	input.interact = true # a tap
	await _frames(2)
	input.interact = false
	await _frames(3)
	var held: float = generator["progress"]
	await _seconds(3.0)
	_check("a mouse's tap stops it", not generator["regressing"] and is_equal_approx(generator["progress"], held))
	_mouse.position = parked
	_cat.position = spot
	await _frames(3)
	_press(_cat)
	await _seconds(Rules.GENERATOR_KICK_TIME + 0.3)
	_check("and it can be kicked again (%.3f)" % generator["progress"], generator["regressing"] and absf(generator["progress"] - held + 0.05) < 0.003)
	_objects.add_generator_progress(gen, 0.03 - generator["progress"])
	Engine.time_scale = 8.0
	await _seconds(0.03 / Rules.GENERATOR_REGRESS + 1.0)
	Engine.time_scale = 1.0
	_check("at nothing it stops", generator["progress"] == 0.0 and not generator["regressing"])
	_objects.add_generator_progress(gen, 0.02)
	_press(_cat)
	await _seconds(Rules.GENERATOR_KICK_TIME + 0.3)
	_check("a kick takes no more than there is", generator["progress"] == 0.0 and not generator["regressing"])
	_objects.add_generator_progress(gen, 1.0)
	await _frames(3)
	_press(_cat)
	await _frames(4)
	_check("a finished one can't be kicked", generator["done"] and _cat.action_name != "kick generator")


## A generator shows how far it is: pistons, sound, and lamps when it is done. With
## --shot=PATH pictures of one at work, and of every generator's lamps.
func _roller_doors() -> void:
	_check("%d roller doors shut" % _objects.rollers.size(), _objects.rollers.size() >= 6)
	if "--fog" not in OS.get_cmdline_user_args():
		_game.set_fog(false)
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var world: WorldMap = _game._world_map
	var nav := NavGrid.of(world)
	await _seconds(1.0)
	var life: MapLife = _game.get_children().filter(func(node: Node) -> bool: return node is MapLife)[0]
	var fed := life.things.filter(func(thing: MapLife.Thing) -> bool: return thing.mains >= 0)
	_check("%d of %d things hang on a generator, all waiting" % [fed.size(), life.things.size()], fed.size() >= 7
		and life._shown.all(func(thing: MapLife.Thing) -> bool: return thing.mains < 0 or not thing.on and thing.lit <= 0.41))
	var tried: Array = []
	for k in _objects.rollers.size():
		var door: Dictionary = _objects.rollers[k]
		if tried.size() >= 3 or door["generator"] in tried: # (that one is open by now)
			continue
		tried.append(door["generator"])
		var before: Vector2 = door["center"] - door["across"] * 30.0
		var behind: Vector2 = door["center"] + door["across"] * 30.0
		_mouse.position = before
		await _seconds(0.3)
		var around := nav.way_length(before, behind, false)
		_check("door %d: shut, nothing seen through, the way round is %.0f cells" % [k, around],
			world.kind_at(door["cells"][0]) == WallKind.ROLLER and around > 8.0 and not nav.clear_line(before, behind))
		await _hud_shot("door%d_shut" % k)
		_game.set_fog(true)
		await _seconds(0.3)
		_check("door %d: seen above the fog" % k, door["cells"].any(func(cell: Vector2i) -> bool: return _game._fog._shown_doors.has(cell)))
		_game.set_fog("--fog" in OS.get_cmdline_user_args())
		_objects.add_generator_progress(door["generator"], 1.0)
		await _seconds(Rules.ROLLER_TIME * 0.25)
		_check("door %d: going up, not to be passed yet: %.2f" % [k, door["rolled"]], door["rolled"] > 0.1 and door["rolled"] < Rules.ROLLER_PASSABLE and world.kind_at(door["cells"][0]) == WallKind.ROLLER)
		await _hud_shot("door%d_moving" % k)
		for wait in 20: # (longer than its time where the computer is busy)
			await _seconds(Rules.ROLLER_TIME * 0.1)
			if world.kind_at(door["cells"][0]) == WallKind.EMPTY and nav.way_length(before, behind, false) < 5.0: # (the ways follow a little later)
				break
		await _seconds(0.1)
		_check("door %d: half up (%.2f) it is open, %.0f cells through it" % [k, door["rolled"], nav.way_length(before, behind, false)],
			door["rolled"] >= Rules.ROLLER_PASSABLE and world.kind_at(door["cells"][0]) == WallKind.EMPTY and nav.way_length(before, behind, false) < 5.0 and nav.clear_line(before, behind))
		await _hud_shot("door%d_open" % k)
		var own := life._shown.filter(func(thing: MapLife.Thing) -> bool: return thing.mains == door["generator"])
		_check("its %d things in sight run" % own.size(), own.all(func(thing: MapLife.Thing) -> bool: return thing.on and (thing.kind != MapLife.Kind.LAMP or thing.lit > 0.9)))
	_objects.dev_reset("generators")
	await _frames(4)
	_check("put back, they are shut again", _objects.rollers.all(func(door: Dictionary) -> bool:
		return door["rolled"] == 0.0 and door["cells"].all(func(cell: Vector2i) -> bool: return world.kind_at(cell) == WallKind.ROLLER)))


func _generator_works() -> void:
	var counts := [0.0, 0.01, 0.3, 0.6, 0.8, 1.0].map(ObjectHighlights.pistons_pumping)
	_check("more and more pistons %s" % [counts], counts == [0, 1, 2, 3, 4, 4])
	_check("the lamps flicker on and stay", GeneratorLights.brightness(0.0, 0.1) == 0.0 and GeneratorLights.brightness(5.0, 0.1) == 1.0)
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var board: SoundBoard = _game.get_node("SoundBoard")
	_objects.add_generator_progress(0, 0.05)
	await _frames(3)
	var quiet: float = board._hums[0].volume_db
	var slow: float = board._hums[0].pitch_scale
	_objects.add_generator_progress(0, 0.85)
	await _frames(3)
	for k in 2: # (the sound follows the drawn frames: fewer than those on a busy machine)
		await get_tree().process_frame
	_check("louder and faster further on", board._hums[0].volume_db > quiet and board._hums[0].pitch_scale > slow)
	_put_next_to(_mouse, _cells_of(_objects.generators[0]["rect"]))
	await _hud_shot("pistons")
	var lights: GeneratorLights = _game.get_children().filter(func(node: Node) -> bool: return node is GeneratorLights)[0]
	_check("no lamps before", lights._lamps.is_empty())
	for i in _objects.generators.size():
		_objects.add_generator_progress(i, 1.0)
	await _drawn_frames()
	for i in _objects.generators.size():
		var lamps: Array = lights._lamps.get(i, [])
		var house: bool = not lamps.is_empty() and lamps[0]["house"]
		_check("generator %d lights %d lamps %s" % [i, lamps.size(), "in its house" if house else "outside"],
			not lamps.is_empty() and lamps.size() <= (GeneratorLights.HOUSE_LAMPS if house else 20))
		_check("house lamps hang indoors", not house or lamps.all(func(lamp: Dictionary) -> bool:
			return _game._world_map.is_indoor(NavGrid.cell_of(lamp["at"]))))
	await _seconds(2.0)
	if "--fog" not in OS.get_cmdline_user_args():
		_game.set_fog(false)
	for i in _objects.generators.size():
		_put_next_to(_mouse, _cells_of(_objects.generators[i]["rect"]))
		await _hud_shot("lamps%d" % i)
	_objects.dev_reset("generators")
	await _drawn_frames()
	_check("put back, the lamps are out", lights._lamps.is_empty())


## A few drawn frames (several physics frames may fall into one when the machine is busy).
func _drawn_frames() -> void:
	for k in 3:
		await get_tree().process_frame


## Four pictures of a regressing generator, seen by the mouse beside it.
func _shoot_sparks(at: Vector2, shot: String) -> void:
	_mouse.position = at + (at - _objects.generators[0]["center"]).normalized() * 40.0
	await _seconds(2.0) # (the camera gets there)
	for k in 4:
		await _seconds(0.23)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%d.png" % k))


# --- Generators, gate, escape ---------------------------------------------------------

func _objectives() -> void:
	Engine.time_scale = 20.0
	var input: PlayerInput = _mouse.get_node("Input")
	_cat.position = Vector2.ZERO + Vector2.ONE * Rules.CELL_SIZE * 2.0 # out of the way
	var needed := _objects.required_generators
	_check("%d generators needed with one mouse" % needed, needed == Rules.required_generators(1))
	for i in _objects.generators.size():
		if _objects.powered:
			break
		var rect: Rect2i = _objects.generators[i]["rect"]
		if not _put_next_to(_mouse, _cells_of(rect)):
			continue
		input.interact = true
		var waited := 0.0
		while not _objects.generators[i]["done"] and waited < Rules.GENERATOR_TIME * 2.0:
			await get_tree().physics_frame
			waited += get_physics_process_delta_time()
		input.interact = false
		_check("generator %d repaired in %.0f s (skill checks included)" % [i, waited], _objects.generators[i]["done"])
	_check("exit gates powered", _objects.powered)
	var gate: Dictionary = _objects.gates[0]
	_put_next_to(_mouse, [gate["switch"]])
	input.interact = true
	var opened := 0.0
	while not gate["open"] and opened < Rules.GATE_OPEN_TIME * 2.0:
		await get_tree().physics_frame
		opened += get_physics_process_delta_time()
	input.interact = false
	_check("gate opened in %.0f s" % opened, gate["open"])
	_check("endgame collapse started", _objects.collapse_left > 0.0)
	_mouse.position = (Vector2(gate["cells"][2]) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	await _frames(3)
	_check("mouse escaped through the gate", _mouse.health == Rules.Health.ESCAPED)
	Engine.time_scale = 1.0


# --- HUD and the end of the match ------------------------------------------------------

## What the HUD shows of whom, the scores, and the two screens at the end. With
## --shot=PATH also pictures: both HUDs and both end screens.
func _hud() -> void:
	var hud: MatchHUD = _game._hud
	var end: MatchEnd = _game._match_end
	var helper := _spawn_helper_mouse()
	await _frames(3)
	_check("the time is running (%.2f s)" % hud.match_time, hud.match_time > 0.0)
	_check("clock", MatchHUD.clock(187.4) == "3:07")
	_check("both mice listed, one's own first", hud.mice()[0] == _mouse and hud.mice()[1] == helper and hud.mice().size() == 2)
	for health: int in Rules.Health.size():
		helper.health = health as Rules.Health
		_check("state %s has its icon" % MatchHUD.state_of(helper), MatchHUD.STATE_COLORS.has(MatchHUD.state_of(helper))
			and ResourceLoader.exists("res://assets/ui/icon_%s_small.png" % MatchHUD.state_of(helper)))
	helper.health = Rules.Health.INJURED
	helper.hook_count = 1
	_mouse.item = Rules.Item.TOOLBOX
	_mouse.item_charge = 0.6
	_objects.set_collapse(Rules.COLLAPSE_TIME * 0.6)
	await _hud_shot("mouse")
	_game.control(_cat.peer_id)
	await _hud_shot("cat")
	_objects.set_collapse(-1.0)

	# Points: repairing, being unhooked and hit, up to the cap.
	var stats := _rules.stats
	stats.add(_mouse.peer_id, "repair", 0.5)
	stats.add(_mouse.peer_id, "repair", 100.0)
	helper.did.emit("wiggle free")
	stats.add(_cat.peer_id, "hook", 2.0)
	_cat.did.emit("hit")
	helper.health = Rules.Health.ESCAPED
	_mouse.health = Rules.Health.DEAD
	_game.show_match_end()
	await _frames(3)
	var table: Array = stats.results(_characters.get_children())
	_check("three in the table, the cat first", table.size() == 3 and table[0]["id"] == _cat.peer_id)
	var by_id := {}
	for row: Dictionary in table:
		by_id[row["id"]] = row
	_check("a category is capped", by_id[_mouse.peer_id]["points"]["Objectives"] == int(Rules.SCORE_CAP))
	_check("escaping and wiggling count", by_id[helper.peer_id]["points"]["Survival"] == 6000 and by_id[helper.peer_id]["fate"] == "Escaped")
	_check("hooks, the hit, the dead mouse count", by_id[_cat.peer_id]["points"]["Sacrifice"] == 2000
		and by_id[_cat.peer_id]["points"]["Brutality"] == 500 and by_id[_mouse.peer_id]["fate"] == "Died")
	_check("first the end game screen", end.visible and not end.scores_shown())
	await _hud_shot("end")
	Engine.time_scale = 10.0
	await _seconds(MatchEnd.SCORES_AFTER + 0.5)
	Engine.time_scale = 1.0
	_check("then the scores by themselves", end.scores_shown())
	await _hud_shot("scores")


func _hud_shot(part: String, wait := 0.4) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			var shown: PlayerCharacter = _game.dev_character(Network.controlled_id)
			if shown: # (it may just have been put somewhere else)
				shown._fit_camera()
				shown.get_node("Camera2D").reset_smoothing()
			await _seconds(wait)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part))


# --- Chase mode --------------------------------------------------------------------------

## A chase map has loops and nothing else; the chase ends when the mouse goes down, not
## at the first hit, with its time. With --shot=PATH pictures of the map and of the end.
func _chase() -> void:
	_check("this is a chase", Network.is_chase())
	_check("nothing to do but run: %d generators, %d hooks, %d chests, %d lockers, %d gates" % [_objects.generators.size(),
		_objects.hooks.size(), _objects.chests.size(), _objects.lockers.size(), _objects.gates.size()],
		_objects.generators.is_empty() and _objects.hooks.is_empty() and _objects.chests.is_empty()
		and _objects.lockers.is_empty() and _objects.gates.is_empty() and MapGenerator.levels.size() == 1)
	_check("pallets to drop: %d" % _objects.pallets.size(), _objects.pallets.size() >= 3)
	_check("small: %s cells" % MapGenerator.ground_size, MapGenerator.ground_size.x <= 80 and MapGenerator.ground_size.y <= 80)
	await _hud_shot("play")
	_game.set_overview(true)
	_game.set_fog(false)
	await _hud_shot("map")
	_mouse.take_hit()
	await _frames(5)
	_check("one hit does not end it", not _game._game_over and _mouse.health == Rules.Health.INJURED)
	await _seconds(3.0)
	_mouse.take_hit()
	await _frames(5)
	_check("down: the chase is over", _game._game_over and _game._match_end.visible and Network.chases.size() == 1)
	_check("with its time (%s)" % MatchEnd.precise(Network.chases[0]["seconds"]), Network.chases[0]["seconds"] > 2.0)
	await _hud_shot("end")
	var before := MapGenerator.generate(1, MapGenerator.MapType.SUBURB, Network.match_layout)
	_check("the same map every time", before == MapGenerator.generate(2, MapGenerator.MapType.SUBURB, Network.match_layout))
	_check("1:07.4 is written so", MatchEnd.precise(67.4) == "1:07.4")


## The countdown: nobody moves, then the mouse, and the cat only after its head start.
func _start() -> void:
	_check("a chase counts down, the cat longer", _game.start_wait_for(Rules.Role.MOUSE) == Rules.START_COUNTDOWN
		and is_equal_approx(_game.start_wait_for(Rules.Role.CAT), Rules.START_COUNTDOWN + Rules.CHASE_HEAD_START))
	var countdown: StartCountdown = _game.get_node("HUD/StartCountdown")
	var from := {}
	var moved_at := {}
	for character: PlayerCharacter in [_mouse, _cat]:
		character.position = _open_square(3)
		character.start_wait = _game.start_wait_for(character.role)
		character.get_node("Input").attack_presses += 1
	_cat.position += Vector2(2.0 * Rules.CELL_SIZE, 0)
	_cat._hit_cooldown = 0.0
	await _frames(2)
	for character: PlayerCharacter in [_mouse, _cat]:
		from[character] = character.position
		character.get_node("Input").direction = Vector2.UP if character == _mouse else Vector2.DOWN
	_game._match_time = 0.0
	var time := 0.0
	var clock_at_go := -1.0
	while time < Rules.START_COUNTDOWN + Rules.CHASE_HEAD_START + 0.5:
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		for character: PlayerCharacter in from:
			if not moved_at.has(character) and character.position.distance_to(from[character]) > 1.0:
				moved_at[character] = time
				if character == _mouse:
					clock_at_go = _game._match_time
		if absf(time - 1.5) < 0.01:
			_check("no chase and no attack during the countdown", not _mouse.in_chase and not _cat.attacking and _cat.bloodlust == 0)
			await _hud_shot("countdown")
		if absf(time - Rules.START_COUNTDOWN - 1.5) < 0.01:
			_check("the mouse is told when the cat starts (%s)" % countdown.caption(),
				Network.controlled_id != _mouse.peer_id or countdown.caption() == "The cat starts in 2")
			await _hud_shot("head_start")
	_check("the mouse starts after the countdown (%.2f s)" % moved_at.get(_mouse, -1.0),
		absf(moved_at.get(_mouse, -1.0) - Rules.START_COUNTDOWN) < 0.15)
	_check("the cat starts 3 s later (%.2f s)" % moved_at.get(_cat, -1.0),
		absf(moved_at.get(_cat, -1.0) - Rules.START_COUNTDOWN - Rules.CHASE_HEAD_START) < 0.15)
	_check("the clock starts with the mouse (%.2f)" % clock_at_go, clock_at_go >= 0.0 and clock_at_go < 0.3)
	_check("then nothing more is shown", countdown.caption() == "")


## The red stain: a mouse sees it round a corner before the cat itself, not through walls.
func _stain() -> void:
	var world: WorldMap = _game._world_map
	var warned := 0
	var hidden := 0
	var shot := false
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_cat.get_node("Input").aim = Vector2.ZERO
	for attempt in 4000:
		if warned >= 20 and hidden >= 20:
			break
		var at := Vector2(rng.randf() * MapGenerator.ground_size.x, rng.randf() * MapGenerator.ground_size.y) * Rules.CELL_SIZE
		var other := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 14.0) * Rules.CELL_SIZE
		if not world.has_room(at) or not world.has_room(other):
			continue
		_mouse.position = at
		_cat.position = other
		_cat.facing = Vector2.from_angle(rng.randf() * TAU)
		if attempt % 200 == 0:
			await _frames(1)
		if Sight.can_see(_mouse, _cat, world):
			continue
		if RedStain.visible_to(_mouse, _cat, world):
			warned += 1
			if not shot and warned == 4:
				shot = true
				await _hud_shot("stain")
		else:
			hidden += 1
	_check("round a corner the stain shows first (%d places)" % warned, warned >= 20)
	_check("and behind a wall nothing of it (%d places)" % hidden, hidden >= 20)
	_check("a mouse has none", not RedStain.visible_to(_cat, _mouse, world))
	var spot := _open_strip(-2, 7)
	_mouse.position = spot
	_cat.position = spot + Vector2(5.0 * Rules.CELL_SIZE, 0)
	_cat.facing = Vector2.LEFT
	await _frames(2)
	_check("it lights the ground before the cat", RedStain.visible_to(_mouse, _cat, world))
	var stain: RedStain = _game.get_node("RedStain")
	await _seconds(0.4)
	var mine := Network.controlled_id
	_game.control(_mouse.peer_id)
	await _seconds(0.4)
	_check("the mouse sees it", stain.visible)
	_game.control(_cat.peer_id)
	await _seconds(0.4)
	_check("the cat does not", not stain.visible)
	_game.control(mine)


## Bots move only in the eight directions of the keys (EightWays), and get about with them.
func _eight_ways() -> void:
	Network.bot_mode = true # (the controlled one, too)
	for c: PlayerCharacter in [_cat, _mouse]:
		(c.get_node("Input") as PlayerInput).bot = true
		(c.get_node("Input") as PlayerInput).set_process(true)
	var askew := 0
	var moving := {_cat: 0, _mouse: 0}
	var went := {_cat: 0.0, _mouse: 0.0}
	var before := {_cat: _cat.position, _mouse: _mouse.position}
	for frame in 900:
		await get_tree().physics_frame
		for c: PlayerCharacter in moving:
			var way := (c.get_node("Input") as PlayerInput).direction
			if not way.is_zero_approx():
				moving[c] += 1
				if absf(fposmod(way.angle() + PI / 8.0, PI / 4.0) - PI / 8.0) > 0.001:
					askew += 1
			went[c] += minf(c.position.distance_to(before[c]), Rules.CELL_SIZE) / Rules.CELL_SIZE
			before[c] = c.position
	_check("only the eight directions (%d steps moving, %d askew)" % [moving[_cat] + moving[_mouse], askew],
		askew == 0 and moving[_cat] > 100)
	_check("the cat gets about (%.0f cells in 15 s)" % went[_cat], went[_cat] > 40.0)
	Network.bot_mode = false


## The tricks of the thinking bots (BotSkill.HARD), each in a place made for it: a pallet
## with room to run on either side.
func _wits() -> void:
	var nav := NavGrid.of(_game._world_map)
	while not nav.mesh_ready():
		await get_tree().physics_frame
	var chosen := -1
	var run := Vector2.ZERO
	for i in _objects.pallets.size():
		var pallet: Dictionary = _objects.pallets[i]
		run = pallet["across"] * 11.0 * Rules.CELL_SIZE
		if nav.clear_line(pallet["center"] - run, pallet["center"] + run * 0.4):
			chosen = i
			break
	_check("a pallet with a run up to it", chosen >= 0)
	if chosen < 0:
		return
	var center: Vector2 = _objects.pallets[chosen]["center"]
	var cat_input: PlayerInput = _cat.get_node("Input")
	var mouse_input: PlayerInput = _mouse.get_node("Input")
	_game.control(_cat.peer_id)
	_cat._hit_cooldown = 0.0

	# The cat (straight at it) and a thinking mouse behind the pallet.
	mouse_input.bot_level = BotSkill.Level.HARD
	_cat.position = center - run
	_mouse.position = center + run.normalized() * 1.4 * Rules.CELL_SIZE
	await _frames(3)
	mouse_input.bot = true
	mouse_input.set_process(true)
	var waited := false
	for frame in 150:
		cat_input.aim = run.normalized()
		cat_input.direction = _cat.position.direction_to(_mouse.position)
		await get_tree().physics_frame
		waited = waited or mouse_input.mouse_brain != null and mouse_input.mouse_brain.reason == "wait behind the pallet"
		if _objects.pallets[chosen]["state"] == MatchObjects.PalletState.DOWN:
			break
	_check("the mouse waits behind the pallet", waited)
	_check("and drops it on the cat", _objects.pallets[chosen]["state"] == MatchObjects.PalletState.DOWN)
	_check("before it is hit", _mouse.health == Rules.Health.HEALTHY)

	# It keeps its distance for a while after the cat is gone.
	cat_input.direction = Vector2.ZERO
	_cat.position = _far_corner(center)
	await _seconds(2.0)
	_check("still on its guard with the cat out of sight (%s)" % mouse_input.mouse_brain.reason, mouse_input.mouse_brain._threatened())

	# A thinking cat and a mouse that stands behind the pallet: it stops short of it once.
	mouse_input.bot = false
	mouse_input.set_process(false)
	mouse_input.direction = Vector2.ZERO
	await _frames(3)
	_objects.dev_reset("pallets")
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	_mouse.position = center + run.normalized() * 1.4 * Rules.CELL_SIZE
	_cat.position = center - run
	_cat._hit_cooldown = 0.0
	cat_input.aim = run.normalized()
	cat_input.bot = true
	cat_input.cat_brain = CatBrain.new(_cat, cat_input)
	cat_input.cat_brain.skill = BotSkill.TRAITS[BotSkill.Level.HARD].merged({"cunning": 1.0}, true)
	for k in 30: # (it has worked on this mouse before)
		cat_input.cat_brain._book.learn(_mouse.peer_id, "wait", 1.5)
		cat_input.cat_brain._book.learn(_mouse.peer_id, TrickBook.PLAIN, -1.5)
	cat_input.set_process(true)
	_game.control(_mouse.peer_id)
	var baited := false
	for frame in 240:
		await get_tree().physics_frame
		mouse_input.direction = Vector2.ZERO
		baited = baited or cat_input.cat_brain.reason == "wait at pallet" or cat_input.cat_brain._trick == "fake_pallet"
		if _mouse.health != Rules.Health.HEALTHY:
			break
	_check("the cat stops short of the pallet to have it dropped", baited)
	_check("and goes for the mouse when it is not", _mouse.health != Rules.Health.HEALTHY)

	# The levels.
	cat_input.bot_level = BotSkill.Level.EASY
	_check("an easy bot spoils blows, a hard one none", cat_input.cat_brain.skill["mistimes"] > 0.2 and BotSkill.TRAITS[BotSkill.Level.HARD]["mistimes"] == 0.0)


## What the bots know about each other and do for each other: learning, the cat's use of its time, blows
## with a mouse on the shoulder, and mice that save one of them from the cat.
func _tactics() -> void:
	var nav := NavGrid.of(_game._world_map)
	while not nav.mesh_ready():
		await get_tree().physics_frame
	var cat_input: PlayerInput = _cat.get_node("Input")
	var mouse_input: PlayerInput = _mouse.get_node("Input")
	_game.control(_cat.peer_id)
	_cat._hit_cooldown = 0.0

	# Learning: what works on one is played on that one, and sooner on the others, too.
	var book := TrickBook.new("cat_")
	for k in 12:
		book.learn(1, "cut_back", 1.4)
		book.learn(1, "hide_stain", -1.0)
		book.learn(2, "cut_back", -1.2)
	var picks := [0, 0]
	for k in 200:
		picks[0] += 1 if book.pick(1, ["cut_back", "hide_stain"]) == "cut_back" else 0
		picks[1] += 1 if book.pick(2, ["cut_back", "hide_stain"]) == "cut_back" else 0
	_check("a trick that works is played again (%d of 200), one that does not is not (%d)" % picks, picks[0] > 120 and picks[1] < 80) # (by chance: about 148 and 50)
	book.learns = false
	_check("a bot that does not learn goes by what it is worth on the whole", is_equal_approx(book.worth(1, "cut_back"), BotTuning.number("cat_cut_back")))

	# The levels: only cats cheat, and only that one hits like a person.
	_check("no cheating mice", BotSkill.Level.CHEATER >= BotSkill.names_for(Rules.Role.MOUSE).size() and not BotSkill.traits(BotSkill.Level.CHEATER, Rules.Role.MOUSE)["knows_all"])
	cat_input.bot = true
	cat_input.set_process(false)
	cat_input.bot_level = BotSkill.Level.HARD
	var reach := _cat.hit_reach()
	cat_input.bot_level = BotSkill.Level.CHEATER
	_check("the cheater's blows reach farther: %.2f, not %.2f cells" % [_cat.hit_reach(), reach], _cat.hit_reach() > reach)

	# The cat's time.
	var helper := _spawn_helper_mouse()
	await _frames(2)
	var open := _open_square(3)
	_cat.position = open
	_mouse.position = open + Vector2(6, 0) * Rules.CELL_SIZE
	helper.position = open + Vector2(-6, 0) * Rules.CELL_SIZE
	var mind := CatBrain.new(_cat, cat_input)
	mind._sense = MatchSense.of(_cat, _objects)
	mind._plan._liking = {_mouse.peer_id: 1.0, helper.peer_id: 1.0}
	var both: Array[PlayerCharacter] = [_mouse, helper]
	helper.hook_count = 2
	_check("rather the one it takes only one more hook for", mind._pick_target(both, _objects) == helper)
	helper.hook_count = 0
	_mouse.health = Rules.Health.INJURED
	_check("rather the hurt one of two fresh ones", mind._pick_target(both, _objects) == _mouse)
	for k in 6:
		mind._plan.hit_after(_mouse, 55.0, false)
	_mouse.health = Rules.Health.HEALTHY
	_check("rather not the one that always leads it about", mind._pick_target(both, _objects) == helper)
	helper.position = open + Vector2(-8, 0) * Rules.CELL_SIZE
	_mouse.position = open + Vector2(9, 0) * Rules.CELL_SIZE
	_check("a chase that leads nowhere is dropped for an easier one", mind._plan.should_drop(_mouse, 30.0, _objects, both))
	_check("one that has just begun is not", not mind._plan.should_drop(_mouse, 2.0, _objects, both))
	_cat.position = _objects.generator_spot(0, _objects.generators[0]["sides"][0])
	mind._progress[0] = 0.5
	_check("a kick at a half done generator pays with nobody about", mind._plan.kick_pays(0, _objects, null))
	mind._progress[0] = 0.0
	_check("at one nobody has touched it does not", not mind._plan.kick_pays(0, _objects, null))

	# A pallet between the two: how to get past it without being under it.
	for index in _objects.pallets.size():
		var it: Dictionary = _objects.pallets[index]
		var before: Vector2 = it["center"] - it["across"] * 7.0 * Rules.CELL_SIZE
		var behind: Vector2 = it["center"] + it["across"] * 1.3 * Rules.CELL_SIZE
		if MapGenerator.level_at(NavGrid.cell_of(it["center"]))["level"] != 0 or not nav.clear_line(before, behind):
			continue
		_check("the pallet between them", PalletGame.between(_objects, before, behind, MatchObjects.PalletState.UP) == index \
			and PalletGame.between(_objects, behind, behind + it["across"] * 32.0, MatchObjects.PalletState.UP) < 0)
		var round_it := PalletGame.way_round(nav, it, before, behind)
		_check("the way round is longer than the one through it: %.0f cells" % round_it[0], round_it[0] > 8.3)
		_cat.position = before
		_mouse.position = behind
		mind._reader.follow(behind, 0.0)
		mind.skill = BotSkill.TRAITS[BotSkill.Level.HARD]
		mind._clock = 10.0
		var tricks := mind._tricks_here(_mouse, nav, _objects, [], before.distance_to(behind) / Rules.CELL_SIZE)
		_check("before a pallet it can pretend to come (%s)" % [tricks.keys()], tricks.has("fake_pallet"))
		_check("but never as far as it falls", tricks.has("fake_pallet") and absf(PalletGame.depth(it, tricks["fake_pallet"]["way"][0][0])) > Rules.PALLET_STUN_REACH)
		break

	# A hard mouse knows where one can run round for long.
	var chase_map := ChaseMap.of(_game._world_map, _objects)
	for k in 2000:
		chase_map.warm_up()
		if chase_map._is_rated():
			break
		await get_tree().process_frame
	var ratings: Array = chase_map._weakness.values()
	_check("it tells good places from weak ones: %.2f to %.2f" % [ratings.min(), ratings.max()], chase_map._is_rated() and ratings.min() < ratings.max())

	var laps: Array = [] # [strength, cells the cat goes round]
	for opening: Dictionary in _objects.vaults + _objects.pallets:
		var off: Vector2 = opening["across"] * 1.6 * Rules.CELL_SIZE
		laps.append([snappedf(PalletGame.loop_strength(nav, _objects, opening), 0.01), snappedf(PalletGame.way_round(nav, opening, opening["center"] + off, opening["center"] - off)[0], 0.1)])
	print("laps (strength, cells round): %s" % [laps])
	_check("no good lap that is too short", laps.all(func(lap: Array) -> bool: return lap[0] < 0.4 or lap[1] > 8.0))

	# A swipe with a mouse on the shoulder: at whoever stands in the way.
	cat_input.bot = false
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	helper.dev_reset(Rules.Health.HEALTHY, true)
	await _carry_helper(helper, open)
	_mouse.position = open + Vector2(1.5, 0) * Rules.CELL_SIZE
	cat_input.aim = Vector2.RIGHT
	await _frames(3)
	cat_input.attack_presses += 1
	cat_input.attack_held = true
	await _seconds(0.4)
	cat_input.attack_held = false
	_check("a cat that carries a mouse hits another in its way", _mouse.health == Rules.Health.INJURED and _cat.carrying == helper)
	_cat.release_carried()

	# Blinded or stunned in the middle of picking one up: that one is on its feet.
	for stunned: bool in [true, false]:
		helper.dev_reset(Rules.Health.DYING, true)
		_cat.position = open
		_cat._hit_cooldown = 0.0
		_cat._stun_left = 0.0
		_mouse.position = _far_corner(open)
		helper.position = open + Vector2(1.0, 0) * Rules.CELL_SIZE
		cat_input.aim = Vector2.RIGHT
		await _frames(3)
		cat_input.vault_presses += 1
		await _seconds(Rules.PICKUP_TIME * 0.6)
		_check("it is being picked up", helper.action_name == "being picked up")
		if stunned:
			_cat.stun(0.5)
		else:
			_cat.go_blind(0.5)
		await _frames(2)
		_check("%s while it picks one up: that one gets away" % ("stunned" if stunned else "blinded"),
			helper.health == Rules.Health.INJURED and helper.carried_by == null and _cat.carrying == null and helper.posture == Rules.Posture.STAND)
		await _seconds(1.0)

	# A mouse with a light saves it by itself.
	mouse_input.bot_level = BotSkill.Level.HARD
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	_give(Rules.Item.FLASHLIGHT, Rules.Quality.EPIC)
	helper.dev_reset(Rules.Health.HEALTHY, true)
	await _carry_helper(helper, open)
	_mouse.position = open + Vector2(6, 0) * Rules.CELL_SIZE
	cat_input.aim = Vector2.RIGHT
	_wake(_mouse)
	for k in 360:
		await get_tree().physics_frame
		if _cat.carrying == null:
			break
	_check("a flashlight saves it (%s)" % mouse_input.mouse_brain.reason, _cat.carrying == null and helper.health == Rules.Health.INJURED)
	_put_to_sleep(_mouse)
	_give(Rules.Item.NONE)

	# And a pallet on the cat's way, pulled down in time.
	var saved := false
	var tried := false
	for pallet: Dictionary in _objects.pallets:
		var along: Vector2 = pallet["across"]
		if MapGenerator.level_at(NavGrid.cell_of(pallet["center"]))["level"] != 0 or not nav.clear_line(pallet["center"] - along * 112.0, pallet["center"] + along * 48.0):
			continue
		tried = true
		await _seconds(1.0)
		_cat._stun_left = 0.0
		helper.dev_reset(Rules.Health.HEALTHY, true)
		await _carry_helper(helper, pallet["center"] - along * 112.0)
		_mouse.position = pallet["center"] + along * 1.2 * Rules.CELL_SIZE
		var brain := _wake(_mouse)
		brain._goal = {"kind": "pallet save", "key": "pallet save %d" % helper.peer_id, "target": helper.peer_id, "spot": _mouse.position,
			"pallet": _objects.pallets.find(pallet)}
		brain._decide_left = 10.0
		for k in 200:
			cat_input.direction = along
			cat_input.aim = along
			await get_tree().physics_frame
			if _cat.carrying == null:
				break
		saved = _cat.carrying == null
		cat_input.direction = Vector2.ZERO
		_put_to_sleep(_mouse)
		break
	_check("a pallet saves it", saved or not tried)
	helper.position = Vector2.ONE * 3.0 * Rules.CELL_SIZE


## The cat stands at `at` with `helper` on its shoulder.
func _carry_helper(helper: PlayerCharacter, at: Vector2) -> void:
	_cat.position = at
	_cat._hit_cooldown = 0.0
	helper.dev_reset(Rules.Health.DYING, true)
	helper.position = at
	_cat.pick_up(helper)
	await _frames(2)


## What the bots make of their perks, their items, the things on the map and each other.
func _habits() -> void:
	var nav := NavGrid.of(_game._world_map)
	while not nav.mesh_ready():
		await get_tree().physics_frame
	_check("a habit for every perk and item", Perks.Perk.values().all(func(perk: int) -> bool: return BotHabits.PERKS.has(perk))
		and Rules.Item.values().all(func(item: int) -> bool: return BotHabits.ITEMS.has(item)))
	_game.control(_cat.peer_id)
	var corner := _far_corner(_mouse.position)
	await _saves_its_sprint()
	_cat.position = corner
	_cat.get_node("Input").direction = Vector2.ZERO
	await _gathers()
	await _opens_and_hides()
	await _scatters()
	await _lies_in_wait()


## `mouse` from now on by a new mind of its own.
func _wake(mouse: PlayerCharacter) -> MouseBrain:
	var input: PlayerInput = mouse.get_node("Input")
	input.mouse_brain = MouseBrain.new(mouse, input)
	input.mouse_brain._nature["whims"] = 1
	input.bot = true
	input.set_process(true)
	return input.mouse_brain


func _put_to_sleep(mouse: PlayerCharacter) -> void:
	var input: PlayerInput = mouse.get_node("Input")
	input.bot = false
	input.set_process(false)
	input.direction = Vector2.ZERO
	input.interact = false
	input.use_item = false
	mouse.dev_reset(Rules.Health.HEALTHY, true)


## Walks away from a cat, and bursts off right before it is within reach.
func _saves_its_sprint() -> void:
	var cat_input: PlayerInput = _cat.get_node("Input")
	_cat._hit_cooldown = 0.0
	for level: int in [BotSkill.Level.HARD, BotSkill.Level.NORMAL]:
		_mouse.dev_reset(Rules.Health.HEALTHY, true)
		_mouse.position = _open_strip(-14, 14)
		_cat.position = _mouse.position + Vector2.LEFT * 13.0 * Rules.CELL_SIZE
		_mouse.perk = Perks.Perk.SPRINT
		var brain := _wake(_mouse)
		brain.skill = BotSkill.TRAITS[level]
		var walked := 0
		var at := -1.0
		for frame in 240:
			cat_input.direction = _cat.position.direction_to(_mouse.position)
			cat_input.aim = cat_input.direction
			await get_tree().physics_frame
			if _mouse.perk_active:
				at = _cat.position.distance_to(_mouse.position) / Rules.CELL_SIZE
				break
			walked += 1 if _mouse.velocity.length() > Rules.CELL_SIZE and _mouse.velocity.length() <= Rules.MOUSE_WALK_SPEED * 1.05 * Rules.CELL_SIZE else 0
		_check("%s: walks for %d frames, bursts off with the cat %.1f cells behind" % [BotSkill.NAMES[level], walked, at], walked > 10 and at > 2.6 and at < 8.0)
		_put_to_sleep(_mouse)
	# With no cat about: a few steps are walked, a long way to a long job is run.
	cat_input.direction = Vector2.ZERO
	_cat.position = _far_corner(_mouse.position)
	var brain := _wake(_mouse)
	await _seconds(0.3)
	brain._goal = {"kind": "chest", "key": "x", "spot": _mouse.position + Vector2(8, 0) * Rules.CELL_SIZE}
	_check("a few steps: %s" % _runs(brain), not _runs(brain))
	brain._goal = {"kind": "repair", "key": "x", "left": 60.0, "spot": _mouse.position + Vector2(30, 0) * Rules.CELL_SIZE}
	_mouse.terror = 0.0
	brain._cat_time = -INF
	_check("a long way to a long job", _runs(brain))
	_mouse.terror = 0.4
	_check("but not with the cat about", not _runs(brain))
	brain._goal["kind"] = "unhook"
	_check("unless it is urgent", _runs(brain))
	_put_to_sleep(_mouse)
	_mouse.perk = Perks.Perk.NONE


func _runs(brain: MouseBrain) -> bool:
	brain._threat_since = -INF
	brain.me.perk_active = false
	brain.me.perk_rest = 0
	brain.input.run = true
	brain.input.direction = Vector2.RIGHT
	for habit in brain._habits():
		habit.finish(brain)
	return brain.input.run


## With Teamwork in the team they go to one generator, without it each to its own.
func _gathers() -> void:
	var helper := _spawn_helper_mouse()
	var firsts := {}
	for perk: Perks.Perk in [Perks.Perk.NONE, Perks.Perk.TEAMWORK]:
		MouseBrain.claims.clear()
		_objects.dev_reset("generators")
		var spots: Array = []
		for i in 2:
			spots.append(_objects.generator_spot(0, _objects.generators[0]["sides"][0]) + Vector2(0.0, 6.0 * i))
		for mouse: PlayerCharacter in [_mouse, helper]:
			mouse.dev_reset(Rules.Health.HEALTHY, true)
			mouse.perk = perk
			mouse.position = spots[0]
			_wake(mouse)
		for k in 50: # (until both have made up their minds)
			await _seconds(0.1)
			if k >= 19 and [_mouse, helper].all(func(mouse: PlayerCharacter) -> bool: return not mouse.get_node("Input").mouse_brain._goal.is_empty()):
				break
		firsts[perk] = [_mouse, helper].map(func(mouse: PlayerCharacter) -> String: return mouse.get_node("Input").mouse_brain._goal.get("key", ""))
		for mouse: PlayerCharacter in [_mouse, helper]:
			_put_to_sleep(mouse)
			mouse.perk = Perks.Perk.NONE
	var next := INF # (where the next one is far, two go to one as well)
	for i in range(1, _objects.generators.size()):
		if MapGenerator.level_at(NavGrid.cell_of(_objects.generators[i]["center"])) != MapGenerator.level_at(NavGrid.cell_of(_objects.generators[0]["center"])):
			continue
		next = minf(next, NavGrid.of(_game._world_map).way_length(_objects.generator_spot(0, _objects.generators[0]["sides"][0]),
			_objects.generator_spot(i, _objects.generators[i]["sides"][0]), false))
	_check("without Teamwork each its own: %s, the next %.0f cells away" % [firsts[Perks.Perk.NONE], next], firsts[Perks.Perk.NONE][0] != firsts[Perks.Perk.NONE][1] or next > 40.0)
	_check("with it the same: %s" % [firsts[Perks.Perk.TEAMWORK]], firsts[Perks.Perk.TEAMWORK][0] == firsts[Perks.Perk.TEAMWORK][1])
	helper.position = Vector2.ONE * 3.0 * Rules.CELL_SIZE


## A chest close by is opened and what is in it taken; a locker hides it from a cat that has lost it.
func _opens_and_hides() -> void:
	MouseBrain.claims.clear()
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	var chest: Dictionary = _objects.chests[0] # the one furthest from a generator (which would come first)
	var far := -1.0
	for one: Dictionary in _objects.chests:
		var away: float = _objects.generators.map(func(gen: Dictionary) -> float: return gen["center"].distance_to(one["center"])).min()
		if away > far and MapGenerator.level_at(NavGrid.cell_of(one["center"]))["level"] == 0: # (upstairs and below, far on the map is not far)
			far = away
			chest = one
	_mouse.position = MatchObjects.front_spot(chest)
	_cat.position = _far_corner(_mouse.position)
	_give(Rules.Item.NONE)
	var needed := _objects.required_generators
	_objects.required_generators = 0 # (nothing to repair: that would come first)
	var brain := _wake(_mouse)
	for k in 60:
		if k % 20 == 0 and k > 0 and not chest["opened"]: # (now and then one prefers a generator: another mind)
			_put_to_sleep(_mouse)
			_give(Rules.Item.NONE)
			_mouse.position = MatchObjects.front_spot(chest)
			brain = _wake(_mouse)
		await _seconds(0.1)
		if chest["opened"]:
			_objects.required_generators = needed # (else a toolbox in there is worth nothing)
		await _seconds(0.4)
		if _mouse.item != Rules.Item.NONE and chest["opened"]:
			break
	_check("opened a chest and took a %s (%s, %.1f cells off, %s)" % [Rules.item_name(_mouse.item), brain.reason, _mouse.position.distance_to(MatchObjects.front_spot(chest)) / Rules.CELL_SIZE, chest["opened"]], chest["opened"]
		and (_mouse.item != Rules.Item.NONE or brain._goal.get("kind", "") != "chest"))
	_objects.required_generators = needed
	var hurt := BotHabits.for_item(Rules.Item.MEDKIT).worth(brain)
	_mouse.health = Rules.Health.INJURED
	_check("a medkit is worth more to the hurt", BotHabits.for_item(Rules.Item.MEDKIT).worth(brain) > hurt)
	_put_to_sleep(_mouse)
	var locker: Dictionary = _objects.lockers[0]
	_mouse.position = MatchObjects.front_spot(locker)
	_cat.position = _far_corner(_mouse.position) # (the real one out of sight: it runs from the one it is told of below)
	brain = _wake(_mouse)
	for k in 240: # (getting in takes 80 of them)
		brain._cat = _cat
		brain._cat_at = _mouse.position + Vector2(15, 0) * Rules.CELL_SIZE
		brain._cat_time = brain._clock - 1.0
		brain._threat_since = brain._clock # (else it rolls anew when the threat begins, and may run)
		brain._hide_roll = 0.0
		brain._hide_roll_until = INF
		await _frames(1)
		if _mouse.locker_index >= 0:
			break
	_check("into a locker while the cat does not see it (%s, %s, threatened %s, chase %s, cat %.1f, near %d)" % [brain.reason, _mouse.action_name, brain._threatened(), _mouse.in_chase,
		brain._cat_distance(), _objects.locker_near(_mouse.position)], _mouse.locker_index >= 0)
	await _seconds(3.0)
	_put_to_sleep(_mouse)


## In the open with a cat coming: where a teammate runs already, the mouse does not. (How much a
## heap of them scatters in a whole match differs too much from one to the next to check.)
func _scatters() -> void:
	var chase_map := ChaseMap.of(_game._world_map, _objects)
	var room := _widest_place()
	var turned := 0
	var tried := 0
	for k in 48: # (in many a place there is only one good way)
		var here := _some_place(k)
		var mine := chase_map.starts(here, Rules.Role.MOUSE)
		var theirs := chase_map.starts(here + Vector2.from_angle(TAU * k / 8.0) * 12.0 * Rules.CELL_SIZE, Rules.Role.CAT)
		if mine.is_empty() or theirs.is_empty():
			continue
		var alone := chase_map.escape(mine, theirs, 3.5, 12)
		tried += 1
		var way := here.direction_to(chase_map.spots[alone[1]])
		var together := chase_map.escape(mine, theirs, 3.5, 12, [0.0], -1, [[way, 1.5], [way, 1.5]])
		turned += 1 if way.dot(here.direction_to(chase_map.spots[together[1]])) < 0.8 else 0
	_check("another way than the others: %d of %d times" % [turned, tried], tried > 20 and turned >= tried * 0.2)
	var helper: PlayerCharacter = _characters.get_node("3")
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	_mouse.position = room
	helper.position = room + Vector2(3, 0) * Rules.CELL_SIZE
	var brain := _wake(_mouse)
	_check("it heeds who is close by", brain._crowd().any(func(other: Array) -> bool: return other[0].dot(Vector2.RIGHT) > 0.95))
	_put_to_sleep(_mouse)


## An open cell of the ground floor, always the same for `k`.
func _some_place(k: int) -> Vector2:
	var nav := NavGrid.of(_game._world_map)
	var rng := RandomNumberGenerator.new()
	rng.seed = k + 1
	for attempt in 50:
		var cell := Vector2i(rng.randi_range(10, MapGenerator.ground_size.x - 11), rng.randi_range(10, MapGenerator.ground_size.y - 11))
		if nav.is_open(cell):
			return NavGrid.center_of(cell)
	return _mouse.position


## The spot with the most room around it on the ground floor.
func _widest_place() -> Vector2:
	var nav := NavGrid.of(_game._world_map)
	var best := Vector2.ZERO
	var most := -1.0
	for y in range(12, MapGenerator.ground_size.y - 12, 3):
		for x in range(12, MapGenerator.ground_size.x - 12, 3):
			var at := NavGrid.center_of(Vector2i(x, y))
			var open := 0.0
			for k in 16:
				for far: float in [4.0, 8.0, 12.0]:
					open += 1.0 if nav.clear_line(at, at + Vector2.from_angle(TAU * k / 16.0) * far * Rules.CELL_SIZE) else 0.0
			if open > most:
				most = open
				best = at
	return best


## A cat with Insidious stands still near a generator that somebody has begun.
func _lies_in_wait() -> void:
	var input: PlayerInput = _cat.get_node("Input")
	_objects.dev_reset("generators")
	_game.control(_mouse.peer_id)
	for mouse: PlayerCharacter in [_mouse, _characters.get_node("3")]:
		mouse.position = _far_corner(_objects.generators[0]["center"])
	_cat.perk = Perks.Perk.INSIDIOUS
	_cat.position = _objects.generator_spot(0, _objects.generators[0]["sides"][0])
	input.cat_brain = CatBrain.new(_cat, input)
	input.cat_brain._progress[0] = 0.4
	input.bot = true
	input.set_process(true)
	_objects.generators[0]["progress"] = 0.4
	_objects.generators[0]["regressing"] = true # (kicked already)
	var hidden := false
	var did := {}
	for k in 90:
		await _seconds(0.2)
		did[input.cat_brain.reason] = true
		hidden = hidden or _cat.is_undetectable() and input.cat_brain.reason == "lie in wait"
	_check("the cat lies in wait by a generator, unnoticed (%s)" % [did.keys()], hidden)


## An open spot far from `point`.
func _far_corner(point: Vector2) -> Vector2:
	var nav := NavGrid.of(_game._world_map)
	var best := point
	for y in range(3, MapGenerator.ground_size.y, 5):
		for x in range(3, MapGenerator.ground_size.x, 5):
			var at := NavGrid.center_of(Vector2i(x, y))
			if nav.is_open(Vector2i(x, y)) and at.distance_to(point) > best.distance_to(point):
				best = at
	return best


## Chases between two bots, one after the other, to measure how good they are: how long
## a mouse stays on its feet. --rounds=N --first=N (the number of the first round, which
## decides where they start) --cat-level=hard --mouse-level=hard --limit=SECONDS --trace.
## Run it with --fixed-fps 60: as fast as the machine can, and the same as in play.
func _duel() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	var limit := String(options.get("limit", "60")).to_float()
	var first := String(options.get("first", "0")).to_int()
	var times: Array[float] = []
	var enough := Time.get_ticks_msec() + int(String(options.get("seconds", "600")).to_float() * 1000.0)
	for k in String(options.get("rounds", "6")).to_int():
		if Time.get_ticks_msec() > enough:
			break
		if k > 0:
			_game.reset_objects("pallets")
			_game.reset_objects("tracks")
			for character: PlayerCharacter in [_cat, _mouse]:
				_game.reset_character(character.peer_id)
				character.get_node("Input").mouse_brain = null
				character.get_node("Input").cat_brain = null
			await _seconds(0.3)
		var nav := NavGrid.of(_game._world_map)
		while not nav.mesh_ready():
			await get_tree().physics_frame
		seed(first + k)
		var rng := RandomNumberGenerator.new()
		rng.seed = first + k
		var start: Vector2i = MapGenerator.pick_spawn_cells(_game._grid, 1, rng, 0.0)[0]
		_mouse.position = NavGrid.center_of(start)
		_cat.position = NavGrid.center_of(_game._cell_near(start, rng))
		_cat._hit_cooldown = 0.0
		_cat.get_node("Input").aim = _cat.position.direction_to(_mouse.position)
		for character: PlayerCharacter in [_cat, _mouse]:
			var input: PlayerInput = character.get_node("Input")
			input.bot_level = BotSkill.by_name(options.get("cat-level" if character == _cat else "mouse-level", "easy")) as BotSkill.Level
			if character == _cat:
				input.cat_brain = CatBrain.new(_cat, input)
				input.cat_brain.skill = BotSkill.traits(input.bot_level, Rules.Role.CAT)
				input.cat_brain.keeps_at_it = true
			input.bot = true
			input.set_process(true)
		_game.control(_cat.peer_id)
		_game.set_fog(false) # (nobody watches, and most of a frame goes into drawing)
		for drawn: String in ["HUD", "WorldMap", "ObjectHighlights", "FogOfWar", "WorldMarkers"]:
			_game.get_node(drawn).visible = false
		var time := 0.0
		var too_fast := 0.0 # (nobody moves faster than the rules allow)
		var last_at := {_cat: _cat.position, _mouse: _mouse.position}
		var allowed_before := {_cat: INF, _mouse: INF}
		var stood := {}
		var hit_at := -1.0
		var tally := {"vaults": 0, "stuns": 0, "swings": 0, "drops": 0}
		var before := {}
		var frame := 0
		var began := Time.get_ticks_usec()
		var work := 0.0
		var steps := 0.0
		while time < limit and _mouse.health in [Rules.Health.HEALTHY, Rules.Health.INJURED]:
			await get_tree().physics_frame
			time += get_physics_process_delta_time()
			frame += 1
			work += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			steps += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			for character: PlayerCharacter in last_at:
				var went := character.position.distance_to(last_at[character]) / Rules.CELL_SIZE / get_physics_process_delta_time()
				last_at[character] = character.position
				var allowed := Rules.CAT_SPEED * Rules.LUNGE_SPEED if character.attacking else character.current_speed()
				if character.posture == Rules.Posture.STAND and stood.get(character, false) and went < 60.0: # (not vaulting, nor put somewhere)
					too_fast = maxf(too_fast, went - maxf(allowed, allowed_before[character]))
					var of := "cat" if character == _cat else "mouse"
					if not character.attacking:
						_speeds[of] = _speeds.get(of, []) + [went] if frame % 10 == 0 else _speeds.get(of, [])
				allowed_before[character] = allowed
				stood[character] = character.posture == Rules.Posture.STAND
			if hit_at < 0.0 and _mouse.health == Rules.Health.INJURED:
				hit_at = time
			var now := {"vaults": _mouse.posture == Rules.Posture.VAULT, "stuns": _cat.posture == Rules.Posture.STUNNED,
				"swings": _cat.attacking, "drops": _mouse.action_name == "drop pallet"}
			for deed: String in now:
				if now[deed] and not before.get(deed, false):
					tally[deed] += 1
			before = now
			if options.has("trace") and frame % 12 == 0:
				var cat_mind: CatBrain = _cat.get_node("Input").cat_brain
				var mouse_mind: MouseBrain = _mouse.get_node("Input").mouse_brain
				print("  %5.1f cat %s %s | mouse %s %s | %.1f apart" % [time, (_cat.position / 16.0).round(), cat_mind.reason if cat_mind else "",
					(_mouse.position / 16.0).round(), mouse_mind.reason if mouse_mind else "", _cat.position.distance_to(_mouse.position) / 16.0])
		if options.has("trace"):
			print("frames %d, %.2f ms a frame, process %.2f, physics %.2f" % [frame, (Time.get_ticks_usec() - began) / 1000.0 / frame,
				work / frame, steps / frame])
		times.append(time)
		print("DUEL %d %.1f %.1f %s" % [first + k, time, hit_at, tally])
		for of: String in _speeds:
			_speeds[of].sort()
			print("  %s speed: median %.2f, fastest %.2f" % [of, _speeds[of][_speeds[of].size() / 2], _speeds[of][-1]])
		_check("nobody faster than the rules allow (%.2f cells a second over)" % too_fast, too_fast < 1.5)
	times.sort()
	_check("chases played: %d, median %.1f s" % [times.size(), times[times.size() / 2]], not times.is_empty())


# --- Animations --------------------------------------------------------------------------

## Every action has its sheet, and the cat's body and head turn apart. With --shot=PATH
## a picture of each pose of both.
func _poses() -> void:
	for mouse_action: String in PlayerCharacter.MOUSE_ACTIONS:
		_mouse.action_name = mouse_action
		var sheet := _mouse._animation()
		_check("mouse, %s: %s" % [mouse_action, sheet], SpriteBank.character("mouse", sheet) != null)
	for cat_action: String in PlayerCharacter.CAT_ACTIONS:
		_cat.action_name = cat_action
		var sheet := _cat._animation()
		_check("cat, %s: %s" % [cat_action, sheet], SpriteBank.character("cat", sheet) != null)
	for sheet: String in ["hang", "struggle", "hang_bad", "hook_death", "hook_dead", "impaled", "carried", "vault_slow", "stagger"]:
		_check("mouse sheet %s" % sheet, SpriteBank.character("mouse", sheet) != null)
	var bloodless := [] # every drawing off the hook has its blood, of the same size
	for file in ResourceLoader.list_directory("res://assets/sprites/characters/"):
		if file.begins_with("mouse_") and file.ends_with(".png") and file.trim_prefix("mouse_").trim_suffix(".png") not in ["hang", "struggle", "hang_bad", "hook_death", "hook_dead", "impaled"]:
			for folder in ["blood1/", "blood2/"]:
				var blood := SpriteBank.texture("characters/" + folder + file)
				if blood == null or blood.get_size() != SpriteBank.texture("characters/" + file).get_size():
					bloodless.append(folder + file)
	_check("blood for every pose, missing: %s" % [bloodless], bloodless.is_empty())
	_mouse.action_name = ""
	_cat.action_name = ""
	for table: Array in [["mouse", ActionMotion.MOUSE], ["cat", ActionMotion.CAT]]: # every phase has its frames
		var missing: Array = []
		for action: String in table[1]:
			for k in 101:
				var pose := ActionMotion.pose(table[0] == "cat", action, k / 100.0)
				var drawn := SpriteBank.character(table[0], pose["sheet"])
				if drawn == null or pose["frame"] < 0 or pose["frame"] >= drawn.get_width() * 8 / drawn.get_height():
					missing.append([action, k, pose])
		_check("the %s's poses in motion: %d actions, missing %s" % [table[0], table[1].size(), missing.slice(0, 2)], missing.is_empty())
	var spot := _mouse.position
	for attempt in 500: # open ground all around: it walks a few cells
		var cell := Vector2i(randi_range(6, 73), randi_range(6, 73))
		if range(-4, 5).all(func(y: int) -> bool: return range(-4, 5).all(func(x: int) -> bool:
			return MapGenerator.is_free(_game._grid, cell + Vector2i(x, y)))):
			spot = NavGrid.center_of(cell)
			break
	_cat.position = spot
	_mouse.position = spot + Vector2(0, 28)
	_game.control(_cat.peer_id)
	_cat._fit_camera()
	var input: PlayerInput = _cat.get_node("Input")
	input.aim = Vector2.RIGHT
	input.direction = Vector2.UP
	await _seconds(0.35)
	_check("walking up it looks right (body %s, head %s)" % [_cat._body_way.round(), _cat.facing.round()],
		_cat._body_way.y < -0.9 and _cat.facing.x > 0.9)
	await _hud_shot("sideways")
	input.direction = Vector2.LEFT
	await _seconds(0.35)
	_check("backing off its body goes backward", _cat._body_way.x > 0.9)
	input.direction = Vector2.ZERO
	input.aim = Vector2.LEFT
	await _seconds(0.6)
	_check("standing the body follows the head", _cat._body_way.x < -0.9)
	_cat.pick_up(_mouse)
	await _seconds(0.3)
	_check("a carried mouse faces with the cat", _mouse._animation() == "carried" and _mouse.facing.x < -0.9)
	await _hud_shot("carried")
	_cat.stun(3.0)
	await _seconds(0.2)
	_check("stunned", _cat._animation() == "dazed")
	await _hud_shot("stunned")


## Every action with moving parts, from its start to its end: the doors, lids and pallets
## move with it and are where they belong after it, the bodies go where the action takes
## them. With --shot=PATH a strip of pictures of each.
func _motions() -> void:
	var motion: ObjectMotion = _game.get_node("ObjectMotion")
	var world: WorldMap = _game._world_map
	var away := _far_corner(_mouse.position)
	_game.set_fog("--fog" in OS.get_cmdline_user_args())
	if _objects.lockers.is_empty() or _objects.chests.is_empty():
		_check("the map has lockers and chests", false)
		return
	var locker := 0
	var center := MatchObjects.thing_center(_objects.lockers[locker])
	var front := MatchObjects.front_spot(_objects.lockers[locker])
	_game.control(_mouse.peer_id)
	_cat.position = away
	_mouse.position = front
	await _frames(3)
	# In and out, slowly and in a hurry.
	var peeked := [false]
	_press(_mouse)
	var seen := await _film("hide", _mouse, center, Rules.LOCKER_ENTER_TIME, func() -> float: return motion.door_open(locker))
	_check("hiding: the doors opened wide (%.2f) and are shut again (%.2f)" % [seen[0], motion.door_open(locker)], seen[0] > 0.95 and motion.door_open(locker) <= 0.0)
	_check("it is inside, looking out", _mouse.posture == Rules.Posture.HIDING and _mouse.position.distance_to(center) < 1.0
		and _mouse.facing.dot(center.direction_to(front)) > 0.9)
	_press(_mouse)
	seen = await _film("leave", _mouse, center, Rules.LOCKER_EXIT_TIME, func() -> float:
		if _mouse._pose.get("sheet", "") == "peek" and motion.doors_open(locker).x > 0.3 and motion.doors_open(locker).y <= 0.0:
			peeked[0] = true
		return motion.door_open(locker), 16)
	_check("it peeped out by one door first", peeked[0])
	_check("leaving: it shut the doors behind it (%.2f, %.2f)" % [seen[0], motion.door_open(locker)], seen[0] > 0.95 and motion.door_open(locker) <= 0.0)
	_check("it stands before them", _mouse.position.distance_to(front) < 1.0 and _mouse.locker_index < 0)
	_mouse.get_node("Input").run = true # (as a player does: the key held, Space pressed)
	_press(_mouse)
	seen = await _film("rush_in", _mouse, center, Rules.LOCKER_RUSH_TIME + 0.3, func() -> float: return motion.door_open(locker))
	_check("rushed in", _mouse.posture == Rules.Posture.HIDING and seen[0] > 0.9)
	_check("and the doors slammed after it", motion.door_open(locker) <= 0.0)
	_press(_mouse)
	await _seconds(Rules.LOCKER_RUSH_TIME)
	_check("rushed out: the doors are left open", motion.door_open(locker) > 0.5)
	await _seconds(0.4)
	_check("and slam behind it", motion.door_open(locker) <= 0.0)
	_mouse.position = front
	_press(_mouse)
	await _seconds(Rules.LOCKER_RUSH_TIME + 0.2)
	_press(_mouse)
	await _film("rush_out", _mouse, center, Rules.LOCKER_RUSH_TIME + 0.3, func() -> float: return motion.door_open(locker))
	_mouse.get_node("Input").run = false
	# Hit halfway in: it is out again, and the doors fall shut.
	_mouse.position = front
	await _frames(2)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME * 0.5)
	_check("halfway in it can be hit", _mouse.can_be_hit() and _mouse.position.distance_to(front) > 2.0)
	_mouse.take_hit()
	_check("a hit has it out again", _mouse.position.distance_to(front) < 1.0 and _mouse.action_name == "")
	await _seconds(0.6)
	_check("nobody in it, the doors shut", _objects.lockers[locker]["occupant"] == 0 and motion.door_open(locker) <= 0.0)
	_mouse.dev_reset(Rules.Health.HEALTHY)
	# The cat: an empty one, then the mouse in it.
	_mouse.position = away
	_cat.position = front
	await _frames(3)
	_press(_cat)
	seen = await _film("look_in", _cat, center, Rules.LOCKER_SEARCH_TIME, func() -> float: return motion.door_open(locker))
	_check("the cat looked in and shut the doors", seen[0] > 0.95 and motion.door_open(locker) <= 0.0 and _cat.carrying == null)
	_cat.position = away
	await _frames(2) # (else the two bump into each other)
	_mouse.position = front
	await _frames(3)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_cat.position = front
	await _frames(3)
	_press(_cat)
	await _seconds(Rules.LOCKER_SEARCH_TIME * ActionMotion.DOORS_OPEN + 0.1)
	_check("found: the cat pulls it out (%s, %s)" % [_cat.action_name, _mouse.action_name],
		_cat.action_name == "grab from locker" and _mouse.action_name == "being pulled out" and _mouse.carried_by == null)
	await _seconds(Rules.LOCKER_GRAB_TIME + 0.7)
	_check("over its shoulder, the doors shut", _mouse.carried_by == _cat and _objects.lockers[locker]["occupant"] == 0
		and motion.door_open(locker) <= 0.0)
	_cat.release_carried()
	_mouse.dev_reset(Rules.Health.HEALTHY)
	_cat.position = away
	await _frames(2) # (else the two bump into each other)
	_mouse.position = front
	await _frames(3)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_cat.position = front
	await _frames(3)
	_press(_cat)
	await _film("grab", _cat, center, Rules.LOCKER_SEARCH_TIME * ActionMotion.DOORS_OPEN + Rules.LOCKER_GRAB_TIME, func() -> float: return 0.0, 16)
	# Hooked, then taken down, then picked up from the ground.
	var hook := _objects.hook_spot(0)
	_cat.position = hook
	await _frames(3)
	_press(_cat)
	await _film("hook", _cat, hook, Rules.HOOK_TIME + 0.2, func() -> float: return 0.0)
	var in_its_back := _mouse.position + _mouse._shift + _mouse.facing * 4.6 # (HOOK_AT in motion_sprites.py)
	var from_post := in_its_back.distance_to(_objects.hooks[0]["center"])
	_check("hooked: the arm ends in its back (%.1f pixels from the post)" % from_post, _mouse.health == Rules.Health.HOOKED and from_post > 4.0 and from_post < 9.0)
	_mouse.unhook(_mouse.position)
	_objects.set_hook(0, 0)
	_mouse.dev_reset(Rules.Health.DYING, true)
	var open := _open_square(4)
	_mouse.position = open
	_cat.position = open + Vector2(18, 0)
	await _frames(3)
	_press(_cat)
	await _film("pick_up", _cat, open, Rules.PICKUP_TIME, func() -> float: return 0.0)
	_check("picked up", _mouse.carried_by == _cat and _mouse._size < 0.95)
	_cat.release_carried()
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	# A chest: its lid comes up at once and falls when it is left.
	_cat.position = away
	var chest: Dictionary = _objects.chests[0]
	_mouse.position = MatchObjects.front_spot(chest)
	_mouse.get_node("Input").interact = true
	await _seconds(0.6)
	_check("searching: the lid is up", motion.lid_open(0) > 0.95)
	_mouse.get_node("Input").interact = false
	await _seconds(0.7)
	_check("left alone it falls shut", motion.lid_open(0) <= 0.0)
	_mouse.get_node("Input").interact = true
	chest["progress"] = 0.93
	await _film("chest", _mouse, chest["center"], Rules.CHEST_TIME * 0.07 + 1.0, func() -> float: return 0.0)
	_mouse.get_node("Input").interact = false
	_check("searched: something lies on it", chest["opened"] and _game.get_node("GroundItems").items.values().any(func(entry: Dictionary) -> bool: return entry["on_chest"]) and not motion._lids.has(0))
	# A pallet tips over, cracks and breaks.
	var pallet: Dictionary = _objects.pallets[0]
	_mouse.position = pallet["center"] + pallet["across"] * 18.0
	await _frames(3)
	_press(_mouse)
	seen = await _film("drop", _mouse, pallet["center"], Rules.PALLET_DROP_TIME, func() -> float: return motion._falling.get(0, 0.0))
	_check("the pallet tipped over (%.2f) and lies" % seen[0], seen[0] > 0.7 and pallet["state"] == MatchObjects.PalletState.DOWN and motion._falling.is_empty())
	_mouse.position = away
	_cat.position = pallet["center"] + pallet["across"] * 18.0
	await _frames(3)
	_press(_cat)
	seen = await _film("break", _cat, pallet["center"], Rules.PALLET_BREAK_TIME + 0.3, func() -> float: return motion._cracks.get(0, 0))
	_check("cracked twice, then broken", seen[0] == 2.0 and pallet["state"] == MatchObjects.PalletState.BROKEN and motion._cracks.is_empty())
	# A kick jolts the generator.
	var generator: Dictionary = _objects.generators[0]
	_objects.add_generator_progress(0, 0.5)
	_cat.position = _objects.generator_spot(0, generator["sides"][0])
	await _frames(3)
	_press(_cat)
	seen = await _film("kick", _cat, generator["center"], Rules.GENERATOR_KICK_TIME, func() -> float: return float(motion._shakes.has("generator 0")))
	_check("the kick jolted the generator", seen[0] == 1.0)
	# The exit gate: the lever, a lamp for every third, the wings apart.
	_cat.position = away
	if not _objects.gates.is_empty():
		_objects.power_gates()
		var gate: Dictionary = _objects.gates[0]
		var switch := NavGrid.center_of(gate["switch"])
		_mouse.position = MatchObjects.side_spot(Rect2i(gate["switch"], Vector2i.ONE), _objects.open_sides(Rect2i(gate["switch"], Vector2i.ONE))[0])
		gate["progress"] = 0.9
		_mouse.get_node("Input").interact = true
		await _seconds(0.3)
		_check("the lever is down (%s)" % _mouse._animation(), motion._levers.has(0) and _mouse._animation() == "lever")
		await _film("gate", _mouse, switch, Rules.GATE_OPEN_TIME * 0.1 + 0.6, func() -> float: return 0.0)
		_mouse.get_node("Input").interact = false
		_check("open, its wings slid apart", gate["open"])
		await _seconds(ObjectMotion.GATE_TIME)
		_check("and gone in the walls", motion._gates.is_empty())
	# The hatch: the cat's paws bring the lid down; a mouse goes down it.
	if _objects.hatch_cell.x >= 0:
		var hatch := NavGrid.center_of(_objects.hatch_cell)
		var sides := _objects.open_sides(_objects.hatch_rect())
		_mouse.position = away
		_objects.set_hatch(MatchObjects.HatchState.OPEN)
		_cat.position = MatchObjects.side_spot(_objects.hatch_rect(), sides[0])
		await _frames(3)
		_press(_cat)
		seen = await _film("close_hatch", _cat, hatch, Rules.HATCH_CLOSE_TIME, func() -> float: return motion._hatch)
		_check("the lid came down", seen[0] > 0.9 and _objects.hatch_state == MatchObjects.HatchState.CLOSED and motion._hatch <= 0.0)
		_cat.position = away
		_objects.set_hatch(MatchObjects.HatchState.OPEN)
		_mouse.position = MatchObjects.side_spot(_objects.hatch_rect(), sides[0])
		await _frames(3)
		_press(_mouse)
		await _film("jump", _mouse, hatch, Rules.HATCH_JUMP_TIME, func() -> float: return 0.0)
		_check("down the hatch", _mouse.health == Rules.Health.ESCAPED and _mouse.position.distance_to(hatch) < 1.0)
	_mouse.dev_reset(Rules.Health.HEALTHY)
	await _film_vaults()
	await _film_cat()
	_check("nothing is left moving", motion._doors.is_empty() and motion._falling.is_empty() and world != null)


## The three vaults of a mouse over the same opening: the slow one silent, the others heard.
func _film_vaults() -> void:
	var board := get_tree().get_first_node_in_group(SoundBoard.GROUP) as SoundBoard
	var markers: WorldMarkers = _game._markers
	for vault: Dictionary in _objects.vaults:
		var across: Vector2 = vault["across"]
		var start: Vector2 = vault["center"] - across * 1.1 * Rules.CELL_SIZE
		if not _game._world_map.has_room(start) or not _game._world_map.has_room(vault["center"] + across * Rules.CELL_SIZE):
			continue
		var run := across * Rules.MOUSE_RUN_SPEED
		for kind: Array in [["slow", Rules.VAULT_TIME_SLOW, Vector2.ZERO, 0.0], ["medium", Rules.VAULT_TIME_MEDIUM, run, 0.0],
				["fast", Rules.VAULT_TIME_FAST, run, 99.0]]:
			_mouse.position = start
			await _seconds(0.3)
			markers._noises.clear()
			board._last_event = "" # (not the heartbeat, which may go on)
			_mouse._momentum = kind[2]
			_mouse._run_up = kind[3]
			_mouse._run_direction = across if kind[3] > 0.0 else Vector2.ZERO
			_press(_mouse)
			var seen := await _film("vault_" + kind[0], _mouse, vault["center"], kind[1] + (0.0 if kind[0] == "slow" else 0.3),
				func() -> float: return _mouse.action_progress, 16 if kind[0] == "slow" else 12)
			_check("a %s vault over it (%s, %.2f)" % [kind[0], _mouse._last_vault, seen[0]], _mouse._last_vault.begins_with(kind[0])
				and (_mouse.position - vault["center"]).dot(across) > 10.0 and _mouse.posture == Rules.Posture.STAND)
			var loud: bool = kind[0] != "slow"
			_check("%s" % ("the cat is shown the noise, and it is heard" if loud else "without a sound"),
				(markers.noise_count() > 0) == loud and (board._last_event != "") == loud)
		return
	_check("an opening to vault", false)


## The cat's own moves: over a window, a swing that hits, one that misses, a lunge, and
## what a pallet on the head does to it.
func _film_cat() -> void:
	var input: PlayerInput = _cat.get_node("Input")
	for vault: Dictionary in _objects.vaults:
		var across: Vector2 = vault["across"]
		var start: Vector2 = vault["center"] - across * 1.1 * Rules.CELL_SIZE
		if not _game._world_map.has_room(start) or not _game._world_map.has_room(vault["center"] + across * Rules.CELL_SIZE):
			continue
		_mouse.position = _far_corner(start)
		_cat.position = start
		_cat.facing = across
		input.aim = across
		await _seconds(0.3)
		(_game._markers as WorldMarkers).clear()
		_press(_cat)
		await _film("cat_vault", _cat, vault["center"], Rules.VAULT_TIME_CAT, func() -> float: return _cat.action_progress, 16)
		_check("the cat goes over it", (_cat.position - vault["center"]).dot(across) > 10.0 and _cat.posture == Rules.Posture.STAND)
		break
	var spot := _open_strip(-2, 7)
	for kind: String in ["hit", "miss", "lunge"]:
		_mouse.health = Rules.Health.HEALTHY
		_cat.position = spot
		_mouse.position = spot + Vector2({"hit": 1.6, "miss": 5.5, "lunge": 4.5}[kind] * Rules.CELL_SIZE, 0)
		input.aim = Vector2.RIGHT
		_cat._hit_cooldown = 0.0
		await _seconds(0.2)
		input.attack_held = kind == "lunge"
		input.attack_presses += 1
		var before := _mouse.health
		await _film("cat_" + kind, _cat, spot + Vector2(20, 0), 0.9, func() -> float: return 0.0, 16)
		input.attack_held = false
		_check("cat, %s" % kind, (_mouse.health != before) == (kind != "miss") \
			and _cat.aftermath == (PlayerCharacter.Aftermath.NONE if kind == "miss" and _cat._hit_cooldown < 0.27 else \
			(PlayerCharacter.Aftermath.MISS if kind == "miss" else PlayerCharacter.Aftermath.HIT)))
		await _seconds(Rules.ATTACK_HIT_COOLDOWN)
		_check("and nothing of it is left", _cat.aftermath == PlayerCharacter.Aftermath.NONE and _cat._animation() == "walk")
	_cat.stun(Rules.PALLET_STUN_TIME)
	await _film("cat_dazed", _cat, _cat.position, Rules.PALLET_STUN_TIME, func() -> float: return 0.0, 16)
	_check("on its feet again after the stun", _cat._animation() == "walk")


## Waits `seconds` and a little for an action that has just begun; returns the highest of
## what `watch` gives meanwhile. With --shot=PATH also a strip of `count` pictures around
## `at` (--only=PART,PART: only of these).
func _film(part: String, who: PlayerCharacter, at: Vector2, seconds: float, watch: Callable, count := 12) -> Array:
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=").replace(".png", "_%s.png" % part)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only=") and not part in arg.trim_prefix("--only=").split(","):
			shot = ""
	var most := 0.0
	var gone := 0.0
	var total := seconds + 0.15
	if shot == "":
		while gone < total:
			gone += await _seconds(0.02)
			most = maxf(most, watch.call())
		return [most]
	_game.control(who.peer_id)
	_game.set_zoom(4.0)
	who._fit_camera() # (it may be on another floor now)
	var normal := Engine.time_scale
	Engine.time_scale = 0.25
	var side := 260
	_game.get_node("HUD").visible = false
	var strip := Image.create(side * 8, side * ceili(count / 8.0), false, Image.FORMAT_RGB8)
	var taken := 0
	while gone < total:
		gone += get_process_delta_time()
		await RenderingServer.frame_post_draw
		most = maxf(most, watch.call())
		if taken < count and gone >= total * (taken + 0.5) / count:
			var picture := get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var scale := picture.get_width() / get_viewport().get_visible_rect().size.x # (the window may be stretched)
			var middle := Vector2i(get_viewport().get_canvas_transform() * at * scale)
			strip.blit_rect(picture, Rect2i(middle - Vector2i.ONE * side / 2, Vector2i.ONE * side), Vector2i(taken % 8, taken / 8) * side)
			taken += 1
		await get_tree().process_frame
	strip.save_png(shot)
	_game.get_node("HUD").visible = true
	Engine.time_scale = normal
	return [most]


## A styled outdoor map: its own look, some of it under a roof, little details that are only for
## show; and one gets everywhere. With --shot=PATH pictures of each kind of detail.
func _styles() -> void:
	var world: WorldMap = _game._world_map
	var life: MapLife = _game.get_node("MapLife")
	_check("%s: a style of its own" % MapGenerator.layout_name, StyleTheme.STYLES.has(MapGenerator.style) and MapGenerator.building == "")
	for kind: int in [WallKind.BRICK, WallKind.ROCK, WallKind.SHED, WallKind.FURNITURE] if not StyleTheme.STYLES[MapGenerator.style].has("theme") else [WallKind.WHEAT]:
		_check("%s has a picture of its own" % WallKind.name_of(kind), SpriteBank.fill(kind) != SpriteBank.texture("fills/%s.png" % WallKind.name_of(kind).replace(" ", "_")))
	var roofed := 0
	for y in MapGenerator.ground_size.y:
		for x in MapGenerator.ground_size.x:
			roofed += 1 if world.is_indoor(Vector2i(x, y)) else 0
	_check("a part of it is indoors (%d cells)" % roofed, roofed > 200)
	await _life_checks(life)
	var nav := NavGrid.of(world)
	var far: Array = []
	for thing: Dictionary in _objects.generators + _objects.gates:
		var cell: Vector2i = thing["rect"].position if thing.has("rect") else thing["cells"][0]
		if nav.path(_mouse.position, NavGrid.center_of(nav.nearest_open(cell, nav.grid_for(true))), true).is_empty():
			far.append(cell)
	_check("a cat gets to every generator and gate %s" % [far], far.is_empty())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await _picture_life(life, arg.trim_prefix("--shot="))


## What MapLife puts on a map is only for show, the same every time, and enough of it.
func _life_checks(life: MapLife) -> void:
	var kinds := {}
	for thing in life.things:
		var kind: String = MapLife.Kind.keys()[thing.kind]
		kinds[kind] = kinds.get(kind, 0) + 1
	print("%d little things: %s" % [life.things.size(), kinds])
	_check("it has little things of its own", life.things.size() >= 10 and kinds.size() >= 2)
	var fires := life.things.filter(func(thing: MapLife.Thing) -> bool: return thing.sort == "torch" or thing.kind == MapLife.Kind.HEARTH and MapGenerator.look() == "outdoor/forest")
	_check("%d flames, each in what it burns in" % fires.size(), fires.all(func(thing: MapLife.Thing) -> bool: return thing.under >= 0)) # (or its own thing hides it)
	var again := MapLife.find(life.world)
	_check("the same ones every time", again.size() == life.things.size() and range(again.size()).all(func(k: int) -> bool:
		return again[k].kind == life.things[k].kind and again[k].at == life.things[k].at))
	_check("without bodies", life.find_children("*", "CollisionObject2D", true, false).is_empty())
	var ambience := life.ambience
	ambience._gust = Ambience.GUST_TIME
	await _seconds(0.6)
	_check("few sounds at a time (%d)" % ambience.voices, ambience.voices <= Ambience.VOICES)


## A strip of six pictures of one of each kind, in a gust.
func _picture_life(life: MapLife, path: String) -> void:
	_game.set_fog(false)
	var camera := Camera2D.new()
	camera.zoom = Vector2.ONE * 3.0
	_game.add_child(camera)
	camera.make_current()
	_characters_hidden(true)
	_game.get_node("HUD").visible = false
	var side := 280
	var rows: Array[Image] = []
	for kind: int in MapLife.Kind.values():
		var alike := life.things.filter(func(thing: MapLife.Thing) -> bool: return thing.kind == kind)
		if alike.is_empty():
			continue
		var one: MapLife.Thing = alike[alike.size() / 2]
		camera.position = one.at
		one.next = 1.0
		life.ambience._gust = Ambience.GUST_TIME
		await _seconds(0.7)
		var strip := Image.create(side * 6, side, false, Image.FORMAT_RGB8)
		for k in 6:
			await _seconds(0.2)
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			strip.blit_rect(picture, Rect2i(picture.get_size() / 2 - Vector2i.ONE * side / 2, Vector2i.ONE * side), Vector2i(k * side, 0))
		print("row %d: %s" % [rows.size(), MapLife.Kind.keys()[kind]])
		rows.append(strip)
	var all := Image.create(side * 6, side * rows.size(), false, Image.FORMAT_RGB8)
	for k in rows.size():
		all.blit_rect(rows[k], Rect2i(Vector2i.ZERO, rows[k].get_size()), Vector2i(0, k * side))
	all.save_png(path)
	camera.queue_free()


## Off an upper floor: one sees the fall, the floor passing by, and comes down with the camera
## where it belongs. With --shot=OUT.png a strip of pictures.
func _plunge() -> void:
	var world: WorldMap = _game._world_map
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	_game.set_fog(true)
	var edges: Array = []
	for level: Dictionary in MapGenerator.levels:
		if level["level"] != 1:
			continue
		for cell in MapPieces.rect_cells((level["area"] as Rect2i).grow(-3)):
			for way in MapCanvas.DIRECTIONS:
				if edges.size() < 200 and world.is_open_floor(cell) and world.is_open_floor(cell - way) and world.is_open_floor(cell - way * 2) \
						and world.kind_at(cell + way) == WallKind.AIR and world.kind_at(cell + way * 2) == WallKind.AIR:
					edges.append([cell, way])
	_check("%d edges to step off" % edges.size(), not edges.is_empty())
	for character: PlayerCharacter in [_mouse, _cat]:
		var edge: Array = edges[edges.size() / 2]
		var other := _cat if character == _mouse else _mouse
		_game.control(character.peer_id)
		character.position = NavGrid.center_of(edge[0] - edge[1])
		other.position = NavGrid.center_of(edge[0] - edge[1] * 2) if shot != "" else Vector2.ONE * 40.0
		character._fit_camera()
		character.facing = Vector2(edge[1])
		await _seconds(0.8)
		var input: PlayerInput = character.get_node("Input")
		input.aim = Vector2(edge[1])
		input.direction = Vector2(edge[1])
		var waited := 0
		while not character.is_falling() and waited < 200:
			waited += 1
			await get_tree().process_frame
		input.direction = Vector2.ZERO
		await _frames(1)
		var windows := _game.get_children().filter(func(node: Node) -> bool: return node is LevelWindow and node._falls)
		var who := "cat" if character == _cat else "mouse"
		_check("the %s falls, and the floor passes by" % who, character.is_falling() and windows.size() == 1)
		var before := character.fallen()
		var steady := true
		var hittable := false
		var strip: Array[Image] = []
		while character.is_falling() or character.since_impact() < 0.3:
			steady = steady and character.fallen() >= before
			before = character.fallen()
			hittable = hittable or character.action_name == "fall" and character.can_be_hit()
			if shot != "" and strip.size() < 12:
				await RenderingServer.frame_post_draw
				var picture := get_viewport().get_texture().get_image()
				picture.convert(Image.FORMAT_RGB8)
				strip.append(picture)
				await _seconds(0.05)
			else:
				await get_tree().process_frame
		_check("faster and faster, out of everybody's reach", steady and not hittable)
		await _seconds(0.3)
		_check("then the camera is where it belongs", character._camera.offset == Vector2.ZERO and _game.get_children().all(func(node: Node) -> bool: return not node is LevelWindow or not node._falls))
		await _seconds(1.0)
		_check("and it walks on", character.action_name == "" and MapGenerator.level_at(NavGrid.cell_of(character.position))["level"] == 0)
		if shot != "":
			for k in strip.size():
				strip[k].save_png(shot.replace(".png", "_%s_%02d.png" % [who, k]))


## Lamps and fans under the ceiling, and signs, are over the heads of those in sight, and stay under the
## fog elsewhere. With --shot=OUT.png: OUT_lamp.png and so on, the mouse under each.
func _overhead() -> void:
	var life: MapLife = _game.get_node("MapLife")
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	_game.set_fog(true)
	_game.control(_mouse.peer_id)
	var places := {}
	for thing in life.things:
		var sort: String = "fan" if thing.kind == MapLife.Kind.FAN else thing.sort
		if thing.is_overhead() and not places.has(sort) and _game._world_map.is_open_floor(NavGrid.cell_of(thing.at)):
			places[sort] = thing
	for flat: Dictionary in MapGenerator.flats:
		if flat["look"].begins_with("sign_") and not places.has("sign"):
			places["sign"] = flat
	print("under %s" % [places.keys()])
	_check("there is something to walk under", not places.is_empty())
	for sort: String in places:
		var at: Vector2 = places[sort]["at"]
		_mouse.position = at + (Vector2(0, 7) if sort == "sign" else Vector2.ZERO)
		_cat.position = _mouse.position + Vector2(40, 0)
		await _seconds(0.7)
		var shown: bool = life._signs.has(places[sort]) and _game._fog.sees(at) if sort == "sign" else life._hangs_in_sight(places[sort])
		_check("a %s hangs over the mouse under it" % sort, shown and life._over.z_index > _mouse.z_index)
		if shot != "":
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			var middle := Vector2i(get_viewport().get_canvas_transform() * _mouse.position * Vector2(picture.get_size()) / get_viewport().get_visible_rect().size)
			picture.get_region(Rect2i(middle - Vector2i(160, 120), Vector2i(320, 240)).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))).save_png(shot.replace(".png", "_%s.png" % sort))
	var hidden := life.things.filter(func(thing: MapLife.Thing) -> bool: return thing.is_overhead() and not _game._fog.sees(thing.at) and thing.under < 0)
	_check("%d out of sight stay under the fog" % hidden.size(), hidden.all(func(thing: MapLife.Thing) -> bool: return not life._hangs_in_sight(thing)))


## An indoor map is a building through and through: its look, its floors, what one hears and
## what lives there; but for its yard, under the sky; and one gets everywhere.
func _indoor() -> void:
	var board: SoundBoard = _game.get_node("SoundBoard")
	var world: WorldMap = _game._world_map
	_check("%s: a building, an ordinary match on it" % MapGenerator.layout_name, IndoorTheme.BUILDINGS.has(MapGenerator.building) and not Network.is_chase())
	_check("its walls have a picture of their own", SpriteBank.fill(WallKind.BRICK) != SpriteBank.texture("fills/brick_wall.png"))
	var grounds := {}
	var outdoors := 0
	var roofed := 0
	for y in MapGenerator.ground_size.y:
		for x in MapGenerator.ground_size.x:
			var cell := Vector2i(x, y)
			if world.is_open_floor(cell):
				outdoors += 0 if world.is_indoor(cell) else 1
				roofed += 1 if world.is_indoor(cell) else 0
				grounds[board.ground_at(NavGrid.center_of(cell))] = true
	_check("nearly everywhere indoors (%d cells of yard, %d not), steps on %s" % [outdoors, roofed, grounds.keys()],
		outdoors == 0 if MapGenerator.building in ["warehouse", "laboratory"] else outdoors > (150 if MapGenerator.building == "hospital" else 300) and outdoors < roofed / (2 if MapGenerator.building == "school" else 4)) # (the school has its court)
	await _life_checks(_game.get_node("MapLife"))
	var nav := NavGrid.of(world)
	var far: Array = []
	for thing: Dictionary in _objects.generators + _objects.gates:
		var cell: Vector2i = thing["rect"].position if thing.has("rect") else thing["cells"][0]
		if nav.path(_mouse.position, NavGrid.center_of(nav.nearest_open(cell, nav.grid_for(true))), true).is_empty():
			far.append(cell)
	_check("a cat gets to every generator and gate %s" % [far], far.is_empty())
	var birds := (_game.get_node("Ambience") as Ambience).critters.filter(func(critter: Critter) -> bool:
		return critter.kind in [Critter.Kind.BIRD, Critter.Kind.FROG] and world.is_indoor(NavGrid.cell_of(critter.home)))
	_check("nothing lives indoors that belongs outside %s" % [birds.map(func(critter: Critter) -> Array:
		return [Critter.Kind.keys()[critter.kind], NavGrid.cell_of(critter.home), world.is_indoor(NavGrid.cell_of(critter.home))])], birds.is_empty())


## The little things that live on the map: the same ones every time, no part of the game,
## and a bird only minds whom this peer sees. With --shot=PATH pictures of each kind.
func _ambience() -> void:
	var ambience: Ambience = _game.get_node("Ambience")
	var world: WorldMap = _game._world_map
	var kinds := {}
	for critter in ambience.critters:
		var kind: String = Critter.Kind.keys()[critter.kind]
		kinds[kind] = kinds.get(kind, 0) + 1
	print("%d live here: %s" % [ambience.critters.size(), kinds])
	_check("something lives here", ambience.critters.size() >= 12 and kinds.size() >= (4 if MapGenerator.building == "" else 2))
	_check("nothing lives in the cellars", ambience.critters.all(func(critter: Critter) -> bool:
		return critter.kind == Critter.Kind.DRIP or MapGenerator.level_at(NavGrid.cell_of(critter.home))["level"] >= 0))
	var again := Ambience.find(world)
	_check("the same ones every time", again.size() == ambience.critters.size() and range(again.size()).all(func(k: int) -> bool:
		return again[k].kind == ambience.critters[k].kind and again[k].home == ambience.critters[k].home))
	_check("none of it has a body", ambience.find_children("*", "CollisionObject2D", true, false).is_empty())
	var bird: Critter = null
	for critter in ambience.critters:
		if critter.kind == Critter.Kind.BIRD and MapGenerator.level_at(Vector2i(critter.home / Rules.CELL_SIZE)).get("level", 0) == 0:
			bird = critter
			break
	_check("a bird lives here, under the sky", bird != null or MapGenerator.building != "")
	if bird:
		bird.at = bird.home # (it may have been scared off when the match began)
		bird._do("", 0.0)
		var markers: WorldMarkers = _game._markers
		var board := get_tree().get_first_node_in_group(SoundBoard.GROUP) as SoundBoard
		_game.set_fog(true)
		_game.control(_cat.peer_id)
		_cat.position = bird.home + Vector2(130, 0)
		_mouse.position = _far_corner(bird.home)
		_cat.facing = Vector2.RIGHT # (the bird is behind it)
		(_cat.get_node("Input") as PlayerInput).aim = Vector2.RIGHT
		await _seconds(1.0)
		_mouse.position = bird.home + Vector2(-20, 0)
		await _seconds(0.5)
		_check("it does not mind a mouse this cat does not see", not _mouse.visible and bird._doing in ["", "hop"])
		markers.clear()
		board._last_event = ""
		_game.control(_mouse.peer_id)
		await _seconds(0.3)
		_check("it flies up from one's own mouse", bird._doing == "off")
		await _seconds(1.5)
		_check("and is gone for a while", bird.is_away())
		_check("which tells nobody anything", markers.noise_count() == 0 and markers.crow_count() == 0 and board._last_event == "")
	await _hens_go_round(ambience)
	for critter in ambience.critters:
		critter._call = 0.0
	ambience._sort_out()
	await _seconds(0.5)
	_check("few sounds at a time (%d)" % ambience.voices, ambience.voices <= Ambience.VOICES)
	_check("every sound is quiet", Ambience.LOUDNESS.values().all(func(db: float) -> bool: return db <= -16.0))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await _picture_ambience(ambience, arg.trim_prefix("--shot="))


## The mouse drives the hens about: they run from it, but never onto the coop or through a wall.
func _hens_go_round(ambience: Ambience) -> void:
	var hens := ambience.critters.filter(func(critter: Critter) -> bool: return critter.kind == Critter.Kind.HEN)
	if hens.is_empty():
		return
	_game.control(_mouse.peer_id)
	_mouse.position = hens[0].home + Vector2(120, 0)
	await _seconds(1.0) # (they wake up when somebody is about, and come out from under the coop)
	var on_things := 0
	var moved := {}
	for k in 12:
		var hen: Critter = hens[k % 4]
		var before := hen.at
		_mouse.position = hen.at + Vector2.from_angle(k * TAU / 8.0) * 24.0
		for i in 12:
			await _seconds(0.05)
			for one: Critter in hens.slice(0, 4):
				on_things += int(ambience._is_solid(one.at))
		if hen.at.distance_to(before) > 6.0:
			moved[k % 4] = true
	_check("hens never stand on things (%d)" % on_things, on_things == 0)
	_check("but run from a mouse (%d of 4)" % moved.size(), moved.size() >= 3)


func _characters_hidden(hidden: bool) -> void:
	_game._characters.visible = not hidden
	for character: PlayerCharacter in [_mouse, _cat]:
		character.position = Vector2.ONE * Rules.CELL_SIZE * 2.0


## Eight pictures of one of each kind, half a second apart, a row each.
func _picture_ambience(ambience: Ambience, path: String) -> void:
	_game.set_fog(false)
	var camera := Camera2D.new()
	camera.zoom = Vector2.ONE * 4.0
	_game.add_child(camera)
	camera.make_current()
	_characters_hidden(true)
	_game.get_node("HUD").visible = false
	var side := 260
	var rows: Array[Image] = []
	for kind: int in Critter.Kind.values():
		var alike := ambience.critters.filter(func(c: Critter) -> bool: return c.kind == kind)
		if alike.is_empty():
			continue
		var one: Critter = alike[alike.size() / 2]
		camera.position = one.home
		one._do("", 0.0)
		one._next = 0.0
		await _seconds(0.6)
		var strip := Image.create(side * 8, side, false, Image.FORMAT_RGB8)
		for k in 8:
			if k == 3 and Critter.SHY.has(kind):
				one._get_away(one.at + Vector2(6, 20))
			await _seconds(0.22)
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var scale := picture.get_width() / get_viewport().get_visible_rect().size.x
			var middle := Vector2i(get_viewport().get_canvas_transform() * one.home * scale)
			strip.blit_rect(picture, Rect2i(middle - Vector2i.ONE * side / 2, Vector2i.ONE * side), Vector2i(k * side, 0))
		print("row %d: %s" % [rows.size(), Critter.Kind.keys()[kind]])
		rows.append(strip)
	var all := Image.create(side * 8, side * rows.size(), false, Image.FORMAT_RGB8)
	for k in rows.size():
		all.blit_rect(rows[k], Rect2i(Vector2i.ZERO, rows[k].get_size()), Vector2i(0, k * side))
	all.save_png(path)
	camera.zoom = Vector2.ONE * 2.0 # and what one sees of it at once
	for k in 3:
		camera.position = Vector2(MapGenerator.ground_size) * Rules.CELL_SIZE * [Vector2(0.3, 0.55), Vector2(0.5, 0.5), Vector2(0.75, 0.3)][k]
		await _seconds(1.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_wide%d.png" % k))
	camera.queue_free()


## A soft wall bends the way one walks through it and comes to rest after; not for one
## this peer does not see. With --shot=PATH pictures in the middle and after.
func _sway() -> void:
	var sway: SoftSway = _game.get_node("SoftSway")
	var input: PlayerInput = _mouse.get_node("Input")
	_game.control(_mouse.peer_id)
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var kinds := {}
	for segment: Dictionary in _game._world_map._walls:
		var kind: int = segment["kind"]
		if not WallKind.is_soft(kind) or kinds.has(kind):
			continue
		var middle := Vector2.ZERO
		var across := Vector2.RIGHT
		if segment.has("blocks"): # (a bush: from within it to the right)
			var blocks: Array = MapBlocks.rects(segment["blocks"])
			middle = blocks[blocks.size() / 2].get_center()
		elif segment["a"].distance_to(segment["b"]) < 40.0:
			continue
		else:
			middle = (segment["a"] + segment["b"]) / 2.0
			across = segment["dir"].orthogonal()
		kinds[kind] = true
		_mouse.position = middle - across * 10.0
		await _frames(20)
		input.direction = across
		input.run = true
		await _seconds(0.12)
		var bend: Vector2 = sway.places.get(_mouse.peer_id, {}).get("bend", Vector2.ZERO)
		await _hud_shot("sway_%d" % kind, 0.0)
		input.direction = Vector2.ZERO
		input.run = false
		_check("wall kind %d bends along (%s, walking %s)" % [kind, bend.round(), across.round()], bend.dot(across) > 1.5)
		_mouse.position = _cat.position
		await _seconds(1.5)
		_check("and comes to rest", not sway.places.has(_mouse.peer_id))
		if kinds.size() == 1: # the cat, far off, sees none of it
			_game.control(_cat.peer_id)
			_mouse.position = middle - across * 10.0
			await _frames(20)
			input.direction = across
			input.run = true
			await _seconds(0.12)
			input.direction = Vector2.ZERO
			input.run = false
			_check("a hidden mouse moves nothing", not _mouse.visible and not sway.places.has(_mouse.peer_id))
			_game.control(_mouse.peer_id)
	_check("tried several kinds (%d)" % kinds.size(), kinds.size() >= 4)


# --- Hooks ------------------------------------------------------------------------------

func _hook() -> void:
	Engine.time_scale = 10.0
	var helper := _spawn_helper_mouse()
	await _frames(3)
	var hook: Dictionary = _objects.hooks[0]
	var hook_spot := _objects.hook_spot(0) # in front of the hook's first side
	_pickup_offset = Vector2(hook["side"]) # away from the hook, so never inside it

	# Only from a side the hook has: from a free side without a hook nothing happens.
	var hook_sides := _objects.hooks.filter(func(other: Dictionary) -> bool: return other["cell"] == hook["cell"]) \
		.map(func(other: Dictionary) -> Vector2i: return other["side"])
	var wrong := Vector2i.ZERO
	for direction in MapCanvas.DIRECTIONS:
		if not hook_sides.has(direction) and not _game._world_map.blocks_movement(hook["cell"] + direction):
			wrong = direction
	var back: Vector2i = hook["cell"] + wrong
	if wrong != Vector2i.ZERO:
		while _mouse.health != Rules.Health.DYING:
			_mouse.take_hit()
		_cat.position = _mouse.position + _pickup_offset * Rules.CELL_SIZE * 0.8
		await _frames(2)
		_press(_cat)
		await _seconds(Rules.PICKUP_TIME + 0.2)
		_cat.position = (Vector2(back) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
		await _frames(2)
		_press(_cat)
		await _seconds(Rules.HOOK_TIME + 0.2)
		_check("no hooking from a side without a hook (%d sided hook)" % hook_sides.size(), _mouse.carried_by == _cat)
		_cat.release_carried()
		_mouse.health = Rules.Health.HEALTHY
		await _frames(2)
		_mouse.position = hook_spot # (open ground; the cat's side may be cramped)

	await _down_and_hook(hook_spot)
	_check("mouse on the hook, stage 1", _mouse.health == Rules.Health.HOOKED and _mouse.hook_stage == 1)
	await _self_unhook_tries()
	_check("hook taken", hook["occupant"] == _mouse.peer_id)
	helper.position = _mouse.position + Vector2(Rules.CELL_SIZE, 0) * 0.8
	helper.get_node("Input").interact = true
	await _seconds(Rules.UNHOOK_TIME + 0.3)
	helper.get_node("Input").interact = false
	_check("unhooked by the other mouse, injured", _mouse.health == Rules.Health.INJURED)
	await _frames(3)
	_check("hook free again", hook["occupant"] == 0)

	await _down_and_hook(hook_spot)
	_check("second hook starts at stage 2", _mouse.health == Rules.Health.HOOKED and _mouse.hook_stage == 2)
	helper.position = _mouse.position + Vector2(Rules.CELL_SIZE, 0) * 0.8
	helper.get_node("Input").interact = true
	await _seconds(Rules.UNHOOK_TIME + 0.3)
	helper.get_node("Input").interact = false

	# Wiggling free: alternate left and right while carried.
	_mouse.take_hit()
	_cat.position = _mouse.position + _pickup_offset * Rules.CELL_SIZE * 0.8
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.PICKUP_TIME + 0.2)
	_check("picked up", _mouse.carried_by == _cat)
	var input: PlayerInput = _mouse.get_node("Input")
	var side := 1.0
	var wiggled := 0.0
	while _mouse.carried_by and wiggled < Rules.WIGGLE_TIME * 2.0:
		input.direction = Vector2(side, 0)
		side = -side
		wiggled += await _seconds(0.2)
	input.direction = Vector2.ZERO
	_check("wiggled free in %.1f s, cat stunned" % wiggled, _mouse.carried_by == null and _cat.posture == Rules.Posture.STUNNED)
	_check("and as dazed as by a pallet", _cat.sight < 0.5 and _cat._stun_left > Rules.PALLET_STUN_TIME - 0.5)
	await _seconds(Rules.PALLET_STUN_TIME + 0.2)

	await _down_and_hook(hook_spot)
	_check("third hook kills", _mouse.health == Rules.Health.DEAD)
	Engine.time_scale = 1.0


## Carrying is slow; a wiggling mouse pulls the walking cat about, but never stops it.
func _carry() -> void:
	var cat_input: PlayerInput = _cat.get_node("Input")
	var mouse_input: PlayerInput = _mouse.get_node("Input")
	_mouse.position = _open_strip(-8, 8)
	_cat.position = _mouse.position
	_mouse.take_hit()
	_mouse.take_hit()
	_check("downed", _mouse.health == Rules.Health.DYING)
	_cat.pick_up(_mouse)
	await _seconds(0.3)
	var start := _cat.position - Vector2(7.0 * Rules.CELL_SIZE, 0)
	_cat.position = start
	cat_input.direction = Vector2.RIGHT
	var waited := await _seconds(0.8)
	var speed := (_cat.position.x - start.x) / Rules.CELL_SIZE / waited
	_check("carrying at %.2f cells/s, slower than a running mouse" % speed, absf(speed - Rules.CAT_SPEED * Rules.CARRY_SPEED) < 0.4 \
		and speed < Rules.MOUSE_RUN_SPEED)
	_check("no pull while it hangs still", _cat.tug == Vector2.ZERO)
	# To and fro on the strip, wiggled all the time.
	var way := Vector2.RIGHT
	var side := 1.0
	var clock := 0.0
	var along := [INF, -INF] # the slowest and the fastest it went the way it wanted, as shares
	var across := 0.0
	var pulls := {}
	var rests := 0
	while _mouse.carried_by and clock < Rules.WIGGLE_TIME * 0.8:
		if fmod(clock, 0.15) < 0.02:
			side = -side
			mouse_input.direction = Vector2(side, 0)
		if _cat.position.distance_to(start + Vector2(7.0 * Rules.CELL_SIZE, 0)) > 5.0 * Rules.CELL_SIZE: # clear of the ends
			_cat.position = start + Vector2(7.0 * Rules.CELL_SIZE, 0)
			way = -way
		cat_input.direction = way
		clock += await _seconds(0.01)
		if _cat.tug == Vector2.ZERO:
			rests += 1
		else:
			pulls[_cat.tug] = true
		var share := _cat._pulled(way)
		along = [minf(along[0], share.dot(way)), maxf(along[1], share.dot(way))]
		across = maxf(across, absf(share.dot(way.orthogonal())))
	_check("pulled %d times, with pauses" % pulls.size(), pulls.size() >= 6 and rests > 10)
	_check("each %d%% of its speed" % roundi(Rules.WIGGLE_PULL * 100.0), pulls.keys().all(func(pull: Vector2) -> bool: return is_equal_approx(pull.length(), Rules.WIGGLE_PULL)))
	_check("it keeps going its way: %.2f to %.2f of its speed" % along, along[0] >= 1.0 - Rules.WIGGLE_PULL - 0.01 and along[1] <= 1.0 + Rules.WIGGLE_PULL + 0.01)
	_check("and is dragged aside (%.2f)" % across, across > 0.1)
	cat_input.direction = Vector2.ZERO
	await _frames(3)
	var stood := _cat.position
	while _mouse.carried_by and clock < Rules.WIGGLE_TIME * 0.95:
		side = -side
		mouse_input.direction = Vector2(side, 0)
		clock += await _seconds(0.15)
	_check("standing, it stands firm", _cat.position.distance_to(stood) < 0.5)
	mouse_input.direction = Vector2.ZERO
	_cat.release_carried()
	_check("nothing pulls once it is down", _cat.tug == Vector2.ZERO)


## Who shows to whom through the walls, and the cry of a caught mouse.
func _auras() -> void:
	var helper := _spawn_helper_mouse()
	var third: PlayerCharacter = _game.get_node("PlayerSpawner").spawn({"peer_id": 4, "role": Rules.Role.MOUSE, "name": "third",
		"cell": Vector2i((_mouse.position / Rules.CELL_SIZE).floor())})
	third.get_node("Input").set_process(false)
	await _frames(3)
	_check("the healthy do not see each other", Auras.shown_to(_mouse, _characters).is_empty())
	var board: SoundBoard = _game.get_node("SoundBoard")
	helper.position = _open_strip(-3, 3)
	_cat.position = helper.position + Vector2(1.2 * Rules.CELL_SIZE, 0)
	helper.health = Rules.Health.INJURED
	_cat._hit_cooldown = 0.0
	_cat.facing = Vector2.LEFT
	_cat.get_node("Input").aim = Vector2.LEFT
	board._last_event = ""
	_cat.get_node("Input").attack_presses += 1
	for k in 60:
		await _frames(1)
		if helper.health == Rules.Health.DYING:
			break
	_check("a downed mouse cries out", helper.health == Rules.Health.DYING and board._last_event == "mouse_down")
	_check("the others see it", Auras.shown_to(_mouse, _characters) == [helper] and Auras.shown_to(third, _characters) == [helper])
	_check("it sees them all, too", Auras.shown_to(helper, _characters).size() == 2)
	_check("the closer, the larger the arrow", EdgeIndicators.scale_for(10.0) > EdgeIndicators.scale_for(30.0) \
		and EdgeIndicators.scale_for(30.0) > EdgeIndicators.scale_for(80.0) and EdgeIndicators.scale_for(10.0) > 2.0 * EdgeIndicators.scale_for(150.0))
	_mouse.position = helper.position + Vector2(0, -14 if helper.position.y > 40 * Rules.CELL_SIZE else 14) * Rules.CELL_SIZE
	third.position = NavGrid.center_of(MapGenerator.pick_spawn_cells(_game._grid, 1, RandomNumberGenerator.new(), 0.0)[0])
	Network.controlled_id = helper.peer_id
	_game.apply_view()
	await _hud_shot("downed")
	Network.controlled_id = _mouse.peer_id
	_game.apply_view()
	_check("nor does the cat see anyone", Auras.shown_to(_cat, _characters).is_empty())
	await _hud_shot("down")
	_cat.pick_up(helper)
	await _frames(2)
	_check("carried, it does not give the cat away", Auras.shown_to(_mouse, _characters).is_empty())
	_check("but sees the others still", Auras.shown_to(helper, _characters).size() == 2)
	third._hook_left = INF
	_mouse._hook_left = INF
	third.health = Rules.Health.HOOKED
	_check("the hooked see everyone, the carried too", Auras.shown_to(third, _characters).size() == 2)
	_check("and everyone sees them", Auras.shown_to(_mouse, _characters) == [third])
	_check("the cat still nobody", Auras.shown_to(_cat, _characters).is_empty())
	_cat.release_carried()
	_mouse.health = Rules.Health.HOOKED
	for i in _objects.hooks.size(): # one on the ground floor
		_mouse.position = _objects.hook_spot(i)
		if MapGenerator.same_level(_mouse.position, _cat.position) or i == _objects.hooks.size() - 1:
			break
	third.health = Rules.Health.HEALTHY
	third.position = _mouse.position + Vector2(9, 5) * Rules.CELL_SIZE
	helper.health = Rules.Health.DYING
	helper.position = _mouse.position + Vector2(-8, -5) * Rules.CELL_SIZE
	_cat.position = _mouse.position + Vector2(0, 30 * Rules.CELL_SIZE)
	await _frames(2)
	_game.apply_view()
	await _hud_shot("hooked")
	third.health = Rules.Health.DEAD
	_check("the dead show to nobody", not Auras.shows(_mouse, third))


## Out of the match one watches the other mice, one after the other.
func _spectate() -> void:
	var helper := _spawn_helper_mouse()
	helper.position = _mouse.position
	var third: PlayerCharacter = _game.get_node("PlayerSpawner").spawn({"peer_id": 4, "role": Rules.Role.MOUSE, "name": "third",
		"cell": Vector2i((_open_strip(-3, 3) / Rules.CELL_SIZE).floor())})
	third.get_node("Input").set_process(false)
	var spectator: Spectator = _game._spectator
	var fog: FogOfWar = _game.get_node("FogOfWar")
	await _seconds(0.5)
	_check("playing: one's own eyes", Network.view_id() == _mouse.peer_id and spectator.watched() == null)
	_mouse.health = Rules.Health.ESCAPED
	await _seconds(1.0)
	_check("first one still looks at one's own end", Network.view_id() == _mouse.peer_id)
	await _seconds(Spectator.WAIT)
	_check("then at another mouse", spectator.watched() == helper)
	_check("through its camera and its eyes", get_viewport().get_camera_2d() == helper.get_node("Camera2D") and fog._viewer == helper)
	await _hud_shot("watching")
	await _key("move_right")
	_check("D: the next one", spectator.watched() == third and get_viewport().get_camera_2d() == third.get_node("Camera2D"))
	await _hud_shot("next")
	await _key("move_right")
	_check("and round again", spectator.watched() == helper)
	await _key("move_left")
	_check("A: back", spectator.watched() == third)
	third.health = Rules.Health.DEAD
	await _seconds(Spectator.WAIT + 0.5)
	_check("the one watched dies: on to who is left", spectator.watched() == helper)
	_mouse.health = Rules.Health.HEALTHY
	await _frames(4)
	_check("back in play: one's own eyes", Network.view_id() == _mouse.peer_id and get_viewport().get_camera_2d() == _mouse.get_node("Camera2D"))
	_check("never the cat", _cat not in Spectator.mates(_mouse, _characters))


## A finished generator is told to everyone, wherever it is.
func _news() -> void:
	var news: GeneratorNews = _game._news
	var board: SoundBoard = _game.get_node("SoundBoard")
	await _seconds(0.5)
	_check("nothing yet", news.spot() == Vector2.INF)
	for who: PlayerCharacter in [_mouse, _cat]:
		_game.control(who.peer_id)
		await _frames(3)
		var index := 0
		for i in _objects.generators.size(): # the furthest one
			if not _objects.generators[i]["done"] and (_objects.generators[index]["done"] or who.position.distance_to(_objects.generators[i]["center"]) \
					> who.position.distance_to(_objects.generators[index]["center"])):
				index = i
		_objects.add_generator_progress(index, 0.5)
		_check("half done is no news", news.spot() == Vector2.INF)
		var before := board.played()
		_objects.add_generator_progress(index, 1.0)
		_check("%s: %d sounds" % [Rules.role_name(who.role), board.played() - before], board.played() - before == (2 if who == _mouse else 1))
		_check("it is pointed out", news.spot() == _objects.generators[index]["center"]
			and Pointers.of(who, _objects, news).any(func(thing: Dictionary) -> bool: return thing.has("news") and thing["at"] == news.spot()))
		await _hud_shot("cat" if who == _cat else "mouse", 0.6)
		await _seconds(GeneratorNews.SHOWN + 0.3)
		_check("gone after a while", news.spot() == Vector2.INF)


## Trying to get off the hook alone: one try a press, each costs time, three at most.
func _self_unhook_tries() -> void:
	var held: PlayerInput = _mouse.get_node("Input")
	_mouse._hook_left = INF # (tested below)
	_rules.self_unhook_chance = 0.0
	held.interact = true
	await _seconds(0.3)
	_check("it struggles on the hook (%s)" % _mouse.action_name, _mouse.action_name == "free itself" and _mouse._animation() == "struggle")
	await _seconds(Rules.SELF_UNHOOK_TIME * 3.0)
	_check("one try a press, %d made" % _mouse.unhook_tries, _mouse.unhook_tries == 1 and _mouse.health == Rules.Health.HOOKED)
	_mouse._hook_left = 1000.0
	for k in Rules.SELF_UNHOOK_TRIES:
		held.interact = false
		await _frames(3)
		held.interact = true
		await _seconds(Rules.SELF_UNHOOK_TIME + 0.4)
	held.interact = false
	var lost := 1000.0 - _mouse._hook_left
	_check("three tries at most", _mouse.unhook_tries == Rules.SELF_UNHOOK_TRIES)
	_check("the last two cost time (%.1f s)" % lost, lost > Rules.SELF_UNHOOK_COST * 2.0 and lost < Rules.SELF_UNHOOK_COST * 3.0)
	_mouse._hook_left = Rules.HOOK_STAGE_TIME
	_mouse.unhook_tries = 0
	_rules.self_unhook_chance = 1.0
	held.interact = true
	await _seconds(Rules.SELF_UNHOOK_TIME + 0.4)
	held.interact = false
	_check("and with luck it is off, injured", _mouse.health == Rules.Health.INJURED and _mouse.hook_index < 0)
	_rules.self_unhook_chance = Rules.SELF_UNHOOK_CHANCE
	await _frames(3)
	# Back on it, as it was, for the rest.
	_mouse.hook_count = 0
	_mouse.hang_on_hook(0, _objects.hook_spot(0))
	_objects.set_hook(0, _mouse.peer_id)
	await _frames(3)


## Hits the mouse down to dying, picks it up and hooks it from `spot`.
func _down_and_hook(spot: Vector2) -> void:
	while _mouse.health != Rules.Health.DYING:
		_mouse.take_hit()
	_cat.position = _mouse.position + _pickup_offset * Rules.CELL_SIZE * 0.8
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.PICKUP_TIME + 0.2)
	_cat.position = spot
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.HOOK_TIME + 0.2)


func _spawn_helper_mouse() -> PlayerCharacter:
	var spawner: MultiplayerSpawner = _game.get_node("PlayerSpawner")
	var cell := Vector2i((_mouse.position / Rules.CELL_SIZE).floor())
	var helper: PlayerCharacter = spawner.spawn({"peer_id": 3, "role": Rules.Role.MOUSE, "name": "helper", "cell": cell})
	helper.get_node("Input").set_process(false)
	return helper


## Mice see the generators for a while at the start and the gates for a while
## once they are powered; nothing else through the fog.
func _reveal() -> void:
	await get_tree().process_frame # let the game scene notice its character first
	var auras: Auras = _game.get_node("Auras")
	var names := func(who: PlayerCharacter) -> String: return "".join(Pointers.of(who, _objects, _game._news).map(func(thing: Dictionary) -> String: return thing["label"]))
	_check("a mouse is shown nothing at the start", names.call(_mouse) == "" and auras.things_for(_mouse).is_empty())
	_check("the cat the generators and the gates: %s" % names.call(_cat), names.call(_cat).count("G") == _objects.generators.size() and names.call(_cat).count("E") == _objects.gates.size())
	_check("gates not revealed before they are powered", not _objects.gates_revealed())
	_objects.power_gates()
	await _frames(2)
	_check("gates revealed when powered", _objects.gates_revealed() and names.call(_mouse) == "E".repeat(_objects.gates.size()))
	await _seconds(Rules.GATE_REVEAL_TIME + 0.5)
	_check("and not after %.0f s" % Rules.GATE_REVEAL_TIME, not _objects.gates_revealed() and names.call(_mouse) == "")
	# On the screen it glows only while it is not seen, off the screen it has an arrow.
	_game.control(_cat.peer_id)
	var generator: Dictionary = _objects.generators.filter(func(one: Dictionary) -> bool: return MapGenerator.level_at(one["cell"])["level"] == 0)[0] # (upstairs one falls down)
	var fog: FogOfWar = _game._fog
	var floor_area: Rect2i = MapGenerator.level_at(generator["cell"])["area"]
	var left: bool = generator["cell"].x < floor_area.get_center().x
	for aside: int in [4, (floor_area.end.x - generator["cell"].x if left else generator["cell"].x - floor_area.position.x) - 3]:
		_cat.position = generator["center"] + Vector2(aside if left else -aside, 0) * Rules.CELL_SIZE
		_cat._fit_camera() # (else it glides there, for longer than we wait, and the generator is off the screen)
		for look: float in [0.0, PI]:
			_cat.get_node("Input").aim = _cat.position.direction_to(generator["center"]).rotated(look)
			await _seconds(0.4)
			var glows := auras.things_for(_cat).any(func(thing: Dictionary) -> bool: return thing["at"] == generator["center"])
			var arrow: bool = _game._edges._arrows.any(func(one: Array) -> bool: return one[4] == "G" and one[6] == 0 and absf(one[0] - _cat.position.distance_to(generator["center"]) / Rules.CELL_SIZE) < 1.0)
			if aside == 4:
				_check("right there: it glows exactly if unseen, no arrow (glows %s, arrow %s)" % [glows, arrow], glows != fog.sees(generator["center"]) and not arrow)
			else:
				_check("far off: an arrow, no glow", arrow and not glows)
	# One mark for a post, however many hooks it has.
	_cat.is_carrying = true
	var posts := {}
	for hook: Dictionary in _objects.hooks:
		posts[hook["cell"]] = true
	var marked := Pointers.of(_cat, _objects, null).filter(func(thing: Dictionary) -> bool: return thing["label"] == "H")
	var cells := marked.map(func(thing: Dictionary) -> Vector2i: return thing["cell"])
	_check("%d hooks on %d posts: %d marks" % [_objects.hooks.size(), posts.size(), marked.size()], marked.size() == mini(posts.size(), Pointers.HOOKS_SHOWN)
		and cells.all(func(one: Vector2i) -> bool: return cells.count(one) == 1))
	_cat.is_carrying = false
	# No arrow under the list of the mice or the item.
	_game.control(_mouse.peer_id)
	await _frames(2)
	var edges: EdgeIndicators = _game._edges
	var hidden := 0
	for step in 72:
		edges._arrows.clear()
		edges._arrow(_mouse.position + Vector2.from_angle(TAU * step / 72.0) * 900.0, _mouse, Color.WHITE, "G")
		for one: Array in edges._arrows:
			hidden += 1 if _game._hud.taken().any(func(rect: Rect2) -> bool: return rect.has_point(one[1])) else 0
	_check("arrows all around: %d under the list" % hidden, hidden == 0)
	_mouse.in_chase = false
	_check("not chased: its usual face", not MatchHUD.is_fleeing(_mouse))
	_mouse.in_chase = true
	_check("chased: a frightened face", MatchHUD.is_fleeing(_mouse))
	_mouse.in_chase = false


## For a look (not headless): the cat's edge arrows to generators, a loud noise
## far away, and hooks while carrying.
func _indicators() -> void:
	var input: PlayerInput = _cat.get_node("Input")
	input.aim = Vector2.RIGHT
	_cat.position = _open_strip(-2, 7)
	await _seconds(1.0)
	var markers: WorldMarkers = _game.get_node("WorldMarkers")
	markers.report_loud_noise(_cat.position + Vector2(60, -40) * Rules.CELL_SIZE)
	await _seconds(1.0)
	_mouse.position = _cat.position + Vector2(1.2 * Rules.CELL_SIZE, 0)
	_mouse.take_hit()
	_mouse.take_hit()
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.PICKUP_TIME + 0.3)
	_check("carrying shows on the cat (is_carrying)", _cat.is_carrying)
	await _seconds(1.5)
	await _arrows_to_floors()


## What is on another floor says so by an arrow up or down, off the screen and on it. With
## --shot=PATH a picture from each floor.
func _arrows_to_floors() -> void:
	var edges: EdgeIndicators = _game._edges
	_game.control(_cat.peer_id)
	for level: Dictionary in MapGenerator.levels:
		var area: Rect2i = level["area"]
		var world: WorldMap = _game._world_map
		var spot := Vector2i(-1, -1)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if spot.x < 0 and (level["level"] != 1 or world.is_indoor(Vector2i(x, y))) and Ambience.is_roomy(world, Vector2i(x, y)) and world.is_open_floor(Vector2i(x, y)) \
						and world.stairs_at(NavGrid.center_of(Vector2i(x, y))).is_empty():
					spot = Vector2i(x, y)
		_cat.position = NavGrid.center_of(spot)
		await _seconds(0.5)
		var wrong: Array = []
		var others := 0
		for generator: Dictionary in _objects.generators:
			if generator["done"]:
				continue
			var floors: int = MapGenerator.level_at(generator["cell"])["level"] - level["level"]
			others += 1 if floors != 0 else 0
			edges._arrows.clear()
			edges._arrow(generator["center"], _cat, Color.WHITE, "G")
			if edges._arrows.is_empty() and floors != 0 or not edges._arrows.is_empty() and edges._arrows[0][6] != floors:
				wrong.append(generator["cell"])
		_check("%s: arrows to %d generators of other floors, each up or down as it is %s" % [level["name"], others, wrong], wrong.is_empty())
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shot="):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % level["name"].to_lower().replace(" ", "_")))


## Footsteps, a hit and a pallet make sounds; a generator being repaired hums.
## The calm loop, the other one in a chase (for the mouse and for its cat), silence if off.
func _music_follows() -> void:
	var music: MatchMusic = _game._music
	var kept := Settings.music
	Settings.music = Settings.LOUDEST
	for c: PlayerCharacter in [_mouse, _cat]:
		_game.control(c.peer_id)
		_mouse._chase_left = 0.0
		_mouse.in_chase = false
		_check("%s: calm music" % Rules.role_name(c.role), music.wanted() == "calm")
		_mouse.in_chase = true
		_check("%s: chase music" % Rules.role_name(c.role), music.wanted() == "chase")
	var tolls: int = _game._sounds.played()
	_objects.set_collapse(Rules.COLLAPSE_TIME)
	_check("the collapse begins: everyone hears it", _game._sounds.played() == tolls + 1)
	_objects.set_collapse(Rules.COLLAPSE_TIME * 0.5)
	_check("but only once", _game._sounds.played() == tolls + 1)
	_check("its music, even in a chase", music.wanted() == "collapse")
	await _seconds(1.5)
	var tune: AudioStreamPlayer = music._players["collapse"]
	_check("as long as the collapse (%.1f s)" % tune.stream.get_length(), absf(tune.stream.get_length() - Rules.COLLAPSE_TIME - 3.0) < 0.5)
	var off := tune.get_playback_position() - (Rules.COLLAPSE_TIME - _objects.collapse_left)
	_check("in step with the time left (%.2f s off)" % off, tune.playing and absf(off) < 0.6)
	_objects.set_collapse(-1.0)
	_check("called off: the chase music again", music.wanted() == "chase")
	_mouse._chase_left = 30.0
	await _seconds(MatchMusic.FADE_OUT + 1.5)
	_check("only the chase music plays", music.is_playing("chase") and not music.is_playing("calm") and not Network.menu_music.is_playing())
	music.over = true
	await _seconds(MatchMusic.FADE_OUT + 0.5)
	_check("the match is over: the music of the menus", not music.is_playing("chase") and Network.menu_music.is_playing())
	music.over = false
	Settings.music = 0
	await _seconds(MatchMusic.FADE_OUT + 0.5)
	_check("Off: no music", not music.is_playing("chase") and not music.is_playing("calm") and not Network.menu_music.is_playing())
	Settings.music = kept
	_mouse._chase_left = 0.0
	_game.control(_mouse.peer_id)


func _sounds() -> void:
	var board: SoundBoard = _game.get_node("SoundBoard")
	var input: PlayerInput = _mouse.get_node("Input")
	var before := board.played()
	input.run = true
	input.direction = Vector2.LEFT
	await _seconds(1.0)
	input.direction = Vector2.RIGHT
	await _seconds(1.0)
	input.direction = Vector2.ZERO
	_check("footsteps while running (%d sounds)" % (board.played() - before), board.played() - before >= 3)
	var grounds := {}
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var ground := board.ground_at(NavGrid.center_of(Vector2i(x, y)))
			grounds[ground] = grounds.get(ground, 0) + 1
	_check("steps by the ground: %s, each with its sound" % grounds, (grounds.has("grass") and grounds.has("wood") or MapGenerator.building != "") \
		and (grounds.has("concrete") or MapGenerator.surfaces.is_empty() and MapGenerator.levels.size() < 2) \
		and grounds.keys().all(func(ground: String) -> bool: return SoundBoard.VARIED.has("footstep_" + ground)))
	before = board.played()
	_cat._hit_cooldown = 0.0
	_cat.position = _mouse.position - Vector2(1.4 * Rules.CELL_SIZE, 0)
	_cat.get_node("Input").aim = Vector2.RIGHT
	await _frames(2)
	_cat.get_node("Input").attack_presses += 1
	await _seconds(0.4)
	_check("a hit makes a sound, and the mouse squeaks", board.played() > before and board._last_event == "mouse_hurt")
	await _music_follows()
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	_mouse.health = Rules.Health.HEALTHY
	_put_next_to(_mouse, _cells_of(_objects.generators[0]["rect"]))
	input.interact = true
	await _seconds(1.0)
	input.interact = false
	_check("a generator being repaired hums", board._hums.has(0))


## A chest gives an item; the medkit, toolbox and map do their jobs.
func _items() -> void:
	Engine.time_scale = 5.0
	SkillCheckUI.bot_result = SkillCheckUI.Result.GOOD # no random fails in the comparisons
	var input: PlayerInput = _mouse.get_node("Input")
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var chest: Dictionary = _objects.chests[0]
	var beside := _open_side_cell(chest["cell"], chest["front"])
	if beside != Vector2.ZERO: # not from its back or its sides: only at the lock
		_mouse.position = beside
		input.interact = true
		await _seconds(1.0)
		input.interact = false
		_check("a chest can't be searched from its side or back", chest["progress"] == 0.0)
	_mouse.position = NavGrid.center_of(chest["cell"] + chest["front"])
	await _frames(2)
	input.interact = true
	await _seconds(Rules.CHEST_TIME + 0.5)
	input.interact = false
	await _taking_items(input, chest)

	_mouse.item = Rules.Item.MEDKIT
	_mouse.item_quality = Rules.Quality.COMMON
	_mouse.item_charge = 1.0
	_mouse.health = Rules.Health.INJURED
	input.use_item = true
	await _seconds(1.0)
	_check("it sees how far along it is: %s" % [MatchHUD.jobs_of(_mouse, _characters)], MatchHUD.jobs_of(_mouse, _characters).size() == 1
		and MatchHUD.jobs_of(_mouse, _characters)[0][0] == "Healing yourself")
	await _hud_shot("medkit", 0.1)
	await _seconds(Rules.HEAL_TIME * 1.3 - 1.0) # skill checks may take some back
	input.use_item = false
	_check("the medkit healed the mouse itself", _mouse.health == Rules.Health.HEALTHY)
	_medkits()
	await _healing_shown()

	var generator: Dictionary = _objects.generators[0]
	_put_next_to(_mouse, _cells_of(generator["rect"]))
	input.interact = true
	await _seconds(2.0)
	var plain: float = generator["progress"]
	_mouse.item = Rules.Item.TOOLBOX
	_mouse.item_quality = Rules.Quality.UNCOMMON
	_mouse.item_charge = 1.0
	input.use_item = true
	await _seconds(2.0)
	input.use_item = false
	input.interact = false
	var with_toolbox: float = generator["progress"] - plain
	_check("the toolbox speeds up repairs (%.3f vs %.3f in 2 s)" % [with_toolbox, plain], with_toolbox > plain * 1.3)

	_mouse.item = Rules.Item.MAP
	_mouse.item_charge = 1.0
	input.use_item = true
	await _seconds(2.0)
	_check("the map is in use and runs down (%.2f left)" % _mouse.item_charge, _mouse.using_item and _mouse.item_charge < 1.0)
	Engine.time_scale = 1.0
	var kinds := func() -> Array: return WorldMarkers.on_map(_mouse, _objects).map(func(thing: Dictionary) -> String: return thing["icon"])
	var reach := func(at: Vector2) -> bool: return MapGenerator.seen_from(at, _mouse.position).distance_to(_mouse.position) <= Rules.MAP_RADIUS[_mouse.item_quality] * Rules.CELL_SIZE
	_mouse.position = NavGrid.center_of(MapGenerator.pick_spawn_cells(_game._grid, 1, RandomNumberGenerator.new(), 0.0)[0])
	_objects.set_hatch(MatchObjects.HatchState.HIDDEN)
	await _frames(3)
	var left := _objects.chests.filter(func(one: Dictionary) -> bool: return not one["opened"] and reach.call(one["center"]))
	var gens := _objects.generators.filter(func(one: Dictionary) -> bool: return not one["done"] and reach.call(one["center"]))
	var gates := _objects.gates.filter(func(one: Dictionary) -> bool: return reach.call((Vector2(one["cells"][2]) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE))
	_check("it shows what is far around: %s" % [kinds.call()], kinds.call().count("generator") == gens.size() and gens.size() > 0
		and kinds.call().count("chest") == left.size() and kinds.call().count("gate") == gates.size())
	_check("a hidden hatch it does not give away", "hatch" not in kinds.call())
	for aside: int in [40, -40, 20, -20, 10, -10]: # (not onto another floor, which lies elsewhere on the grid)
		_objects.hatch_cell = Vector2i((_mouse.position / Rules.CELL_SIZE).floor()) + Vector2i(aside, 0)
		if reach.call(NavGrid.center_of(_objects.hatch_cell)):
			break
	_objects.set_hatch(MatchObjects.HatchState.OPEN)
	await _frames(3)
	_check("an open one it shows", "hatch" in kinds.call())
	_mouse.item_charge = 1.0
	await _hud_shot("map")
	var before: Vector2 = _objects.chests[-1]["center"]
	_objects.chests[-1]["center"] = _mouse.position - Vector2(Rules.MAP_RADIUS[_mouse.item_quality] + 5.0, 0) * Rules.CELL_SIZE # (off the map if it is small)
	_check("nothing beyond its reach", kinds.call().count("chest") == left.filter(func(one: Dictionary) -> bool: return one != _objects.chests[-1]).size())
	_objects.chests[-1]["center"] = before
	input.use_item = false
	await _seconds(0.3)
	_check("put away it shows nothing", kinds.call().is_empty())


## What was in the chest lies on it until someone takes it; G puts it down, with its charge.
func _taking_items(input: PlayerInput, chest: Dictionary) -> void:
	var lying: GroundItems = _game.get_node("GroundItems")
	var on_chest := lying.items.values().filter(func(entry: Dictionary) -> bool: return entry["on_chest"])
	_check("the chest is open, one item lies on it, the mouse has none", _objects.chests[0]["opened"] and on_chest.size() == 1 and _mouse.item == Rules.Item.NONE)
	if on_chest.size() != 1:
		return
	var found: Dictionary = on_chest[0]
	await _frames(5)
	var hints := _rules.hints(_mouse).map(func(hint: Array) -> String: return hint[1])
	_check("the hint says what it is and how full: %s" % [hints], "take %s (100%%)" % Rules.item_label(found["item"], found["quality"]) in hints)
	_check("only then it shows how good and how full it is", lying.offered_to(_mouse) == found["id"] and lying.offered_to(_cat) == 0)
	await _hud_shot("on_chest", 0.1)
	input.interact = true
	await _frames(5)
	_check("E takes the %s" % Rules.item_label(_mouse.item, _mouse.item_quality), _mouse.item == found["item"]
		and _mouse.item_quality == found["quality"] and _mouse.item_charge == 1.0 and not lying.items.has(found["id"]))
	input.interact = false
	_mouse.item_charge = 0.45
	var open := NavGrid.center_of(MapGenerator.pick_spawn_cells(_game._grid, 1, RandomNumberGenerator.new(), 0.0)[0])
	_mouse.position = open
	await _frames(3)
	input.drop_presses += 1
	await _frames(5)
	var put: Dictionary = lying.near(_mouse.position)
	_check("G puts it down with what is left in it", _mouse.item == Rules.Item.NONE and not put.is_empty() and put["item"] == found["item"] and is_equal_approx(put["charge"], 0.45))
	_mouse.item = Rules.Item.MAP
	_mouse.item_quality = Rules.Quality.EPIC
	_mouse.item_charge = 0.0
	await _frames(5)
	_check("the hint: swap, 45%%: %s" % [_rules.hints(_mouse)], _rules.hints(_mouse).any(func(hint: Array) -> bool: return hint[1].begins_with("swap for") and hint[1].ends_with("(45%)")))
	input.interact = true
	await _frames(20)
	input.interact = false
	_check("swapped once: the empty map lies there", _mouse.item == found["item"] and is_equal_approx(_mouse.item_charge, 0.45)
		and lying.items.values().any(func(entry: Dictionary) -> bool: return entry["item"] == Rules.Item.MAP and entry["quality"] == Rules.Quality.EPIC and entry["charge"] == 0.0))
	_mouse.item = Rules.Item.MAP
	_mouse.item_charge = 0.001
	input.use_item = true
	await _frames(20)
	input.use_item = false
	_check("used up it stays, empty", _mouse.item == Rules.Item.MAP and _mouse.item_charge == 0.0 and not _mouse.using_item)


## The Test map has every item in a corner.
func _item_row() -> void:
	var lying: GroundItems = _game.get_node("GroundItems")
	_check("all items of every quality (%d)" % lying.items.size(), lying.items.size() == GroundItems.SPRITES.size() * Rules.Quality.size())
	var middle := Vector2.ZERO
	for entry: Dictionary in lying.items.values():
		middle += entry["at"] / lying.items.size()
	print("around cell %s" % [NavGrid.cell_of(middle)])
	for entry: Dictionary in lying.items.values():
		_mouse.position = entry["at"]
		await _frames(2)
		var label := "take %s (100%%)" % Rules.item_label(entry["item"], entry["quality"])
		if not _rules.hints(_mouse).any(func(hint: Array) -> bool: return hint[1] == label):
			_check("%s can be taken" % label, false)
	_mouse.position = middle
	await _hud_shot("row", 1.0)


func _give(item: Rules.Item, quality := Rules.Quality.COMMON) -> void:
	_game.set_item(_mouse.peer_id, item, quality)


## A toy mouse runs straight on, leaves tracks, falls over; a cat breaks it, and the pieces stay.
func _toy() -> void:
	var toys: ToyMice = _game.get_node("ToyMice")
	var tracks: ScratchMarks = _game.get_node("ScratchMarks")
	var input: PlayerInput = _mouse.get_node("Input")
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	_mouse.position = _open_strip(-2, 12)
	_mouse.facing = Vector2.RIGHT
	_give(Rules.Item.TOY)
	await _frames(3)
	var from := _mouse.position
	input.use_item = true
	await _frames(10)
	input.use_item = false
	_check("one is off, the mouse has none left", toys.toys.size() == 1 and _mouse.item == Rules.Item.NONE)
	await _seconds(0.6)
	var toy: Dictionary = toys.toys[0]
	_check("it runs straight the way the mouse looked (%s)" % [toy["at"] - from], toy["state"] == ToyMice.State.RUNNING and toy["at"].x > from.x + 60.0 and absf(toy["at"].y - from.y) < 0.1)
	_check("leaving scratch marks (%d)" % tracks.count(ScratchMarks.Kind.SCRATCH), tracks.count(ScratchMarks.Kind.SCRATCH) >= 3)
	await _hud_shot("running", 0.0)
	await _seconds(Rules.TOY_CELLS[0] / Rules.MOUSE_RUN_SPEED)
	_check("run down it lies there, no more than %d cells away" % Rules.TOY_CELLS[0], toy["state"] == ToyMice.State.FALLEN
		and from.distance_to(toy["at"]) <= Rules.TOY_CELLS[0] * Rules.CELL_SIZE + 0.1)
	var marks := tracks.count(ScratchMarks.Kind.SCRATCH)
	await _seconds(0.5)
	_check("and leaves no more marks", tracks.count(ScratchMarks.Kind.SCRATCH) <= marks)
	_mouse.position = toy["at"] - Vector2(40, 0)
	await _hud_shot("fallen", 0.3)
	_cat.position = toy["at"] - Vector2(20, 0)
	_mouse.position = toy["at"] - Vector2(60, 0)
	_cat._hit_cooldown = 0.0
	_cat.get_node("Input").aim = Vector2.LEFT
	await _swing()
	_check("a swing the other way misses it", toy["state"] == ToyMice.State.FALLEN)
	_cat.get_node("Input").aim = Vector2.RIGHT
	await _frames(3)
	await _swing()
	_check("one at it breaks it", toy["state"] == ToyMice.State.BROKEN)
	_cat.position += Vector2(-60, 0)
	await _hud_shot("broken", 0.3)
	# One on the run.
	_mouse.position = from
	_mouse.facing = Vector2.RIGHT
	_cat.position = from + Vector2(80, 14)
	_cat.get_node("Input").aim = Vector2.UP
	_give(Rules.Item.TOY, Rules.Quality.EPIC)
	await _frames(2)
	input.use_item = true
	await _frames(2)
	input.use_item = false
	_cat._hit_cooldown = 0.0
	await _seconds(80.0 / 160.0 - 0.16)
	await _swing()
	_check("a cat gets one on the run, too", toys.toys.size() == 2 and toys.toys[1]["state"] == ToyMice.State.BROKEN)
	_check("the pieces stay", toys.toys[0]["state"] == ToyMice.State.BROKEN)


func _swing() -> void:
	_cat._hit_cooldown = 0.0
	_cat.get_node("Input").attack_presses += 1
	await _seconds(0.35)


## Binoculars: the better, the farther one sees, in a strip toward the cursor; the camera keeps its zoom
## and goes out along it; one can only walk meanwhile. With --shot=PATH a picture.
func _binoculars() -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	var plain := Rules.MOUSE_VIEW_RADIUS
	_check("with nothing in the hand as far as ever", _mouse.view_range() == plain)
	_give(Rules.Item.BINOCULARS, 0)
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	_mouse.position = _open_square(3)
	_game.control(_mouse.peer_id)
	_game.set_zoom(0.0)
	await _frames(3)
	var near := get_viewport().get_camera_2d().zoom.x
	for quality in 4:
		_give(Rules.Item.BINOCULARS, quality)
		input.use_item = true
		await _seconds(Rules.BINOCULARS_RAISE + 0.3)
		await get_tree().process_frame
		var whole: float = plain * Rules.BINOCULARS_SIGHT[quality]
		_check("%s: %.1f cells" % [Rules.item_label(Rules.Item.BINOCULARS, quality), _mouse.view_range()], is_equal_approx(_mouse.view_range(), whole))
		_check("the zoom stays", is_equal_approx(get_viewport().get_camera_2d().zoom.x, near))
		_check("only a strip: %.0f degrees" % _mouse.view_angle(), is_equal_approx(_mouse.view_angle(), Rules.BINOCULARS_ANGLE))
		# (the cursor at the edge of the screen: the end of the strip)
		var view := get_viewport().get_visible_rect().size
		var half := minf(view.x, view.y) / 2.0 / near / Rules.CELL_SIZE
		var out := get_viewport().get_camera_2d().position.length() / Rules.CELL_SIZE
		_check("the camera out along it, never beyond its end: %.1f cells" % out, out + half <= maxf(whole, half) + 0.1)
		_check("they wear off (%.3f)" % _mouse.item_charge, _mouse.item_charge < 1.0 and _mouse.item_charge > 0.9)
	await _shot_if_asked()
	input.run = true
	_check("one only walks with them", _mouse.current_speed() == Rules.MOUSE_WALK_SPEED)
	input.use_item = false
	_check("and runs without", _mouse.current_speed() == Rules.MOUSE_RUN_SPEED)
	input.run = false
	await _seconds(Rules.BINOCULARS_RAISE * 2.0 + 0.3)
	await get_tree().process_frame
	_check("put down: as before", _mouse.view_range() == plain and is_equal_approx(get_viewport().get_camera_2d().zoom.x, near))
	var left := _mouse.item_charge
	await _seconds(0.3)
	_check("and nothing is used up", _mouse.item_charge == left)
	# The cat, farther away than one sees without them.
	var spot := _open_strip(0, 20, 1)
	if spot != _mouse.position:
		_mouse.position = spot
		input.aim = Vector2.RIGHT
		_cat.position = spot + Vector2(20.0 * Rules.CELL_SIZE, 0)
		await _frames(3)
		_check("the cat 20 cells away: not seen", not Sight.can_see(_mouse, _cat, _game._world_map))
		input.use_item = true
		await _seconds(Rules.BINOCULARS_RAISE + 0.3)
		_check("through them it is", Sight.can_see(_mouse, _cat, _game._world_map))
		input.aim = Vector2.DOWN
		await _frames(2)
		_check("but not when they point elsewhere", not Sight.can_see(_mouse, _cat, _game._world_map))
		_mouse.item_charge = 0.01
		await _seconds(1.0)
		_check("used up: they stay, empty", _mouse.item == Rules.Item.BINOCULARS and _mouse.item_charge == 0.0 and not _mouse.using_item and _mouse.view_range() == plain)
	input.use_item = false


func _shot_if_asked() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_game.set_fog(true)
			await _seconds(0.3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))


## The flashlight: held on the point round a cat's head it blinds it, again and again.
func _flashlight() -> void:
	var lights: Flashlights = _game.get_node("Flashlights")
	var input: PlayerInput = _mouse.get_node("Input")
	var look: PlayerInput = _cat.get_node("Input")
	var start := _open_strip(-2, 14)
	_mouse.position = start
	_cat.position = start + Vector2(5.0 * Rules.CELL_SIZE, 0)
	look.aim = Vector2.LEFT
	input.aim = Vector2.RIGHT
	_give(Rules.Item.FLASHLIGHT, Rules.Quality.UNCOMMON)
	await _frames(5)
	_check("off: nothing", _mouse.light_target == 0 and _cat.dazzle == 0.0)
	input.use_item = true
	input.light_on = _cat.peer_id
	input.light_at = Vector2(200, 0)
	await _seconds(0.5)
	_check("shining at the cat: a point at its head", _mouse.is_shining() and _mouse.light_target == _cat.peer_id and absf(_mouse.light_spot.length() - Flashlights.SPOT_ROUND) < 1.5)
	_check("beside the point it does nothing", _cat.dazzle == 0.0)
	var reach: float = Rules.LIGHT_RANGE[Rules.Quality.UNCOMMON] * Rules.CELL_SIZE
	for off: float in [6.0, 16.0]: # (its near half still in the light, or all of it out of it)
		_cat.position = start + Vector2(reach + off, 0)
		await _frames(3)
		_check("it dazzles as far as the beam is drawn (%+d px)" % off, (_mouse.light_target == _cat.peer_id) == (off < Flashlights.BODY))
		await _hud_shot("reach%d" % off, 0.0)
	_cat.position = start + Vector2(5.0 * Rules.CELL_SIZE, 0)
	await _frames(3)
	input.direction = Vector2.UP
	input.run = true
	_check("one only walks with it", _mouse.current_speed() == Rules.MOUSE_WALK_SPEED)
	input.direction = Vector2.ZERO
	await _follow_point(input, 1.0)
	var half := _cat.dazzle
	_check("on it the cat gets dazzled (%.2f)" % half, absf(half - 1.0 / Rules.LIGHT_BUILDUP[1]) < 0.12 and not _cat.blind)
	await _hud_shot("half", 0.0)
	_check("its screen whitens (%.2f)" % DazzleOverlay.whiteness(_cat), DazzleOverlay.whiteness(_cat) > 0.2 and DazzleOverlay.whiteness(_mouse) == 0.0)
	look.aim = Vector2.RIGHT
	await _follow_point(input, 0.4)
	_check("looking away it gets over a little of it (%.2f)" % _cat.dazzle, _cat.dazzle < half - 0.05 and _cat.dazzle > half - 0.25)
	look.aim = Vector2.LEFT
	var spent := 0.0
	while not _cat.blind and spent < 3.0:
		spent += await _follow_point(input, 0.05)
		if _cat.dazzle > 0.9 and spent < 5.0:
			await _hud_shot("line", 0.0)
	_check("then it is blind (%.1f s more)" % spent, _cat.blind and spent < 1.8)
	_check("all white", DazzleOverlay.whiteness(_cat) == 1.0)
	await _hud_shot("flash", 0.03)
	_game.control(_cat.peer_id)
	await _hud_shot("cat_blind", 0.1)
	_game.control(_mouse.peer_id)
	await _follow_point(input, 1.0)
	_check("the next one begins at once (%.2f)" % _cat.dazzle, _cat.dazzle > 0.3)
	_give(Rules.Item.FLASHLIGHT, Rules.Quality.EPIC)
	var again := 0
	for k in 60:
		await _follow_point(input, 0.05)
		if _cat.blind and _cat._blind_left > Rules.BLIND_TIME - 0.06:
			again += 1
	_check("blinded again and again (%d)" % again, again >= 2)
	input.use_item = false
	await _seconds(Rules.BLIND_TIME + 0.1)
	_check("it sees again", not _cat.blind)
	await _seconds(3.0)
	_check("and has got over it", _cat.dazzle == 0.0 and _mouse.light_target == 0 and not _mouse.using_item)
	# A carried mouse gets free.
	var helper := _spawn_helper_mouse()
	helper.health = Rules.Health.DYING
	_cat.pick_up(helper)
	_give(Rules.Item.FLASHLIGHT, Rules.Quality.EPIC)
	input.use_item = true
	await _follow_point(input, 1.6)
	_check("a blinded cat drops its mouse", _cat.carrying == null and helper.health == Rules.Health.INJURED)
	_mouse.item_charge = 0.01
	await _seconds(0.4)
	_check("the battery is empty, the light is out", _mouse.item == Rules.Item.FLASHLIGHT and _mouse.item_charge == 0.0 and not _mouse.using_item)
	input.use_item = false
	_game.reset_objects("tracks")
	_check("nothing flickers on", lights._flashes.size() <= 1)


## Keeps the light on the point for `seconds`.
func _follow_point(input: PlayerInput, seconds: float) -> float:
	var time := 0.0
	while time < seconds:
		input.light_on = _mouse.light_target
		input.light_at = _mouse.light_spot
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	return time


## Who heals and who is healed both see how far along it is.
func _healing_shown() -> void:
	var helper := _spawn_helper_mouse()
	helper.position = _mouse.position + Vector2(Rules.CELL_SIZE, 0)
	_mouse.health = Rules.Health.INJURED
	helper.get_node("Input").interact = true
	await _seconds(2.0)
	var mine := MatchHUD.jobs_of(_mouse, _characters)
	var its := MatchHUD.jobs_of(helper, _characters)
	_check("the healed one sees %s, the healer %s" % [mine, its], mine.size() == 1 and its.size() == 1
		and mine[0][0] == "helper is healing you" and its[0][0] == "Healing " + _mouse.display_name and mine[0][1] == its[0][1] and mine[0][1] > 0.05)
	_check("the cat nothing", MatchHUD.jobs_of(_cat, _characters).is_empty())
	await _hud_shot("healed", 0.1)
	_game.control(helper.peer_id)
	helper.get_node("Input").interact = true
	await _seconds(0.5)
	helper.get_node("Input").interact = true
	await _hud_shot("healer", 0.1)
	_game.control(_mouse.peer_id)
	helper.get_node("Input").interact = false
	await _seconds(0.5)
	_check("let go: no bar", MatchHUD.jobs_of(_mouse, _characters).is_empty())
	_characters.remove_child(helper)
	helper.queue_free()
	_mouse.health = Rules.Health.HEALTHY


## A mouse that is healed holds still and does nothing else, until it runs. Who could heal it
## sees beforehand how far it is.
func _heal_held() -> void:
	var helper := _spawn_helper_mouse()
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var start := _open_strip(-3, 8)
	var input: PlayerInput = _mouse.get_node("Input")
	var other: PlayerInput = helper.get_node("Input")
	_mouse.position = start
	helper.position = start - Vector2(1.2 * Rules.CELL_SIZE, 0)
	for mouse in [_mouse, helper]:
		mouse.health = Rules.Health.INJURED
	_mouse.heal_progress = 0.3
	await _frames(3)
	var offer: Array = _rules.hints(helper).filter(func(hint: Array) -> bool: return hint[1] == "heal")
	_check("the offer to heal says how far it is: %s" % [offer], offer.size() == 1 and offer[0][3] == _mouse.peer_id and is_equal_approx(offer[0][4], 0.3))
	other.interact = true
	await _frames(3)
	input.interact = true # (it would heal the other one)
	input.direction = Vector2.RIGHT
	await _frames(30)
	_check("healed: it holds still (%.1f px), %s" % [_mouse.position.distance_to(start), _mouse.action_name],
		_mouse.position.distance_to(start) < 1.0 and _mouse.is_being_healed() and _mouse.posture == Rules.Posture.ACTION)
	_check("and does nothing itself", helper.heal_progress == 0.0 and not _mouse.is_free_to_act() and _mouse.heal_progress > 0.3)
	_check("it is told how to break away", _rules.hints(_mouse) == [["run", "break away", Vector2.ZERO, _mouse.peer_id]])
	input.interact = false
	input.run = true
	await _frames(12)
	var kept := _mouse.heal_progress
	await _frames(20)
	_check("running it breaks away (%.0f px), held or not" % _mouse.position.distance_to(start),
		_mouse.position.distance_to(start) > 40.0 and _mouse.heal_progress == kept and not _mouse.is_being_healed())
	_mouse.position = start
	input.direction = Vector2.ZERO
	await _frames(20)
	_check("not held again at once", not _mouse.is_being_healed())
	await _seconds(Rules.HEAL_BREAK_TIME)
	_check("but once it has stopped", _mouse.is_being_healed())
	input.run = false
	await _frames(5)
	input.run = true
	await _frames(3)
	_check("the key alone is enough", not _mouse.is_being_healed())
	input.run = false
	Engine.time_scale = 6.0
	await _seconds(Rules.HEAL_TIME + 2.0)
	Engine.time_scale = 1.0
	_check("healed in the end, and free", _mouse.health == Rules.Health.HEALTHY and _mouse.action_name == "")
	other.interact = false
	_mouse.health = Rules.Health.DYING
	await _frames(5)
	other.interact = true
	input.direction = Vector2.RIGHT
	await _frames(20)
	_check("a dying one holds still, too", _mouse.is_being_healed())
	input.run = true
	var at := _mouse.position
	await _frames(30)
	_check("and may crawl off", _mouse.position.x > at.x + 3.0 and not _mouse.is_being_healed())


## What the cheats of a sandbox match do (Cheats): teleport, ghosts, things, health, items.
func _cheats() -> void:
	var cheats: Cheats = _game.cheats
	_game.control(_mouse.peer_id)
	var input: PlayerInput = _mouse.get_node("Input")
	var world: WorldMap = _game._world_map
	_cat.position = Vector2.ONE * Rules.CELL_SIZE * 2.0
	var free := _open_square(1)
	cheats.ask("teleport", 0, free)
	_check("teleported", _mouse.position == free)
	var before := _spot_before_wall()
	var wall := before + Vector2(2.0 * Rules.CELL_SIZE, 0)
	cheats.ask("teleport", 0, wall)
	_check("not into a wall", _mouse.position == free)
	cheats.ask("ghost", 0, true)
	_mouse.position = before
	input.direction = Vector2.RIGHT
	await _seconds(0.6)
	input.direction = Vector2.ZERO
	_check("a ghost flies through walls (%.0f px)" % (_mouse.position.x - before.x), _mouse.position.x > wall.x + 8.0)
	_check("and can't be hit", not _mouse.can_be_hit() and _mouse.collision_layer == 0)
	_mouse.position = wall
	cheats.ask("ghost", 0, false)
	_check("a body again: beside the wall", world.has_room(_mouse.position) and _mouse.position.distance_to(wall) < 60.0 and _mouse.can_be_hit())
	for stairs: Dictionary in MapGenerator.staircases:
		await _ghost_on_stairs(stairs)
	await _ghost_off_the_floor()
	_check_things(cheats, world)
	cheats.ask("health", 0, Rules.Health.DYING)
	_check("dying at will", _mouse.health == Rules.Health.DYING)
	cheats.ask("health", 0, Rules.Health.HEALTHY)
	cheats.ask("give", 0, Rules.Item.BINOCULARS, Rules.Quality.EPIC)
	_check("healthy again, with epic binoculars", _mouse.health == Rules.Health.HEALTHY and _mouse.item == Rules.Item.BINOCULARS and _mouse.item_quality == Rules.Quality.EPIC)
	var lying: Dictionary = _game._ground_items.items
	var many := lying.size()
	cheats.ask("put", 0, Rules.Item.MAP, 1)
	_check("a map on the ground", lying.size() == many + 1)
	cheats.ask("fog", 0, false)
	_check("the server knows who sees all", cheats.sees_all(1))
	Network.test_mode = false
	_check("in a match without cheats nothing of it", not Cheats.allowed())
	Network.test_mode = true


## A ghost above a staircase stays on its level, unless it comes along the stairs.
func _ghost_on_stairs(stairs: Dictionary) -> void:
	var name: String = MapGenerator.level_at(stairs["b_area"].position)["name"]
	var route := _stairs_route(stairs["shape"])
	var input: PlayerInput = _mouse.get_node("Input")
	_game.cheats.ask("ghost", 0, true)
	if not stairs["shape"].has("spiral"): # (straight over that one leads along its steps, too)
		var beyond: Vector2 = route[route.size() - 3] # (in its upper half, seen from A)
		var side := Vector2(stairs["shape"]["dir_b"]).orthogonal()
		if (route[0] - beyond).dot(side) > 1.0: # (round a corner the lower half is on one side: from there one comes along the steps)
			side = -side
		_mouse.position = beyond + side * 4.0 * Rules.CELL_SIZE
		input.direction = -side
		await _seconds(0.5)
		input.direction = Vector2.ZERO
		_check("%s: a ghost from the side stays where it is" % name, stairs["a_area"].has_point(NavGrid.cell_of(_mouse.position)))
	_mouse.position = route[0]
	await _walk_route(route, stairs)
	_check("%s: along the stairs it gets there" % name, stairs["b_area"].has_point(NavGrid.cell_of(_mouse.position)))
	route.reverse()
	await _walk_route(route, stairs)
	_check("%s: and back" % name, stairs["a_area"].has_point(NavGrid.cell_of(_mouse.position)))
	_game.cheats.ask("ghost", 0, false)


## Through the wall of an upper floor a ghost falls onto the ground.
func _ghost_off_the_floor() -> void:
	for level: Dictionary in MapGenerator.levels:
		if level["level"] != 1:
			continue
		var world: WorldMap = _game._world_map
		var input: PlayerInput = _mouse.get_node("Input")
		for cell in MapPieces.rect_cells(level["area"].grow(-4)): # (above open air: beside the house, or a hole in a hall)
			if world.kind_at(cell) == WallKind.AIR and range(1, 4).all(func(k: int) -> bool: return world.kind_at(cell - Vector2i(0, k)) != WallKind.AIR):
				_mouse.position = NavGrid.center_of(cell - Vector2i(0, 3))
				break
		_game.cheats.ask("ghost", 0, true)
		input.direction = Vector2.DOWN
		var waited := 0.0
		while MapGenerator.level_at(NavGrid.cell_of(_mouse.position))["level"] == 1 and waited < 5.0:
			waited += await _seconds(0.05)
		input.direction = Vector2.ZERO
		_check("a ghost walks off the upper floor and lands on the ground", MapGenerator.level_at(NavGrid.cell_of(_mouse.position))["level"] == 0)
		_game.cheats.ask("ghost", 0, false)
		await _seconds(1.2)
		return


func _check_things(cheats: Cheats, world: WorldMap) -> void:
	var generator: Dictionary = _objects.generators[0]
	_mouse.position = generator["center"] + Vector2(0, 2.0 * Rules.CELL_SIZE)
	_check("at a generator: %s" % [cheats.thing_at(_mouse.position)], cheats.thing_at(_mouse.position)[0] == "generator")
	cheats.ask("fill")
	_check("done at once", generator["done"])
	cheats.ask("reset")
	_check("and as before", not generator["done"] and generator["progress"] == 0.0)
	var gate: Dictionary = _objects.gates[0]
	_mouse.position = NavGrid.center_of(gate["switch"])
	cheats.ask("fill")
	_check("a gate opens, without a generator", gate["open"] and _objects.powered and _objects.collapse_left > 0.0)
	cheats.ask("reset")
	_check("shut again, no collapse", not gate["open"] and not _objects.powered and _objects.collapse_left < 0.0
		and world.kind_at(gate["cells"][0]) == WallKind.GATE)
	var chest: Dictionary = _objects.chests[0]
	var lying: Dictionary = _game._ground_items.items
	var many := lying.size()
	_mouse.position = MatchObjects.front_spot(chest)
	cheats.ask("fill")
	_check("a chest open, something on it", chest["opened"] and lying.size() == many + 1)
	cheats.ask("reset")
	_check("shut again, that gone", not chest["opened"] and lying.size() == many)
	var pallet: Dictionary = _objects.pallets[0]
	_mouse.position = pallet["center"]
	cheats.ask("fill")
	var down: bool = pallet["state"] == MatchObjects.PalletState.DOWN
	cheats.ask("reset")
	_check("a pallet down and up", down and pallet["state"] == MatchObjects.PalletState.UP)
	if _objects.hatch_cell.x >= 0:
		_mouse.position = NavGrid.center_of(_objects.hatch_cell)
		cheats.ask("fill")
		_check("the hatch open", _objects.hatch_state == MatchObjects.HatchState.OPEN)
		cheats.ask("reset")


## Hiding in a locker, getting out, and the cat finding a mouse inside.
func _locker() -> void:
	if _objects.lockers.is_empty():
		_check("the map has lockers", false)
		return
	_check("room to stand before every locker (%d)" % _objects.lockers.size(), _objects.lockers.all(func(other: Dictionary) -> bool:
		return _game._world_map.has_room(MatchObjects.front_spot(other))))
	var locker: Dictionary = _objects.lockers[0]
	var beside := _open_side_cell(locker["cell"], locker["front"])
	if beside != Vector2.ZERO: # only through its door
		_mouse.position = beside
		await _frames(2)
		_press(_mouse)
		await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
		_check("a locker can't be entered from its side or back", _mouse.posture != Rules.Posture.HIDING)
	var outside := MatchObjects.front_spot(locker)
	_mouse.position = outside
	await _frames(2)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_check("the mouse hides in the locker", _mouse.posture == Rules.Posture.HIDING)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="): # what it sees from inside
			_mouse._fit_camera()
			await _seconds(2.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
	_cat.position = outside
	_cat.get_node("Input").aim = (Vector2(locker["cell"]) * Rules.CELL_SIZE - outside).normalized()
	await _frames(2)
	_check("the cat can't see it", not Sight.can_see(_cat, _mouse, _game._world_map))
	_check("the mouse looks out and sees the cat", Sight.can_see(_mouse, _cat, _game._world_map))
	await _see_out_of_lockers(locker)
	_check("and can't hit it", not _mouse.can_be_hit())
	_cat.position = outside + Vector2(0, 30 * Rules.CELL_SIZE) # away for a moment
	_press(_mouse)
	await _seconds(Rules.LOCKER_EXIT_TIME + 0.2)
	var door: Vector2 = MatchObjects.front_spot(locker)
	_check("out again in front of its door", _mouse.posture == Rules.Posture.STAND and _mouse.position.distance_to(door) < 1.0)
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_mouse.get_node("Input").run = true
	_press(_mouse)
	await _seconds(Rules.LOCKER_RUSH_TIME + 0.2)
	_check("with the run key it rushes out in a blink", _mouse.posture == Rules.Posture.STAND)
	_mouse.get_node("Input").run = false
	_press(_mouse)
	await _seconds(Rules.LOCKER_ENTER_TIME + 0.2)
	_cat.position = outside
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.LOCKER_SEARCH_TIME * ActionMotion.DOORS_OPEN + Rules.LOCKER_GRAB_TIME + 0.3)
	_check("the cat opens the locker and carries the mouse off", _mouse.carried_by == _cat)


## A mouse in a locker sees all around, as if the locker were not there: the cat in
## every direction and at two distances, against a bare ray past the locker.
func _see_out_of_lockers(locker: Dictionary) -> void:
	var world: WorldMap = _game._world_map
	var kept := _cat.position
	var front := MatchObjects.front_way(locker)
	var seen := 0
	var behind := 0
	var open_behind := 0 # (a locker of a random map may stand in a corner)
	var wrong := 0
	for k in 24:
		for cells: float in [2.5, 5.0]:
			var way := front.rotated(TAU * k / 24.0)
			_cat.position = _mouse.position + way * cells * Rules.CELL_SIZE
			await _frames(1)
			var query := PhysicsRayQueryParameters2D.create(_mouse.position + way * 1.0, _cat.position, WorldMap.sight_mask(_mouse.height()))
			query.exclude = world.bodies_under([_mouse.position, _cat.position])
			var clear := world.get_world_2d().direct_space_state.intersect_ray(query).is_empty() \
				and world.low_walls_between(_mouse.position, _cat.position, _mouse.height()).is_empty() \
				and world.soft.open_share(_mouse.position, _cat.position, Rules.PLAYER_RADIUS * Rules.CELL_SIZE, _mouse.height()) >= 1.0
			var sees := Sight.can_see(_mouse, _cat, world)
			seen += 1 if sees else 0
			behind += 1 if sees and way.dot(front) < 0.1 else 0
			wrong += 1 if clear and not sees else 0
			open_behind += 1 if clear and way.dot(front) < 0.1 else 0
	_cat.position = kept
	await _frames(1)
	_check("looks out all around: sees %d of 48 spots, %d beside or behind its door, %d missed" % [seen, behind, wrong], wrong == 0 and seen > 4 and (behind > 0 or open_behind == 0))


## What one sees of a mouse on a hook, how it swings there, and the hook it dies on.
## A mouse on the ground heals itself nearly all the way (E held), but never gets up by itself;
## a friend then needs only a moment. Once it was on its feet it begins anew.
func _recovering() -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	_mouse.position = _open_strip(-6, 6)
	_cat.position = _mouse.position + Vector2(0, 30 * Rules.CELL_SIZE)
	_mouse.take_hit()
	_mouse.take_hit()
	await _seconds(0.3)
	_check("on the ground it is told so", _offers(_mouse, "recover"))
	var bled := _mouse.bleed_left
	input.interact = true
	await _seconds(2.0)
	var share := _mouse.heal_progress
	_check("recovers (%.3f), seen as %s, bleeding on" % [share, MatchHUD.jobs_of(_mouse, _characters)],
		absf(share - 2.0 / Rules.RECOVER_TIME) < 0.02 and MatchHUD.jobs_of(_mouse, _characters).size() == 1 and _mouse.bleed_left < bled - 1.5)
	await _hud_shot("recover", 0.1)
	input.interact = false
	input.direction = Vector2.RIGHT
	var start := _mouse.position
	await _seconds(0.5)
	input.direction = Vector2.ZERO
	_check("lets go: crawls on, and keeps what it has", _mouse.position.x > start.x + 2.0 and _mouse.heal_progress >= share)
	_mouse.heal_progress = Rules.RECOVER_SHARE - 0.02
	input.interact = true
	await _seconds(2.0)
	_check("stops at %.2f, still down (%s)" % [_mouse.heal_progress, _mouse.action_name],
		is_equal_approx(_mouse.heal_progress, Rules.RECOVER_SHARE) and _mouse.health == Rules.Health.DYING and _mouse.action_name == "recovered")
	await _hud_shot("recovered", 0.1)
	var helper := _spawn_helper_mouse()
	helper.position = _mouse.position + Vector2(Rules.CELL_SIZE, 0)
	helper.get_node("Input").interact = true # (it still tries by itself, too: no harm)
	var took := 0.0
	while _mouse.health == Rules.Health.DYING and took < 5.0:
		took += await _seconds(0.1)
	_check("a friend has it up in %.1f s" % took, _mouse.health == Rules.Health.INJURED and took < Rules.HEAL_TIME * 0.05 + 0.6)
	helper.get_node("Input").interact = false
	input.interact = false
	_characters.remove_child(helper)
	helper.queue_free()
	_mouse.take_hit()
	_check("down again: from the beginning (%.2f)" % _mouse.heal_progress, _mouse.heal_progress < 0.02)
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	await _seconds(0.3)


func _hooked() -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	var tracks: ScratchMarks = _game.get_node("ScratchMarks")
	var used := {} # hooks somebody died on, by where they stand
	for time in [1, 2, 3]:
		var index: int = range(_objects.hooks.size()).filter(func(i: int) -> bool: return _objects.hooks[i]["occupant"] == 0)[0]
		var hook: Dictionary = _objects.hooks[index]
		_mouse.health = Rules.Health.DYING
		_cat.position = _objects.hook_spot(index)
		_cat.pick_up(_mouse)
		_cat.get_node("Input").aim = _cat.position.direction_to(hook["center"])
		await _seconds(0.3)
		_press(_cat)
		await _seconds(Rules.HOOK_TIME * 0.3)
		_check("%d: still on the shoulder" % time, _mouse._animation() == "carried")
		await _seconds(Rules.HOOK_TIME * 0.45)
		_check("%d: hung up (%s)" % [time, _mouse._animation()], _mouse._animation() == "impaled")
		await _hud_shot("%d_up" % time, 0.0)
		await _seconds(Rules.HOOK_TIME * 0.35)
		_cat.position += _cat.position.direction_to(hook["center"]) * -3.0 * Rules.CELL_SIZE
		if time == 3:
			_check("3: it dies there", _mouse.health == Rules.Health.DEAD and _mouse._animation() == "hook_death")
			await _hud_shot("3_spasm", 0.1)
			await _hud_shot("3_reach", 0.9)
			_check("the hook is used up at once", _objects.hooks.all(func(h: Dictionary) -> bool:
				return h["center"] != hook["center"] or h["occupant"] == MatchObjects.USED_UP))
			await _seconds(Rules.HOOK_DEATH_TIME)
			_check("then it hangs there dead, and the hook is broken (%s)" % hook["piece"]["sprite"],
				_mouse._animation() == "hook_dead" and _mouse._shift.length() > 3.0 and (hook["piece"]["sprite"] as String).ends_with("_used"))
			await _hud_shot("3_end", 0.1)
			_check("no use to a cat", _objects.hook_near(_objects.hook_spot(index), true) != index)
			used[index] = true
			break
		_check("%d: on the hook (%s)" % [time, _mouse._animation()], _mouse.health == Rules.Health.HOOKED
			and _mouse._animation() == ("hang" if time == 1 else "hang_bad"))
		tracks.clear()
		await _seconds(2.0)
		_check("%d: it bleeds a lot (%d pools)" % [time, tracks.count(ScratchMarks.Kind.HOOK)], tracks.count(ScratchMarks.Kind.HOOK) >= 5)
		await _hud_shot("%d_hangs" % time, 0.0)
		_check("%d: the clock runs (%.2f of %.2f)" % [time, _mouse.hook_left, _mouse._hook_left], absf(_mouse.hook_left - _mouse._hook_left) < 0.3)
		if time == 1:
			_check("1: no skill checks yet", not _rules._jobs.has(_mouse.peer_id))
			_mouse._hook_left = 0.1
			await _seconds(0.3)
			_check("1: its time over, it is as if hooked twice", _mouse.hook_stage == 2 and _mouse.hook_count == 2)
			_check("1: it writhes (%s)" % _mouse._animation(), _mouse._animation() == "pang")
			await _hud_shot("1_pang", 0.0)
			await _seconds(Rules.HOOK_CHECK_FIRST)
			_check("1: and the first skill check comes at once", _rules._pending.has(_mouse.peer_id))
			await _hud_shot("1_pang_on", 0.0)
			await _seconds(PlayerCharacter.PANG_TIME)
			_check("1: then it hangs there hurt (%s)" % _mouse._animation(), _mouse._animation() != "pang")
			await _hud_shot("1_second", 0.0)
			_mouse.hook_count = 1
		else:
			await _holding_on()
		_mouse.unhook(_mouse.position)
		_objects.set_hook(index, 0)
		await _seconds(0.2)
	_mouse.dev_reset(Rules.Health.HEALTHY, true)
	_objects.dev_reset("hooks")
	_check("put back it is whole again", used.keys().all(func(i: int) -> bool:
		return _objects.hooks[i]["occupant"] == 0 and not (_objects.hooks[i]["piece"]["sprite"] as String).ends_with("_used")))
	var seen := {} # a picture of each kind there is, with nobody on it
	for index in _objects.hooks.size():
		var sprite: String = _objects.hooks[index]["piece"]["sprite"]
		if not seen.has(sprite):
			seen[sprite] = true
			_mouse.position = _objects.hook_spot(index) + _objects.hook_spot(index) - _objects.hooks[index]["center"]
			_cat.position = _mouse.position + Vector2(0, 30 * Rules.CELL_SIZE)
			await _seconds(0.6)
			await _hud_shot("kind_" + sprite, 0.0)
	var most := 0.0 # nobody on them: a breath of air tips them now and then, else they hang still
	var still := 0
	for k in 400:
		var tipped := absf(HookSway.tilt(0, k * 0.1))
		most = maxf(most, tipped)
		still += int(tipped == 0.0)
	_check("the hook swings now and then (as far as %.2f, still %d %% of the time)" % [most, still / 4], most > 0.4 and most <= 1.0 and still > 200)
	var sway: HookSway = _game.find_child("HookSway", true, false)
	for index in _objects.hooks.size():
		if _objects.hooks[index]["piece"]["sprite"] == "hook":
			_mouse.position = _objects.hook_spot(index) + (_objects.hook_spot(index) - _objects.hooks[index]["center"]) * 1.5
			for k in 4:
				sway._time = 200.0 * (HookSway.EVERY + 6.0 * sin(index * 2.4)) - index * 7.3 + 0.3 + k * 0.58 - 0.3 * int(k == 0)
				await _frames(2)
				await _hud_shot("sway_%d" % k, 0.0)
			break


## The second stage: skill checks come more and more often, then get harder; what is failed counts.
func _holding_on() -> void:
	var gaps := []
	var zones := []
	var holds := []
	for share: float in [0.0, 0.3, 0.6, 1.0, 1.0 + Rules.HOOK_OVERTIME / Rules.HOOK_STAGE_TIME]: # (the last: far into overtime)
		_mouse.hook_left = Rules.HOOK_STAGE_TIME * (1.0 - share)
		gaps.append(range(40).reduce(func(sum: float, _k: int) -> float: return sum + _rules._struggle_gap(_mouse.peer_id) / 40.0, 0.0))
		zones.append(_rules._struggle_zone(_mouse.peer_id))
		holds.append(range(16).filter(func(k: int) -> bool:
			_mouse.hook_left = Rules.HOOK_STAGE_TIME * (1.0 - share) - k * 0.25
			return _mouse._holds_on()).size() / 16.0)
	_check("they come more often: %s s" % [gaps.map(func(gap: float) -> String: return "%.1f" % gap)], gaps[0] > gaps[1] and gaps[1] > gaps[2] and gaps[2] > gaps[3] and gaps[3] > gaps[4])
	_check("much faster at first than at the end", gaps[0] - gaps[1] > (gaps[2] - gaps[3]) * 1.5)
	_check("then get smaller: %s" % [zones], zones[0] == 1.0 and is_equal_approx(zones[2], 1.0) and is_equal_approx(zones[3], Rules.HOOK_CHECK_ZONE[0]) and is_equal_approx(zones[4], Rules.HOOK_CHECK_ZONE[1]))
	_check("and it holds on longer: %s" % [holds], holds[0] < 0.5 and holds[4] > 0.8)
	_mouse._hook_left = Rules.HOOK_STAGE_TIME * 0.3
	await _seconds(0.5)
	_check("a skill check is due", _rules._next_check.has(_mouse.peer_id) or _rules._pending.has(_mouse.peer_id))
	while not _mouse._holds_on():
		await _frames(1)
	await _frames(2)
	_check("it pulls itself up (%s)" % _mouse._animation(), _mouse._animation() == "struggle")
	await _hud_shot("2_holds", 0.0)
	# A great one stops the clock, and the next check waits.
	_rules._pending.erase(_mouse.peer_id)
	_rules._apply_result(_mouse.peer_id, MatchRules.Result.GREAT)
	var stood := _mouse._hook_left
	_check("great: the next one is put off (%.1f s)" % _rules._next_check[_mouse.peer_id], _rules._next_check[_mouse.peer_id] > Rules.HOOK_GREAT_FREEZE)
	await _seconds(Rules.HOOK_GREAT_FREEZE * 0.6)
	_check("and the clock stands still", _mouse.hook_frozen and _mouse._hook_left == stood)
	await _hud_shot("2_frozen", 0.0)
	await _seconds(Rules.HOOK_GREAT_FREEZE * 0.6)
	_check("then runs again", not _mouse.hook_frozen and _mouse._hook_left < stood)
	_mouse._hook_left = 0.2
	await _seconds(1.5)
	_check("time over: it lives on in overtime (%s)" % MatchHUD.hook_state(_mouse), _mouse.health == Rules.Health.HOOKED
		and _mouse.hook_left < 0.0 and MatchHUD.hook_state(_mouse).begins_with("Overtime"))
	await _hud_shot("2_overtime", 0.0)
	# Fail, pass, fail: alive. One more: three in all.
	for row: Array in [[[false, true, false], false, "two failed, one passed between"], [[false, true, false, false], true, "two in a row"],
			[[false, true, false, true, false], true, "three in all"]]:
		_mouse.health = Rules.Health.HOOKED
		_mouse.hook_stage = 2
		_mouse.hook_fails = 0
		_mouse.fails_in_row = 0
		for passed: bool in row[0]:
			if _mouse.health == Rules.Health.HOOKED: # (before the rules look at it again)
				_mouse.hold_on(passed)
		_check("%s: %s" % [row[2], "dead" if row[1] else "alive"], (_mouse.health == Rules.Health.DEAD) == row[1])
	_mouse.health = Rules.Health.HOOKED
	_mouse.hook_stage = 2


## Just hit, a mouse runs through the cat that shuts it in, and only for a moment.
func _slip() -> void:
	var cell := _open_strip(-1, 12)
	var input: PlayerInput = _mouse.get_node("Input")
	for hit in [false, true]:
		_mouse.dev_reset(Rules.Health.HEALTHY, true)
		_mouse.position = cell
		_cat.position = cell + Vector2(1.2 * Rules.CELL_SIZE, 0)
		_cat.velocity = Vector2.ZERO
		await _frames(3)
		if hit:
			_mouse.take_hit()
			_check("hit: no body for a moment", _mouse.slips and _mouse.collision_layer == 0)
		input.set_process(false)
		input.direction = Vector2.RIGHT
		input.run = true
		await _seconds(0.5)
		input.direction = Vector2.ZERO
		input.run = false
		await _frames(2)
		var past := _mouse.position.x - _cat.position.x
		_check("%s, %.0f pixels past the cat" % ["just hit it gets by" if hit else "otherwise the cat bars its way", past], (past > 0.0) == hit)
	await _seconds(Rules.HIT_PASS_TIME)
	_check("then it is solid again", not _mouse.slips and _mouse.collision_layer != 0)
	_mouse.take_hit()
	_mouse.dev_reset(Rules.Health.HEALTHY)
	_mouse.take_hit()
	_mouse.position = _cat.position
	await _seconds(Rules.HIT_PASS_TIME + 0.4)
	_check("not while it stands in somebody", _mouse.slips)
	_mouse.position = cell
	await _seconds(0.2)
	_check("but as soon as it is out", not _mouse.slips)
	input.set_process(true)


## Blood on the move, however slowly, rarer than scratch marks; larger spots, and more of them, from a mouse that is down.
## With --shot pictures of both trails.
func _bleeds(tracks: ScratchMarks) -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	var start := _open_strip(-2, 24)
	var drops := {}
	for how: String in ["run", "walk", "crouch", "crawl"]:
		_mouse.health = Rules.Health.DYING if how == "crawl" else Rules.Health.INJURED
		_mouse.bleed_left = Rules.DYING_TIME
		_mouse.position = start
		input.set_process(false) # (apply_view() gives it back to the keyboard)
		input.direction = Vector2.RIGHT
		input.run = how == "run"
		input.crouch = how == "crouch"
		await _seconds(0.3)
		tracks.clear()
		await _seconds(2.0)
		drops[how] = tracks.count(ScratchMarks.Kind.POOL if how == "crawl" else ScratchMarks.Kind.BLOOD)
		if how == "run":
			drops["scratches"] = tracks.count(ScratchMarks.Kind.SCRATCH)
		var before := Network.controlled_id
		Network.controlled_id = _cat.peer_id
		_cat.position = _mouse.position + Vector2(0, 1.5) * Rules.CELL_SIZE
		_cat.facing = Vector2.LEFT
		_cat.get_node("Input").aim = Vector2.LEFT
		_game.apply_view()
		await _hud_shot("blood_" + how, 0.15)
		Network.controlled_id = before
		_game.apply_view()
	var watching := Network.controlled_id
	for eyes: PlayerCharacter in [_mouse, _cat]:
		Network.controlled_id = eyes.peer_id
		await _seconds(0.2)
		_check("%s sees the blood%s" % [Rules.role_name(eyes.role), ", but no scratch marks" if eyes == _mouse else " and the scratch marks"],
			tracks.visible and tracks._shows_scratches == (eyes == _cat))
	Network.controlled_id = watching
	input.direction = Vector2.ZERO
	input.run = false
	input.crouch = false
	_check("drops in two seconds: %s" % drops, drops["run"] >= 3 and drops["run"] < drops["scratches"] * 0.6
		and absi(drops["walk"] - drops["run"]) <= 1 and absi(drops["crouch"] - drops["run"]) <= 1 and drops["crawl"] > drops["run"])


## Bloodlust, blood, crows and the hatch (the mouse jumps in; then a new hatch
## opening the cat closes).
func _extras() -> void:
	Engine.time_scale = 10.0
	var input: PlayerInput = _cat.get_node("Input")
	var spot := _open_square(6)
	_mouse.position = spot
	_cat.position = spot - Vector2(1.5 * Rules.CELL_SIZE, 0)
	input.aim = Vector2.RIGHT
	await _seconds(Rules.BLOODLUST_TIMES[2] + 0.5)
	_check("bloodlust 3 after %.1f s of chase" % Rules.BLOODLUST_TIMES[2], _cat.bloodlust == 3)
	input.aim = Vector2.LEFT # looking away (and beyond the short all-round sight): the chase is lost
	_cat.position = spot - Vector2((Rules.CAT_NEAR_SIGHT + 2.0) * Rules.CELL_SIZE, 0)
	await _seconds(Rules.CHASE_BUFFER + 0.5)
	_check("bloodlust gone when the chase is lost", _cat.bloodlust == 0)

	var tracks: ScratchMarks = _game.get_node("ScratchMarks")
	_mouse.health = Rules.Health.INJURED
	await _seconds(2.0)
	_check("an injured mouse bleeds while standing (%d drops)" % tracks.count(ScratchMarks.Kind.BLOOD),
		tracks.count(ScratchMarks.Kind.BLOOD) > 0)
	await _bleeds(tracks)
	_mouse.health = Rules.Health.HEALTHY

	var markers: WorldMarkers = _game.get_node("WorldMarkers")
	_mouse.position = spot + Vector2(0, 3.0 * Rules.CELL_SIZE) # a step: the idle time starts now
	await _frames(2)
	Engine.time_scale = 6.0
	await _seconds(Rules.CROW_IDLE_TIME - 5.0)
	_check("no crows yet", markers.crow_count() == 0)
	await _seconds(6.0)
	Engine.time_scale = 1.0
	_check("crows after %.0f s standing still" % Rules.CROW_IDLE_TIME, markers.crow_count() > 0)

	_check("no hatch with one mouse and no generator done", _objects.hatch_state == MatchObjects.HatchState.HIDDEN)
	_objects.add_generator_progress(0, 1.0)
	await _frames(3)
	_check("the hatch opens for the last mouse", _objects.hatch_state == MatchObjects.HatchState.OPEN)
	var hatch_spot := _free_cell_next_to(_objects.hatch_cell)
	_mouse.position = hatch_spot
	await _frames(2)
	_press(_mouse)
	await _seconds(Rules.HATCH_JUMP_TIME + 0.2)
	_check("the mouse escaped through the hatch", _mouse.health == Rules.Health.ESCAPED)

	_mouse.health = Rules.Health.HEALTHY # back in play: test the cat closing it
	_objects.set_hatch(MatchObjects.HatchState.OPEN)
	_cat.position = hatch_spot
	_mouse.position = spot
	await _frames(2)
	_press(_cat)
	await _seconds(Rules.HATCH_CLOSE_TIME + 0.2)
	_check("the cat closed the hatch", _objects.hatch_state == MatchObjects.HatchState.CLOSED)
	_check("closing it powered the gates and started the collapse", _objects.powered and _objects.collapse_left > 0.0)
	Engine.time_scale = 1.0


## Running along the walls of the map past its windows, fence gaps and pallets, close to
## the wall and pushing into it: their edges do not stop anyone (Rules.LEDGE).
func _ledges() -> void:
	var world: WorldMap = _game._world_map
	var places: Array = [] # [middle, across, half its length, what]
	for opening: Dictionary in world.openings:
		if opening["kind"] != WallKind.PALLET:
			places.append([opening["center"], opening["across"], opening["half"], WallKind.name_of(opening["kind"])])
	for pallet: Dictionary in _objects.pallets: # (standing in its gap, against the wall)
		places.append([pallet["center"], pallet["across"], pallet["half"], "pallet"])
	_cat.position = Vector2.ONE * 1.5 * Rules.CELL_SIZE
	var input: PlayerInput = _mouse.get_node("Input")
	input.run = true
	var tried := 0
	var stuck: Array[String] = []
	Engine.time_scale = 4.0
	for place: Array in places.slice(0, 24):
		var middle: Vector2 = place[0]
		for side: Vector2 in [place[1], -place[1]]:
			for along: Vector2 in [side.orthogonal(), -side.orthogonal()]:
				var from: Vector2 = middle - along * (place[2] + 2.0 * Rules.CELL_SIZE)
				var start := Vector2.INF # against the wall
				for off in range(4, 26):
					if world.has_room(from + side * off):
						start = from + side * off
						break
				if start == Vector2.INF:
					continue
				var clear := true # (nothing big on this wall there: a locker, a corner ...)
				for step in range(0, int(2.0 * place[2] + 4.0 * Rules.CELL_SIZE), 4):
					clear = clear and world.has_room(start + along * step + side * Rules.LEDGE) \
						and world.stairs_at(start + along * step).is_empty() # (nor stairs one falls onto)
				if not clear:
					continue
				for into: float in [0.0, 45.0]:
					_mouse.position = start
					_mouse.snap_to(start, middle)
					input.direction = (along * cos(deg_to_rad(into)) - side * sin(deg_to_rad(into))).normalized()
					var far: float = place[2] + 1.0 * Rules.CELL_SIZE
					var past := false
					for frame in 90:
						await get_tree().physics_frame
						if (_mouse.position - middle).dot(along) > far or (_mouse.position - middle).dot(side) < -4.0:
							past = true # (or went through the gap)
							break
					tried += 1
					if not past:
						stuck.append("%s at %s, side %s, along %s, %.0f degrees: stands at %s" % [place[3],
							(middle / Rules.CELL_SIZE).round(), side.round(), along.round(), into, _mouse.position - middle])
	Engine.time_scale = 1.0
	input.direction = Vector2.ZERO
	for line in stuck:
		print("     ", line)
	_check("no edge stops a mouse along a wall (%d of %d runs)" % [stuck.size(), tried],
		(tried > 0 or "--map=-1" in OS.get_cmdline_user_args()) and stuck.is_empty()) # (a random map may have no wall with room for it)


## Attacks: a swipe up close, no second hit during the cooldown, a lunge from
## further away, a miss, touching doesn't hurt, body blocking.
func _attack() -> void:
	var input: PlayerInput = _cat.get_node("Input")
	var spot := _open_strip(-6, 7) # free cells from 6 left to 7 right of it
	_cat._hit_cooldown = 0.0
	var place := func(gap_cells: float) -> void:
		_cat.position = spot
		_mouse.position = spot + Vector2(gap_cells * Rules.CELL_SIZE, 0)
		input.aim = Vector2.RIGHT
	place.call(1.4)
	await _frames(2)
	input.attack_presses += 1
	await _seconds(0.3)
	_check("a swipe up close hits", _mouse.health == Rules.Health.INJURED)
	place.call(1.4)
	input.attack_presses += 1
	await _seconds(0.3)
	_check("no second hit during the cooldown", _mouse.health == Rules.Health.INJURED)
	await _seconds(Rules.ATTACK_HIT_COOLDOWN)

	_mouse.health = Rules.Health.HEALTHY
	place.call(4.0)
	await _frames(2)
	input.attack_held = true
	input.attack_presses += 1
	await _seconds(Rules.LUNGE_AFTER + Rules.LUNGE_TIME + 0.1)
	input.attack_held = false
	_check("a lunge reaches a mouse 4 cells away", _mouse.health == Rules.Health.INJURED)
	await _seconds(Rules.ATTACK_HIT_COOLDOWN)

	_mouse.health = Rules.Health.HEALTHY
	place.call(1.4)
	input.aim = Vector2.LEFT
	await _frames(2)
	input.attack_presses += 1
	await _seconds(0.4)
	_check("a swipe the other way misses", _mouse.health == Rules.Health.HEALTHY)
	await _seconds(Rules.ATTACK_MISS_COOLDOWN)

	place.call(1.4)
	await _frames(2)
	input.attack_presses += 1
	await _seconds(Rules.ATTACK_WINDUP * 0.5)
	_mouse.position += Vector2(0, 2.0 * Rules.CELL_SIZE) # a sidestep during the wind-up
	await _seconds(0.4)
	_check("a sidestep at the last moment dodges", _mouse.health == Rules.Health.HEALTHY)
	await _seconds(Rules.ATTACK_MISS_COOLDOWN)

	# A person hits more easily than a bot, which has to strike the mouse's middle.
	var cat_input: PlayerInput = _cat.get_node("Input")
	for how: Array in [[2.1, 0.0], [1.4, 1.0], [2.6, 0.0], [0.6, 2.0]]: # so far ahead and aside
		_mouse.position = spot + Vector2(how[0], how[1]) * Rules.CELL_SIZE
		_cat.position = spot
		_cat.facing = Vector2.RIGHT
		var by_hand := _cat._mouse_in_reach() == _mouse
		cat_input.cat_brain = CatBrain.new(_cat, cat_input)
		var by_bot := _cat._mouse_in_reach() == _mouse
		cat_input.cat_brain = null
		_check("%.1f ahead, %.1f aside: a person %s, a bot misses" % [how[0], how[1], "hits" if by_hand else "misses"],
			by_hand == (how[0] == 2.1 or how[1] == 1.0) and not by_bot)

	_cat.position = spot
	_mouse.position = spot - Vector2(2.0 * Rules.CELL_SIZE, 0) # right behind the cat
	input.aim = Vector2.RIGHT
	await _frames(2)
	_check("the cat sees a mouse right behind it (near sight)", Sight.can_see(_cat, _mouse, _game._world_map))
	_mouse.position = spot - Vector2(5.0 * Rules.CELL_SIZE, 0)
	await _frames(2)
	_check("but not one further behind", not Sight.can_see(_cat, _mouse, _game._world_map))

	# After a hit the cat nearly stops (90%), then gets its speed back.
	_cat._hit_cooldown = 0.0
	place.call(1.4)
	await _frames(2)
	input.attack_presses += 1
	await _seconds(0.3)
	_check("hit again", _mouse.health == Rules.Health.INJURED)
	_mouse.health = Rules.Health.HEALTHY
	_mouse.position = spot + Vector2(0, 30 * Rules.CELL_SIZE) # out of the way
	_check("right after the hit the cat is at %.0f%% speed" % (_cat.cooldown_speed_factor() * 100.0),
		is_equal_approx(_cat.cooldown_speed_factor(), Rules.CAT_HIT_SLOWDOWN))
	_cat.position = spot
	input.direction = Vector2.RIGHT
	var before := _cat.position
	await _seconds(0.4)
	var crawled := (_cat.position.x - before.x) / Rules.CELL_SIZE
	_check("and moves only %.2f cells in 0.4 s" % crawled, crawled < Rules.CAT_SPEED * 0.4 * 0.15)
	input.direction = Vector2.ZERO
	await _seconds(Rules.ATTACK_HIT_COOLDOWN)
	_check("full speed again after the cooldown", _cat.cooldown_speed_factor() == 1.0)

	# A click does not carry the cat forward; a lunge goes on until the button is let
	# go, and only one held to its end costs more cooldown.
	_mouse.position = spot + Vector2(0, 30 * Rules.CELL_SIZE)
	var went: Array[float] = []
	var tired: Array[float] = []
	for held: float in [0.0, 0.1, 0.3, 2.0]:
		_cat._hit_cooldown = 0.0
		_cat.position = spot
		input.aim = Vector2.RIGHT
		await _frames(2)
		input.attack_held = held > 0.0
		input.attack_presses += 1
		var most := 0.0
		for frame in 60:
			await get_tree().physics_frame
			if (frame + 1) / 60.0 >= held:
				input.attack_held = false
			most = maxf(most, _cat._hit_cooldown)
		went.append((_cat.position.x - spot.x) / Rules.CELL_SIZE)
		tired.append(most)
	input.attack_held = false
	_check("a click swipes on the spot (%.2f and %.2f cells)" % [went[0], went[1]], went[0] < 0.1 and went[1] < 0.1)
	_check("a lunge lasts as long as the button is held (%.2f, %.2f cells)" % [went[2], went[3]],
		went[2] > 1.0 and went[3] > went[2] + 2.0)
	_check("only the longest lunge tires (%s)" % [tired], absf(tired[1] - tired[2]) < 0.05
		and tired[3] > tired[2] + Rules.FULL_LUNGE_FATIGUE - 0.05)

	# A lunge into a wall stops there, with the miss cooldown.
	var wall_spot := _spot_before_wall()
	if wall_spot != Vector2.INF:
		_cat.position = wall_spot
		input.aim = Vector2.RIGHT
		await _frames(2)
		input.attack_held = true
		input.attack_presses += 1
		await _seconds(0.3)
		input.attack_held = false
		_check("a lunge into a wall ends there (cooldown %.2f s)" % _cat._hit_cooldown,
			not _cat.attacking and _cat._hit_cooldown > 0.0 and _cat._cooldown_slowdown == Rules.CAT_MISS_SLOWDOWN)
		await _seconds(Rules.ATTACK_MISS_COOLDOWN)
	else:
		print("(no wall spot found for the obstacle check)")
	_mouse.position = spot + Vector2(3.0 * Rules.CELL_SIZE, 0)

	# Walking into the mouse: no damage, and it can't pass through.
	_mouse.position = spot + Vector2(1.2 * Rules.CELL_SIZE, 0)
	_cat.position = spot - Vector2(0.6 * Rules.CELL_SIZE, 0)
	input.aim = Vector2.RIGHT
	input.direction = Vector2.RIGHT
	await _seconds(0.6)
	_check("touching doesn't hurt", _mouse.health == Rules.Health.HEALTHY)
	_check("the mouse blocks the cat", _cat.position.x < _mouse.position.x)
	_mouse.health = Rules.Health.DYING
	await _seconds(0.6)
	input.direction = Vector2.ZERO
	_check("a dying mouse doesn't block", _cat.position.x > _mouse.position.x)


## The cat looks toward its aim while walking another way; its cone is 150 degrees.
func _aim() -> void:
	var input: PlayerInput = _cat.get_node("Input")
	var open_spot := _mouse.position # a spawn cell: the 3 x 3 cells around it are open
	_cat.position = open_spot
	_cat._hit_cooldown = 0.0 # full speed for the walk (the mouse is out of reach)
	_mouse.position = open_spot + Vector2(0, 6 * Rules.CELL_SIZE)
	input.aim = Vector2.RIGHT
	input.direction = Vector2.UP
	await _seconds(0.3)
	input.direction = Vector2.ZERO
	_cat._hit_cooldown = INF
	_check("cat faces its aim (%s) while walking up" % _cat.facing.round(), _cat.facing.is_equal_approx(Vector2.RIGHT))
	_check("and it really walked up", _cat.position.y < open_spot.y - Rules.CELL_SIZE)
	# Beyond the short all-round sight only the cone counts; within it, everything.
	var middle := _open_strip(-6, 6, 5)
	_cat.position = middle
	for distance in [Rules.CAT_NEAR_SIGHT + 1.5, Rules.CAT_NEAR_SIGHT - 1.0]:
		for degrees in [0.0, 70.0, 80.0, 180.0]:
			input.aim = Vector2.RIGHT
			_mouse.position = middle + Vector2.RIGHT.rotated(deg_to_rad(degrees)) * distance * Rules.CELL_SIZE
			await _frames(2)
			var seen := Sight.can_see(_cat, _mouse, _game._world_map)
			_check("mouse %.0f degrees off the aim, %.1f cells away: %s" % [degrees, distance, "seen" if seen else "not seen"],
				seen == (degrees <= Rules.CAT_VIEW_ANGLE / 2.0 or distance < Rules.CAT_NEAR_SIGHT))


## Terror radius strength by distance, and scratch marks only from running.
func _cues() -> void:
	var scratches: ScratchMarks = _game.get_node("ScratchMarks")
	_mouse.position = _open_strip(-11, 11, 1) # room to run 10 cells either way
	# Toward the middle of the ground floor, so the cat stays on it (levels lie to the right).
	var inward := Vector2.LEFT if _mouse.position.x > MapGenerator.ground_size.x * Rules.CELL_SIZE / 2.0 else Vector2.RIGHT
	for distance in [5.0, 40.0, 79.0, 100.0]:
		_cat.position = _mouse.position + inward * distance * Rules.CELL_SIZE
		if _cat.position.x < 0.0 or _cat.position.x > MapGenerator.ground_size.x * Rules.CELL_SIZE \
				or _mouse.position.x > MapGenerator.ground_size.x * Rules.CELL_SIZE: # (a small map, or the strip is upstairs)
			continue
		await _frames(2)
		var intensity := TerrorRadius.intensity_for(_mouse, _characters)
		_check("terror radius at %.0f cells: %.2f" % [distance, intensity],
			(intensity > 0.0) == (distance < Rules.TERROR_RADIUS))
		var board: SoundBoard = _game.get_node("SoundBoard")
		var heard := board.played()
		await _hud_shot("at%.0f" % distance, 0.05)
		await _seconds(1.5)
		_check("the heart beats, plainly, only within it (%d, %.2f)" % [board.played() - heard, TerrorRadius.felt(intensity)],
			board.played() > heard and TerrorRadius.felt(intensity) > 0.3 if intensity > 0.0 else TerrorRadius.felt(intensity) == 0.0)
	_cat.position = _mouse.position + inward * 100 * Rules.CELL_SIZE
	var input: PlayerInput = _mouse.get_node("Input")
	var start := _mouse.position
	for direction in [Vector2.RIGHT, Vector2.LEFT]:
		input.direction = direction
		input.run = false
		await _seconds(1.0)
		_check("walking leaves no scratch marks (%d)" % scratches.count(ScratchMarks.Kind.SCRATCH), scratches.count(ScratchMarks.Kind.SCRATCH) == 0)
		_mouse.position = start
		input.run = true
		await _seconds(1.0)
		_check("running leaves scratch marks (%d)" % scratches.count(ScratchMarks.Kind.SCRATCH), scratches.count(ScratchMarks.Kind.SCRATCH) > 0)
		input.direction = Vector2.ZERO
		await _seconds(Rules.SCRATCH_TIME + 0.5)
		_check("they fade after %.0f s" % Rules.SCRATCH_TIME, scratches.count(ScratchMarks.Kind.SCRATCH) == 0)
		_mouse.position = start
	# For a look (not headless): first as the mouse with the cat close (heartbeat),
	# then as the cat watching the mouse run past (scratch marks).
	_cat.position = _mouse.position + Vector2(8 * Rules.CELL_SIZE, 0)
	await _seconds(1.5)
	_game.control(Network.DEV_CAT_ID)
	_cat.position = _mouse.position + Vector2(-6 * Rules.CELL_SIZE, 0)
	_cat.facing = Vector2.RIGHT
	input.direction = Vector2(1, 0.3).normalized()
	input.run = true
	await _seconds(1.2)
	input.direction = Vector2.ZERO
	await _seconds(0.5)


## Shows each skill check minigame for a while, unanswered.
func _show_skill_checks() -> void:
	Network.bot_mode = false
	var ui: SkillCheckUI = _game.get_node("HUD/SkillCheck")
	for kind in SkillCheckUI.Kind.size():
		var answered := [false]
		ui.start(kind, 1.0, func(_result: int) -> void: answered[0] = true)
		await _seconds(3.5)
		_check("minigame %s ran and timed out" % SkillCheckUI.Kind.keys()[kind], answered[0])


# --- Helpers ----------------------------------------------------------------------------

func _press(character: PlayerCharacter) -> void:
	if character.role == Rules.Role.CAT:
		_look_at_use(character)
	character.get_node("Input").vault_presses += 1


func _put_next_to(character: PlayerCharacter, cells: Array) -> bool:
	for cell: Vector2i in cells:
		for direction in MapCanvas.DIRECTIONS:
			var spot: Vector2i = cell + direction
			if MapGenerator._is_open_area(_game._grid, spot) or _game._world_map.kind_at(spot) == WallKind.EMPTY:
				character.position = (Vector2(spot) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
				return true
	return false


## The middle of an open cell next to `cell` that is not on its `front` side;
## Vector2.ZERO if there is none.
func _open_side_cell(cell: Vector2i, front: Vector2i) -> Vector2:
	for direction in MapCanvas.DIRECTIONS:
		if direction != front and _game._world_map.kind_at(cell + direction) == WallKind.EMPTY:
			return NavGrid.center_of(cell + direction)
	return Vector2.ZERO


func _free_cell_next_to(cell: Vector2i) -> Vector2:
	for direction in MapCanvas.DIRECTIONS:
		if _game._world_map.kind_at(cell + direction) == WallKind.EMPTY:
			return (Vector2(cell + direction) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	return (Vector2(cell) + Vector2(0.5, 1.5)) * Rules.CELL_SIZE


## A ground cell with two free cells to the right and then a solid wall (no
## vault, nothing that changes), all three rows of the way clear.
func _spot_before_wall() -> Vector2:
	var ground := MapGenerator.ground_size
	for y in range(2, ground.y - 2):
		for x in range(2, ground.x - 4):
			var ok := true
			for dy in range(-1, 2):
				for dx in range(0, 2):
					if _game._world_map.kind_at(Vector2i(x + dx, y + dy)) != WallKind.EMPTY:
						ok = false
			if not ok:
				continue
			var wall: int = _game._world_map.kind_at(Vector2i(x + 2, y))
			if wall in [WallKind.BRICK, WallKind.WOOD_FENCE, WallKind.INTERIOR] and not _game._world_map.is_diagonal(Vector2i(x + 2, y)):
				return (Vector2(x, y) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	return Vector2.INF


## The centre of a ground-floor cell with every cell within `radius` empty.
func _open_square(radius: int) -> Vector2:
	var ground := MapGenerator.ground_size
	for y in range(radius + 1, ground.y - radius - 1):
		for x in range(radius + 1, ground.x - radius - 1):
			var ok := true
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					if _game._world_map.kind_at(Vector2i(x + dx, y + dy)) != WallKind.EMPTY:
						ok = false
						break
				if not ok:
					break
			if ok:
				return (Vector2(x, y) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	return _mouse.position


## The centre of a cell with every cell from `left` to `right` columns away (and
## one row above and `below` rows under it) free: with room for a step aside, if there is such a place.
func _open_strip(left: int, right: int, below := 4) -> Vector2:
	for y in range(2, MapGenerator.height - 2):
		for x in range(-left + 1, MapGenerator.width - right - 1):
			var ok := true
			for dy in range(-1, below + 1):
				for dx in range(left, right + 1):
					if _game._world_map.kind_at(Vector2i(x + dx, y + dy)) != WallKind.EMPTY:
						ok = false
						break
				if not ok:
					break
			if ok:
				return (Vector2(x, y) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	return _open_strip(left, right, 1) if below > 1 else _mouse.position


static func _cells_of(rect: Rect2i) -> Array:
	var cells: Array = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	return cells


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Waits at least `seconds` of game time; returns how long it really waited.
func _seconds(seconds: float) -> float:
	var waited := 0.0
	while waited < seconds:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	return waited


func _check(what: String, ok: bool) -> void:
	_failures += 0 if ok else 1
	print("%-4s %s" % ["ok" if ok else "FAIL", what])


## Turns the cat to what it can use where it stands, as a player would.
func _look_at_use(cat: PlayerCharacter) -> void:
	var input: PlayerInput = cat.get_node("Input")
	var kept := cat.facing
	for k in 16:
		cat.facing = kept.rotated(TAU * k / 16.0)
		if _rules._space_use(cat).has("label"):
			input.aim = cat.facing
			return
	cat.facing = kept


# --- Interaction hints ----------------------------------------------------------------

## The keys shown on what one can use (InteractionHints): there exactly when the key
## works. First each thing by itself, then random places and looks around all of them.
func _hints() -> void:
	seed(5)
	var helper := _spawn_helper_mouse()
	await _frames(3)
	for c: PlayerCharacter in [_cat, _mouse, helper]:
		c.set_physics_process(false) # (nothing moves on by itself)
	var home := _mouse.position
	var far := _open_spot()
	helper.position = far

	# The cat at a hook.
	var hook: Dictionary = _objects.hooks[0]
	var way := Vector2(hook["side"]).rotated(hook["turn"])
	_cat.position = _objects.hook_spot(0)
	_cat.facing = -way
	_check("nothing at a hook with empty paws", not _offers(_cat, "hook"))
	_mouse.health = Rules.Health.DYING
	_mouse.position = _cat.position + way.orthogonal() * 8.0
	_cat.facing = _cat.position.direction_to(_mouse.position)
	_check("a dying mouse: pick up", _offers(_cat, "pick up"))
	_check("the hint is on the mouse", _rules.hints(_cat)[0][3] == _mouse.peer_id)
	_cat.facing = -_cat.facing
	_check("looking away from it: nothing", not _offers(_cat, "pick up"))
	_cat.pick_up(_mouse)
	_check("the carried mouse can wiggle", _offers(_mouse, "wiggle free"))
	_cat.facing = -way
	_check("carrying, at the hook, looking at it: hook", _offers(_cat, "hook") and _rules.hints(_cat).size() == 1)
	_check("on the hook, key Space", _rules.hints(_cat)[0][2] == hook["center"] and InteractionHints.key_name(_rules.hints(_cat)[0][0]) == "Space")
	await _hint_picture(_cat, "hook")
	_cat.facing = way
	_check("looking away from the hook: nothing", _rules.hints(_cat).is_empty())
	_cat.facing = -way
	_cat.position = _objects.hook_spot(0) + way * Rules.CELL_SIZE * 3.0
	_check("too far from the hook: nothing", _rules.hints(_cat).is_empty())
	_cat.carrying = null
	_mouse.hang_on_hook(0, _objects.hook_spot(0))
	_objects.set_hook(0, _mouse.peer_id)
	_check("on the hook: try to get off", _offers(_mouse, "try to get off"))
	helper.position = _mouse.position + way * 10.0
	_check("the other mouse: unhook", _offers(helper, "unhook"))
	_mouse.unhook(_mouse.position)
	_objects.set_hook(0, 0)
	_mouse.health = Rules.Health.INJURED
	_mouse.position = far
	helper.position = far + Vector2(8, 0)
	_mouse.item = Rules.Item.MEDKIT
	_mouse.item_charge = 1.0
	_check("an injured friend: heal; oneself with a medkit: heal yourself", _offers(helper, "heal") and _offers(_mouse, "heal yourself"))
	_mouse.health = Rules.Health.HEALTHY
	helper.health = Rules.Health.HEALTHY
	helper.position = home
	_check("nothing in the open", _rules.hints(_mouse).is_empty())

	# Repairing, with a toolbox too; kicking only once it is begun.
	_mouse.item = Rules.Item.TOOLBOX
	_mouse.position = _objects.generator_spot(0, _objects.generators[0]["sides"][0])
	_check("a generator with a toolbox: two hints", _offers(_mouse, "repair") and _offers(_mouse, "repair faster"))
	await _hint_picture(_mouse, "repair")
	_mouse.item = Rules.Item.NONE
	_cat.position = _mouse.position
	_mouse.position = far
	_cat.facing = _cat.position.direction_to(_objects.generators[0]["center"])
	_check("nothing to kick on a new generator", not _offers(_cat, "kick"))
	_objects.generators[0]["progress"] = 0.5
	_check("a begun one: kick", _offers(_cat, "kick"))
	_mouse.position = _cat.position
	_mouse.start_action("test", 1.0, Callable())
	_check("nothing while it is busy", _rules.hints(_mouse).is_empty())
	_stop(_mouse)
	if not _objects.lockers.is_empty():
		_mouse.position = MatchObjects.front_spot(_objects.lockers[0])
		_check("a locker: hide", _offers(_mouse, "hide"))
		await _hint_picture(_mouse, "locker")
	_check("the gate switch only with power", not _gate_hint(false) and _gate_hint(true))

	# What the server says reaches the player it is for, and a bot gets none.
	for c: PlayerCharacter in [_cat, helper]:
		c.position = far
	Network.bot_mode = false
	_game.control(_mouse.peer_id)
	_mouse.position = _objects.generator_spot(0, _objects.generators[0]["sides"][0])
	await _seconds(0.2)
	_check("the player sees it", _game._hints.shown().size() == 1 and _game._hints.shown()[0][1] == "repair")
	Network.bot_mode = true
	await _seconds(0.2)
	_check("a bot is told nothing", _game._hints.shown().is_empty())

	await _hints_all_over(far)


func _offers(c: PlayerCharacter, label: String) -> bool:
	return _rules.hints(c).any(func(hint: Array) -> bool: return hint[1] == label)


func _gate_hint(power: bool) -> bool:
	_objects.powered = power
	for direction in MapCanvas.DIRECTIONS:
		_mouse.position = NavGrid.center_of(_objects.gates[0]["switch"] + direction)
		if _offers(_mouse, "open the gate"):
			return true
	return false


## A free place away from everything one can use.
func _open_spot() -> Vector2:
	var world: WorldMap = _game._world_map
	var kept := _mouse.position
	for k in 5000:
		_mouse.position = NavGrid.center_of(Vector2i(randi_range(3, MapGenerator.width - 4), randi_range(3, MapGenerator.height - 4)))
		if world.has_room(_mouse.position) and _rules.hints(_mouse).is_empty() and _mouse.vault_here().is_empty():
			var spot := _mouse.position
			_mouse.position = kept
			return spot
	return kept


## Breaks off whatever `c` has begun, without its effect.
func _stop(c: PlayerCharacter) -> void:
	c._action_left = 0.0
	c._vault_time = 0.0
	c._vault_request = 0.0
	c.show_action("", 0.0)
	c.posture = Rules.Posture.STAND


## Stands the mouse and the cat at random places by the things of the map, presses Space
## and E, and compares what begins with what the hints said.
func _hints_all_over(far: Vector2) -> void:
	var world: WorldMap = _game._world_map
	var places: Array[Vector2] = []
	for list: Array in [_objects.lockers, _objects.pallets, _objects.hooks, _objects.generators, _objects.chests]:
		for k in mini(list.size(), 8):
			places.append(list[k]["center"])
	var windows: Array[Vector2] = []
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			if WallKind.is_vault(world.kind_at(Vector2i(x, y))):
				windows.append(NavGrid.center_of(Vector2i(x, y)))
	windows.shuffle()
	places.append_array(windows.slice(0, 8))
	for k in range(0, _objects.pallets.size(), 2):
		_objects.set_pallet(k, MatchObjects.PalletState.DOWN)
	for generator: Dictionary in _objects.generators:
		generator["progress"] = 0.5
	await _frames(3)
	var wrong: Array[String] = []
	var tried := 0
	var offered := {}
	for place in places:
		for k in 12:
			var c := _mouse if k % 2 == 0 else _cat
			(_cat if c == _mouse else _mouse).position = far
			c.position = place + Vector2.from_angle(randf() * TAU) * randf_range(0.8, 2.6) * Rules.CELL_SIZE
			if not world.has_room(c.position):
				continue
			var input: PlayerInput = c.get_node("Input")
			c.facing = Vector2.from_angle(randf() * TAU)
			input.aim = c.facing if c == _cat else Vector2.ZERO
			var at := c.position
			var said := _rules.hints(c)
			for key: String in ["vault", "interact"]:
				tried += 1
				c.position = at
				if key == "vault":
					input.vault_presses += 1
				else:
					input.interact = true
				c._physics_process(1.0 / 60.0)
				var began := c.action_name != "" or c.posture == Rules.Posture.VAULT
				var hint: Array = said.filter(func(each: Array) -> bool: return each[0] == key)
				if began != not hint.is_empty():
					wrong.append("%s at %s, %s: said %s, did '%s'" % [Rules.role_name(c.role), at, key, hint, c.action_name])
				elif began:
					offered[hint[0][1]] = offered.get(hint[0][1], 0) + 1
				input.interact = false
				_stop(c)
	for line in wrong.slice(0, 5):
		print("     ", line)
	_check("a hint exactly where the key works: %d presses, %s, %d wrong" % [tried, offered, wrong.size()], wrong.is_empty() and offered.size() >= 5)


## --shot=DIR/name.png: a picture of what `c` is offered.
func _hint_picture(c: PlayerCharacter, name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_game.control(c.peer_id)
			Network.bot_mode = false
			await _seconds(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot=").replace(".png", "_%s.png" % name))
			Network.bot_mode = true


## The edge of the map (MapEdge): a cliff all around it, which the camera shows and one sees
## into, but not through. With --shot=PATH pictures of it.
func _edge() -> void:
	var world: WorldMap = _game._world_map
	var fog: FogOfWar = _game._fog
	var size := MapGenerator.ground_size
	var nav := NavGrid.of(world)
	_game.control(_mouse.peer_id)
	_cat.position = NavGrid.center_of(nav.nearest_open(size / 2, nav.grid_for(true)))
	for spot: Array in [["corner", Vector2i(3, 3)], ["north", Vector2i(size.x / 2, 3)], ["east", Vector2i(size.x - 4, size.y / 2)],
			["south", Vector2i(size.x / 2, size.y - 4)]]:
		var stand := Vector2i(-1, -1)
		for inward in 90: # (a building or a pond may fill the place, or the map lack that corner)
			if stand.x < 0:
				stand = nav.nearest_open(Vector2i(Vector2(spot[1]).move_toward(size / 2.0, inward * 2.0)), nav.grid_for(false))
				if stand.x >= 0 and world.kind_at(stand) == WallKind.STAIRS: # (they would take it to another floor)
					stand = Vector2i(-1, -1)
		_mouse.position = NavGrid.center_of(stand)
		await _seconds(0.3)
		var deepest := 0.0
		var leaks := 0
		var outline := fog.view_outline()
		for point in outline:
			var cell := Vector2i((point / Rules.CELL_SIZE).floor())
			# Past the rock there is no ground to see again.
			var far := _mouse.position.distance_to(point) / Rules.CELL_SIZE
			var steps := maxi(ceili(far * 4.0), 1)
			var rock := false
			var into := 0
			var ground := 0
			for k in steps:
				var on := _mouse.position.lerp(point, k / float(steps))
				var at := Vector2i((on / Rules.CELL_SIZE).floor())
				var solid := not MapGenerator.is_inside(at) or world.kind_at(at) == WallKind.BORDER
				into += int(solid)
				# (at the very tip of a corner one sees a little past it, as past any wall)
				ground = 0 if solid else ground + 1
				if rock and ground >= 2 and cell != at and on.distance_to(point) > 1.5 * Rules.CELL_SIZE:
					leaks += 1
					break
				rock = rock or solid and MapGenerator.is_inside(at)
			deepest = maxf(deepest, into * far / steps)
		_check("%s: sees %.1f cells into the cliff, and nothing behind it (%d)" % [spot[0], deepest, leaks],
			deepest <= MapEdge.DEPTH + 0.5 and (deepest > 3.0 or spot[0] != "north") and leaks == 0)
		await _hud_shot(spot[0], 0.0)
	var camera: Camera2D = _mouse.get_node("Camera2D")
	_check("the camera shows the cliff", camera.limit_left == -MapEdge.DEPTH * Rules.CELL_SIZE and camera.limit_bottom == (size.y + MapEdge.DEPTH) * Rules.CELL_SIZE)
	if not _objects.gates.is_empty():
		var gate: Dictionary = _objects.gates[0]
		_mouse.position = NavGrid.center_of(nav.nearest_open(gate["cells"][0], nav.grid_for(false)))
		await _hud_shot("gate", 0.3)


## A cat hit by a pallet sees only a small circle, then more and more in beats.
func _daze() -> void:
	var fog: FogOfWar = _game._fog
	_game.control(_cat.peer_id)
	var widest := func() -> float:
		var far := 0.0
		for point in fog.view_outline():
			far = maxf(far, point.distance_to(_cat.position) / Rules.CELL_SIZE)
		return far
	await _seconds(0.3)
	_check("it sees far", _cat.sight == 1.0 and _cat.view_range() == Rules.CAT_VIEW_DISTANCE)
	var pallet: Dictionary = _objects.pallets[0]
	_mouse.position = pallet["center"] - pallet["across"] * 1.3 * Rules.CELL_SIZE
	_cat.position = pallet["center"]
	await _frames(5)
	_press(_mouse)
	await _seconds(Rules.PALLET_DROP_TIME + 0.3)
	_check("a pallet leaves it a small circle (%.1f cells)" % widest.call(), _cat.sight == 0.0 and widest.call() <= Rules.CAT_NEAR_SIGHT + 0.5)
	await _hud_shot("small", 0.0)
	_mouse.position = _cat.position + _cat.facing * 6.0 * Rules.CELL_SIZE
	_check("and nobody 6 cells away", not Sight.can_see(_cat, _mouse, null))
	var seen: Array[float] = []
	var sinks := 0
	var rising := true
	for k in 400:
		await get_tree().physics_frame
		if not seen.is_empty() and _cat.sight != seen[-1]:
			if rising and _cat.sight < seen[-1]:
				sinks += 1
				await _hud_shot("beat%d" % sinks, 0.0)
			rising = _cat.sight > seen[-1]
		seen.append(_cat.sight)
		if _cat.sight >= 1.0 and k > 100:
			break
	_check("it comes back in beats (%d times it sank again), whole in the end" % sinks, sinks == 3 and seen[-1] == 1.0)
	_check("the stun is over by then", _cat.posture == Rules.Posture.STAND)


## A medkit is good for exactly so many whole heals, whatever the skill checks do.
func _medkits() -> void:
	for quality: int in Rules.Quality.size():
		_give(Rules.Item.MEDKIT, quality)
		var whole := 0.0
		for heal in 5:
			_mouse.health = Rules.Health.INJURED
			_mouse.heal_progress = 0.0
			_mouse.heal_paid = 0.0
			var ticks := 0
			while _rules._can_use_medkit(_mouse) and ticks < 3000:
				_rules._on_item(_mouse, 1.0 / 60.0)
				ticks += 1
				if ticks == 100:
					_rules._heal_self(_mouse, -0.1) # a failed skill check
				if ticks == 200:
					_rules._heal_self(_mouse, 0.05) # a great one
			if _mouse.health == Rules.Health.HEALTHY:
				whole += 1.0
			else:
				whole += maxf(_mouse.heal_progress, _mouse.heal_paid)
				break
		_check("a %s heals %.2f times, then it is empty (%.4f)" % [Rules.item_label(Rules.Item.MEDKIT, quality), whole, _mouse.item_charge],
			absf(whole - Rules.MEDKIT_HEALS[quality]) < 0.01 and _mouse.item_charge == 0.0)
	_mouse.health = Rules.Health.HEALTHY
	_mouse.heal_progress = 0.0
	_mouse.heal_paid = 0.0


## Hanging meat: nobody walks through, but one sees past it in scraps, fewer the further back.
func _screens() -> void:
	var world: WorldMap = _game._world_map
	var rows := world._objects.filter(func(piece: Dictionary) -> bool: return SoftWalls.is_screen(piece.get("look", "")))
	_check("rows of meat: %d" % rows.size(), not rows.is_empty())
	var shot := false
	for piece: Dictionary in rows:
		var across := Vector2.DOWN.rotated(piece["rotation"])
		var at: Vector2 = piece["position"]
		var spots := [at - across * 2.2 * Rules.CELL_SIZE, at + across * 2.2 * Rules.CELL_SIZE, at + across * 9.5 * Rules.CELL_SIZE]
		if not spots.slice(0, 2).all(func(spot: Vector2) -> bool: return world.has_room(spot)) or not MapGenerator.same_level(at, spots[2]) \
				or not world.has_room(spots[2]) or world.kind_at(NavGrid.cell_of(spots[2])) != WallKind.EMPTY:
			continue
		var shares: Array = []
		for spot: Vector2 in spots.slice(1):
			_mouse.position = spots[0]
			_cat.position = spot
			await _frames(3)
			shares.append(Sight.open_share(_mouse, _cat, world))
		_mouse.facing = across
		_cat.position = spots[1]
		await _frames(3)
		_check("close behind %s it shows partly: %.2f, far behind less: %.2f" % [piece["look"], shares[0], shares[1]],
			shares[0] > 0.02 and shares[0] < 0.9 and shares[1] < 0.05)
		var query := PhysicsRayQueryParameters2D.create(spots[0], spots[1], 1 << (WorldMap.MOVEMENT_LAYER - 1))
		_check("nobody walks through", not _mouse.get_world_2d().direct_space_state.intersect_ray(query).is_empty())
		if not shot:
			shot = true
			_cat.position = spots[0] - Vector2(0, 40 * Rules.CELL_SIZE)
			await _seconds(0.5)
			await _hud_shot("screen", 0.0)


## Every kind of staircase (WarehouseTheme draws one of each for this): one walks up and down,
## the sides hold or let one step off as they should, and only the high steps hide anything.
func _flights() -> void:
	var world: WorldMap = _game._world_map
	var nav := NavGrid.of(world)
	while not nav.mesh_ready():
		await get_tree().process_frame
	_game.control(_mouse.peer_id)
	var size := float(Rules.CELL_SIZE)
	var count := 0
	for stairs: Dictionary in MapGenerator.staircases:
		if not stairs["up"]:
			continue
		count += 1
		if count % 2 != Network.match_seed % 2: # (half of them with each seed: it takes long)
			continue
		var shape: Dictionary = stairs["shape"]
		var open: bool = shape.get("open", false)
		var form := "spiral" if shape.has("spiral") else "double" if shape.has("divider") else "corner" if shape.has("legs") else "straight"
		var name := "%d %s, %d wide%s" % [count, form, shape["width"], "" if open else ", railings"]
		var offset := Vector2(stairs["offset"]) * size
		_cat.position = Vector2.ONE * size * 3.0
		var route := _stairs_route(shape)
		_mouse.position = route[0]
		await _walk_route(route, stairs)
		_check("%s: up" % name, stairs["b_area"].has_point(NavGrid.cell_of(_mouse.position)) and world.stairs_at(_mouse.position).is_empty())
		await _hud_shot("%d_above" % count, 0.0)
		route.reverse()
		await _walk_route(route, stairs)
		_check("%s: and down" % name, stairs["a_area"].has_point(NavGrid.cell_of(_mouse.position)) and world.stairs_at(_mouse.position).is_empty())
		await _hud_shot("%d_below" % count, 0.0)
		var path := nav.path(route[-1], route[0] + offset, false)
		_check("%s: a bot's way leads over the middle" % name, not path.is_empty() and MapGenerator.in_half(path[-1], stairs, "b"))
		path = nav.path(route[0] + offset, route[-1], false)
		_check("%s: and back" % name, not path.is_empty() and MapGenerator.in_half(path[-1] - offset, stairs, "a"))
		for want: Array in [[0.4, Vector2.ZERO, "below"], [0.65, offset, "above"]]:
			var side: Array = []
			for one: Array in stairs["edges"]["sides"]:
				var beside: Vector2 = (one[0] + one[1]) / 2.0 + one[4] * 14.0 + want[1]
				if one[3] - one[2] < 0.2 and absf((one[2] + one[3]) / 2.0 - want[0]) < 0.12 and world.has_room(beside) and world.stairs_at(beside).is_empty() \
						and (side.is_empty() or absf((one[2] + one[3]) / 2.0 - want[0]) < absf((side[2] + side[3]) / 2.0 - want[0])):
					side = one
			if side.is_empty():
				continue
			var out: Vector2 = side[4]
			var edge: Vector2 = (side[0] + side[1]) / 2.0 + want[1]
			var from_above: bool = want[2] == "above"
			await _push(edge + out * 14.0, -out)
			_check("%s: %s, from the side %s" % [name, want[2], "one gets in" if open and from_above else "no way in"],
				world.stairs_at(_mouse.position).is_empty() != (open and from_above))
			await _push(edge - out * 9.0, out)
			_check("%s: %s, over the side %s" % [name, want[2], "one gets down" if open and not from_above else "no way out"],
				world.stairs_at(_mouse.position).is_empty() == (open and not from_above))
		# What they hide: across them, the top steps, the lowest ones, the hole above.
		for want: Array in [[0.92, Vector2.ZERO, false], [0.06, Vector2.ZERO, true], [0.5, offset, true]]:
			var step: Dictionary = stairs["steps"][0]
			for one: Dictionary in stairs["steps"]:
				if absf((one["from"] + one["to"]) / 2.0 - want[0]) < absf((step["from"] + step["to"]) / 2.0 - want[0]):
					step = one
			var middle := Vector2.ZERO
			for point: Vector2 in step["outline"]:
				middle += point / step["outline"].size()
			var across: Vector2 = step["way"].orthogonal() * (shape["width"] * size / 2.0 + 20.0)
			if form != "straight":
				continue
			_mouse.position = middle + across + want[1]
			_cat.position = middle - across + want[1]
			_mouse.facing = -across.normalized()
			await _frames(3)
			_check("%s: across the steps at %.2f one %s" % [name, want[0], "sees" if want[2] else "does not see"], Sight.can_see(_mouse, _cat, world) == want[2])
	_check("%d staircases" % count, count >= 5)


## Puts the mouse at `from` and has it walk `way` for a moment.
func _push(from: Vector2, way: Vector2) -> void:
	var input: PlayerInput = _mouse.get_node("Input")
	_mouse.position = from
	await _frames(3)
	input.direction = way
	await _seconds(0.5)
	input.direction = Vector2.ZERO
	await _seconds(1.2)
