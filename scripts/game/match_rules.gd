class_name MatchRules
extends Node
## The server's match rules, on the lines of Dead by Daylight.
##
## Space (a press) for a mouse drops a standing pallet next to it; a cat standing in
## the pallet's way is stunned and pushed to the far side, a carrying cat drops the
## mouse. For the cat Space picks up a dying mouse, hooks the carried mouse on a
## free hook, breaks a dropped pallet, or kicks a half repaired generator. Anything else falls
## through to vaulting.
## E (held) for a mouse unhooks a hooked mouse, heals an injured or dying one (which holds
## still for it, unless it runs),
## repairs a generator, or opens an exit gate once the gates are powered; a press of it takes
## an item that lies there, G puts the one it has down.
##
## Skill checks come every SKILL_CHECK_MIN_GAP..MAX_GAP seconds while a mouse
## repairs or heals, and during the second hook stage. The server sends one to the
## mouse's peer, which plays a minigame (SkillCheckUI) and answers: a great
## result adds a little progress, a fail takes some back and is loud (and on the
## hook it kills).
##
## The mice win by getting out through an open gate; the cat by killing them
## (hooks, bleeding out, or the endgame collapse after the first gate opens).
## The match ends when no mouse is left in play.

signal match_finished(escaped: int, dead: int, cat_left: bool)
## A chase is over: the mouse is down, or (`caught` false) one of the two left.
signal chase_finished(caught: bool)
## A skill check of `id` was passed or failed (a Result).
signal skill_check_answered(id: int, kind: String, result: int)

enum Result { FAIL, GOOD, GREAT }
const HINTS_EVERY := 3 ## Physics steps between two looks at what the players can do.

var objects: MatchObjects
var characters: Node
var world: WorldMap
var markers: WorldMarkers
var skill_checks: SkillCheckUI
var _shown_check := 0 # the one this peer's player was given last
var hint_display: InteractionHints
var ground_items: GroundItems
var toys: ToyMice
var lights: Flashlights
var infection: Infection ## Only in that mode.

var _started := false
var _finished := false
var _had_cats := false # (a sandbox match may have only mice, or only cats)
var _had_mice := false
var _collapse_done := false
var _frame := 0
var _jobs := {} # character id -> {"kind": String, "target": int, "frame": int}
var _next_check := {} # character id -> seconds until its next skill check
var _pending := {} # character id -> {"id": int, "left": float}
var _check_counter := 0
var _unhook_progress := {} # hooked mouse id -> 0..1
## Server: [seconds until the hook breaks, where] for each mouse that is dying on one.
var _hook_deaths: Array = []
var _self_unhook := {} # hooked mouse id -> 0..1 of its own try, -1 after it
var self_unhook_chance := Rules.SELF_UNHOOK_CHANCE # (tests change it)
## Tutorial: what the next chest holds (then NONE again, and it is left to chance).
var next_find := Rules.Item.NONE
## What everyone did, for the score screen.
var stats := MatchStats.new()
var _chased_for := {} # mouse id -> seconds its chase has lasted
var _chasing_for := 0.0
var _sent_hints := {} # character id -> what its player was told last, see hints()
var _holding := {} # mouse id -> it held E last frame (an item takes a new press)
var _drops_seen := {} # mouse id -> presses of G dealt with
var _idle := {} # mouse id -> {"anchor": Vector2, "time": float, "next": float} for crows


## Server: give a character the rules' Space and E handlers.
func attach(character: PlayerCharacter) -> void:
	character.space_handler = _on_space
	character.interact_handler = _on_interact
	character.item_handler = _on_item
	stats.join(character)
	character.did.connect(func(deed: String) -> void: stats.add(character.peer_id, deed))


## Server: the characters are in; set how many generators the mice need.
func start() -> void:
	update_required_generators()
	_had_cats = not _cats().is_empty()
	_had_mice = not _mice().is_empty()
	_started = true
	if infection:
		infection.start()


## Server: generators needed for the mice there are (again after a dev test adds or
## removes one).
func update_required_generators() -> void:
	var wanted: int = Network.match_options.get("generators", 0)
	if wanted == 0:
		wanted = Rules.required_generators(maxi(_mice().size(), 1))
	objects.set_required_generators(mini(wanted, objects.generators.size()) if Network.match_options.has("generators") else wanted)


## Dev test: forget what was going on with a character that is being removed.
func forget(id: int) -> void:
	for table: Dictionary in [_jobs, _next_check, _pending, _unhook_progress, _self_unhook, _idle, _sent_hints, _holding, _drops_seen]:
		table.erase(id)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not _started or _finished:
		return
	_free_hooks()
	_break_hooks(delta)
	_struggles()
	_self_unhooks()
	_escapes()
	if not Network.tutorial: # (there the lessons say when, and one stands still to read them)
		if infection == null:
			_update_hatch()
		_crows(delta)
	_items_in_use(delta)
	_put_down_items()
	_shine(delta)
	if objects.collapse_left == 0.0 and not _collapse_done:
		_collapse_done = true
		for mouse in _mice():
			if mouse.is_in_play():
				mouse.die("the endgame collapse ended")
	_look_in_lockers()
	_skill_checks(delta)
	_score_chases(delta)
	_count_ways(delta)
	_check_end()
	if _frame % HINTS_EVERY == 0:
		_send_hints()
	_frame += 1 # jobs touched this frame (by the characters, which run first) carry the old value


# --- Space --------------------------------------------------------------------------

## What a press of Space does for `c` where it stands: {do, label (for the hint), at, who
## (the character it is done to), index}; empty if the rules have no use for it (then it may
## be a vault). The key (_on_space()) and the hint (hints()) both go by this.
func _space_use(c: PlayerCharacter) -> Dictionary:
	if c.role == Rules.Role.MOUSE:
		var rush: bool = c._input.run
		if c.locker_index >= 0:
			return {"do": "leave locker", "label": "rush out (loud)" if rush else "get out", "at": c.position, "rush": rush}
		var locker := objects.locker_near(c.position)
		if locker >= 0 and objects.lockers[locker]["occupant"] == 0:
			rush = rush and not c._input.crouch # (what is held: against the doors it stands still)
			return {"do": "hide", "label": "rush in (loud)" if rush else "hide", "at": MatchObjects.thing_center(objects.lockers[locker]),
				"index": locker, "rush": rush}
		var pallet := objects.pallet_near(c.position, MatchObjects.PalletState.UP)
		if pallet >= 0:
			return {"do": "drop pallet", "label": "drop the pallet", "at": objects.pallets[pallet]["center"], "index": pallet}
		if objects.hatch_near(c.position):
			return {"do": "jump in the hatch", "label": "escape", "at": NavGrid.center_of(objects.hatch_cell)}
		return {}
	var look := c.facing # the cat uses only what it looks at
	if objects.hatch_near(c.position) and c.carrying == null \
			and MatchObjects.looks_toward(look, c.position, NavGrid.center_of(objects.hatch_cell)):
		return {"do": "close the hatch", "label": "close the hatch", "at": NavGrid.center_of(objects.hatch_cell)}
	if c.carrying:
		var hook := objects.hook_near(c.position, true, look)
		if hook >= 0:
			return {"do": "hook", "label": "hook", "at": objects.hooks[hook]["center"], "index": hook}
		return {"do": "nothing"} # no vaulting with a mouse on the shoulder
	var dying := _dying_mouse_near(c)
	if dying:
		return {"do": "pick up", "label": "pick up", "at": dying.position, "who": dying}
	var dropped := objects.pallet_near(c.position, MatchObjects.PalletState.DOWN, look)
	if dropped >= 0:
		return {"do": "break pallet", "label": "break the pallet", "at": objects.pallets[dropped]["center"], "index": dropped}
	var searched := objects.locker_near(c.position, look)
	if searched >= 0:
		return {"do": "open locker", "label": "search", "at": MatchObjects.thing_center(objects.lockers[searched]), "index": searched}
	var kicked := objects.kickable_generator_near(c.position, look)
	if kicked >= 0 and _generator_place(c, kicked) != Vector2.INF:
		return {"do": "kick generator", "label": "kick", "at": objects.generators[kicked]["center"], "index": kicked}
	return {}


func _on_space(c: PlayerCharacter) -> bool:
	var use := _space_use(c)
	var index: int = use.get("index", -1)
	match use.get("do", ""):
		"":
			return false
		"leave locker":
			c.facing = c.position.direction_to(c.locker_exit())
			if use["rush"]:
				markers.report_loud_noise(c.position)
			c.start_action("rush out of the locker" if use["rush"] else "leave locker",
				Rules.LOCKER_RUSH_TIME if use["rush"] else Rules.LOCKER_EXIT_TIME, _leave_locker.bind(c, use["rush"]), c.locker_exit())
		"hide":
			if use["rush"]:
				markers.report_loud_noise(c.position) # rushing in is loud
			_snap_to_locker(c, index)
			c.start_action("rush in the locker" if use["rush"] else "hide in locker",
				Rules.LOCKER_RUSH_TIME if use["rush"] else Rules.LOCKER_ENTER_TIME, _enter_locker.bind(c, index), use["at"])
		"drop pallet":
			_snap_to_pallet(c, index)
			c.start_action("drop pallet", Rules.PALLET_DROP_TIME, _drop_pallet.bind(c, index))
			c.action_way = c.position.direction_to(MatchObjects.standing_end(objects.pallets[index])) # it pulls it over
		"jump in the hatch":
			_snap_to_cell(c, objects.hatch_cell)
			c.start_action("jump in the hatch", Rules.HATCH_JUMP_TIME, _jump_in_hatch.bind(c), use["at"])
		"close the hatch":
			_snap_to_cell(c, objects.hatch_cell)
			c.start_action("close the hatch", Rules.HATCH_CLOSE_TIME, _close_hatch)
		"hook":
			c.snap_to(objects.hook_spot(index), use["at"])
			c.start_action("hook", Rules.HOOK_TIME, _hook.bind(c, index))
		"pick up":
			var dying: PlayerCharacter = use["who"]
			c.facing = c.position.direction_to(dying.position)
			c.start_action("pick up", Rules.PICKUP_TIME, _pick_up.bind(c, dying))
			dying.start_action("being picked up", Rules.PICKUP_TIME, Callable(), c.position) # it can't crawl off meanwhile
			dying.action_way = c.action_way
		"break pallet":
			_snap_to_pallet(c, index)
			c.start_action("break pallet", Rules.PALLET_BREAK_TIME * (Rules.PERK_BULLDOZER if c.perk == Perks.Perk.BULLDOZER else 1.0),
				_break_pallet.bind(c, index))
		"open locker":
			_snap_to_locker(c, index)
			c.start_action("open locker", Rules.LOCKER_SEARCH_TIME, _search_locker.bind(c, index))
		"kick generator":
			_snap_to_generator(c, index)
			c.start_action("kick generator", Rules.GENERATOR_KICK_TIME, _kick_generator.bind(c, index))
	return true


# --- Hints --------------------------------------------------------------------------

## Everything `c` can do right here, for InteractionHints: [input actions, what they do,
## where, id of the character it is done to or 0, and for healing how far that is (0..1)] each. Server.
func hints(c: PlayerCharacter) -> Array:
	var list: Array = []
	if not c.is_in_play() or c.start_wait > 0.0:
		return list
	if c.carried_by:
		return [["move_left/move_right", "wiggle free", Vector2.ZERO, c.peer_id]]
	if c.health == Rules.Health.HOOKED:
		if _may_free_itself(c) and c.action_name == "":
			list.append(["interact", "try to get off", Vector2.ZERO, c.peer_id])
		return list
	if c.is_being_healed():
		return [["run", "break away", Vector2.ZERO, c.peer_id]]
	if c.is_crawling() and c.action_name == "" and c.heal_progress < Rules.RECOVER_SHARE:
		return [["interact", "recover", Vector2.ZERO, c.peer_id, snappedf(c.heal_progress, 0.01)]]
	if not c.is_free_to_act():
		return list
	var space := _space_use(c)
	if space.is_empty():
		var opening := c.vault_here()
		if not opening.is_empty():
			list.append(["vault", "vault", opening["middle"], 0])
	elif space.has("label"):
		list.append(_hint("vault", space))
	if c.role == Rules.Role.CAT or c.locker_index >= 0:
		return list
	var use := _interact_use(c)
	if not use.is_empty():
		list.append(_hint("interact", use))
		if use["do"] == "repair" and c.item == Rules.Item.TOOLBOX and c.item_charge > 0.0:
			list.append(["interact+use_item", "repair faster", use["at"], 0])
	if _can_use_medkit(c):
		list.append(["use_item", "heal yourself", Vector2.ZERO, c.peer_id, snappedf(c.heal_progress, 0.01)])
	return list


static func _hint(action: String, use: Dictionary) -> Array:
	var who: PlayerCharacter = use.get("who")
	var hint := [action, use["label"], Vector2.ZERO if who else use["at"], who.peer_id if who else 0]
	return hint + [snappedf(who.heal_progress, 0.01)] if use["do"] in ["heal", "heal itself"] else hint


## Tells every player what its character can do, whenever that changes.
func _send_hints() -> void:
	for node in characters.get_children():
		var c := node as PlayerCharacter
		var played := not c._input.is_ai() and (not Network.test_mode or c.peer_id == Network.controlled_id)
		var list := hints(c) if played else []
		if list != _sent_hints.get(c.peer_id, []):
			_sent_hints[c.peer_id] = list
			_take_hints.rpc_id(c.home_peer(), c.peer_id, list)


@rpc("authority", "call_local", "reliable")
func _take_hints(id: int, list: Array) -> void:
	if hint_display:
		hint_display.hints[id] = list


# --- Pulled to the spot -----------------------------------------------------------

## In front of a locker's door.
func _snap_to_locker(c: PlayerCharacter, index: int) -> void:
	c.snap_to(MatchObjects.front_spot(objects.lockers[index]), objects.lockers[index]["center"])


## In front of a chest's lock.
func _snap_to_chest(c: PlayerCharacter, index: int) -> void:
	var spot := MatchObjects.front_spot(objects.chests[index])
	if c.position.distance_to(spot) > 1.0:
		c.snap_to(spot, objects.chests[index]["center"])
	c.facing = c.position.direction_to(objects.chests[index]["center"])


## On the character's own side of a pallet, in the middle of the gap.
func _snap_to_pallet(c: PlayerCharacter, index: int) -> void:
	var pallet: Dictionary = objects.pallets[index]
	var center: Vector2 = pallet["center"]
	var across: Vector2 = pallet["across"]
	var side := 1.0 if (c.position - center).dot(across) >= 0.0 else -1.0
	c.snap_to(center + across * side * (Rules.PALLET_WIDTH / 2.0 + (Rules.PLAYER_RADIUS + 0.12) * Rules.CELL_SIZE), center)


## The nearest open side of a one-cell thing; Vector2i.ZERO if none.
func _free_side(c: PlayerCharacter, cell: Vector2i) -> Vector2i:
	var rect := Rect2i(cell, Vector2i.ONE)
	return objects.nearest_free_side(rect, c.position, objects.open_sides(rect), [])


## At the nearest open side of a one-cell thing (switch, hatch).
func _snap_to_cell(c: PlayerCharacter, cell: Vector2i) -> bool:
	var rect := objects.hatch_rect() if cell == objects.hatch_cell else Rect2i(cell, Vector2i.ONE)
	var side := objects.nearest_free_side(rect, c.position, objects.open_sides(rect), [])
	if side == Vector2i.ZERO:
		return false
	var spot := MatchObjects.side_spot(rect, side)
	if c.position.distance_to(spot) > 1.0:
		c.snap_to(spot, NavGrid.center_of(cell))
	c.facing = c.position.direction_to(NavGrid.center_of(cell))
	return true


## Where `c` works on generator `index`: the free open side it already holds, else the
## nearest; Vector2.INF if every open side is taken by another mouse.
func _generator_place(c: PlayerCharacter, index: int) -> Vector2:
	var taken: Array = []
	for other in _mice():
		if other != c and other.action_name == "repair":
			taken.append(other.position)
	for side: Vector2i in objects.generators[index]["sides"]:
		var spot := objects.generator_spot(index, side)
		if c.position.distance_to(spot) < 1.0 and not taken.any(func(p: Vector2) -> bool: return p.distance_to(spot) < 4.0):
			return spot
	var side := objects.nearest_generator_side(index, c.position, taken)
	return objects.generator_spot(index, side) if side != Vector2i.ZERO else Vector2.INF


## There (see _generator_place()).
func _snap_to_generator(c: PlayerCharacter, index: int) -> void:
	var spot := _generator_place(c, index)
	var center: Vector2 = objects.generators[index]["center"]
	if c.position.distance_to(spot) < 1.0:
		c.facing = spot.direction_to(center) # already there
	else:
		c.snap_to(spot, center)


func _enter_locker(mouse: PlayerCharacter, index: int) -> void:
	var locker: Dictionary = objects.lockers[index]
	if locker["occupant"] != 0 or mouse.locker_index >= 0: # (another one was quicker)
		mouse.position = MatchObjects.front_spot(locker)
		return
	locker["occupant"] = mouse.peer_id
	mouse.hide_in_locker(index, MatchObjects.thing_center(locker), MatchObjects.front_spot(locker))


func _leave_locker(mouse: PlayerCharacter, rush: bool) -> void:
	if mouse.locker_index < 0:
		return
	objects.lockers[mouse.locker_index]["occupant"] = 0
	mouse.leave_locker()
	if not rush:
		mouse.facing = -mouse.facing # (it has just shut the doors)


## The cat has looked into a locker with nobody in it.
func _search_locker(cat: PlayerCharacter, _index: int) -> void:
	Network.log_line("%s opened an empty locker" % cat.display_name)


## A cat that has got the doors open and finds a mouse in there pulls it out. (Also
## forgets who was in a locker once it is out, whatever got it out.)
func _look_in_lockers() -> void:
	for index in objects.lockers.size():
		var occupant: int = objects.lockers[index]["occupant"]
		if occupant == 0:
			continue
		var mouse := characters.get_node_or_null(str(occupant)) as PlayerCharacter
		if mouse == null or mouse.locker_index != index:
			objects.lockers[index]["occupant"] = 0
			continue
		if not mouse.is_in_locker() or mouse.action_name == "being pulled out":
			continue
		for cat in _cats():
			if cat.action_name == "open locker" and cat.action_progress >= ActionMotion.DOORS_OPEN and objects.locker_near(cat.position) == index:
				cat.facing = cat.action_way
				cat.start_action("grab from locker", Rules.LOCKER_GRAB_TIME, _grab_from_locker.bind(cat, mouse, index))
				mouse.position = MatchObjects.thing_center(objects.lockers[index])
				mouse.start_action("being pulled out", Rules.LOCKER_GRAB_TIME, _slip_back.bind(mouse, index), cat.position)
				mouse.action_way = cat.action_way
				break


## The cat let go of it halfway (it was stunned): the mouse is in its locker again.
func _slip_back(mouse: PlayerCharacter, index: int) -> void:
	if mouse.locker_index == index:
		mouse.position = MatchObjects.thing_center(objects.lockers[index])


func _grab_from_locker(cat: PlayerCharacter, mouse: PlayerCharacter, index: int) -> void:
	if not is_instance_valid(mouse) or mouse.locker_index != index or cat.carrying:
		return
	objects.lockers[index]["occupant"] = 0
	mouse.locker_index = -1
	mouse.health = Rules.Health.DYING
	SoundBoard.event_from(self, "mouse_down", mouse.position)
	cat.pick_up(mouse)
	stats.add(cat.peer_id, "locker grab")
	Network.log_line("%s found %s in a locker" % [cat.display_name, mouse.display_name])


func _drop_pallet(mouse: PlayerCharacter, index: int) -> void:
	var pallet: Dictionary = objects.pallets[index]
	if pallet["state"] != MatchObjects.PalletState.UP:
		return
	objects.set_pallet(index, MatchObjects.PalletState.DOWN)
	var center: Vector2 = pallet["center"]
	SoundBoard.event_from(self, "pallet", center)
	var across: Vector2 = pallet["across"]
	var mouse_side := 1.0 if (mouse.position - center).dot(across) >= 0.0 else -1.0
	_push_off_pallet(mouse, center, across, mouse_side)
	markers.report_loud_noise(center)
	stats.add(mouse.peer_id, "pallet")
	Network.log_line("%s dropped a pallet" % mouse.display_name)
	# Stunned: a cat in the gap's length, near enough to the pallet's middle line.
	var along := across.orthogonal()
	var half_length: float = pallet["half"] + Rules.PLAYER_RADIUS * Rules.CELL_SIZE
	for cat in _cats():
		var offset := cat.position - center
		if not cat.ghost and absf(offset.dot(across)) <= Rules.PALLET_STUN_REACH * Rules.CELL_SIZE and absf(offset.dot(along)) <= half_length:
			_push_off_pallet(cat, center, across, -mouse_side)
			cat.stun(Rules.PALLET_STUN_TIME)
			cat.daze()
			stats.add(mouse.peer_id, "stun")


## Puts a character just off the pallet line on `side` (+1 or -1 along `across`).
func _push_off_pallet(c: PlayerCharacter, center: Vector2, across: Vector2, side: float) -> void:
	var offset := c.position - center
	var depth := offset.dot(across)
	var clearance := Rules.PALLET_WIDTH / 2.0 + (Rules.PLAYER_RADIUS + 0.15) * Rules.CELL_SIZE
	if absf(depth) < clearance or signf(depth) != side:
		c.position += across * (side * clearance - depth)


func _break_pallet(cat: PlayerCharacter, index: int) -> void:
	if objects.pallets[index]["state"] == MatchObjects.PalletState.DOWN:
		objects.set_pallet(index, MatchObjects.PalletState.BROKEN)
		cat.reset_bloodlust()
		stats.add(cat.peer_id, "break pallet")
		SoundBoard.event_from(self, "pallet_break", cat.position)
		Network.log_line("a pallet was broken")


func _kick_generator(cat: PlayerCharacter, index: int) -> void:
	if objects.can_kick(index):
		var heavy := cat.perk == Perks.Perk.PAWS
		objects.kick_generator(index, Rules.PERK_PAWS_LOSS if heavy else Rules.GENERATOR_KICK_LOSS, Rules.PERK_PAWS_REGRESS if heavy else 1.0)
		stats.add(cat.peer_id, "kick")
		cat.reset_bloodlust()
		Network.log_line("%s kicked a generator, now at %d%%" % [cat.display_name, roundi(objects.generators[index]["progress"] * 100.0)])


func _pick_up(cat: PlayerCharacter, mouse: PlayerCharacter) -> void:
	if mouse.health == Rules.Health.DYING and mouse.carried_by == null and cat.carrying == null \
		and cat.position.distance_to(mouse.position) <= _pick_up_reach():
		cat.pick_up(mouse)
		Network.log_line("%s picked up %s" % [cat.display_name, mouse.display_name])


func _hook(cat: PlayerCharacter, index: int) -> void:
	var mouse := cat.carrying
	if mouse == null or objects.hooks[index]["occupant"] != 0:
		return
	cat.carrying = null
	mouse.hang_on_hook(index, objects.hook_spot(index))
	stats.add(cat.peer_id, "hook")
	if infection:
		stats.add(cat.peer_id, "infect")
		infection.catch_mouse(mouse)
	SoundBoard.event_from(self, "hook", cat.position)
	SoundBoard.event_from(self, "hook_slam", mouse.position)
	SoundBoard.event_from(self, "cat_purr", cat.position)
	SoundBoard.event_from(self, "mouse_hooked", mouse.position)
	Network.log_line("%s hooked %s (hook %d of %d)" % [cat.display_name, mouse.display_name,
		mouse.hook_count, Rules.HOOKS_TO_SACRIFICE])
	if mouse.health == Rules.Health.HOOKED:
		objects.set_hook(index, mouse.peer_id)
	elif mouse.health == Rules.Health.DEAD:
		_die_on_hook(mouse, index)


func _dying_mouse_near(cat: PlayerCharacter) -> PlayerCharacter:
	for mouse in _mice():
		if mouse.health == Rules.Health.DYING and mouse.carried_by == null and not mouse.ghost \
			and cat.position.distance_to(mouse.position) <= _pick_up_reach() \
			and MatchObjects.looks_toward(cat.facing, cat.position, mouse.position):
			return mouse
	return null


static func _pick_up_reach() -> float:
	return (Rules.PLAYER_RADIUS * 2.0 + Rules.INTERACT_REACH) * Rules.CELL_SIZE


# --- E (held) -----------------------------------------------------------------------

## What holding E does for the mouse `c` where it stands, like _space_use().
func _interact_use(c: PlayerCharacter) -> Dictionary:
	for other in _mice() if infection == null else []: # (there it is too late)
		if other != c and other.health == Rules.Health.HOOKED and c.position.distance_to(other.position) <= _pick_up_reach():
			return {"do": "unhook", "label": "unhook", "who": other}
	for other in _mice():
		if other != c and other.can_be_healed() \
				and c.position.distance_to(other.position) <= _pick_up_reach():
			return {"do": "heal", "label": "heal", "who": other}
	var generator := objects.generator_near(c.position)
	if generator >= 0 and _generator_place(c, generator) != Vector2.INF:
		return {"do": "repair", "label": "repair", "at": objects.generators[generator]["center"], "index": generator}
	var gate := objects.gate_switch_near(c.position)
	if gate >= 0 and objects.powered and _free_side(c, objects.gates[gate]["switch"]) != Vector2i.ZERO:
		return {"do": "open gate", "label": "open the gate", "at": NavGrid.center_of(objects.gates[gate]["switch"]), "index": gate}
	var chest := objects.chest_near(c.position)
	if chest >= 0:
		return {"do": "search chest", "label": "search", "at": objects.chests[chest]["center"], "index": chest}
	var found := ground_items.near(c.position) if ground_items else {}
	if not found.is_empty():
		return {"do": "take", "label": "%s %s (%d%%)" % ["take" if c.item == Rules.Item.NONE else "swap for",
			Rules.item_label(found["item"], found["quality"]), Rules.percent(found["charge"])], "at": found["at"], "index": found["id"]}
	if c.perk == Perks.Perk.SELF_CARE and c.health == Rules.Health.INJURED:
		return {"do": "heal itself", "label": "heal yourself", "who": c}
	return {}


## `c` picks up item `id` and puts down what it had.
func _take_item(c: PlayerCharacter, id: int) -> void:
	var found := ground_items.take(id)
	if found.is_empty():
		return
	_put_down(c)
	c.item = found["item"]
	c.item_quality = found["quality"]
	c.item_charge = found["charge"]
	SoundBoard.event_from(self, "item", c.position)
	Network.log_line("%s took a %s (%d%%)" % [c.display_name, Rules.item_label(c.item, c.item_quality), Rules.percent(c.item_charge)])


func _put_down(c: PlayerCharacter) -> void:
	if c.item == Rules.Item.NONE:
		return
	ground_items.put(c.item, c.item_quality, c.item_charge, c.position)
	c.item = Rules.Item.NONE
	c.item_charge = 0.0
	c.using_item = false


## G: what a mouse has goes on the ground where it stands.
func _put_down_items() -> void:
	for mouse in _mice():
		_holding[mouse.peer_id] = mouse._input.interact
		var presses := mouse._input.drop_presses
		if presses != _drops_seen.get(mouse.peer_id, 0):
			_drops_seen[mouse.peer_id] = presses
			if mouse.item != Rules.Item.NONE and mouse.is_free_to_act() and mouse.locker_index < 0:
				SoundBoard.event_from(self, "item", mouse.position)
				_put_down(mouse)


func _on_interact(c: PlayerCharacter, delta: float) -> bool:
	if c.role != Rules.Role.MOUSE:
		return false
	if c.health == Rules.Health.HOOKED:
		return _try_self_unhook(c, delta)
	if c.is_crawling():
		_recover(c, delta)
		return true
	var use := _interact_use(c)
	var index: int = use.get("index", -1)
	var other: PlayerCharacter = use.get("who")
	delta *= hurry(use.get("do", ""))
	match use.get("do", ""):
		"":
			return false
		"unhook":
			var progress: float = _unhook_progress.get(other.peer_id, 0.0) + delta / Rules.UNHOOK_TIME
			_unhook_progress[other.peer_id] = progress
			c.show_action("unhook", progress)
			c.facing = c.position.direction_to(other.position)
			if progress >= 1.0:
				_unhook_progress.erase(other.peer_id)
				stats.add(c.peer_id, "unhook")
				var hook := other.hook_index
				other.unhook(other.position)
				objects.set_hook(hook, 0)
				Network.log_line("%s unhooked %s" % [c.display_name, other.display_name])
		"heal":
			other.be_healed(c)
			_heal(other, delta / Rules.HEAL_TIME)
			stats.add(c.peer_id, "heal", delta / Rules.HEAL_TIME)
			c.show_action("heal", other.heal_progress)
			c.action_target = other.peer_id
			c.facing = c.position.direction_to(other.position)
			_job(c, "heal", other.peer_id)
		"heal itself":
			var healed := delta / Rules.HEAL_TIME * Rules.PERK_SELF_CARE * hurry("heal")
			_heal_self(c, healed, false)
			stats.add(c.peer_id, "self heal", healed)
			c.show_action("medkit", c.heal_progress)
			_job(c, "heal", c.peer_id)
			_jobs[c.peer_id]["by_hand"] = true
		"repair":
			_snap_to_generator(c, index)
			objects.hold_generator(index)
			var speed := 1.0
			if c.item == Rules.Item.TOOLBOX and c.item_charge > 0.0 and c._input.use_item:
				speed += Rules.TOOLBOX_BONUS[c.item_quality]
				c.use_charge(delta / Rules.TOOLBOX_TIME[c.item_quality])
			speed *= _together(c, index)
			objects.add_generator_progress(index, delta / Rules.GENERATOR_TIME * speed)
			stats.add(c.peer_id, "repair", delta / Rules.GENERATOR_TIME * speed)
			c.show_action("repair", objects.generators[index]["progress"])
			_job(c, "repair", index)
		"open gate":
			_snap_to_cell(c, objects.gates[index]["switch"])
			objects.add_gate_progress(index, delta / Rules.GATE_OPEN_TIME)
			stats.add(c.peer_id, "open gate", delta / Rules.GATE_OPEN_TIME)
			c.show_action("open gate", objects.gates[index]["progress"])
		"search chest":
			_snap_to_chest(c, index)
			if objects.add_chest_progress(index, delta / Rules.CHEST_TIME):
				stats.add(c.peer_id, "chest")
				Network.log_line("%s found a %s" % [c.display_name, _put_in_chest(index)])
			c.show_action("search chest", objects.chests[index]["progress"])
		"take":
			if _holding.get(c.peer_id, false):
				return false
			_take_item(c, index)
			return false
	return true


## How fast `c` repairs generator `index` for the company it has there: slower in a crowd,
## unless one of them has the perk Teamwork.
func _together(c: PlayerCharacter, index: int) -> float:
	var crew := _mice().filter(func(mouse: PlayerCharacter) -> bool:
		var job: Dictionary = _jobs.get(mouse.peer_id, {})
		return mouse == c or not job.is_empty() and job["kind"] == "repair" and job["target"] == index and job["frame"] >= _frame - 1)
	return crew_speed(crew) / crew.size()


## How fast these mice repair one generator together, a single one being 1. (The bots reckon with it.)
static func crew_speed(crew: Array) -> float:
	if crew.any(func(mouse: PlayerCharacter) -> bool: return mouse.perk == Perks.Perk.TEAMWORK):
		return crew.size() * (1.0 + Rules.PERK_TEAMWORK * (crew.size() - 1))
	return crew.size() * Rules.REPAIR_TOGETHER[mini(crew.size(), Rules.REPAIR_TOGETHER.size()) - 1]


## How much faster a job goes (in the tutorial).
static func hurry(job: String) -> float:
	return Rules.TUTORIAL_HURRY.get(job, 1.0) if Network.tutorial else 1.0


## Something random lies on chest `index`; its name.
func _put_in_chest(index: int) -> String:
	var item: Rules.Item = next_find if next_find != Rules.Item.NONE else _items_to_find().pick_random()
	var quality := Rules.random_quality()
	next_find = Rules.Item.NONE
	ground_items.put(item, quality, 1.0, objects.chests[index]["center"], true)
	return Rules.item_label(item, quality)


## Without generators and gates there is no use for a toolbox or a map.
static func _items_to_find() -> Array:
	return GroundItems.SPRITES.keys().filter(func(item: int) -> bool:
		return not Network.is_infection() or item not in [Rules.Item.TOOLBOX, Rules.Item.MAP])


# --- Cheats ---------------------------------------------------------------------------

## What Cheats.thing_at() found, as if all the work on it were done.
func fill_thing(kind: String, index: int) -> void:
	match kind:
		"generator":
			objects.add_generator_progress(index, 1.0)
		"gate":
			if not objects.powered:
				objects.power_gates()
			objects.add_gate_progress(index, 1.0)
		"chest":
			if objects.add_chest_progress(index, 1.0):
				_put_in_chest(index)
		"pallet":
			objects.set_pallet(index, MatchObjects.PalletState.DOWN)
		"hatch":
			objects.set_hatch(MatchObjects.HatchState.OPEN)


## And as it was at the start.
func reset_thing(kind: String, index: int) -> void:
	if kind == "chest":
		for entry: Dictionary in ground_items.items.values():
			if entry["on_chest"] and entry["at"] == objects.chests[index]["center"]:
				ground_items.take(entry["id"])
	objects.reset_one(kind, index)


## Whether E lets this hooked mouse have a try at getting off by itself.
func _may_free_itself(c: PlayerCharacter) -> bool:
	return infection == null and _self_unhook.get(c.peer_id, 0.0) >= 0.0 and c.hook_stage == 1 and c.unhook_tries < Rules.SELF_UNHOOK_TRIES


## A hooked mouse pulls itself up. One try each time E is pressed; `_self_unhook` keeps
## how far it is, or -1 after a try until E is let go (see _self_unhooks()).
func _try_self_unhook(c: PlayerCharacter, delta: float) -> bool:
	if not _may_free_itself(c):
		return false
	var progress: float = _self_unhook.get(c.peer_id, 0.0) + delta / Rules.SELF_UNHOOK_TIME
	_self_unhook[c.peer_id] = progress
	c.show_action("free itself", progress)
	if progress >= 1.0:
		_self_unhook[c.peer_id] = -1.0
		c.unhook_tries += 1
		if randf() < self_unhook_chance:
			var hook := c.hook_index
			c.unhook(c.position)
			objects.set_hook(hook, 0)
			stats.add(c.peer_id, "free itself")
			Network.log_line("%s got off the hook by itself" % c.display_name)
		else:
			c.lose_hook_time(Rules.SELF_UNHOOK_COST)
			Network.log_line("%s failed to get off the hook (try %d of %d)" % [c.display_name, c.unhook_tries, Rules.SELF_UNHOOK_TRIES])
	return true


## Letting go of E gives the try up, and allows the next one.
func _self_unhooks() -> void:
	for id: int in _self_unhook.keys():
		var c := characters.get_node_or_null(str(id)) as PlayerCharacter
		if c == null or c.health != Rules.Health.HOOKED or not c._input.interact:
			_self_unhook.erase(id)


static func _can_use_medkit(c: PlayerCharacter) -> bool:
	return c.item == Rules.Item.MEDKIT and c.item_charge > 0.0 and c.health == Rules.Health.INJURED


## Right mouse button held with a medkit: the mouse heals itself, standing still.
func _on_item(c: PlayerCharacter, delta: float) -> bool:
	if not _can_use_medkit(c):
		return false
	var healed := delta / Rules.HEAL_TIME * Rules.MEDKIT_SPEED[c.item_quality] * hurry("heal")
	_heal_self(c, healed)
	stats.add(c.peer_id, "self heal", healed)
	c.show_action("medkit", c.heal_progress)
	_job(c, "heal", c.peer_id)
	return true


## The items that are used on the move: a map shows things far around (WorldMarkers), with
## binoculars one sees farther (also while repairing), a flashlight shines, a toy mouse is off at once.
func _items_in_use(delta: float) -> void:
	for mouse in _mice():
		var using := mouse._input.use_item and mouse.item_charge > 0.0 and mouse.is_in_play()
		var before := mouse.is_shining()
		match mouse.item if using else Rules.Item.NONE:
			Rules.Item.MAP:
				mouse.use_charge(delta / Rules.MAP_TIME[mouse.item_quality])
			Rules.Item.BINOCULARS:
				using = mouse.health in [Rules.Health.HEALTHY, Rules.Health.INJURED] and mouse.carried_by == null and mouse.locker_index < 0 \
					and mouse.posture in [Rules.Posture.STAND, Rules.Posture.CROUCH, Rules.Posture.ACTION]
				if using:
					mouse.use_charge(delta / Rules.BINOCULARS_TIME[mouse.item_quality])
			Rules.Item.FLASHLIGHT:
				using = mouse.is_free_to_act() and mouse.locker_index < 0
				if using:
					mouse.use_charge(delta / Rules.LIGHT_TIME[mouse.item_quality])
			Rules.Item.TOY:
				using = false
				if mouse.is_free_to_act() and mouse.locker_index < 0:
					Network.log_line("%s let a toy mouse go" % mouse.display_name)
					toys.wind_up(mouse, Rules.TOY_CELLS[mouse.item_quality])
					if not (DevSettings.active() and DevSettings.endless_items):
						mouse.item = Rules.Item.NONE
						mouse.item_charge = 0.0
					mouse._input.use_item = false # (one a press)
			_:
				using = false
		if using != mouse.using_item:
			mouse.using_item = using
		if mouse.is_shining() != before:
			SoundBoard.event_from(self, "light_off" if before else "light_on", mouse.position)


func _shine(delta: float) -> void:
	if lights:
		for pair: Array in lights.step(_mice(), _cats(), delta):
			stats.add(pair[0].peer_id, "blind")


## On the ground: it gets as far as it can by itself. The rest takes a friend.
func _recover(mouse: PlayerCharacter, delta: float) -> void:
	mouse.heal_progress = maxf(mouse.heal_progress, minf(mouse.heal_progress + delta / Rules.RECOVER_TIME, Rules.RECOVER_SHARE))
	mouse.show_action("recover" if mouse.heal_progress < Rules.RECOVER_SHARE else "recovered", mouse.heal_progress)


## With its medkit (or by hand, which costs nothing). What is healed is what it costs, however fast, whatever the skill checks
## add, and what a failed one takes back is not paid for twice: so a common one is enough
## for one whole heal, exactly.
func _heal_self(mouse: PlayerCharacter, amount: float, with_medkit := true) -> void:
	var paid := maxf(mouse.heal_paid, mouse.heal_progress)
	if mouse.heal_progress + amount > 0.999: # (no rounding error is to leave it a hair short)
		amount = 1.0
	_heal(mouse, amount)
	var healed := mouse.health == Rules.Health.HEALTHY
	var now := 1.0 if healed else maxf(paid, mouse.heal_progress)
	if with_medkit and mouse.item == Rules.Item.MEDKIT:
		mouse.use_charge((now - paid) / Rules.MEDKIT_HEALS[mouse.item_quality])
		if healed and mouse.item_charge < 0.005:
			mouse.use_charge(mouse.item_charge)
	mouse.heal_paid = 0.0 if healed else now


## Adds healing to a mouse; a full bar lifts it one health state.
func _heal(mouse: PlayerCharacter, amount: float) -> void:
	mouse.heal_progress = clampf(mouse.heal_progress + amount, 0.0, 1.0)
	if mouse.heal_progress >= 1.0:
		mouse.heal_progress = 0.0
		mouse.heal_paid = 0.0
		mouse.health = Rules.Health.INJURED if mouse.health == Rules.Health.DYING else Rules.Health.HEALTHY
		Network.log_line("%s is healed, now %s" % [mouse.display_name, Rules.health_name(mouse.health)])


func _job(c: PlayerCharacter, kind: String, target: int) -> void:
	_jobs[c.peer_id] = {"kind": kind, "target": target, "frame": _frame}


# --- Hooks, escapes, end ------------------------------------------------------------

func _free_hooks() -> void:
	for i in objects.hooks.size():
		var occupant: int = objects.hooks[i]["occupant"]
		if occupant <= 0:
			continue
		var mouse := characters.get_node_or_null(str(occupant)) as PlayerCharacter
		if mouse and mouse.health == Rules.Health.DEAD and mouse.hook_index == i:
			_die_on_hook(mouse, i)
			continue
		if mouse == null or mouse.health != Rules.Health.HOOKED or mouse.hook_index != i:
			objects.set_hook(i, 0)


## Nobody hangs on this hook any more: it breaks when the mouse is dead.
func _die_on_hook(mouse: PlayerCharacter, index: int) -> void:
	objects.use_up_hook(index)
	_hook_deaths.append([Rules.HOOK_DEATH_TIME, objects.hooks[index]["center"]])
	SoundBoard.event_from(self, "mouse_down", mouse.position)
	Network.log_line("%s died on the hook, which is used up" % mouse.display_name)


func _break_hooks(delta: float) -> void:
	for death: Array in _hook_deaths:
		death[0] -= delta
		if death[0] <= 0.0:
			SoundBoard.event_from(self, "pallet_break", death[1])
	_hook_deaths = _hook_deaths.filter(func(death: Array) -> bool: return death[0] > 0.0)


## Mice in the second hook stage get struggle skill checks.
func _struggles() -> void:
	for mouse in _mice():
		if mouse.health == Rules.Health.HOOKED and mouse.hook_stage == 2:
			_job(mouse, "struggle", mouse.hook_index)
			if not mouse.struggled:
				mouse.struggled = true
				_next_check[mouse.peer_id] = 2.5 if Network.tutorial else Rules.HOOK_CHECK_FIRST


func _escapes() -> void:
	for mouse in _mice():
		if mouse.health in [Rules.Health.HEALTHY, Rules.Health.INJURED] and mouse.carried_by == null and not mouse.ghost \
			and objects.exit_at(mouse.position) >= 0:
			mouse.health = Rules.Health.ESCAPED
			Network.log_line("%s escaped" % mouse.display_name)


## The hatch opens for the last mouse in play (if the match had more mice, or a
## generator is done).
func _update_hatch() -> void:
	if objects.hatch_state != MatchObjects.HatchState.HIDDEN or objects.hatch_cell.x < 0:
		return
	var mice := _mice()
	var in_play := mice.filter(func(mouse: PlayerCharacter) -> bool: return mouse.is_in_play())
	if in_play.size() == 1 and (mice.size() > 1 or objects.done_generators() >= 1):
		objects.set_hatch(MatchObjects.HatchState.OPEN)
		Network.log_line("the hatch opened")


func _jump_in_hatch(mouse: PlayerCharacter) -> void:
	if objects.hatch_state == MatchObjects.HatchState.OPEN and mouse.is_in_play():
		mouse.health = Rules.Health.ESCAPED
		Network.log_line("%s escaped through the hatch" % mouse.display_name)


func _close_hatch() -> void:
	if objects.hatch_state != MatchObjects.HatchState.OPEN:
		return
	objects.set_hatch(MatchObjects.HatchState.CLOSED)
	objects.power_gates()
	if objects.collapse_left < 0.0:
		objects.set_collapse(Rules.COLLAPSE_TIME)
	Network.log_line("the cat closed the hatch: the gates are powered, the collapse begins")


## Crows: a mouse that stands still (and isn't working on anything) too long
## startles crows every CROW_REPEAT seconds; everyone sees them.
func _crows(delta: float) -> void:
	for mouse in _mice():
		var idle: Dictionary = _idle.get(mouse.peer_id, {"anchor": mouse.position, "time": 0.0, "next": 0.0})
		var still := mouse.health in [Rules.Health.HEALTHY, Rules.Health.INJURED] and mouse.carried_by == null \
			and mouse.posture in [Rules.Posture.STAND, Rules.Posture.CROUCH] \
			and mouse.position.distance_to(idle["anchor"]) < Rules.CROW_MOVE * Rules.CELL_SIZE
		if not still:
			idle = {"anchor": mouse.position, "time": 0.0, "next": 0.0}
		else:
			idle["time"] += delta
			if idle["time"] >= Rules.CROW_IDLE_TIME:
				idle["next"] -= delta
				if idle["next"] <= 0.0:
					idle["next"] = Rules.CROW_REPEAT
					markers.report_crows(mouse.position)
					SoundBoard.event_from(self, "crows", mouse.position)
		_idle[mouse.peer_id] = idle


## What is only counted, for the players' own statistics: the way each went, in cells.
func _count_ways(delta: float) -> void:
	for node in characters.get_children():
		var c := node as PlayerCharacter
		if c.can_move() and not c.ghost and c.start_wait <= 0.0:
			stats.add(c.peer_id, "way", c.velocity.length() * delta / Rules.CELL_SIZE)


## Chases are worth points every second, to the mouse and to the cat (once,
## however many mice it chases).
func _score_chases(delta: float) -> void:
	for mouse in infection.free_mice() if infection and infection.first_cats.all(_has_begun) else []:
		stats.add(mouse.peer_id, "hold out", delta)
	var chased := false
	for mouse in _mice():
		if mouse.in_chase and mouse.can_move() and mouse.carried_by == null and mouse.locker_index < 0:
			chased = true
			stats.add(mouse.peer_id, "evade", delta)
			_chased_for[mouse.peer_id] = _chased_for.get(mouse.peer_id, 0.0) + delta
			stats.longest(mouse.peer_id, "chase", _chased_for[mouse.peer_id])
		else:
			_chased_for.erase(mouse.peer_id)
	_chasing_for = _chasing_for + delta if chased else 0.0
	if chased:
		for cat in _cats():
			stats.add(cat.peer_id, "chase", delta)
			stats.longest(cat.peer_id, "chase", _chasing_for)


func _has_begun(id: int) -> bool:
	var c := characters.get_node_or_null(str(id)) as PlayerCharacter
	return c == null or c.start_wait <= 0.0


## The score table at the end of the match, with what only counts then.
func final_scores() -> Array:
	var mice := _mice()
	for mouse in mice:
		if mouse.health == Rules.Health.ESCAPED:
			stats.add(mouse.peer_id, "escape")
	for cat in _cats():
		stats.add(cat.peer_id, "kill", mice.filter(func(mouse: PlayerCharacter) -> bool: return mouse.health == Rules.Health.DEAD).size())
		stats.add(cat.peer_id, "generator left", maxi(objects.required_generators - objects.done_generators(), 0))
	return stats.results(characters.get_children())


func _check_end() -> void:
	if Network.is_chase():
		var down := not _mice().is_empty() and _mice().all(func(mouse: PlayerCharacter) -> bool:
			return mouse.health in [Rules.Health.DYING, Rules.Health.DEAD])
		if down or not Network.test_mode and (_had_mice and _mice().is_empty() or _had_cats and _cats().is_empty()):
			_finished = true
			chase_finished.emit(down)
		return
	if Network.test_mode or Network.tutorial or infection:
		return
	var mice := _mice()
	if _had_cats and _cats().is_empty():
		_finished = true
		match_finished.emit(0, 0, true)
		return
	if not _hook_deaths.is_empty():
		return # (one sees the last one die)
	if mice.is_empty() and not _had_mice or mice.any(func(mouse: PlayerCharacter) -> bool: return mouse.is_in_play()):
		return
	_finished = true
	var escaped := mice.filter(func(mouse: PlayerCharacter) -> bool: return mouse.health == Rules.Health.ESCAPED).size()
	match_finished.emit(escaped, mice.size() - escaped, false)


func _mice() -> Array[PlayerCharacter]:
	var mice: Array[PlayerCharacter] = []
	for node in characters.get_children():
		if (node as PlayerCharacter).role == Rules.Role.MOUSE:
			mice.append(node)
	return mice


func _cats() -> Array[PlayerCharacter]:
	var cats: Array[PlayerCharacter] = []
	for node in characters.get_children():
		if (node as PlayerCharacter).role == Rules.Role.CAT:
			cats.append(node)
	return cats


# --- Skill checks -------------------------------------------------------------------

func _skill_checks(delta: float) -> void:
	for id: int in _jobs.keys():
		var job: Dictionary = _jobs[id]
		if job["frame"] != _frame:
			_jobs.erase(id)
			_drop_check(id)
			continue
		if _pending.has(id) and _pending[id]["job"] != [job["kind"], job["target"]]:
			_drop_check(id) # (it went straight on to something else)
		if _pending.has(id):
			_pending[id]["left"] -= delta
			if _pending[id]["left"] <= 0.0:
				var result: int = _pending[id].get("bot", Result.FAIL)
				_pending.erase(id)
				_apply_result(id, result)
			continue
		if not _next_check.has(id):
			_next_check[id] = 2.5 if Network.tutorial else _struggle_gap(id) if job["kind"] == "struggle" \
				else randf_range(Rules.SKILL_CHECK_MIN_GAP, Rules.SKILL_CHECK_MAX_GAP)
		_next_check[id] -= delta
		if _next_check[id] <= 0.0:
			_next_check.erase(id)
			_check_counter += 1
			var what := [job["kind"], job["target"]]
			_pending[id] = {"id": _check_counter, "left": Rules.SKILL_CHECK_ANSWER_TIME, "job": what}
			var zone := _struggle_zone(id) if job["kind"] == "struggle" else 1.0
			var brain := _brain_of(id)
			if brain: # a bot on this peer: it answers after a human-like moment
				_pending[id] = {"id": _check_counter, "left": randf_range(0.4, 0.9), "bot": brain.skill_result(job["kind"], zone), "job": what}
				continue
			var kind := SkillCheckUI.Kind.RING if job["kind"] == "struggle" else randi_range(0, SkillCheckUI.Kind.size() - 1)
			_begin_skill_check.rpc_id(_player_of(id), id, _check_counter, kind, zone)


## On the hook: seconds until the next skill check, fewer and fewer ...
func _struggle_gap(id: int) -> float:
	var mouse := characters.get_node(str(id)) as PlayerCharacter
	var gap := lerpf(Rules.HOOK_CHECK_GAP[0], Rules.HOOK_CHECK_GAP[1], ease(mouse.hook_share(), 0.45))
	return lerpf(gap, Rules.HOOK_CHECK_GAP[2], mouse.hook_overtime()) * randf_range(0.85, 1.15)


## ... and how much there is to hit, less and less from late in the stage on.
func _struggle_zone(id: int) -> float:
	var mouse := characters.get_node(str(id)) as PlayerCharacter
	var zone := remap(maxf(mouse.hook_share(), Rules.HOOK_CHECK_SHRINKS), Rules.HOOK_CHECK_SHRINKS, 1.0, 1.0, Rules.HOOK_CHECK_ZONE[0])
	return lerpf(zone, Rules.HOOK_CHECK_ZONE[1], mouse.hook_overtime())


## The peer that answers the skill checks of character `id`.
func _player_of(id: int) -> int:
	return 1 if Network.test_mode else (characters.get_node(str(id)) as PlayerCharacter).home_peer()


## The job of `id` is done or was stopped: its skill check, if there is one, no longer counts
## and goes off the screen.
func _drop_check(id: int) -> void:
	if _pending.has(id) and not _pending[id].has("bot") and characters.has_node(str(id)):
		_drop_skill_check.rpc_id(_player_of(id), _pending[id]["id"])
	_pending.erase(id)


## The bot mind of a mouse played by a bot on this peer, or null.
func _brain_of(id: int) -> MouseBrain:
	var c := characters.get_node_or_null(str(id)) as PlayerCharacter
	if c == null:
		return null
	var input := c.get_node("Input") as PlayerInput
	return input.mouse_brain if input.is_ai() else null


@rpc("authority", "call_local", "reliable")
func _begin_skill_check(character_id: int, check_id: int, kind: int, zone: float) -> void:
	var answer := func(result: int) -> void: _skill_check_result.rpc_id(1, character_id, check_id, result)
	if character_id != Network.local_character_id():
		answer.call(Result.GOOD) # one nobody controls (dev test, a bot just waking up) passes
		return
	_shown_check = check_id
	skill_checks.start(Settings.skill_check_kind(), zone, answer) # the player's chosen minigame


@rpc("authority", "call_local", "reliable")
func _drop_skill_check(check_id: int) -> void:
	if check_id == _shown_check:
		skill_checks.drop()


@rpc("any_peer", "call_local", "reliable")
func _skill_check_result(character_id: int, check_id: int, result: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not Network.test_mode and sender != 0 and sender != character_id and sender != 1:
		return
	if not _pending.has(character_id) or _pending[character_id]["id"] != check_id:
		return # too late, or the job was given up
	_pending.erase(character_id)
	_apply_result(character_id, result)


func _apply_result(character_id: int, result: int) -> void:
	var job: Dictionary = _jobs.get(character_id, {})
	if job.is_empty():
		return
	skill_check_answered.emit(character_id, job["kind"], result)
	var c := characters.get_node_or_null(str(character_id)) as PlayerCharacter
	Network.log_line("skill check %s while %s: %s" % [c.display_name if c else str(character_id), job["kind"],
		Result.keys()[result].to_lower()])
	var amount := 0.0
	if result == Result.GREAT:
		amount = Rules.SKILL_CHECK_GREAT_BONUS
	elif result == Result.FAIL:
		amount = -Rules.SKILL_CHECK_FAIL_PENALTY
	match job["kind"]:
		"repair":
			objects.add_generator_progress(job["target"], amount)
			if result == Result.FAIL:
				var at: Vector2 = objects.generators[job["target"]]["center"]
				markers.report_loud_noise(at)
				SoundBoard.event_from(self, "skill_fail", at)
		"heal":
			var patient := characters.get_node_or_null(str(job["target"])) as PlayerCharacter
			if patient:
				if c == patient:
					_heal_self(c, amount, not job.has("by_hand"))
				else:
					_heal(patient, amount)
		"struggle":
			if c and c.health == Rules.Health.HOOKED:
				c.hold_on(result != Result.FAIL, result == Result.GREAT)
				if result == Result.GREAT:
					_next_check[character_id] = Rules.HOOK_GREAT_FREEZE + _struggle_gap(character_id)
