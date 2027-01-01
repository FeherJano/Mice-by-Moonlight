extends Node
## Connection, lobby and match flow (autoload "Network").
##
## The host runs the server and plays as peer 1. The server owns all lobby state
## and broadcasts it; clients only send requests. During a match the server
## simulates movement and combat, and clients send their input (see player.gd).
##
## Debug command line (after `--`), used for local and headless testing:
##   --host                start hosting right away
##   --code=CODE           the host's code (else a random one)
##   --join=ADDRESS        join right away, ADDRESS is "ip", "ip:port" or the host's code
##   --name=NAME           player name
##   --role=cat|mouse      preferred role in the lobby
##   --autostart=N         host starts the match once N players are in
##   --bot-cats=N, --bot-mice=N  bots the host adds to its lobby
##   --training=match|chase|infection  the training lobby (with --autostart=1 right into the match)
##   --tutorial=mouse|cat  that tutorial
##   --bot                 this peer's character moves by itself
##   --test=cat|mouse      start an offline dev test run controlling that character
##   --map=N               map layout preset (index into MapLayouts.LAYOUTS; -1 random, -20 to -25 indoor, -30 to -34 outdoor styles, -10 and -11 chase,
##                         "test" the Test map, which the menu's Dev Test button loads)
##   --scenario=NAME       with --test: a scripted check (pallet, objectives, hook)
##   --quit-after=SECONDS  print a state dump and quit

signal players_changed
signal peer_left(peer_id: int)
signal all_peers_loaded
signal chat_changed

const DEFAULT_PORT := 8085
## The chat of a session: how many lines are kept, and how long one may be. Someone who sends
## more than so many in as many seconds is not heard for the rest of them.
const CHAT_LINES := 100
const CHAT_LENGTH := 200
const CHAT_BURST := [5, 4.0]
const NAME_LENGTH := 20
const MAX_CLIENTS := MatchSetup.MAX_INFECTION - 1 ## (with the host; how many may play: MatchSetup)

const MENU_SCENE := "res://scenes/main_menu.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"
const GAME_SCENE := "res://scenes/game.tscn"
const EDITOR_SCENE := "res://scenes/map_editor.tscn"
## Character ids in a dev test run (there is no real second peer).
const DEV_CAT_ID := 1
const DEV_MOUSE_ID := 2
## Bots in the lobby have ids from here on (peer ids are large random numbers).
const FIRST_BOT_ID := 2
const BOT_NAMES := {
	Rules.Role.CAT: ["Shadow", "Whiskers", "Tiger", "Salem", "Ginger", "Smokey", "Felix", "Pepper"],
	Rules.Role.MOUSE: ["Nibbles", "Pip", "Crumb", "Squeak", "Biscuit", "Hazel", "Button", "Cheddar"],
}

## Who is in the lobby: peer id (a bot: FIRST_BOT_ID and up) -> {"name", "role": Rules.Role,
## "ready", "swap" (wants to change sides with someone), "bot", and for bots "level"
## (BotSkill.Level), "style", "looks" (role -> its fur, Skins)}. Server owned. In Infection Tag
## all are mice here, and "swap" means: would like to begin as the cat.
var players: Dictionary = {}
## peer_id -> Rules.Role, fixed by the server when the match starts.
var roles: Dictionary = {}
var match_seed := 0
var in_match := false
## The code others on the same network can join this game with (host; LanFinder), or "".
var join_code := ""
## The code others anywhere can join it with (host; OnlineFinder), or "" as long as there is none.
var online_code := ""
var local_name := "Player"
var bot_mode := false
## A dev test run on a map from the editor instead of a generated one:
## {"name": String, "size": Vector2i, "grid": PackedByteArray}; empty for none.
var custom_map := {} # (MapFile)
## The bot's style for --bot, from --bot-style=: a mouse's (MouseBrain.Style:
## balanced, objective, altruist, chaser) or a cat's (CatBrain.Style: balanced,
## patroller, hunter, camper).
var bot_mouse_style := 0
var bot_cat_style := 0
## How good the bots are (--bot-level=easy|normal|hard).
var bot_level := BotSkill.Level.HARD
## What the host set in the lobby for the next match (MatchSetup). Server owned.
var setup := MatchSetup.defaults()
## The map and rule options of the running match (MatchSetup.values_of()).
var match_options := {}
## How the last match ended, for the score screen in the lobby (MatchEnd); empty for none.
var last_match := {}
## An offline game: this player and bots.
var training := false
## The tutorial is on (Tutorial): a training match with rules of its own.
var tutorial := false
## The map of dev test runs: the Test map (MapLayouts.TEST) unless the dev panel
## or --map picked another (a MapLayouts.LAYOUTS index, -1 random).
var test_layout := MapLayouts.TEST
## The layout of the running match, sent by the host with the seed.
var match_layout := -1
## The chases of this session, for comparing: {mouse, cat (names), map, seconds}.
var chases: Array = []
## True during an offline dev test run: a cat and a mouse, no network, no win condition.
var test_mode := false
## What was said since the lobby opened: {"name" ("": nobody, something happened), "text"}. The
## server sends every line to everyone, wherever they are: lobby, match or scores.
var chat: Array = []
## Out of the match: the character this player watches instead (Spectator), 0: none.
var watched_id := 0
## Dev test: the character (peer id) the keyboard controls; Q switches.
var controlled_id := DEV_CAT_ID

var _status_message := ""
var _finder := LanFinder.new()
var _online := OnlineFinder.new()
var _online_wanted := "" # the code of a game that is first looked for on this network
## The scenes that take long to load, and what the loading screen says. (The menus, the lobby
## and the map editor are there at once.)
const LOADING_TITLES := {GAME_SCENE: "Loading the map..."}

var loading := LoadingScreen.new()
var menu_music := MenuMusic.new()
var _next_scene := "" # on the way to it
var _loaded_peers: Array[int] = []
var _autostart_players := 0
var _preferred_role := -1 # (-1: whatever is missing)
var _new_bot_level := BotSkill.Level.NORMAL as int
var _said := {} # peer id -> when it said something lately (server)
var _done_watching := {} # who has seen the end of the match


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	add_child(_finder)
	add_child(loading)
	add_child(menu_music)
	_finder.found.connect(_connect_to)
	_finder.not_found.connect(_on_not_on_this_network)
	add_child(_online)
	_online.found.connect(_connect_to)
	_online.not_found.connect(func(reason: String) -> void: leave(reason))
	_online.code_changed.connect(_on_online_code)
	_apply_command_line.call_deferred()


# --- Connecting ---------------------------------------------------------------

func host_game(player_name: String, port := DEFAULT_PORT, code := LanFinder.random_code()) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	local_name = player_name
	chat.clear()
	setup = _setup_from_command_line()
	players = {}
	players[1] = _new_entry(player_name, _side_for(_preferred_role))
	join_code = code if _finder.announce(code, port) == OK else ""
	log_line("hosting on port %d, code %s" % [port, join_code])
	if _may_go_online():
		_online.host(peer)
	_goto(LOBBY_SCENE)
	players_changed.emit()
	return OK


## An offline lobby: this player and bots in every other place.
func start_training(player_name: String, mode: MatchSetup.Mode) -> void:
	_reset_session()
	training = true
	local_name = player_name
	setup = MatchSetup.defaults(mode)
	players[1] = _new_entry(player_name, _side_for(_preferred_role))
	_fill_with_bots()
	_goto(LOBBY_SCENE)


## Tests do not bother the server of OnlineFinder, unless they bring their own (--noray=HOST).
func _may_go_online() -> bool:
	return DisplayServer.get_name() != "headless" or _online.server != OnlineFinder.SERVER


func is_looking_for_online_code() -> bool:
	return _online.is_busy()


func _on_online_code(code: String) -> void:
	online_code = code
	_finder.answer_to(code)
	log_line("others can join over the internet" if code != "" else "no code for the internet")
	players_changed.emit()


func _on_not_on_this_network(reason: String) -> void:
	if _online_wanted == "":
		leave(reason)
		return
	log_line("not on this network, asking further away")
	_online.join(_online_wanted)
	_online_wanted = ""


## Starts connecting; the lobby opens when the server answers. `address` is the code of a game
## on the same network (LanFinder) or anywhere (OnlineFinder), or "ip" or "ip:port".
func join_game(player_name: String, address: String) -> Error:
	local_name = player_name
	if OnlineFinder.is_code(address): # (next door the way over the internet may be closed)
		_online_wanted = address
		_finder.find(address, 1.0)
		return OK
	if LanFinder.is_code(address):
		log_line("looking for the game with code %s" % address)
		_finder.find(address)
		return OK
	return _connect_to(address)


## `local_port`: the port of this machine that has to be used, 0: any.
func _connect_to(address: String, local_port := 0) -> Error:
	_online_wanted = ""
	var host := address
	var port := DEFAULT_PORT
	if address.contains(":"):
		host = address.get_slice(":", 0)
		port = address.get_slice(":", 1).to_int()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host, port, 0, 0, 0, local_port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	log_line("connecting to %s:%d" % [host, port] if local_port == 0 else "connecting over the internet")
	return OK


## Gives up joining before anyone answered.
func stop_joining() -> void:
	_reset_session()


## Opens the map editor (its own scene) on Network.custom_map, or an empty map.
func open_editor() -> void:
	_reset_session()
	_goto(EDITOR_SCENE)


## Closes the connection and goes back to the main menu.
func leave(message := "") -> void:
	_reset_session()
	_status_message = message
	_goto(MENU_SCENE)


## The tutorial of a side, on its own map: this player as character 1, two or three others
## that Tutorial moves about.
func start_tutorial(role: Rules.Role) -> void:
	_reset_session()
	training = true
	tutorial = true
	players[1] = _new_entry(local_name, role)
	players[2] = _new_entry("Whiskers" if role == Rules.Role.MOUSE else "Nibbles", _other_side(role), true)
	players[3] = _new_entry("Pip", Rules.Role.MOUSE, true)
	var new_roles := {}
	for id: int in players:
		new_roles[id] = players[id]["role"]
	_begin_match(randi(), new_roles, MapLayouts.TUTORIAL)


## Starts an offline dev run on a fresh map with both a cat and a mouse; `role`
## is the one the keyboard controls first (Q switches, see switch_test_character()).
## Uses OfflineMultiplayerPeer, so this peer is its own server (id 1) and the
## normal game code runs unchanged; the game scene skips the win condition.
func start_test_match(role: Rules.Role) -> void:
	_reset_session()
	test_mode = true
	controlled_id = DEV_CAT_ID if role == Rules.Role.CAT else DEV_MOUSE_ID
	players = {
		DEV_CAT_ID: _new_entry(local_name + " (cat)", Rules.Role.CAT),
		DEV_MOUSE_ID: _new_entry(local_name + " (mouse)", Rules.Role.MOUSE),
	}
	var seed_value := randi()
	for arg in OS.get_cmdline_user_args(): # --seed=N: the same map again (to repeat a test run)
		if arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
	_begin_match(seed_value, {DEV_CAT_ID: Rules.Role.CAT, DEV_MOUSE_ID: Rules.Role.MOUSE}, test_layout)


## Same controlled character, new map.
func restart_test_match() -> void:
	if test_mode:
		start_test_match(roles.get(controlled_id, Rules.Role.CAT))


## Dev test: hand the keyboard to the next character of `ids` (all there are).
func switch_test_character(ids: Array = [DEV_CAT_ID, DEV_MOUSE_ID]) -> void:
	if ids.is_empty():
		return
	ids.sort()
	var at := ids.find(controlled_id)
	controlled_id = ids[(at + 1) % ids.size()]


## The id of the character this peer controls and sees through: its own peer id,
## or in a dev test run the character picked with Q.
func local_character_id() -> int:
	return controlled_id if test_mode else multiplayer.get_unique_id()


## The id of the character this peer sees through: its own, or the one it watches.
func view_id() -> int:
	return watched_id if watched_id != 0 else local_character_id()


func _reset_session() -> void:
	_finder.stop()
	_online.stop()
	_online_wanted = ""
	join_code = ""
	online_code = ""
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	roles.clear()
	chases.clear()
	last_match = {}
	chat.clear()
	_said.clear()
	watched_id = 0
	match_options = {}
	_loaded_peers.clear()
	in_match = false
	test_mode = false
	training = false
	tutorial = false
	get_tree().paused = false
	Engine.time_scale = 1.0


## Returns the last disconnect or error message once, for the main menu to show.
func consume_status_message() -> String:
	var message := _status_message
	_status_message = ""
	return message


# --- Lobby --------------------------------------------------------------------

## Ask the server for the other side. Where that is full (see MatchSetup.most()) a bot
## gives up its place; a human has to ask for the same, and then the two change places.
func send_role(role: Rules.Role) -> void:
	_preferred_role = role
	_set_role.rpc_id(1, role)


## The fur this player wears as `role`, from now on.
func send_look(role: Rules.Role, look: int) -> void:
	Settings.looks[role] = look
	Settings.save_settings()
	_set_looks.rpc_id(1, Settings.looks)


## Bring this into the next match (Perks): only what is in `change` is changed. Remembered for next time.
func send_loadout(change: Dictionary) -> void:
	Settings.loadout = Perks.checked(Settings.loadout.merged(change, true))
	Settings.save_settings()
	_set_loadout.rpc_id(1, Settings.loadout)


## Perks and items are brought only into the usual match.
func has_loadouts() -> bool:
	return setup["mode"] == MatchSetup.Mode.MATCH and not test_mode and not tutorial


func send_ready(is_ready: bool) -> void:
	_set_ready.rpc_id(1, is_ready)


## Says `text` to everyone in this session.
func say(text: String) -> void:
	var clean := _clean_line(text)
	if clean != "":
		_say.rpc_id(1, clean)


static func _clean_line(text: String) -> String:
	return text.replace("\n", " ").replace("\t", " ").strip_escapes().strip_edges().left(CHAT_LENGTH)


## True while a chase is played: one mouse against one cat, for time.
func is_chase() -> bool:
	return in_match and MapLayouts.is_chase(match_layout)


## True while Infection Tag is played (Infection).
func is_infection() -> bool:
	return in_match and match_options.has("infection")


func is_bot(id: int) -> bool:
	return players.has(id) and players[id]["bot"]


## Host: change one thing of the setup (MatchSetup), for everyone in the lobby.
func change_setup(key: String, value: Variant) -> void:
	if not multiplayer.is_server() or in_match:
		return
	var before: int = setup["mode"]
	setup[key] = value
	if key == "cat" and players.has(value):
		players[value]["swap"] = false # (granted)
	if key == "mode":
		setup["layout"] = MatchSetup.layouts(value)[0][1]
		if value != before:
			_change_sides(value)
	if key == "mode" or key == "sandbox":
		_trim_bots()
		if training and key == "mode":
			_fill_with_bots()
	_sync_setup.rpc(setup)
	_send_players()


## Everyone is a mouse in the lobby of Infection Tag; back from it a bot is the cat.
func _change_sides(mode: int) -> void:
	setup["cat"] = 0
	for id: int in players:
		players[id]["swap"] = false
		if mode == MatchSetup.Mode.INFECTION and players[id]["role"] == Rules.Role.CAT:
			players[id]["role"] = Rules.Role.MOUSE
			players[id]["style"] = 0
	if mode != MatchSetup.Mode.INFECTION and MatchSetup.count(players, Rules.Role.CAT) == 0:
		for id: int in players:
			if players[id]["bot"]:
				players[id]["role"] = Rules.Role.CAT
				players[id]["style"] = 0
				players[id]["name"] = _bot_name(Rules.Role.CAT)
				break


## Host: one more bot, as good as the last one. False if there is no room.
func add_bot(role: Rules.Role) -> bool:
	if not multiplayer.is_server() or in_match or players.size() >= MatchSetup.most_players(setup) \
			or MatchSetup.count(players, role) >= MatchSetup.most(setup, role):
		return false
	_put_bot(role)
	_send_players()
	return true


func remove_bot(id: int) -> void:
	if multiplayer.is_server() and not in_match and is_bot(id):
		players.erase(id)
		_forget_cat(id)
		_send_players()


## Someone who is gone does not begin as the cat of Infection Tag.
func _forget_cat(id: int) -> void:
	if setup["cat"] == id:
		setup["cat"] = 0
		_sync_setup.rpc(setup)


## Host: `key` is "level" (BotSkill.Level) or "style" (MouseBrain.Style, CatBrain.Style).
func change_bot(id: int, key: String, value: int) -> void:
	if multiplayer.is_server() and not in_match and is_bot(id):
		players[id][key] = value
		if key == "level":
			_new_bot_level = value
		_send_players()


func can_start() -> bool:
	return MatchSetup.problem(setup, players) == ""


## Server only. Picks the map seed and moves everyone to the game.
func start_match() -> void:
	if not multiplayer.is_server() or in_match:
		return
	var new_roles := {}
	for id: int in players:
		players[id]["swap"] = false
		new_roles[id] = players[id]["role"]
	if setup["mode"] == MatchSetup.Mode.INFECTION:
		new_roles[setup["cat"] if players.has(setup["cat"]) else players.keys().pick_random()] = Rules.Role.CAT
		setup["cat"] = 0 # (the next time it is up to chance again)
		_sync_setup.rpc(setup)
	_send_players()
	_loaded_peers.clear()
	log_line("starting match with %d players" % players.size())
	_begin_match.rpc(randi(), new_roles, setup["layout"], MatchSetup.values_of(setup))


## Server only. Ends the match and takes everyone back to the lobby, where the scores
## (last_match) are shown first.
func return_to_lobby() -> void:
	if not multiplayer.is_server() or not in_match:
		return
	var humans := _humans()
	for id: int in players:
		players[id]["ready"] = false
		if is_chase() and humans.size() == 2 and players.size() == 2: # the other way round next time
			players[id]["role"] = _other_side(players[id]["role"])
	_send_players()
	_go_to_lobby.rpc()


## This player has seen how the match ended. Once everyone has, it is back to the lobby.
func done_watching() -> void:
	_watched.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _watched() -> void:
	if not multiplayer.is_server() or not in_match:
		return
	_done_watching[_sender_id()] = true
	_check_watched()


func _check_watched() -> void:
	if in_match and not _done_watching.is_empty() \
			and _humans().all(func(id: int) -> bool: return _done_watching.has(id)):
		return_to_lobby()


## Called by the game scene once it is ready on this peer.
func notify_scene_loaded() -> void:
	if test_mode:
		_peer_loaded() # offline: no RPC needed
	else:
		_peer_loaded.rpc_id(1)


func _humans() -> Array:
	return players.keys().filter(func(id: int) -> bool: return not players[id]["bot"])


static func _other_side(role: int) -> int:
	return Rules.Role.MOUSE if role == Rules.Role.CAT else Rules.Role.CAT


func _new_entry(player_name: String, role: int, bot := false) -> Dictionary:
	return {"name": player_name, "role": role, "ready": false, "swap": false,
		"bot": bot, "level": _new_bot_level, "style": 0,
		"looks": Skins.rare(players) if bot else Settings.looks.duplicate(),
		"loadout": Perks.plain() if bot else Settings.loadout.duplicate()}


func _put_bot(role: int) -> void:
	var id := FIRST_BOT_ID
	while players.has(id):
		id += 1
	players[id] = _new_entry(_bot_name(role), role, true)


## A name nobody in the lobby has.
func _bot_name(role: int) -> String:
	var taken := players.values().map(func(entry: Dictionary) -> String: return entry["name"])
	var free: Array = BOT_NAMES[role].filter(func(bot_name: String) -> bool: return bot_name not in taken)
	return free.pick_random() if not free.is_empty() else _free_name("Bot")


## `wanted` as nobody else is called: "Player", then "Player 1", "Player 2" and so on.
func _free_name(wanted: String) -> String:
	var clean := wanted.strip_edges().left(NAME_LENGTH)
	if clean.is_empty():
		clean = "Player"
	var taken := players.values().map(func(entry: Dictionary) -> String: return entry["name"].to_lower())
	if clean.to_lower() not in taken:
		return clean
	var number := RegEx.create_from_string(" \\d+$").search(clean) # ("Player 1" is there: "Player 2", not "Player 1 1")
	var root := clean.left(number.get_start()) if number else clean
	var k := 1
	while true:
		var ending := " %d" % k
		clean = root.left(NAME_LENGTH - ending.length()) + ending
		if clean.to_lower() not in taken:
			break
		k += 1
	return clean


## The newest bot with this role leaves. False if there is none.
func _drop_bot(role: int) -> bool:
	var ids := players.keys().filter(func(id: int) -> bool: return players[id]["bot"] and players[id]["role"] == role)
	if ids.is_empty():
		return false
	players.erase(ids.max())
	return true


## Bots there is no room for (any more) leave.
func _trim_bots() -> void:
	for role: int in [Rules.Role.CAT, Rules.Role.MOUSE]:
		while MatchSetup.count(players, role) > MatchSetup.most(setup, role):
			if not _drop_bot(role):
				break
	while players.size() > MatchSetup.most_players(setup) and (_drop_bot(Rules.Role.MOUSE) or _drop_bot(Rules.Role.CAT)):
		pass


## Training: every free place gets a bot (in Infection Tag only some).
func _fill_with_bots() -> void:
	if setup["mode"] == MatchSetup.Mode.INFECTION:
		while players.size() < MatchSetup.TRAINING_INFECTION:
			_put_bot(Rules.Role.MOUSE)
		return
	for role: int in [Rules.Role.CAT, Rules.Role.MOUSE]:
		while players.size() < MatchSetup.MAX_PLAYERS and not setup["sandbox"] \
				and MatchSetup.count(players, role) < MatchSetup.most(setup, role):
			_put_bot(role)


## The side for someone new who would like `wanted` (-1: whatever is missing). Bots
## make room for humans.
func _side_for(wanted: int) -> int:
	var cats := MatchSetup.count(players, Rules.Role.CAT)
	if wanted < 0:
		wanted = Rules.Role.CAT if cats == 0 and not players.is_empty() else Rules.Role.MOUSE
	var full := func(role: int) -> bool:
		return MatchSetup.count(players, role) >= MatchSetup.most(setup, role) and not _drop_bot(role)
	if not full.call(wanted):
		return wanted
	return _other_side(wanted) if not full.call(_other_side(wanted)) else int(Rules.Role.MOUSE)


# --- RPCs ---------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String, role_pref: int, looks: Dictionary, loadout: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if in_match: # (joining a running match is not supported yet)
		_turn_away(id, "That game has already started.")
		return
	if players.size() >= MatchSetup.most_players(setup) and not _drop_bot(Rules.Role.MOUSE) and not _drop_bot(Rules.Role.CAT):
		_turn_away(id, "That game is full.")
		return
	var clean_name := _free_name(player_name)
	players[id] = _new_entry(clean_name, _side_for(clampi(role_pref, -1, Rules.Role.size() - 1)))
	players[id]["looks"] = Skins.checked(looks)
	players[id]["loadout"] = Perks.checked(loadout)
	if not players.has(setup["cat"]): # (it may have been a bot that made room)
		_forget_cat(setup["cat"])
	log_line("%s joined (peer %d)" % [clean_name, id])
	_send_players()
	_sync_setup.rpc_id(id, setup)
	_add_chat.rpc({"name": "", "text": "%s joined" % clean_name})
	_sync_chat.rpc_id(id, chat)
	if _autostart_players > 0 and _humans().size() >= _autostart_players:
		start_match.call_deferred()


## Tells somebody who can't join why; it leaves by itself, or else is put out.
func _turn_away(id: int, reason: String) -> void:
	_turned_away.rpc_id(id, reason)
	await get_tree().create_timer(2.0).timeout
	if multiplayer.is_server() and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("authority", "call_remote", "reliable")
func _turned_away(reason: String) -> void:
	leave(reason)


@rpc("any_peer", "call_local", "reliable")
func _set_role(role: int) -> void:
	var id := _sender_id()
	if not multiplayer.is_server() or not players.has(id) or in_match or role not in [Rules.Role.CAT, Rules.Role.MOUSE]:
		return
	var mine: Dictionary = players[id]
	if setup["mode"] == MatchSetup.Mode.INFECTION: # (it asks for it; the host decides)
		if id == 1:
			change_setup("cat", 1 if role == Rules.Role.CAT else 0)
			return
		if role == Rules.Role.MOUSE and setup["cat"] == id:
			_forget_cat(id)
		mine["swap"] = role == Rules.Role.CAT and setup["cat"] != id
		_send_players()
		return
	if mine["role"] == role: # (it no longer wants to change)
		mine["swap"] = false
		_send_players()
		return
	var there := players.keys().filter(func(other: int) -> bool: return players[other]["role"] == role)
	var room: bool = there.size() < MatchSetup.most(setup, role)
	var alone := MatchSetup.count(players, mine["role"]) == 1
	var partner := 0
	if not setup["sandbox"] and (not room or alone):
		for other: int in there: # a human who asked for it, else a bot
			if players[other]["swap"] or players[other]["bot"] and partner == 0:
				partner = other
	if partner != 0:
		var entry: Dictionary = players[partner]
		entry["role"] = mine["role"]
		entry["swap"] = false
		if entry["bot"]: # (the styles and the names of cats and mice differ)
			entry["style"] = 0
			entry["name"] = _bot_name(entry["role"])
	if partner != 0 or room:
		mine["role"] = role
		mine["swap"] = false
	else:
		mine["swap"] = not mine["swap"]
	_send_players()


@rpc("any_peer", "call_local", "reliable")
func _set_looks(looks: Dictionary) -> void:
	var id := _sender_id()
	if multiplayer.is_server() and players.has(id) and not in_match:
		players[id]["looks"] = Skins.checked(looks)
		_send_players()


@rpc("any_peer", "call_local", "reliable")
func _set_loadout(loadout: Dictionary) -> void:
	var id := _sender_id()
	if multiplayer.is_server() and players.has(id) and not in_match:
		players[id]["loadout"] = Perks.checked(loadout)
		_send_players()


@rpc("any_peer", "call_local", "reliable")
func _set_ready(is_ready: bool) -> void:
	var id := _sender_id()
	if multiplayer.is_server() and players.has(id) and not in_match:
		players[id]["ready"] = is_ready
		_send_players()


@rpc("any_peer", "call_local", "reliable")
func _say(text: String) -> void:
	var id := _sender_id()
	if not multiplayer.is_server() or not players.has(id):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var lately: Array = _said.get(id, []).filter(func(at: float) -> bool: return now - at < CHAT_BURST[1])
	var clean := _clean_line(text)
	if clean == "" or lately.size() >= CHAT_BURST[0]:
		return
	_said[id] = lately + [now]
	_add_chat.rpc({"name": players[id]["name"], "text": clean})


@rpc("authority", "call_local", "reliable")
func _add_chat(entry: Dictionary) -> void:
	chat.append(entry)
	chat = chat.slice(-CHAT_LINES)
	chat_changed.emit()


## For someone new: what was said before.
@rpc("authority", "call_remote", "reliable")
func _sync_chat(lines: Array) -> void:
	chat = lines
	chat_changed.emit()


## Server: tells everyone who is in the lobby. What a player brings into the match goes only to
## its own side.
func _send_players() -> void:
	for peer in multiplayer.get_peers():
		_sync_players.rpc_id(peer, _players_for(peer))
	_sync_players(players)


func _players_for(peer: int) -> Dictionary:
	var seen := players.duplicate(true)
	for id: int in seen:
		if not players.has(peer) or players[peer]["role"] != players[id]["role"]:
			seen[id]["loadout"] = {}
	return seen


## What this peer may know of what `id` brings into the match, as {"perk", "item"}: that of its own
## side, or nothing. A bot has the perk of its style.
func loadout_seen(id: int) -> Dictionary:
	var me: Dictionary = players.get(multiplayer.get_unique_id(), {})
	if not has_loadouts() or me.is_empty() or players[id]["role"] != me["role"] or not players[id].has("loadout") or players[id]["loadout"].is_empty():
		return {}
	var entry: Dictionary = players[id]
	if entry["bot"]:
		return {"perk": Perks.LISTS[entry["role"]][entry["style"]], "item": Rules.Item.NONE}
	if entry["role"] == Rules.Role.CAT:
		return {"perk": entry["loadout"]["cat"], "item": Rules.Item.NONE}
	return {"perk": entry["loadout"]["mouse"], "item": entry["loadout"]["item"]}


@rpc("authority", "call_remote", "reliable")
func _sync_players(data: Dictionary) -> void:
	players = data
	players_changed.emit()


@rpc("authority", "call_local", "reliable")
func _sync_setup(data: Dictionary) -> void:
	setup = data
	players_changed.emit()


@rpc("authority", "call_local", "reliable")
func _begin_match(new_seed: int, new_roles: Dictionary, layout: int, options := {}) -> void:
	match_seed = new_seed
	match_layout = layout
	match_options = options
	last_match = {}
	watched_id = 0
	ChatBox.let_go()
	_done_watching.clear()
	roles = new_roles
	in_match = true
	_finder.busy = true
	log_line("match begins, seed %d, role %s" % [new_seed, Rules.role_name(roles.get(multiplayer.get_unique_id(), 0))])
	_goto(GAME_SCENE)


@rpc("authority", "call_local", "reliable")
func _go_to_lobby() -> void:
	in_match = false
	get_tree().paused = false
	_finder.busy = false
	roles.clear()
	_goto(LOBBY_SCENE)


@rpc("any_peer", "call_local", "reliable")
func _peer_loaded() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender_id()
	if id not in _loaded_peers:
		_loaded_peers.append(id)
	_check_all_loaded()


func _check_all_loaded() -> void:
	if not in_match or _loaded_peers.is_empty():
		return
	for id: int in roles:
		if id not in _loaded_peers and not test_mode and not is_bot(id): # a dev test has only this peer
			return
	_loaded_peers.clear()
	all_peers_loaded.emit()


## RPC sender, or this peer's own id when the call ran locally.
func _sender_id() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


# --- Connection events --------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		log_line("peer %d connected" % id)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	log_line("peer %d left" % id)
	if players.has(id):
		_add_chat.rpc({"name": "", "text": "%s left" % players[id]["name"]})
	_said.erase(id)
	players.erase(id)
	_forget_cat(id)
	roles.erase(id)
	_loaded_peers.erase(id)
	_send_players()
	peer_left.emit(id)
	_check_all_loaded()
	_check_watched()


func _on_connected_to_server() -> void:
	log_line("connected to server")
	_register.rpc_id(1, local_name, _preferred_role, Settings.looks, Settings.loadout)
	_goto(LOBBY_SCENE)


func _on_connection_failed() -> void:
	leave("Could not connect to the server.")


func _on_server_disconnected() -> void:
	leave("The host closed the game.")


# --- Helpers ------------------------------------------------------------------

## Changes the scene. What takes a while to load does so behind the loading screen; for that
## the old scene goes first and two frames are drawn.
func _goto(scene_path: String) -> void:
	var waiting := _next_scene != ""
	_next_scene = scene_path
	if not waiting:
		_change_scene.call_deferred()


func _change_scene() -> void:
	loading.end_waiting()
	if LOADING_TITLES.has(_next_scene):
		get_tree().unload_current_scene()
		loading.open("%s %d" % [_next_scene, match_layout if _next_scene == GAME_SCENE else 0], LOADING_TITLES[_next_scene])
		for k in 2:
			await get_tree().process_frame
	var path := _next_scene # (it may be another by now)
	_next_scene = ""
	get_tree().change_scene_to_file(path)


var _lines: Array[String] = [] # waiting to be written
var _lines_lock := Mutex.new()
var _writing := -1 # the WorkerThreadPool task that writes them


## Writes a line to the log. On Windows that can take 15 ms, a frame lost: a game with a
## window has it done on a worker thread, in order. (Tests, without one, write at once.)
func log_line(text: String) -> void:
	var id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	var line := "[peer %d] %s" % [id, text]
	if DisplayServer.get_name() == "headless":
		print(line)
		return
	_lines_lock.lock()
	_lines.append(line)
	_lines_lock.unlock()
	_write_lines()


## Sees to it that somebody writes the waiting lines, if there are any.
func _write_lines() -> void:
	if _writing >= 0:
		if not WorkerThreadPool.is_task_completed(_writing):
			return # (it asks again when it is done)
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1
	if not _lines.is_empty():
		_writing = WorkerThreadPool.add_task(_print_lines, false, "log")


func _print_lines() -> void:
	_lines_lock.lock()
	var lines := _lines.duplicate()
	_lines.clear()
	_lines_lock.unlock()
	for line in lines:
		print(line)
	_write_lines.call_deferred()


func _exit_tree() -> void:
	if _writing >= 0:
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1
	_print_lines()


func _apply_command_line() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""

	if args.has("name"):
		local_name = args["name"]
	if args.get("noray", "") != "": # (HOST or HOST:PORT; the port after it is its registrar if PORT is given)
		_online.server = String(args["noray"]).get_slice(":", 0)
		if String(args["noray"]).contains(":"):
			_online.port = String(args["noray"]).get_slice(":", 1).to_int()
			_online.registrar = String(args["noray"]).get_slice(":", 2).to_int() if String(args["noray"]).count(":") > 1 else OnlineFinder.REGISTRAR
	if args.get("role", "") == "cat":
		_preferred_role = Rules.Role.CAT
	elif args.get("role", "") == "mouse":
		_preferred_role = Rules.Role.MOUSE
	bot_mode = args.has("bot")
	if args.has("bot-style"):
		var wanted := String(args["bot-style"]).to_lower()
		bot_mouse_style = maxi(0, MouseBrain.STYLE_NAMES.map(func(n: String) -> String: return n.to_lower()).find(wanted))
		bot_cat_style = maxi(0, CatBrain.STYLE_NAMES.map(func(n: String) -> String: return n.to_lower()).find(wanted))
	if args.has("bot-level"):
		bot_level = BotSkill.by_name(args["bot-level"]) as BotSkill.Level
	_autostart_players = String(args.get("autostart", "0")).to_int()
	if args.has("quit-after"):
		get_tree().create_timer(String(args["quit-after"]).to_float()).timeout.connect(_debug_quit)

	if args.has("map"):
		test_layout = MapLayouts.TEST if args["map"] == "test" else String(args["map"]).to_int()
	elif args.has("test"):
		test_layout = -1 # scripted runs: a random map unless --map says otherwise
	if args.has("test"):
		start_test_match(Rules.Role.CAT if args["test"] == "cat" else Rules.Role.MOUSE)
		if args.has("scenario"):
			var runner: Node = load("res://scripts/dev/dev_scenario.gd").new()
			runner.scenario = args["scenario"]
			get_tree().root.add_child.call_deferred(runner)
	elif args.has("training"):
		var modes := {"chase": MatchSetup.Mode.CHASE, "infection": MatchSetup.Mode.INFECTION}
		start_training(local_name, modes.get(args["training"], MatchSetup.Mode.MATCH))
		if args.has("map"):
			setup["layout"] = test_layout
		if _autostart_players > 0:
			start_match()
	elif args.has("tutorial"):
		start_tutorial(Rules.Role.CAT if args["tutorial"] == "cat" else Rules.Role.MOUSE)
	elif args.has("host"):
		var err := host_game(local_name, DEFAULT_PORT, args.get("code", LanFinder.random_code()))
		if err != OK:
			log_line("could not host: %s" % error_string(err))
			return
		if args.get("mode", "") == "infection":
			change_setup("mode", MatchSetup.Mode.INFECTION)
		for role: int in [Rules.Role.CAT, Rules.Role.MOUSE]:
			for k in String(args.get("bot-cats" if role == Rules.Role.CAT else "bot-mice", "0")).to_int():
				add_bot(role as Rules.Role)
	elif args.has("join"):
		var address: String = args["join"] if args["join"] != "" else "127.0.0.1"
		join_game(local_name, address)


## --map=N: the map of a lobby a debug run hosts.
func _setup_from_command_line() -> Dictionary:
	var result := MatchSetup.defaults()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			var layout := arg.trim_prefix("--map=").to_int()
			result = MatchSetup.defaults(MatchSetup.Mode.CHASE if MapLayouts.is_chase(layout) else MatchSetup.Mode.MATCH)
			result["layout"] = layout
	return result


func _debug_quit() -> void:
	var root := get_tree().current_scene
	log_line("quitting, scene: %s, players: %d" % [root.name if root else "none", players.size()])
	var characters := root.get_node_or_null("Players") if root else null
	if characters:
		for character in characters.get_children():
			log_line("  %s" % character.describe())
	get_tree().quit()
