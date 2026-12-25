class_name Cheats
extends Node
## What the players may do in a sandbox match with cheats on (MatchSetup, "cheats"): see the
## whole map, look through the fog, teleport, become a ghost, change anyone's health, make
## items, and fill or reset the thing they stand at. The keys and the panel (CheatPanel) ask the
## server (this node on it), which does it if the match has cheats. What only changes one's own
## view (the overview and the fog) stays on this peer; for the fog the server also has to send
## what one could not see.

const REACH := 3.5 ## Cells to the thing that is filled or reset.
## What filling and resetting mean for each kind of thing.
const FILL_NAMES := {"generator": "Finish", "gate": "Open", "chest": "Open", "pallet": "Drop", "hatch": "Open"}
const RESET_NAMES := {"generator": "Reset", "gate": "Close", "chest": "Close", "pallet": "Stand up", "hatch": "Hide"}

## This player looks at the whole map, and sees the fog of war.
static var overview := false
static var fog := true

## The game scene (game.gd).
var game: Node
var objects: MatchObjects
var characters: Node
var rules: MatchRules
var ground_items: GroundItems

var _all_seeing := {} # server: the peers without fog


func _ready() -> void:
	overview = false
	fog = true


## Whether this match has them. (The dev test does not need to ask.)
static func allowed() -> bool:
	return Network.test_mode or Network.in_match and Network.match_options.get("cheats", false)


## Server: whether this peer sees through the fog.
func sees_all(peer: int) -> bool:
	return _all_seeing.has(peer)


## Asks the server: `what` is one of the cases in _do(), `id` the character it is done to.
func ask(what: String, id := 0, value: Variant = null, quality := 0) -> void:
	_ask.rpc_id(1, what, id, value, quality)


@rpc("any_peer", "call_local", "reliable")
func _ask(what: String, id: int, value: Variant, quality: int) -> void:
	if not multiplayer.is_server() or not allowed():
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0:
		peer = multiplayer.get_unique_id()
	var me := _character(Network.controlled_id if Network.test_mode else peer)
	if me:
		_do(what, peer, me, _character(id) if id != 0 else me, value, clampi(quality, 0, Rules.Quality.size() - 1))


func _character(id: int) -> PlayerCharacter:
	return characters.get_node_or_null(str(id)) as PlayerCharacter


func _do(what: String, peer: int, me: PlayerCharacter, target: PlayerCharacter, value: Variant, quality: int) -> void:
	match what:
		"fog":
			if value:
				_all_seeing.erase(peer)
			else:
				_all_seeing[peer] = true
		"teleport":
			if value is Vector2:
				_teleport(me, value)
		"ghost":
			_let_go(me)
			me.set_ghost(value == true)
		"health":
			if target and target.role == Rules.Role.MOUSE and value in [Rules.Health.HEALTHY, Rules.Health.INJURED, Rules.Health.DYING]:
				target.dev_reset(value)
		"reset character":
			if target:
				target.dev_reset(Rules.Health.HEALTHY, true)
		"give":
			if target and target.role == Rules.Role.MOUSE and value in GroundItems.SPRITES:
				target.item = value
				target.item_quality = quality as Rules.Quality
				target.item_charge = 1.0
		"put":
			if value in GroundItems.SPRITES:
				ground_items.put(value, quality, 1.0, me.position)
		"fill", "reset":
			var thing := thing_at(me.position)
			if not thing.is_empty():
				rules.fill_thing(thing[0], thing[1]) if what == "fill" else rules.reset_thing(thing[0], thing[1])
	if what not in ["teleport", "fog"]:
		Network.log_line("%s cheats: %s %s" % [me.display_name, what, value if value != null else ""])


## Off a hook, out of a locker, off a shoulder.
static func _let_go(c: PlayerCharacter) -> void:
	if c.locker_index >= 0 or c.hook_index >= 0 or c.carried_by:
		c.dev_reset(c.health if c.health != Rules.Health.HOOKED else Rules.Health.INJURED)


## A ghost may be put anywhere, the others only on open floor.
func _teleport(c: PlayerCharacter, at: Vector2) -> void:
	var cell := NavGrid.cell_of(at)
	var inside := MapGenerator.levels.any(func(level: Dictionary) -> bool: return level["area"].has_point(cell))
	if not inside or not c.ghost and not WallKind.is_passable(objects.world.kind_at(cell)):
		return
	_let_go(c)
	c.position = at
	c.velocity = Vector2.ZERO
	c._fit_camera()


## The nearest thing one can fill or reset from `point`: [kind, index, how it stands], or empty.
## (On every peer: the panel names it.)
func thing_at(point: Vector2) -> Array:
	var best := []
	var nearest := REACH * Rules.CELL_SIZE
	for entry: Array in _things():
		var distance := point.distance_to(entry[3])
		if distance < nearest:
			nearest = distance
			best = entry.slice(0, 3)
	return best


func _things() -> Array:
	var list := []
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		list.append(["generator", i, "done" if generator["done"] else "%d%%" % roundi(generator["progress"] * 100.0), generator["center"]])
	for i in objects.gates.size():
		var gate: Dictionary = objects.gates[i]
		var how := "open" if gate["open"] else "%d%%" % roundi(gate["progress"] * 100.0)
		list.append(["gate", i, how, NavGrid.center_of(gate["switch"])])
		list.append(["gate", i, how, NavGrid.center_of(gate["cells"][2])])
	for i in objects.chests.size():
		var chest: Dictionary = objects.chests[i]
		var state := "open" if chest["opened"] else "%d%%" % roundi(chest["progress"] * 100.0)
		list.append(["chest", i, state, chest["center"]])
	for i in objects.pallets.size():
		list.append(["pallet", i, ["standing", "down", "broken"][objects.pallets[i]["state"]], objects.pallets[i]["center"]])
	if objects.hatch_cell.x >= 0:
		list.append(["hatch", 0, ["hidden", "open", "closed"][objects.hatch_state], NavGrid.center_of(objects.hatch_cell)])
	return list
