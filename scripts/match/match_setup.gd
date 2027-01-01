class_name MatchSetup
extends RefCounted
## What the host sets in the lobby (Network.setup, a dictionary that every peer gets):
## the mode, the map and its options, and whether the usual line-up may be left (sandbox),
## with cheats too if they like (Cheats).
## And the rules of the line-up: how many cats and mice may play.

enum Mode { MATCH, CHASE, INFECTION }
const MODE_NAMES := ["Match", "Chase", "Infection Tag"]
const MAX_PLAYERS := 8 ## Humans and bots together.
const MAX_INFECTION := 12 ## The same in Infection Tag.
const TRAINING_INFECTION := 7 ## How many play a training match of it, if one does not change that.

## The options under "Advanced": the setup keeps the place of the chosen one in "names".
## "values" is what the map generator (or the rules) gets for it. "preset": it also
## counts on a preset map, "chase": and on a random chase map.
const OPTIONS := {
	"size": {"label": "Map size", "names": ["Small", "Medium", "Large"], "values": [0, 1, 2], "default": 1, "chase": true},
	"setting": {"label": "Setting", "names": ["Any", "Outdoor", "Indoor"], "values": [0, 1, 2], "default": 0},
	# (Each only with its setting. "": any of them.)
	"outdoor_style": {"label": "Style", "names": ["Any", "Suburb", "Forest", "Snowy village", "Farm"],
		"values": [""] + MapGenerator.OUTDOOR_STYLES, "default": 0},
	"indoor_style": {"label": "Style", "names": ["Any", "Warehouse", "Hospital", "Laboratory", "School", "Prison"],
		"values": [""] + MapGenerator.INDOOR_STYLES, "default": 0},
	"generators": {"label": "Generators to repair", "names": ["Auto", "1", "2", "3", "4", "5", "6", "7"],
		"values": [0, 1, 2, 3, 4, 5, 6, 7], "default": 0, "preset": true},
	"pallets": {"label": "Pallets", "names": ["Few", "Normal", "Many"], "values": [0, 1, 2], "default": 1},
	"hills": {"label": "Hills", "names": ["None", "Normal", "Many"], "values": [0, 1, 2], "default": 1},
	"chests": {"label": "Chests", "names": ["Few", "Normal", "Many"], "values": [0, 3, 6], "default": 1},
}


static func defaults(mode := Mode.MATCH) -> Dictionary:
	var setup := {"mode": mode, "layout": layouts(mode)[0][1], "sandbox": false, "cheats": false,
		"cat": 0} # (Infection Tag: who begins as the cat, 0: anyone, by chance)
	for key: String in OPTIONS:
		setup[key] = OPTIONS[key]["default"]
	return setup


## The maps of a mode: [name, layout index] each. Matches start on a random one, chases
## on a preset (there the times can be compared).
static func layouts(mode: int) -> Array:
	var list: Array = []
	if mode == Mode.CHASE:
		for k in MapLayouts.CHASE_LAYOUTS.size():
			list.append([MapLayouts.CHASE_LAYOUTS[k]["name"], MapLayouts.CHASE - k])
		list.append(["Random", MapLayouts.CHASE_RANDOM])
		return list
	list.append(["Random", -1])
	for k in MapLayouts.LAYOUTS.size():
		list.append([MapLayouts.LAYOUTS[k]["name"], k])
	return list


## The heading above this map in the lobby's list ("" for none).
static func map_group(layout: int) -> String:
	if layout < 0 or layout >= MapLayouts.LAYOUTS.size():
		return ""
	return "Indoor" if MapLayouts.LAYOUTS[layout].has("building") else "Outdoor"


static func is_random(setup: Dictionary) -> bool:
	return setup["layout"] in [-1, MapLayouts.CHASE_RANDOM]


## The options that count with this mode and map.
static func options_of(setup: Dictionary) -> Array:
	return OPTIONS.keys().filter(func(key: String) -> bool:
		if setup["mode"] == Mode.CHASE:
			return is_random(setup) and OPTIONS[key].get("chase", false)
		if setup["mode"] == Mode.INFECTION and key == "generators":
			return false
		var setting: int = OPTIONS["setting"]["values"][setup["setting"]]
		if key == "outdoor_style" and setting != MapGenerator.Setting.OUTDOOR or key == "indoor_style" and setting != MapGenerator.Setting.INDOOR:
			return false
		if key == "hills" and setting == MapGenerator.Setting.INDOOR:
			return false
		return is_random(setup) or OPTIONS[key].get("preset", false))


## What the match gets: option -> its value.
static func values_of(setup: Dictionary) -> Dictionary:
	var values := {}
	for key: String in options_of(setup):
		values[key] = OPTIONS[key]["values"][setup[key]]
	if setup["sandbox"] and setup["cheats"]:
		values["cheats"] = true
	if setup["mode"] == Mode.INFECTION:
		values["infection"] = true
	return values


static func most_players(setup: Dictionary) -> int:
	return MAX_INFECTION if setup["mode"] == Mode.INFECTION else MAX_PLAYERS


## The most characters of a role. In the lobby of Infection Tag everyone is a mouse: the cat is
## picked when it starts.
static func most(setup: Dictionary, role: int) -> int:
	if setup["mode"] == Mode.INFECTION:
		return 0 if role == Rules.Role.CAT else MAX_INFECTION
	if setup["sandbox"]:
		return MAX_PLAYERS
	return 1 if role == Rules.Role.CAT or setup["mode"] == Mode.CHASE else 4


## How many of `players` (Network.players) play `role`.
static func count(players: Dictionary, role: int) -> int:
	return players.values().filter(func(entry: Dictionary) -> bool: return entry["role"] == role).size()


## Why the match can't start with these players, or "".
static func problem(setup: Dictionary, players: Dictionary) -> String:
	var cats := count(players, Rules.Role.CAT)
	var mice := count(players, Rules.Role.MOUSE)
	if players.size() > most_players(setup):
		return "At most %d can play this." % most_players(setup)
	if setup["mode"] == Mode.INFECTION:
		if players.size() < 2:
			return "It takes two at least: a cat and a mouse."
	elif not setup["sandbox"]:
		if cats == 0:
			return "Nobody is the cat."
		if mice == 0:
			return "There is no mouse to catch."
		if cats > most(setup, Rules.Role.CAT):
			return "Only one cat, unless you turn Sandbox on."
		if mice > most(setup, Rules.Role.MOUSE):
			return "A chase is one mouse against one cat, unless you turn Sandbox on." if setup["mode"] == Mode.CHASE \
				else "At most 4 mice, unless you turn Sandbox on."
	var waiting: Array = []
	for id: int in players:
		if id != 1 and not players[id]["bot"] and not players[id]["ready"]:
			waiting.append(players[id]["name"])
	return "Waiting for %s to get ready." % ", ".join(waiting) if not waiting.is_empty() else ""
