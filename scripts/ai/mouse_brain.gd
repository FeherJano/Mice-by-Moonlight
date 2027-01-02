class_name MouseBrain
extends RefCounted
## A mouse bot. Each frame it fills in its PlayerInput like a player would (move,
## run, crouch, Space, E, item) from what its mouse can know: the cat only when it
## sees it (it remembers where); its teammates' state and whereabouts (as if the
## team talked); the map's objects.
##
## When the cat is a threat it evades: it runs to the spot that keeps a pallet, a
## window or just distance between itself and the cat, drops pallets when the cat
## is right behind, vaults, and sometimes hides in a locker. Otherwise it picks the
## goal with the best score: repair, unhook, heal, open a gate, escape, the hatch,
## a chest, a medkit, helping a teammate in trouble (MouseHelp), or looking around.
## Once the cat has lost sight of it, it has more than one way to stay lost (_shake_off()): run on,
## walk and leave no scratch marks, or hide in a locker. Which one works on this cat it finds out
## (TrickBook). What it risks depends on how the match stands (MatchSense).
## What its perk, its item and the team's perks change about that is in BotHabits. Each bot has
## a nature of its own as well (_nature), so that they do not all do the same.

## How much it cares about each goal.
const WEIGHTS := {"repair": 1.1, "unhook": 1.5, "heal": 1.1, "gate": 1.5, "escape": 1.0, "chest": 0.6,
	"self_heal": 1.0, "distract": 0.35, "explore": 1.0}
## The cat counts as a threat closer than this (cells), when seen.
const THREAT_RANGE := 15.0
## Terror radius strength above which the mouse sneaks (walks, crouches).
const TERROR_TOLERANCE := 0.55
## How much a flee spot by a pallet or window is worth.
const LOOP_BONUS := 2.5
## Chance, per threat, of hiding in a nearby locker instead of running.
const WORTH_A_STOP := 0.12 ## So much better an item has to be (BotHabits.Habit.worth()).
const LOCKER_CHANCE := 0.15
const RUN_UP := 3.4 ## Cells straight at an opening for a fast vault (Rules.VAULT_RUN_UP, and a bit).
const FAKE_TIME := 0.13 ## Seconds it pretends to drop a pallet; then there is still time to do it.
const SHAKE_SHOWS := 7.0 ## Seconds out of the cat's sight after which it has shaken it off.
const COVER_TIME := 1.0 ## Looks for a better place to walk to this often.
const LOCKER_RANGE := 10.0 ## Cells to a locker worth running to.
const DISTANCE_SCALE := 45.0 ## Cells at which a goal is worth half as much.
## ... except these, worth crossing the map for.
const FAR_GOALS := {"unhook": 140.0, "heal": 70.0, "escape": 200.0, "gate": 120.0, "chest": 28.0, "take": 28.0}
const WHIM := 0.15 ## Its liking for one thing or another moves the scores this much at most,
const WHIM_TIME := 20.0 ## and changes after so many seconds.
const CROWD_RANGE := 14.0 ## Cells: from teammates this near it runs another way.
const DECIDE_TIME := 0.5
## A thinking mouse stays on its guard this long after it saw the cat this near (cells).
const CAUTIOUS_TIME := 7.0
const CAUTIOUS_RANGE := 16.0
const HIDDEN_LIMIT := 1.2
const DODGE_TIME := 0.3
const KEEP_BONUS := 1.25 ## The current goal's score is raised this much (no flip-flopping).
const CAMP_RANGE := 14.0 ## A cat seen this close to a hook is camping it.

## Seconds a plan may wait for the other bots' (ChaseMap.my_turn()).
const MOST_LATE := 0.08

## Who went for what: "unhook 3" / "heal 4" / "repair 2" -> {bot id: until when}.
## Others prefer something else: nobody else for a rescue, few on one generator.
static var claims := {}

var me: PlayerCharacter
var input: PlayerInput
## How good it is (a row of BotSkill.TRAITS).
var skill: Dictionary = BotSkill.traits(BotSkill.Level.HARD, Rules.Role.MOUSE):
	set(value):
		skill = value
		_reader.reaction = value["reaction"]
var follower := PathFollower.new()
## What it is doing, for the dev overlay.
var reason := ""

var _clock := 0.0
var _goal: Dictionary = {}
var _decide_left := 0.0
var _cat: PlayerCharacter
var _cat_at := Vector2.INF
var _cat_time := -INF
var _stain_after := 0.0 # when it looks for the cat's red stain again
var _threat_since := -INF
var _hide_roll := 1.0
var _hide_roll_until := 0.0
var _flee_spot := Vector2.INF
var _cat_attacked := false
var _evaded_at := -INF
var _startled_until := -INF # it has only just noticed the cat
var _dodge_until := -INF
var _dodge_way := Vector2.ZERO
var _flee_corner := -1 # the spot of the ChaseMap it runs to
var _flee_left := 0.0
var _reader := ChaseReader.new()
var _wiggle_left := 0.0
var _wiggle_side := 1.0
var _locker_time := 0.0
var _explore_spot := Vector2.INF
var _explore_left := 0.0
var sense: MatchSense
var _sense_left := 0.0
var _help := MouseHelp.new(self)
var _slam := false # it only goes into this locker to make a noise
var _book := TrickBook.new("mouse_")
var _brave_after := -INF
var _pallet_bet: Array = [] # how it plays this pallet: [which, how, since when, health, the cat shied]
var _past_pallets_until := -INF # it runs on and leaves the pallet standing
var _shake := "" # how it gets rid of a cat that has lost it
var _shake_since := -INF
var _cover := Vector2.INF # where it walks to, out of the cat's sight
var _cover_left := 0.0
var _stand_until := -INF # it hesitates
var _slip_until := -INF # it has the wrong key down
var _run_up: Dictionary = {} # the opening it runs at in a straight line: {"from", "center", "into", "until"}
var _seen_mice := {} # id -> clock when last seen
var _perk_habit: BotHabits.Habit
var _habit_of := -1 # the perk that is for
## What sets it apart: "nerve" (how near it lets the cat come), "loner" (how much it keeps away
## from the others when it runs), and a number for its whims.
var _nature := {"nerve": randf_range(0.85, 1.2), "loner": randf_range(0.8, 2.2), "whims": randi()}


func _init(character: PlayerCharacter, character_input: PlayerInput) -> void:
	me = character
	input = character_input


## A skill check result for this bot (MatchRules asks for bots on the server).
## On the hook it takes more care, but the smaller the `zone` to hit, the more it misses.
func skill_result(job: String, zone := 1.0) -> int:
	var roll := randf()
	if job == "struggle":
		return MatchRules.Result.FAIL if roll < lerpf(0.55, 0.04, zone) * (0.5 + 4.0 * skill["fumbles"]) else MatchRules.Result.GREAT if roll > 0.88 else MatchRules.Result.GOOD
	if roll < skill["great"]:
		return MatchRules.Result.GREAT
	return MatchRules.Result.FAIL if roll > 1.0 - skill["fumbles"] else MatchRules.Result.GOOD


func think(delta: float) -> void:
	_think(delta)
	for habit in _habits():
		habit.finish(self)


## Its perk's and its item's.
func _habits() -> Array[BotHabits.Habit]:
	if _habit_of != me.perk:
		_habit_of = me.perk
		_perk_habit = BotHabits.for_perk(me.perk)
	return [_perk_habit, BotHabits.for_item(me.item if me.item_charge > 0.0 else Rules.Item.NONE)]


func _think(delta: float) -> void:
	_clock += delta
	var scene := me.get_tree().current_scene
	var objects := scene.get_node_or_null("MatchObjects") as MatchObjects if scene else null
	var world := me.get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	input.direction = Vector2.ZERO
	input.interact = false
	input.use_item = false
	input.crouch = false
	input.run = true
	if objects == null or world == null or me.health in [Rules.Health.HOOKED, Rules.Health.DEAD, Rules.Health.ESCAPED]:
		reason = ""
		return
	if me.carried_by:
		_wiggle(delta)
		return
	_look(world)
	ChaseMap.of(world, objects).warm_up()
	_sense_left -= delta
	if sense == null or _sense_left <= 0.0:
		_sense_left = 0.5
		sense = MatchSense.of(me, objects)
		_book.learns = skill["learns"]
	_settle_shake()
	_settle_pallet()
	if me.locker_index >= 0:
		_hide(delta)
		return
	if me.posture == Rules.Posture.ACTION and me.action_name in ["drop pallet", "hide in locker", "leave locker", "jump in the hatch"]:
		return
	if me.health == Rules.Health.DYING:
		_crawl(delta, world)
		return
	if _blind_the_cat(delta, world):
		return
	if _help.is_brave(_goal) and _help.is_valid(_goal, objects):
		_threat_since = -INF
		_decide_left -= delta
		if _decide_left <= 0.0: # (is that still the best it can do?)
			_decide_left = DECIDE_TIME
			_choose_goal(world, objects)
		_pursue(delta, world, objects)
		return
	if _threatened() and not _braves_it(world, objects):
		if _threat_since == -INF:
			_threat_since = _clock
			_hide_roll = randf()
			_hide_roll_until = _clock + 6.0
		elif _clock > _hide_roll_until: # (a long flight has more than one chance to hide)
			_hide_roll = randf()
			_hide_roll_until = _clock + 6.0
		_evade(delta, world, objects)
		return
	_threat_since = -INF
	_flee_spot = Vector2.INF
	_run_up.clear()
	if _clock < _stand_until:
		reason = "hesitate"
		return
	if _help.is_brave(_goal):
		_pursue(delta, world, objects)
		return
	if _being_healed():
		reason = "being healed"
		return
	_decide_left -= delta
	if _decide_left <= 0.0 and (ChaseMap.my_turn() or _decide_left < -MOST_LATE) or _goal.is_empty() or not _goal_valid(objects):
		_decide_left = DECIDE_TIME
		_choose_goal(world, objects)
	_pursue(delta, world, objects)


# --- What it knows ----------------------------------------------------------------

func _mice() -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for node in me.get_parent().get_children():
		var c := node as PlayerCharacter
		if c and c != me and c.role == Rules.Role.MOUSE and not c.is_queued_for_deletion():
			list.append(c)
	return list


## A character whose position this peer really has (the server has every one; a
## client only those it was sent recently).
func _known(c: PlayerCharacter) -> bool:
	return me.multiplayer.is_server() or Time.get_ticks_msec() / 1000.0 - c.last_net_time < Rules.NET_STALE_TIME


func _look(world: WorldMap) -> void:
	for node in me.get_parent().get_children():
		var c := node as PlayerCharacter
		if c == null or c == me or not _known(c):
			continue
		if c.role == Rules.Role.CAT and c != _cat and _cat_seen_within(0.5) \
				and me.position.distance_to(c.position) > me.position.distance_to(_cat_at):
			continue # of several cats the nearest matters
		if c.ghost or not Sight.can_see(me, c, world):
			if c.role == Rules.Role.CAT and _clock >= _stain_after:
				_stain_after = _clock + 0.1
				if Auras.shows(me, c) or RedStain.visible_to(me, c, world): # round the corner: it must be right behind its light
					_cat = c
					_cat_at = c.position
					_cat_time = _clock
			continue
		if c.role == Rules.Role.CAT:
			_cat = c
			_cat_at = c.position
			_cat_time = _clock
			_reader.follow(c.position, _clock)
		else:
			_seen_mice[c.peer_id] = _clock


func _cat_seen_within(seconds: float) -> bool:
	return _clock - _cat_time <= seconds


func _cat_distance() -> float:
	return me.position.distance_to(_cat_at) / Rules.CELL_SIZE if _cat_at != Vector2.INF else INF


func _threatened() -> bool:
	if me.in_chase and _cat_seen_within(4.0):
		return true
	if _cat_seen_within(CAUTIOUS_TIME) and _cat_distance() < CAUTIOUS_RANGE \
			and not (_cat and _cat.is_carrying):
		return true # it can't have gone far: no strolling back into it
	if not _cat_seen_within(0.6):
		return false
	var distance := _cat_distance()
	if _cat and _cat.is_carrying:
		return distance < 3.0
	return distance < THREAT_RANGE / _nature["nerve"]


## With the cat near but busy with a teammate: is there something it can do about it, that is worth it?
func _braves_it(world: WorldMap, objects: MatchObjects) -> bool:
	if me.in_chase and _cat_seen_within(0.5) and (_cat == null or not _cat.is_carrying):
		return false
	if _clock >= _brave_after and _mice().any(func(c: PlayerCharacter) -> bool: return c.carried_by != null or c.in_chase):
		_brave_after = _clock + DECIDE_TIME
		_goal = {}
		_choose_goal(world, objects)
	return _help.is_brave(_goal)


## It runs from the cat (and does not hold still for anyone).
func is_fleeing() -> bool:
	return _threat_since > -INF


## A teammate is healing this mouse: stand still for it.
func _being_healed() -> bool:
	if me.is_being_healed():
		return true
	if me.health != Rules.Health.INJURED:
		return false
	for c in _mice():
		if c.action_name == "heal" and c.action_target == me.peer_id and c.position.distance_to(me.position) < 2.0 * Rules.CELL_SIZE:
			return true
	return false


# --- Under threat -----------------------------------------------------------------

## With a flashlight: shines at a cat that carries a teammate and looks this way, its light
## after the point as well as it can.
func _blind_the_cat(delta: float, world: WorldMap) -> bool:
	if me.item != Rules.Item.FLASHLIGHT or me.item_charge <= 0.0 or _cat == null or not _cat_seen_within(0.2) \
			or not _cat.is_carrying and _cat.action_name != "pick up":
		return false
	var far := _cat_distance()
	var reach: float = Rules.LIGHT_RANGE[me.item_quality]
	if far > reach + 8.0 or not Sight.can_see(me, _cat, world):
		return false
	reason = "blind the cat"
	if far > reach * 0.9 or not Flashlights.faces(_cat, me.position):
		if far > reach * 0.6:
			_go(_cat.position + _cat.facing * reach * 0.6 * Rules.CELL_SIZE, delta, world)
		return true
	input.use_item = true
	input.aim = me.position.direction_to(_cat.position)
	input.light_on = me.light_target
	input.light_at = input.light_at.lerp(me.light_spot, 1.0 - exp(-delta / (0.08 + skill["reaction"])))
	return true


func _evade(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	_goal = {}
	var cat_at := _cat_at
	_leaves_it(objects, cat_at)
	if _clock > _past_pallets_until and _try_pallet(objects, cat_at):
		return
	if _dodge(NavGrid.of(world)):
		return
	_flee_left -= delta
	if _clock - _evaded_at > 1.0:
		_startled_until = _clock + skill["reaction"] + (randf_range(0.2, 0.5) if randf() < skill["hesitates"] else 0.0)
	_evaded_at = _clock
	if _clock < _startled_until:
		return
	if _shake_off(delta, world, objects):
		return
	if _flee_spot == Vector2.INF or _flee_left <= 0.0 and (ChaseMap.my_turn() or _flee_left < -MOST_LATE):
		_flee_left = 0.12 + skill["reaction"]
		_flee_spot = _best_escape(world, objects)
	if _flee_spot != Vector2.INF and me.position.distance_to(_flee_spot) > 0.4 * Rules.CELL_SIZE:
		if not _runs_up(world, objects):
			_go(_flee_spot, delta, world)


## The cat does not see it (any more). It decides once how to stay out of its sight: running on
## gets it farthest but leaves scratch marks, walking leaves none, a locker hides it if nobody
## looks inside. True while it walks or hides.
func _shake_off(delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	var lost := _clock - _cat_time
	if _cat == null or lost < BotTuning.number("sneak_after") or _cat_distance() < 5.0:
		return false
	if _shake == "":
		var ways := ["walk"]
		if _hide_roll < LOCKER_CHANCE + 0.25 + (0.1 if me.health == Rules.Health.INJURED else 0.0) and _to_a_locker(0.0, world, objects):
			ways.append("locker")
		_shake = "run"
		if randf() < maxf(skill["cunning"], 0.25):
			_shake = _book.pick(_cat.peer_id, ways + ["run"])
			if _shake == TrickBook.PLAIN:
				_shake = "run"
		_shake_since = _clock
		_cover = Vector2.INF
	match _shake:
		"locker":
			if _to_a_locker(delta, world, objects):
				return true
			_shake = "walk" # (taken, or the cat is too near by now)
		"walk":
			_cover_left -= delta
			if _cover == Vector2.INF or _cover_left <= 0.0 or me.position.distance_to(_cover) < Rules.CELL_SIZE:
				_cover_left = COVER_TIME
				_cover = _place_out_of_sight(world)
			if _cover != Vector2.INF:
				_go(_cover, delta, world)
				input.run = false
				reason = "walk off"
				return true
	return false


## How it went: seen again soon, or not for a while.
func _settle_shake() -> void:
	if _shake == "" or _cat == null:
		return
	var seen := me.in_chase and _cat_seen_within(0.2) and _clock - _shake_since > 0.5
	if seen or _clock - _shake_since > SHAKE_SHOWS:
		_book.learn(_cat.peer_id, _shake, -1.0 if seen else 1.0)
		_shake = ""


## A place a few steps from here that the cat does not look into from where it was last seen, not
## the way it saw the mouse go, and not where the others are.
func _place_out_of_sight(world: WorldMap) -> Vector2:
	var nav := NavGrid.of(world)
	var away := _cat_at.direction_to(me.position)
	var best := Vector2.INF
	var best_score := -INF
	for k in 16:
		for far: float in [5.0, 9.0]:
			var way := Vector2.from_angle(TAU * k / 16.0)
			var spot := me.position + way * far * Rules.CELL_SIZE
			if not nav.is_open(NavGrid.cell_of(spot)) or spot.distance_to(_cat_at) < me.position.distance_to(_cat_at) * 0.7:
				continue
			var score := (0.0 if nav.clear_line(_cat_at, spot, 0.1) else 4.0) + (2.0 if nav.clear_line(me.position, spot) else 0.0) \
				+ way.dot(away) * 1.5 + absf(way.dot(away.orthogonal())) * 1.5 + far * 0.15 + randf()
			for other: Array in _crowd():
				score -= 2.0 * other[1] * maxf(other[0].dot(way), 0.0)
			if score > best_score:
				best_score = score
				best = spot
	return best


## On the way through a window (or over a dropped pallet) ahead: straight at it from far enough, if
## that costs less than a fast vault saves. True while it does that.
func _runs_up(world: WorldMap, objects: MatchObjects) -> bool:
	if not _run_up.is_empty():
		var center: Vector2 = _run_up["center"]
		var into: Vector2 = _run_up["into"]
		if _clock > _run_up["until"] or (me.position - center).dot(into) > -0.2 * Rules.CELL_SIZE or me.posture == Rules.Posture.VAULT:
			_run_up.clear()
			return false
		var from: Vector2 = _run_up["from"]
		if from != Vector2.INF and me.position.distance_to(from) > 0.45 * Rules.CELL_SIZE:
			input.direction = me.position.direction_to(from)
			return true
		_run_up["from"] = Vector2.INF
		input.direction = into
		if (center - me.position).dot(into) < 1.3 * Rules.CELL_SIZE and _clock >= _run_up.get("pressed", -INF) + 0.15:
			_run_up["pressed"] = _clock
			_press_vault()
		reason += ", running up"
		return true
	var nav := NavGrid.of(world)
	var next := Vector2.INF
	var gone := 0.0
	var at := me.position
	for point in follower.points():
		gone += at.distance_to(point) / Rules.CELL_SIZE
		at = point
		if gone > 9.0:
			break
		if nav.is_vault_point(point):
			next = point
			break
	if next == Vector2.INF or skill["cunning"] < 0.3 and randf() < 0.9:
		return false
	var openings: Array = objects.vaults + objects.pallets.filter(func(pallet: Dictionary) -> bool: return pallet["state"] == MatchObjects.PalletState.DOWN)
	for opening: Dictionary in openings:
		if opening["center"].distance_to(next) > 1.6 * Rules.CELL_SIZE:
			continue
		var into: Vector2 = opening["across"] * (-1.0 if (me.position - opening["center"]).dot(opening["across"]) > 0.0 else 1.0)
		var beside: float = (me.position - opening["center"]).dot(into.orthogonal()) / Rules.CELL_SIZE
		var deep: float = (opening["center"] - me.position).dot(into) / Rules.CELL_SIZE
		if deep < 1.0:
			return false
		var line: Vector2 = opening["center"] + into.orthogonal() * clampf(beside, -0.45, 0.45) * Rules.CELL_SIZE
		var start := line - into * maxf(RUN_UP, deep - absf(beside)) * Rules.CELL_SIZE
		if absf(beside) < 0.5 and deep >= RUN_UP:
			start = me.position
		var detour := (me.position.distance_to(start) + start.distance_to(line) - me.position.distance_to(line)) / Rules.CELL_SIZE
		if detour > BotTuning.number("vault_detour") or _cat_distance() < detour + 3.0 and detour > 0.3 \
				or not nav.clear_line(me.position, start, 0.3) or not nav.clear_line(start, line - into * 0.9 * Rules.CELL_SIZE, 0.3):
			return false
		_run_up = {"from": start, "center": line, "into": into, "until": _clock + 1.6}
		return _runs_up(world, objects)
	return false


## Space at an opening; now and then a bot that is not so good has the wrong key down with it.
func _press_vault() -> void:
	input.vault_presses += 1
	if randf() < skill["slips"]:
		_slip_until = _clock + 0.2


## The cat lunges: a step aside at the last moment, and it flies past (Rules.ATTACK_ARC).
func _dodge(nav: NavGrid) -> bool:
	if _cat and _cat.attacking and not _cat_attacked and _cat_seen_within(0.1) and _cat_distance() < BotTuning.number("dodge_range") and randf() < skill["dodges"]:
		var away := _cat_at.direction_to(me.position)
		var sides: Array = [away.orthogonal(), -away.orthogonal()].filter(func(side: Vector2) -> bool:
			return nav.clear_line(me.position, me.position + side * 3.0 * Rules.CELL_SIZE, 0.2))
		if not sides.is_empty() and _cat_distance() > 1.5:
			_dodge_way = (sides.pick_random() + away * 0.3).normalized()
			_dodge_until = _clock + DODGE_TIME
	_cat_attacked = _cat != null and _cat.attacking
	if _clock > _dodge_until:
		return false
	input.direction = _dodge_way
	reason = "dodge"
	return true


## Where the cat may be starting from now ([spot, seconds until there] each). Out of sight
## it can be anywhere it has had time to run to: the worst is what counts.
func _cat_starts(chase_map: ChaseMap) -> Array:
	var hidden := minf(_clock - _cat_time, HIDDEN_LIMIT)
	var seen_at := _cat_at
	if hidden < 0.1:
		seen_at += _reader.velocity * 0.08
	var recovering := _cat.recovering() * 0.7 if _cat else 0.0 # it has just swung: time to get away
	var starts := chase_map.starts(seen_at, Rules.Role.CAT)
	for start: Array in starts:
		start[1] = maxf(start[1] + recovering - hidden * 0.85, 0.0)
	return starts


## The way out on which the cat is furthest behind in the end, whatever it does (see
## ChaseMap.escape()). Round an obstacle that is a loop; when the cat comes round the other
## side it is the way back; and with something between the two it can be to stand and see
## which way the cat comes.
func _best_escape(world: WorldMap, objects: MatchObjects) -> Vector2:
	var chase_map := ChaseMap.of(world, objects)
	var mine := chase_map.starts(me.position, Rules.Role.MOUSE)
	var theirs := _cat_starts(chase_map)
	if mine.is_empty() or theirs.is_empty():
		return _pick_flee_spot(world, objects, _cat_at)
	var pallet := objects.pallet_near(me.position, MatchObjects.PalletState.UP)
	if pallet >= 0 and _clock > _past_pallets_until:
		var behind_it := chase_map.ambush(pallet, me.position, theirs, 1.3)
		if behind_it != Vector2.INF:
			reason = "wait behind the pallet"
			return behind_it
	var in_the_open := NavGrid.of(world).clear_line(_cat_at, me.position, 0.2)
	var plan := chase_map.escape(mine, theirs, 3.5, 12, [0.0] if in_the_open else [0.0, 0.35], _flee_corner, _crowd(), skill["cunning"] > 0.6)
	_flee_corner = plan[1]
	reason = "evade (%.1f)" % plan[0]
	if plan[3] > 0.0:
		reason = "wait and see"
		return me.position
	var first := chase_map.spots[plan[1]]
	if plan[2] >= 0 and me.position.distance_to(first) < 1.3 * Rules.CELL_SIZE:
		return chase_map.spots[plan[2]]
	return first


## The teammates close by, as [the way it goes (or where it stands), how much to keep off that way].
## Together they are one target, and what works for one of them leads the cat to all.
func _crowd() -> Array:
	var ways: Array = []
	for c in _mice():
		var far := me.position.distance_to(c.position) / Rules.CELL_SIZE
		if far > CROWD_RANGE or c.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED] or c.carried_by or not _known(c) or c.locker_index >= 0:
			continue
		var way := c.velocity.normalized() if c.velocity.length() > 2.0 * Rules.CELL_SIZE else me.position.direction_to(c.position)
		ways.append([way, _nature["loner"] * (1.0 - 0.5 * far / CROWD_RANGE)])
	# And away from what the cat had better not find: one on a hook, a generator half done.
	var lead: float = BotTuning.number("lead_away") * skill["helps"]
	var precious: Array = []
	for c in _mice():
		if c.health in [Rules.Health.HOOKED, Rules.Health.DYING] and c.carried_by == null:
			precious.append(c.position)
	var objects := me.get_tree().current_scene.get_node_or_null("MatchObjects") as MatchObjects
	for generator: Dictionary in objects.generators if objects else []:
		if not generator["done"] and generator["progress"] > 0.3:
			precious.append(generator["center"])
	for at: Vector2 in precious:
		var far := me.position.distance_to(at) / Rules.CELL_SIZE
		if far > 4.0 and far < 30.0:
			ways.append([me.position.direction_to(at), lead * (1.0 - far / 40.0)])
	return ways


## Drops the pallet it stands at when the cat is right behind, on the other side.
func _try_pallet(objects: MatchObjects, cat_at: Vector2) -> bool:
	var index := objects.pallet_near(me.position, MatchObjects.PalletState.UP)
	if index < 0 or not _cat_seen_within(0.5):
		return false
	var pallet: Dictionary = objects.pallets[index]
	var center: Vector2 = pallet["center"]
	var across: Vector2 = pallet["across"]
	var mine := (me.position - center).dot(across) / Rules.CELL_SIZE
	var theirs := (cat_at - center).dot(across) / Rules.CELL_SIZE
	# (So that it falls right on a cat that runs, and not for one that waits.)
	var from := 2.8 + maxf(_reader.velocity.dot(cat_at.direction_to(center)) / Rules.CELL_SIZE, 0.0) * Rules.PALLET_DROP_TIME
	if absf(mine) < 0.3 or cat_at.distance_to(center) / Rules.CELL_SIZE > from:
		return false
	if signf(mine) == signf(theirs) and absf(theirs) > 0.9:
		return false # the cat is on this side: dropping it would not stop it
	if _only_pretends(index, center):
		return true
	input.vault_presses += 1
	reason = "drop pallet"
	return true


## Against a cat that shies back from pallets: it steps up to it as if to drop it, and when the cat
## stops for that it runs on, with the pallet still there for later. A cat that comes on anyway gets
## it on the head. What this cat does it finds out (TrickBook).
func _only_pretends(index: int, center: Vector2) -> bool:
	if _pallet_bet.is_empty() or _pallet_bet[0] != index:
		var how := TrickBook.PLAIN
		if _cat and randf() < skill["cunning"]:
			how = _book.pick(_cat.peer_id, ["fake_drop"])
		_pallet_bet = [index, how, _clock, me.health, false]
	if _pallet_bet[1] == TrickBook.PLAIN or _clock - _pallet_bet[2] > FAKE_TIME:
		return false
	input.direction = me.position.direction_to(center)
	input.run = false
	reason = "pretend to drop the pallet"
	return true


## The cat stands or steps back before the pallet instead of coming: off, while it does.
func _leaves_it(objects: MatchObjects, cat_at: Vector2) -> void:
	if _cat == null or not _cat_seen_within(0.2) or _clock < _past_pallets_until:
		return
	var index := PalletGame.between(objects, me.position, cat_at, MatchObjects.PalletState.UP)
	if index < 0 or _pallet_bet.is_empty() or _pallet_bet[0] != index or _pallet_bet[1] == TrickBook.PLAIN or _pallet_bet[4]:
		return
	var coming := _reader.velocity.dot(cat_at.direction_to(me.position)) / Rules.CELL_SIZE
	if coming < 2.0 and cat_at.distance_to(me.position) > 3.0 * Rules.CELL_SIZE:
		_pallet_bet[4] = true
		_past_pallets_until = _clock + 1.5
		_flee_spot = Vector2.INF


func _settle_pallet() -> void:
	if _pallet_bet.is_empty() or _cat == null or _clock - _pallet_bet[2] < 3.0 and me.health == _pallet_bet[3]:
		return
	var brought := -1.0 if me.health != _pallet_bet[3] else 0.8 if _pallet_bet[4] else 0.0
	_book.learn(_cat.peer_id, _pallet_bet[1], brought)
	_pallet_bet.clear()


## To the nearest locker it can be in before the cat is there; false if there is none.
func _to_a_locker(delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	var best := -1
	var best_distance := LOCKER_RANGE * Rules.CELL_SIZE
	for i in objects.lockers.size():
		var locker: Dictionary = objects.lockers[i]
		var at := NavGrid.center_of(locker["cell"])
		var distance := me.position.distance_to(at)
		var time := distance / Rules.CELL_SIZE / Rules.MOUSE_RUN_SPEED + Rules.LOCKER_ENTER_TIME * 0.7
		if locker["occupant"] == 0 and distance < best_distance and MapGenerator.same_level(at, me.position) \
				and (_cat_at == Vector2.INF or at.distance_to(_cat_at) / Rules.CELL_SIZE / Rules.CAT_SPEED > time):
			best = i
			best_distance = distance
	if best < 0:
		return false
	if objects.locker_near(me.position) == best:
		input.run = randf() < skill["slips"] # (quietly, or by mistake with a bang)
		input.vault_presses += 1
		reason = "hide in locker"
		_locker_time = 0.0
		return true
	_go(_front_of(objects.lockers[best]), delta, world) # its door: the only way in
	reason = "to a locker"
	return true


## The best place to run to: by a pallet or window with it between the mouse and
## the cat, or just away, where the mouse gets before the cat.
func _pick_flee_spot(world: WorldMap, objects: MatchObjects, cat_at: Vector2) -> Vector2:
	var nav := NavGrid.of(world)
	var level: Rect2i = MapGenerator.level_at(NavGrid.cell_of(me.position))["area"]
	var away := (me.position - cat_at).normalized() if cat_at != Vector2.INF else Vector2.RIGHT
	var candidates: Array = [] # [spot, bonus]
	for pallet: Dictionary in objects.pallets:
		if pallet["state"] == MatchObjects.PalletState.BROKEN:
			continue
		var center: Vector2 = pallet["center"]
		var standing: bool = pallet["state"] == MatchObjects.PalletState.UP
		_add_loop_spots(candidates, center, pallet["across"], cat_at, LOOP_BONUS * (1.0 if standing else 0.7))
	for vault: Dictionary in objects.vaults:
		_add_loop_spots(candidates, vault["center"], vault["across"],
			cat_at, LOOP_BONUS * 0.8)
	for k in 12:
		var direction := Vector2.from_angle(TAU * k / 12.0)
		candidates.append([me.position + direction * 9.0 * Rules.CELL_SIZE, 0.0])

	var crowd := _crowd()
	var scored: Array = [] # [score, spot]
	for candidate: Array in candidates:
		var spot: Vector2 = candidate[0]
		var cell := NavGrid.cell_of(spot)
		if not nav.is_open(cell) or MapGenerator.level_at(cell)["area"] != level:
			continue
		var mine := me.position.distance_to(spot) / Rules.CELL_SIZE
		if mine > 24.0:
			continue
		var theirs := cat_at.distance_to(spot) / Rules.CELL_SIZE if cat_at != Vector2.INF else 30.0
		var score: float = (theirs - mine) + theirs * 0.2 + candidate[1] \
			+ 2.5 * (spot - me.position).normalized().dot(away) + 2.0 * _openness(nav, cell)
		if mine < 1.5:
			score -= 3.0 # already there: move on
		for other: Array in crowd:
			score -= 2.5 * other[1] * maxf(other[0].dot(me.position.direction_to(spot)), 0.0)
		scored.append([score, spot])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# The straight-line guesses for the best few, checked against real paths.
	var best := me.position + away * 6.0 * Rules.CELL_SIZE
	var best_score := -INF
	for entry: Array in scored.slice(0, 4):
		var spot: Vector2 = entry[1]
		var length := nav.way_length(me.position, spot, false)
		if length == INF:
			continue
		var straight := me.position.distance_to(spot) / Rules.CELL_SIZE
		var score: float = entry[0] - (length - straight) * 1.2
		if _flee_spot != Vector2.INF and spot.distance_to(_flee_spot) < 2.0 * Rules.CELL_SIZE:
			score += 1.0 # keep the plan
		if score > best_score:
			best_score = score
			best = spot
	reason = "evade"
	return best


## Spots on both sides of a pallet or window: the one away from the cat is worth
## `bonus` (the obstacle is between them); the cat's side is worth less.
func _add_loop_spots(candidates: Array, center: Vector2, across: Vector2, cat_at: Vector2, bonus: float) -> void:
	if center.distance_to(me.position) > 22.0 * Rules.CELL_SIZE:
		return
	var cat_side := signf((cat_at - center).dot(across)) if cat_at != Vector2.INF else 0.0
	for side in [-1.0, 1.0]:
		var spot: Vector2 = center + across * side * 1.6 * Rules.CELL_SIZE
		candidates.append([spot, bonus if side != cat_side else -2.0])


## Share of open cells in the 5 x 5 around `cell` (dead ends and corners are bad).
static func _openness(nav: NavGrid, cell: Vector2i) -> float:
	var open := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if nav.is_open(cell + Vector2i(dx, dy)):
				open += 1
	return open / 25.0


func _hide(delta: float) -> void:
	_locker_time += delta
	reason = "hiding"
	if _slam: # it was only for the noise: out again and away
		_slam = false
		_locker_time = -3.0
		input.run = true
		input.vault_presses += 1
		_goal = {}
		return
	var danger := _cat_seen_within(3.0) and _cat_distance() < 12.0
	var infection := me.get_tree().current_scene.get_node_or_null("Infection") as Infection
	var told := infection != null and infection.until_squeak > Rules.SQUEAK_EVERY - 1.0 # every cat has just heard it in here
	if told and not danger or _locker_time > 4.0 and not danger and me.terror < 0.5:
		input.run = false
		input.vault_presses += 1 # out again
		_locker_time = -3.0 # (the press takes a moment)


func _wiggle(delta: float) -> void:
	_wiggle_left -= delta
	if _wiggle_left <= 0.0:
		_wiggle_left = 0.15
		_wiggle_side = -_wiggle_side
	input.direction = Vector2(_wiggle_side, 0.0)
	reason = "wiggle"


## Dying: crawls away from the cat, or toward a teammate.
func _crawl(delta: float, world: WorldMap) -> void:
	reason = "crawl"
	if _cat_seen_within(5.0) and _cat_distance() < 12.0:
		var away := (me.position - _cat_at).normalized()
		_go(me.position + away * 6.0 * Rules.CELL_SIZE, delta, world)
		return
	if me.heal_progress < Rules.RECOVER_SHARE:
		reason = "recover"
		input.interact = true
		return
	var nearest: PlayerCharacter = null
	for c in _mice():
		if c.is_in_play() and c.health != Rules.Health.DYING and _known(c) \
				and (nearest == null or me.position.distance_to(c.position) < me.position.distance_to(nearest.position)):
			nearest = c
	if nearest and me.position.distance_to(nearest.position) > 2.0 * Rules.CELL_SIZE:
		_go(nearest.position, delta, world)


# --- Goals --------------------------------------------------------------------------

func _choose_goal(world: WorldMap, objects: MatchObjects) -> void:
	var nav := NavGrid.of(world)
	var options := _options(world, objects)
	var team := _team_habits()
	for option: Dictionary in options:
		var distance := me.position.distance_to(option["spot"]) / Rules.CELL_SIZE
		option["scale"] = FAR_GOALS.get(option["kind"], DISTANCE_SCALE)
		for habit in _habits():
			option["urgency"] *= habit.weigh(self, option)
		for habit in team:
			option["urgency"] *= habit.weigh_for_team(self, option)
		option["urgency"] *= sense.weigh(me, option, mouse(option["target"]) if option["kind"] in ["unhook", "heal"] else null)
		option["score"] = option["urgency"] * _whim(option["key"]) * WEIGHTS.get(option["kind"], 1.0) / (1.0 + distance / option["scale"])
		if not _goal.is_empty() and option["key"] == _goal["key"]:
			option["score"] *= KEEP_BONUS
		var others := _claimed_by_others(option["key"])
		if others > 0 and (option["kind"] in ["unhook", "heal"] or option["kind"] in MouseHelp.KINDS):
			option["score"] *= 0.3 # a teammate is on it
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	# The best few, with the real walking distance.
	var best: Dictionary = {}
	for option: Dictionary in options.slice(0, 3):
		var length := nav.way_length(me.position, option["spot"], false) \
			if me.position.distance_to(option["spot"]) > 2.0 * Rules.CELL_SIZE else 0.0
		if length == INF:
			continue
		var straight := me.position.distance_to(option["spot"]) / Rules.CELL_SIZE
		option["score"] *= (1.0 + straight / option["scale"]) / (1.0 + length / option["scale"])
		if best.is_empty() or option["score"] > best["score"]:
			best = option
	if best.is_empty():
		best = options[0] if not options.is_empty() else {}
	if best.get("key", "") != _goal.get("key", "") and randf() < skill["hesitates"]:
		_stand_until = _clock + randf_range(0.3, 0.8)
	_goal = best
	if not _goal.is_empty() and (_goal["kind"] in ["unhook", "heal", "repair", "chest", "take"] or _goal["kind"] in MouseHelp.KINDS):
		if not claims.has(_goal["key"]):
			claims[_goal["key"]] = {}
		claims[_goal["key"]][me.peer_id] = Time.get_ticks_msec() / 1000.0 + DECIDE_TIME * 3.0


## One for every perk in the team, its own too: teammates know them from the lobby.
func _team_habits() -> Array[BotHabits.Habit]:
	var perks := {me.perk: true}
	for c in _mice():
		if c.is_in_play():
			perks[c.perk] = true
	var list: Array[BotHabits.Habit] = []
	for perk: int in perks:
		list.append(BotHabits.for_perk(perk))
	return list


## Times how much it likes `key` just now.
func _whim(key: String) -> float:
	var roll := hash([_nature["whims"], key, int(_clock / WHIM_TIME)]) % 1000 / 999.0
	return 1.0 + WHIM * (2.0 * roll - 1.0)


func mouse(id: int) -> PlayerCharacter:
	return me.get_parent().get_node_or_null(str(id)) as PlayerCharacter


## Cells to where it is going.
func way_to_goal() -> float:
	return me.position.distance_to(_goal["spot"]) / Rules.CELL_SIZE if _goal.has("spot") else 0.0


## Seconds it will stand there and work.
func time_at_goal() -> float:
	match _goal.get("kind", ""):
		"repair":
			return _goal["left"]
		"heal":
			var patient := me.get_parent().get_node_or_null(str(_goal["target"])) as PlayerCharacter
			return Rules.HEAL_TIME * (1.0 - patient.heal_progress if patient else 1.0)
		"self_heal":
			return Rules.HEAL_TIME if _has_medkit() else Rules.HEAL_TIME / Rules.PERK_SELF_CARE
		"chest":
			return Rules.CHEST_TIME
	return 0.0


func repairs_left() -> bool:
	var objects := me.get_tree().current_scene.get_node_or_null("MatchObjects") as MatchObjects
	return objects != null and objects.done_generators() < objects.required_generators


## The other bots that are going for `key` right now.
func _claimers(key: String) -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	return claims.get(key, {}).keys().filter(func(id: int) -> bool: return id != me.peer_id and claims[key][id] > now)


func _claimed_by_others(key: String) -> int:
	return _claimers(key).size()


## Who repairs generator `index` or is on the way there.
func _crew(generator: Dictionary, index: int, mice: Array[PlayerCharacter]) -> Array:
	var coming := _claimers("repair %d" % index)
	return mice.filter(func(c: PlayerCharacter) -> bool:
		return c.is_in_play() and (c.peer_id in coming or c.action_name == "repair" and MatchObjects.near(generator, c.position)))


## Everything it could do now: {kind, key, spot (where to stand), urgency, ...}.
func _options(world: WorldMap, objects: MatchObjects) -> Array:
	var options: Array = []
	var mice := _mice()
	var hooked := mice.filter(func(c: PlayerCharacter) -> bool: return c.health == Rules.Health.HOOKED)
	var gate_open := objects.gates.any(func(gate: Dictionary) -> bool: return gate["open"])

	# Out: an open gate, the hatch for the last one.
	if gate_open:
		# Nobody is left behind whom it can still help; but not for its own life and nothing.
		var stay := mice.any(func(c: PlayerCharacter) -> bool:
			return sense.worth_staying(me, c, _cat_seen_within(8.0) and _cat_at.distance_to(c.position) / Rules.CELL_SIZE < CAMP_RANGE))
		for i in objects.gates.size():
			if objects.gates[i]["open"]:
				var cells: Array = objects.gates[i]["cells"]
				options.append({"kind": "escape", "key": "escape %d" % i, "urgency": 0.8 if stay else 6.0,
					"spot": NavGrid.center_of(cells[cells.size() / 2])})
	if objects.hatch_state == MatchObjects.HatchState.OPEN and mice.all(func(c: PlayerCharacter) -> bool: return not c.is_in_play()):
		options.append({"kind": "escape", "key": "hatch", "urgency": 8.0, "spot": NavGrid.center_of(objects.hatch_cell)})

	# Gates once powered.
	if objects.powered and not gate_open:
		for i in objects.gates.size():
			var switch: Vector2i = objects.gates[i]["switch"]
			options.append({"kind": "gate", "key": "gate %d" % i, "urgency": 3.0, "target": i,
				"spot": _spot_next_to([switch], world, me.position)})

	# Teammates: on hooks (always known), dying (aura), injured (when seen lately).
	for c in hooked if not Network.is_infection() else []: # (there it is a cat before anyone comes)
		var camped := _cat_seen_within(8.0) and _cat_at.distance_to(c.position) / Rules.CELL_SIZE < CAMP_RANGE
		var urgency := 2.4 + (1.2 if c.hook_stage == 2 else 0.0)
		if camped:
			urgency *= 0.8 if MatchSense.seconds_to_spare(me, c) < MatchSense.NOW_OR_NEVER else 0.35
		options.append({"kind": "unhook", "key": "unhook %d" % c.peer_id, "urgency": urgency, "target": c.peer_id,
			"spot": c.position})
	for c in mice:
		if c.carried_by or c.in_chase or not c.is_in_play() or not _known(c):
			continue
		var dying := c.health == Rules.Health.DYING
		if not dying and c.health != Rules.Health.INJURED:
			continue
		if dying and _cat_seen_within(6.0) and _cat_at.distance_to(c.position) / Rules.CELL_SIZE < 10.0:
			continue # the cat is still standing over it
		options.append({"kind": "heal", "key": "heal %d" % c.peer_id, "urgency": 2.0 + c.heal_progress if dying else 0.7,
			"target": c.peer_id, "spot": c.position})

	# Generators.
	if objects.done_generators() < objects.required_generators:
		for i in objects.generators.size():
			var generator: Dictionary = objects.generators[i]
			if generator["done"]:
				continue
			var center: Vector2 = generator["center"]
			var urgency: float = 1.0 + generator["progress"] * 0.8 + (0.2 if generator["regressing"] else 0.0)
			var crew := _crew(generator, i, mice)
			var speed := MatchRules.crew_speed(crew + [me])
			urgency *= speed - (MatchRules.crew_speed(crew) if not crew.is_empty() else 0.0) # what it adds there
			if _cat_seen_within(10.0) and _cat_at.distance_to(center) / Rules.CELL_SIZE < 12.0:
				urgency *= 0.3
			var spot := _generator_spot(objects, i, mice)
			if spot == Vector2.INF:
				continue # every side it can be repaired from is taken
			options.append({"kind": "repair", "key": "repair %d" % i, "urgency": urgency, "target": i, "spot": spot,
				"crew": crew, "left": (1.0 - generator["progress"]) * Rules.GENERATOR_TIME / speed})

	# Its own state and things.
	for habit in _habits():
		options.append_array(habit.options(self, world, objects))
	var lying := _ground_items()
	for id: int in lying.items if lying else {}:
		var better := _gain_from(lying.items[id])
		if better > WORTH_A_STOP and MapGenerator.same_level(me.position, lying.items[id]["at"]):
			options.append({"kind": "take", "key": "take %d" % id, "urgency": better * 2.5 * pow(0.4, _claimed_by_others("take %d" % id)), "target": id,
				"spot": _item_spot(lying.items[id], objects)})
	var hope := BotHabits.worth_of_a_chest(self) - _item_worth(me.item, me.item_charge)
	for i in objects.chests.size():
		if not objects.chests[i]["opened"] and hope > WORTH_A_STOP:
			options.append({"kind": "chest", "key": "chest %d" % i, "urgency": hope * 4.5 * pow(0.4, _claimed_by_others("chest %d" % i)),
				"target": i, "spot": _front_of(objects.chests[i])})

	# Draw the cat off a teammate: go where the chase is (the teammate being chased
	# or carried), or where the cat was last seen.
	var in_trouble: PlayerCharacter = null
	for c in mice if not Network.is_infection() else []: # (there everyone looks after itself)
		if (c.in_chase or c.carried_by != null) and _known(c) \
				and (in_trouble == null or me.position.distance_to(c.position) < me.position.distance_to(in_trouble.position)):
			in_trouble = c
	if in_trouble:
		var urgency := 1.6 if in_trouble.health != Rules.Health.HEALTHY or in_trouble.carried_by else 0.5
		options.append({"kind": "distract", "key": "distract", "urgency": urgency, "spot": in_trouble.position})

	if not Network.is_infection():
		options.append_array(_help.options(mice, world, objects))
	_explore_left -= DECIDE_TIME
	if _explore_spot == Vector2.INF or _explore_left <= 0.0 or me.position.distance_to(_explore_spot) < 3.0 * Rules.CELL_SIZE:
		_explore_left = 12.0
		_explore_spot = _quiet_spot(world)
	options.append({"kind": "explore", "key": "explore", "urgency": 0.12, "spot": _explore_spot})
	return options


## The nearest side of generator `index` one can repair from that no teammate
## holds; Vector2.INF if none.
func _generator_spot(objects: MatchObjects, index: int, mice: Array[PlayerCharacter]) -> Vector2:
	var taken: Array = []
	for c in mice:
		if c.action_name == "repair":
			taken.append(c.position)
	var side := objects.nearest_generator_side(index, me.position, taken)
	return objects.generator_spot(index, side) if side != Vector2i.ZERO else Vector2.INF


func _item_worth(item: int, charge: float) -> float:
	return BotHabits.for_item(item).worth(self) * minf(charge * 1.5, 1.0)


## How much better off it is with `entry` (GroundItems.items) than with what it has.
func _gain_from(entry: Dictionary) -> float:
	return _item_worth(entry["item"], entry["charge"]) - _item_worth(me.item, me.item_charge)


func _has_medkit() -> bool:
	return me.item == Rules.Item.MEDKIT and me.item_charge > 0.0


## With a medkit, or by hand (Perks.Perk.SELF_CARE) where the key means nothing else.
func _can_heal_itself() -> bool:
	if _has_medkit() or me.perk != Perks.Perk.SELF_CARE:
		return _has_medkit()
	var rules := me.get_tree().current_scene.get_node_or_null("MatchRules") as MatchRules
	return rules != null and rules._interact_use(me).get("do", "") == "heal itself"


func _ground_items() -> GroundItems:
	return me.get_tree().current_scene.get_node_or_null("GroundItems") as GroundItems


## Where to stand to take `entry` (GroundItems.items).
static func _item_spot(entry: Dictionary, objects: MatchObjects) -> Vector2:
	for chest: Dictionary in objects.chests if entry["on_chest"] else []:
		if chest["center"] == entry["at"]:
			return _front_of(chest)
	return entry["at"]


func _goal_valid(objects: MatchObjects) -> bool:
	match _goal.get("kind", ""):
		"repair":
			return not objects.generators[_goal["target"]]["done"]
		"gate":
			return not objects.gates[_goal["target"]]["open"]
		"chest":
			return not objects.chests[_goal["target"]]["opened"]
		"take":
			return _ground_items().items.has(_goal["target"]) and _gain_from(_ground_items().items[_goal["target"]]) > WORTH_A_STOP
		"self_heal":
			return me.health == Rules.Health.INJURED and (_can_heal_itself() or way_to_goal() > 0.5)
		"unhook", "heal":
			var c := me.get_parent().get_node_or_null(str(_goal["target"])) as PlayerCharacter
			if c == null:
				return false
			return c.health == Rules.Health.HOOKED if _goal["kind"] == "unhook" \
				else c.health in [Rules.Health.INJURED, Rules.Health.DYING] and c.carried_by == null
		"flash", "pallet save", "block", "shield", "noise", "shadow":
			return _help.is_valid(_goal, objects)
	return true


func _pursue(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	if _goal.is_empty():
		return
	var kind: String = _goal["kind"]
	reason = "%s (%s)" % [kind, _goal["key"]]
	if kind in MouseHelp.KINDS:
		_help.pursue(_goal, delta, world, objects)
		return
	var sneaking: bool = me.terror > TERROR_TOLERANCE and not _cat_seen_within(2.0)
	if kind == "unhook" and mouse(_goal["target"]) and MatchSense.seconds_to_spare(me, mouse(_goal["target"])) < MatchSense.NOW_OR_NEVER * 0.5:
		sneaking = false # (no time for that)
	match kind:
		"repair":
			if MatchObjects.near(objects.generators[_goal["target"]], me.position):
				if sneaking and me.terror > TERROR_TOLERANCE + 0.25:
					if _hide_roll < LOCKER_CHANCE + 0.25 and _to_a_locker(delta, world, objects):
						return
					_sneak_away(delta, world) # too close for comfort
					return
				input.interact = true
				return
		"gate":
			if MatchObjects.in_reach(me.position, [objects.gates[_goal["target"]]["switch"]]):
				input.interact = true
				return
		"chest":
			if objects.chest_near(me.position) == _goal["target"]:
				input.interact = true
				return
		"take":
			if me.position.distance_to(_goal["spot"]) < 0.6 * Rules.CELL_SIZE:
				input.interact = fmod(_clock, 0.2) < 0.1 # (it takes a new press)
				return
		"unhook", "heal":
			var c := me.get_parent().get_node_or_null(str(_goal["target"])) as PlayerCharacter
			if c:
				_goal["spot"] = c.position
				if me.position.distance_to(c.position) <= MatchRules._pick_up_reach() * 0.9:
					input.interact = true
					return
		"self_heal":
			if _can_heal_itself():
				input.use_item = _has_medkit()
				input.interact = not input.use_item
				return
		"escape":
			if _goal["key"] == "hatch" and objects.hatch_near(me.position):
				input.vault_presses += 1
				return
		"distract":
			if me.position.distance_to(_goal["spot"]) < 3.0 * Rules.CELL_SIZE:
				_goal = {} # nobody there any more
				return
	_go(_goal["spot"], delta, world)
	input.run = not sneaking or kind in ["escape", "distract"]
	input.crouch = sneaking and me.terror > 0.8 and kind not in ["escape", "distract"]


## Sneaks (crouched) away from where the cat was last seen or heard.
func _sneak_away(delta: float, world: WorldMap) -> void:
	var from := _cat_at if _cat_at != Vector2.INF else me.position + Vector2.RIGHT
	_go(me.position + (me.position - from).normalized() * 6.0 * Rules.CELL_SIZE, delta, world)
	input.run = false
	input.crouch = true
	reason = "sneak away"


func _go(spot: Vector2, delta: float, world: WorldMap) -> void:
	var steer := follower.steer(me, spot, delta, world)
	input.direction = steer[0]
	if steer[1]:
		_press_vault()
	if _clock < _slip_until:
		input.run = false


## Where to stand to use something covering `cells`: the open neighbour cell
## nearest to `from`.
## Where one stands in front of a locker or a chest (used from the front only).
static func _front_of(thing: Dictionary) -> Vector2:
	return MatchObjects.front_spot(thing)


func _spot_next_to(cells: Array, world: WorldMap, from: Vector2) -> Vector2:
	var nav := NavGrid.of(world)
	var best := NavGrid.center_of(cells[0])
	var best_distance := INF
	for cell: Vector2i in cells:
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + direction
			if cells.has(next) or not nav.is_open(next):
				continue
			var at := NavGrid.center_of(next)
			var distance := from.distance_to(at)
			if distance < best_distance:
				best_distance = distance
				best = at
	return best


## Somewhere to look around: the best of a few places by chance, away from where it knows the cat
## to be and not where a teammate is.
func _quiet_spot(world: WorldMap) -> Vector2:
	var best := me.position
	var best_score := -INF
	for k in 6:
		var spot := _random_spot(world)
		var score := randf() * 15.0 - me.position.distance_to(spot) / Rules.CELL_SIZE * 0.15
		if _cat_seen_within(30.0):
			score += minf(spot.distance_to(_cat_at) / Rules.CELL_SIZE, 80.0) * 0.4
		for c in _mice():
			if c.is_in_play() and _known(c):
				score -= maxf(25.0 - spot.distance_to(c.position) / Rules.CELL_SIZE, 0.0) * 0.6 * _nature["loner"]
		if score > best_score:
			best_score = score
			best = spot
	return best


## A free place a few steps from here.
func _spot_aside(world: WorldMap) -> Vector2:
	var nav := NavGrid.of(world)
	for k in 8:
		var spot := me.position + Vector2.from_angle(TAU * k / 8.0) * 4.0 * Rules.CELL_SIZE
		if nav.is_open(NavGrid.cell_of(spot)) and nav.clear_line(me.position, spot, 0.2):
			return spot
	return me.position


func _random_spot(world: WorldMap) -> Vector2:
	var nav := NavGrid.of(world)
	var ground := MapGenerator.ground_size
	for attempt in 30:
		var cell := Vector2i(randi_range(2, ground.x - 3), randi_range(2, ground.y - 3))
		if nav.is_open(cell) and me.position.distance_to(NavGrid.center_of(cell)) > 15.0 * Rules.CELL_SIZE:
			return NavGrid.center_of(cell)
	return me.position
