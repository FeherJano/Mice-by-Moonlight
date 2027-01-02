class_name CatBrain
extends RefCounted
## The cat bot. Each frame it fills in its PlayerInput like a player would (move,
## aim, attack, lunge, Space), from what a cat can know: mice it sees in its view
## cone (and its short all-round sight), loud noises (fast vaults, pallets, failed
## skill checks, rushing into a locker), crows, scratch marks and blood, which
## generators are done (the HUD), and the hum of generators being repaired
## nearby. It does not know where unseen mice are (but for the level that cheats, BotSkill).
##
## It patrols generators (and the exit gates once powered), goes after noises,
## crows and fresh scratch marks, chases what it sees (aiming its swing and lunge
## ahead of the mouse, breaking dropped pallets, sometimes waiting out a mouse at
## a standing pallet), kicks half repaired generators close by, follows the tracks of a mouse it
## lost, checks lockers, picks
## up downed mice and hooks them on the nearest hook by path.
##
## In a chase it has tricks (_tricks_here()): it turns back, comes round the other way, hides its red
## stain by looking elsewhere while it runs, has pallets dropped on nobody. What each of them brings against
## each mouse it writes down (TrickBook), and plays what works. Whom it chases and for how long, and
## whether a kick is worth the time, it weighs by what each brings in a second (CatPlan).

## Gives up a chase without a hit after this long (seconds).
const GIVE_UP := 30.0
## Lunges from this far (cells, centre to centre).
const LUNGE_FROM := 3.6
## Chance of checking the lockers where a mouse vanished.
const LOCKER_CHECK := 0.5
## Follows a loud noise or crows this far away (cells).
const NOISE_RANGE := 70.0
## Goes this far (cells) to kick a generator with enough done to be worth it.
const KICK_RANGE := 14.0
const KICK_FROM := 0.04 ## The least progress worth a kick.
const HEAR_GENERATORS := 32.0 ## Cells: a generator being repaired is heard this far.
const CAMP_RANGE := 9.0 ## Cells from the hook the camper waits at.
const MAX_SEARCH := 30.0 ## Seconds of following one trail at most.
const TRACK_AGE := 5.0 ## Tracks younger than this (seconds) are worth following.
const TRICK_SHOWS := 2.5 ## Seconds after which one sees what a trick has brought.
const TRICK_PALLET := 0.9 ## A pallet dropped on nobody.
const PALLET_AGAIN := 4.0 ## Seconds.
const ROUND_DETOUR := 9.0 ## Cells it goes farther at most, not to walk under a pallet.
const TRICK_HIT := 1.5 ## What a hit is worth then, in seconds.
const TRICK_RANGE := 16.0 ## Cells.
const ALONE_TIME := 8.0 ## Seconds it leaves a mouse alone that it gave up on, unless it comes near.

var me: PlayerCharacter
var input: PlayerInput
var keeps_at_it := false ## There is nothing else to do: it never gives up a chase.
## How good it is (a row of BotSkill.TRAITS).
var skill: Dictionary = BotSkill.traits(BotSkill.Level.HARD, Rules.Role.CAT):
	set(value):
		skill = value
		_reader.reaction = value["reaction"]
var follower := PathFollower.new(true)
## What it is doing, for the dev overlay.
var reason := ""

var _clock := 0.0
var _climbs := false # its path has it vault or break something here
var _target: PlayerCharacter # the mouse being chased
var _target_at := Vector2.INF # where it was last seen
var _target_seen := -INF
var _target_velocity := Vector2.ZERO
var _target_last := Vector2.INF
var _chase_start := -INF
var _reader := ChaseReader.new()
var _press_until := 0.0 # holds the button until then, whatever it thinks (the lunge is starting)
var _aim_error := 0.0 # radians its next swing goes wide
var _spoiled := 0.0 # its next blow: so many cells too far off, or (below 0) so many seconds late
var _reach_since := INF # since when it could strike
var _stand_until := -INF # it hesitates
var _baited_pallet := -1 # the last pallet it played a trick at
var _baited_until := -INF # not at that one again before
var _down_plan := [-1, false, -INF] # a dropped pallet in its way: [which, goes round it, until when]
var _plan_spot := Vector2.INF # where it runs to catch the mouse
var _plan_until := -INF
var _plan_name := ""
var _book := TrickBook.new("cat_")
var _plan := CatPlan.new(self)
var _since_hit := -INF # the chase began, or the last hit in it
var _target_health := Rules.Health.HEALTHY
var _lunging_at: PlayerCharacter
var _leaving_until := -INF # it has dropped a chase: no looking at the tracks of that one
var _weighed := -INF
var _places: Array = [] # where somebody may stand hidden who was at a generator a moment ago
var _place_until := -INF
var _trust := 1.0 # in noises: less after every one where nobody was
var _trick := "" # what it plays just now
var _trick_way: Array = [] # [spot, until when] each
var _trick_look := Vector2.INF # where it looks meanwhile, so that its red stain falls there
var _next_trick := -INF
var _bet: Array = [] # what it waits to see the result of: [trick, mouse, its health then, seconds behind it then, clock]
var _left_alone := {} # mouse id -> until when it does not chase it
var _sense: MatchSense
var _sense_until := -INF
var _guarded: PlayerCharacter # the mouse on the ground whose friends it drives off first
var _guard_until := -INF
var _hunch := false # it has lost a mouse and has one more idea where it is
var _blocked_for := 0.0 # seconds somebody has stood in its way with a mouse on its shoulder
var _search_point := Vector2.INF
var _search_until := -INF
var _search_stood := 0.0 # seconds it has not got any further
var _search_limit := -INF
var _noise_point := Vector2.INF
var _repairs := {} # generator index -> clock when it was heard being repaired
var _patrol_spot := Vector2.INF
var _patrol_until := -INF
var _visited := {} # generator index -> clock of the last visit
var _progress := {} # generator index -> last known progress
var _hooked_at := {} # mouse id -> [hook position, clock]
var _tunnel: PlayerCharacter # the camper's next victim: the mouse just unhooked
var _lockers_to_check: Array = [] # locker indices
var _sweep := 0.0
var _blind_way := Vector2.ZERO
var _noise_done := {} # noise key -> true, noises already checked
var _habit: BotHabits.Habit # what its perk changes
var _habit_of := -1


func _init(character: PlayerCharacter, character_input: PlayerInput) -> void:
	me = character
	input = character_input


## Its number `value` for `what` ("give up", "respect", "kick range", "locker check"), as its perk
## has it (BotHabits).
func _tuned(what: String, value: float) -> float:
	return _perk_habit().tune(what, value)


func _perk_habit() -> BotHabits.Habit:
	if _habit_of != me.perk:
		_habit_of = me.perk
		_habit = BotHabits.for_perk(me.perk)
	return _habit


func think(delta: float) -> void:
	_climbs = false
	var presses := input.vault_presses
	_decide(delta)
	if me.is_carrying and me.dazzle > 0.3 and skill["cunning"] > 0.0 and input.vault_presses == presses:
		_look_away_from_light(skill["cunning"])
	if _climbs and not input.direction.is_zero_approx():
		input.aim = input.direction # (a pallet has to be looked at to break it)


## Someone shines in its eyes: it turns its head, the more cunning the further.
func _look_away_from_light(cunning: float) -> void:
	for c in _mice():
		if c.light_target == me.peer_id and _known(c):
			input.aim = c.position.direction_to(me.position).rotated((1.0 - cunning) * PI * 0.75)
			return


func _decide(delta: float) -> void:
	_clock += delta
	var scene := me.get_tree().current_scene
	var objects := scene.get_node_or_null("MatchObjects") as MatchObjects if scene else null
	var world := me.get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	input.direction = Vector2.ZERO
	input.attack_held = false
	input.run = true
	if objects == null or world == null:
		return
	if me.blind: # it stumbles on the way it was going
		reason = "blinded"
		input.direction = _blind_way
		return
	if me.velocity.length() > 1.0:
		_blind_way = me.velocity.normalized()
	if me.posture in [Rules.Posture.STUNNED, Rules.Posture.VAULT, Rules.Posture.ACTION]:
		return
	_remember(world, objects)
	ChaseMap.of(world, objects).warm_up()
	_settle_bet(NavGrid.of(world))
	if _sense == null or _clock > _sense_until:
		_sense_until = _clock + 0.5
		_sense = MatchSense.of(me, objects)
		_book.learns = skill["learns"]
	if me.carrying:
		_carry(delta, world, objects)
		return
	var dying := _dying_mouse_in_view(world)
	if dying and not _drive_off(dying, delta, world, objects):
		_end_chase()
		_search_point = Vector2.INF
		_go_pick_up(dying, delta, world)
		return
	if dying:
		return
	var seen := _visible_mice(world)
	if _target not in seen and _run_blind(delta, world):
		return
	var target := _pick_target(seen, objects)
	if target and _kick_first(target, delta, world, objects):
		return
	if target:
		_search_point = Vector2.INF
		_places.clear()
		_chase(target, delta, world, objects)
		return
	if _target and _search_point == Vector2.INF:
		_start_search(_where_it_went(NavGrid.of(world)), 5.0)
		_hunch = randf() < skill["cunning"]
	if _search_point != Vector2.INF and _clock < _search_until:
		_search(delta, world, objects)
		return
	_end_chase()
	_search_point = Vector2.INF
	if not _lockers_to_check.is_empty():
		_check_lockers(delta, world, objects)
		return
	if _camp(delta, world, objects):
		return
	if _look_behind_things(delta, world):
		return
	var lead := _visible_track() if _clock > _leaving_until else Vector2.INF
	if lead != Vector2.INF:
		_start_search(lead, 5.0)
		_search(delta, world, objects)
		return
	if _follow_noise(delta, world):
		return
	if _kick(delta, world, objects):
		return
	if _heard_repair(delta, world, objects):
		return
	if _perk_habit().idle(self, delta, world, objects):
		return
	if objects.hatch_state == MatchObjects.HatchState.OPEN and objects.hatch_cell.x >= 0:
		_close_hatch(delta, world, objects)
		return
	_patrol(delta, world, objects)


# --- What it knows ----------------------------------------------------------------

func _mice() -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for node in me.get_parent().get_children():
		var c := node as PlayerCharacter
		if c and c.role == Rules.Role.MOUSE and not c.is_queued_for_deletion():
			list.append(c)
	return list


func _known(c: PlayerCharacter) -> bool:
	return me.multiplayer.is_server() or Time.get_ticks_msec() / 1000.0 - c.last_net_time < Rules.NET_STALE_TIME


func _visible_mice(world: WorldMap) -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for c in _mice():
		if _known(c) and c.is_in_play() and not c.ghost and (skill["knows_all"] or Sight.can_see(me, c, world, input.aim)):
			list.append(c)
	return list


## Generators: which are done (the HUD and their aura say so), and the progress of
## those heard humming nearby or seen.
func _remember(_world: WorldMap, objects: MatchObjects) -> void:
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		var center: Vector2 = generator["center"]
		if me.position.distance_to(center) / Rules.CELL_SIZE < HEAR_GENERATORS:
			if generator["progress"] > _progress.get(i, 0.0) + 0.0005 and not generator["done"]:
				_repairs[i] = _clock # it hums: someone is on it
			_progress[i] = generator["progress"]
			if me.position.distance_to(center) / Rules.CELL_SIZE < 8.0:
				_visited[i] = _clock
	# Hooked mice: where (for camping), and who just came off (for tunnelling).
	for c in _mice():
		if c.health == Rules.Health.HOOKED:
			if not _hooked_at.has(c.peer_id):
				_hooked_at[c.peer_id] = [c.position, _clock]
		elif _hooked_at.has(c.peer_id):
			_hooked_at.erase(c.peer_id)
			if c.is_in_play() and c.hook_count >= 2 and _sense and (_sense.alive <= 2 or _sense.powered):
				_tunnel = c # one more hook, and there is little else to do: after it


func _pick_target(seen: Array[PlayerCharacter], objects: MatchObjects) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_score := -INF
	for c in seen:
		if c.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED] or c.carried_by:
			continue
		var distance := me.position.distance_to(c.position) / Rules.CELL_SIZE
		if c.locker_index >= 0: # (only one that knows all sees it in there)
			if distance < 12.0 and c.locker_index not in _lockers_to_check:
				_lockers_to_check = [c.locker_index]
			continue
		if _clock < _left_alone.get(c.peer_id, -INF) and distance > 6.0:
			continue
		var score := _plan.rate(c, objects, _clock - _since_hit if c == _target else 0.0)
		if c == _target:
			score *= CatPlan.SWITCH # stay on the one being chased
		if c == _tunnel:
			score *= 2.0
		if score > best_score:
			best_score = score
			best = c
	return best


func _dying_mouse_in_view(world: WorldMap) -> PlayerCharacter:
	for c in _mice():
		if c.health == Rules.Health.DYING and c.carried_by == null and _known(c) \
				and not c.ghost and (Sight.can_see(me, c, world, input.aim) or me.position.distance_to(c.position) < 6.0 * Rules.CELL_SIZE):
			return c
	return null


# --- Chase ------------------------------------------------------------------------

func _chase(target: PlayerCharacter, delta: float, world: WorldMap, objects: MatchObjects) -> void:
	if target != _target:
		_target = target
		_chase_start = _clock
		_target_last = target.position
		_target_velocity = Vector2.ZERO
		_drop_trick()
		_hesitate()
		_since_hit = _clock
		_target_health = target.health
		_trust = minf(_trust + 0.4, 1.0) # (there was somebody where it looked)
	if target.health > _target_health: # (got it)
		_plan.hit_after(target, _clock - _since_hit, true)
		_since_hit = _clock
	_target_health = target.health
	_target_velocity = _target_velocity.lerp((target.position - _target_last) / maxf(delta, 0.001), 0.3)
	_target_last = target.position
	_target_at = target.position
	_target_seen = _clock
	_lockers_to_check.clear()
	if target != _tunnel and not keeps_at_it and _clock > _weighed + 0.5:
		_weighed = _clock
		if _clock - _since_hit > _tuned("give up", GIVE_UP) * _sense.patience(target) * 1.3 \
				or _plan.should_drop(target, (_clock - _since_hit) * 30.0 / _tuned("give up", GIVE_UP), objects, _visible_mice(world)):
			reason = "give up the chase"
			_plan.hit_after(target, _clock - _since_hit, false)
			_left_alone[target.peer_id] = _clock + ALONE_TIME
			_leaving_until = _clock + ALONE_TIME
			_end_chase()
			_patrol_until = -INF
			if not _heard_repair(delta, world, objects):
				_patrol(delta, world, objects)
			return
	var distance := me.position.distance_to(target.position) / Rules.CELL_SIZE
	# Aim a little ahead of a mouse running across the view.
	var lead := target.position + _target_velocity * Rules.ATTACK_WINDUP
	var to_target := me.position.direction_to(lead).rotated(_aim_error if me.attacking else 0.0)
	if _clock < _stand_until:
		input.aim = to_target
		reason = "hesitate"
		return
	_reader.follow(target.position, _clock)
	if _clock >= _plan_until and (ChaseMap.my_turn() or _clock > _plan_until + MouseBrain.MOST_LATE):
		_plan_until = _clock + 0.12 + skill["reaction"]
		_plan_chase(target, world, objects)
	if _trick == "wait":
		input.aim = to_target
		reason = "wait at pallet"
		return
	_go(_plan_spot if _plan_spot != Vector2.INF else _head_off(target, NavGrid.of(world)), delta, world)
	input.aim = to_target if _trick_look == Vector2.INF else _elsewhere() # (else it never lets the mouse out of its sight)
	_strike(target, distance, to_target, world)
	reason = "chase %s (%.0fs)%s" % [target.display_name, _clock - _chase_start, _plan_name]


## Hits the mouse when it can. A spoiled blow comes too early or too late (BotSkill, "mistimes").
func _strike(target: PlayerCharacter, distance: float, to_target: Vector2, world: WorldMap) -> void:
	if _lunging_at and not me.attacking and _clock > _press_until + 0.1: # how did that go?
		_plan.lunged(_lunging_at, me.aftermath == PlayerCharacter.Aftermath.MISS)
		_lunging_at = null
	if me.can_hit() and Sight.can_see(me, target, world, to_target):
		var swing := me.hit_reach() * 0.97
		var far := _lunge_reach(target) + maxf(_spoiled, 0.0)
		if distance < swing or distance < far and NavGrid.of(world).clear_line(me.position, target.position): # (a wall would stop a lunge)
			_reach_since = minf(_reach_since, _clock)
		else:
			_reach_since = INF
		if _clock - _reach_since >= maxf(-_spoiled, skill["reaction"] - 0.05):
			input.aim = to_target
			input.attack_presses += 1
			if distance >= swing:
				_press_until = _clock + 0.05
				_lunging_at = target
			_reach_since = INF
			_aim_error = deg_to_rad(skill["aim_error"]) * randf_range(-1.0, 1.0)
			_spoiled = 0.0
			if randf() < skill["mistimes"]:
				_spoiled = randf_range(1.0, 2.2) if randf() < 0.6 else -randf_range(0.25, 0.5)
	elif me.attacking:
		input.attack_held = distance > me.hit_reach() * 0.97 # keep lunging until in reach
		if _trick_look != Vector2.INF:
			input.aim = to_target
	if _clock < _press_until:
		input.attack_held = true


## From how far (cells, middle to middle) a lunge gets `target`, running on as it does or away.
func _lunge_reach(target: PlayerCharacter) -> float:
	var away := maxf(_target_velocity.dot(me.position.direction_to(target.position)) / Rules.CELL_SIZE, Rules.MOUSE_RUN_SPEED * 0.8)
	var sure := me.hit_reach() + (Rules.CAT_SPEED - away) * Rules.LUNGE_AFTER \
		+ (Rules.CAT_SPEED * Rules.LUNGE_SPEED - away) * Rules.LUNGE_TIME - BotTuning.number("lunge_margin") - _plan.wary(target)
	return sure if skill["cunning"] > 0.5 else minf(sure, LUNGE_FROM)


## Something new: one that is not so good stands a moment first.
func _hesitate() -> void:
	if randf() < skill["hesitates"]:
		_stand_until = _clock + randf_range(0.25, 0.6)


## Where to run to catch `target`: at it, to where it will come by (cutting its way off),
## or, with something between the two that has a way round on either side, a bluff.
func _plan_chase(target: PlayerCharacter, world: WorldMap, objects: MatchObjects) -> void:
	var nav := NavGrid.of(world)
	_plan_spot = Vector2.INF
	_plan_name = ""
	var apart := me.position.distance_to(target.position) / Rules.CELL_SIZE
	if apart < 3.0 and nav.clear_line(me.position, target.position):
		_drop_trick()
		return
	if apart > 24.0:
		return # (still far off)
	var crossings := ChaseReader.crossings_near(objects, target.position, 22.0)
	if _play_trick(target, nav, objects, crossings, apart):
		return
	if _round_dropped(target, nav, objects):
		return
	if nav.clear_line(me.position, target.position, 0.3):
		return # (nothing to be clever about: _head_off())
	var chase_map := ChaseMap.of(world, objects)
	var mine := chase_map.starts(me.position, Rules.Role.CAT)
	var theirs := chase_map.starts(target.position, Rules.Role.MOUSE, 7)
	if mine.is_empty() or theirs.is_empty():
		return
	# It runs somewhere it can be met on the way?
	var refuges := _refuges(objects)
	var straight := chase_map.nearest_start(mine, theirs[0][0])
	var behind := chase_map.seconds_from(straight, theirs[0][0])
	if not _reader.is_still():
		var every := 0.2
		var ahead := _reader.expected_way(nav, refuges, every, 8)
		for k in ahead.size():
			var there := ChaseReader.travel_time(nav.corners(me.position, ahead[k], true), Rules.Role.CAT, crossings)
			if there <= every * (k + 1):
				_plan_spot = ahead[k]
				_plan_name = ", cutting it off"
				return
	# Round which side? The one that leaves it the least, whatever it does then.
	var ways_round := mine.filter(func(start: Array) -> bool:
		return start[1] > 0.12 and chase_map.seconds_from(start, theirs[0][0]) < behind + 0.8)
	if ways_round.size() < 2:
		return
	var left: Array = chase_map.escape(theirs, [straight], 2.0, 4)
	var plan := chase_map.hunt(ways_round, theirs, 2.0, 4)
	if plan[1] >= 0 and plan[0] < left[0] - 0.4:
		_plan_spot = chase_map.spots[plan[1]]
		_plan_name = ", from the other side"


## Not at the mouse but at the point where the two meet if it runs on like this. For a mouse
## going straight away that is the same; across the cat's way it saves the corner.
func _head_off(target: PlayerCharacter, nav: NavGrid) -> Vector2:
	var offset := target.position - me.position
	var speed := Rules.CAT_SPEED * Rules.CELL_SIZE
	var run := _reader.velocity
	var a := speed * speed - run.length_squared()
	var b := offset.dot(run)
	if a <= 0.0:
		return target.position
	var time := (b + sqrt(b * b + a * offset.length_squared())) / a
	var meet := target.position + run * clampf(time, 0.0, 1.2)
	return meet if nav.clear_line(target.position, meet) and nav.clear_line(me.position, meet) else target.position


static func _refuges(objects: MatchObjects) -> Array:
	var refuges := objects.vaults.map(func(vault: Dictionary) -> Vector2: return vault["center"])
	for pallet: Dictionary in objects.pallets:
		if pallet["state"] != MatchObjects.PalletState.BROKEN:
			refuges.append(pallet["center"])
	return refuges


# --- Tricks -----------------------------------------------------------------------

## Goes on with its trick, or begins one where there is room for it: what has worked on this
## mouse, or what it is not sure about yet. True while it plays one.
func _play_trick(target: PlayerCharacter, nav: NavGrid, objects: MatchObjects, crossings: Array, apart: float) -> bool:
	while not _trick_way.is_empty() and _clock > _trick_way[0][1]:
		_trick_way.pop_front()
	if not _trick_way.is_empty():
		_plan_spot = _trick_way[0][0]
		_plan_name = ", %s" % _trick
		return true
	_drop_trick()
	if _clock < _next_trick or apart > TRICK_RANGE:
		return false
	var tricks := _tricks_here(target, nav, objects, crossings, apart)
	if tricks.is_empty():
		return false
	_next_trick = _clock + randf_range(1.2, 2.2)
	var chosen := TrickBook.PLAIN
	if randf() < skill["cunning"]:
		chosen = _book.pick(target.peer_id, tricks.keys())
	if _bet.is_empty():
		_bet = [chosen, target, target.health, _seconds_behind(target.position, nav), _clock, _baited_pallet]
	if chosen == TrickBook.PLAIN:
		return false
	_trick = chosen
	_trick_way = tricks[chosen]["way"]
	_trick_look = tricks[chosen].get("look", Vector2.INF)
	_plan_spot = _trick_way[0][0]
	_plan_name = ", %s" % _trick
	return true


## Every trick there is room for now: name -> {"way": [spot, until when] each, "look": where to look}.
func _tricks_here(target: PlayerCharacter, nav: NavGrid, objects: MatchObjects, crossings: Array, apart: float) -> Dictionary:
	var tricks := {}
	var at := target.position
	# A standing pallet between them, to be dropped on the cat: stop short of it, or run at it and
	# step back at the last moment, and it falls on nobody; or go round it if that is not far.
	var pallet := PalletGame.between(objects, me.position, at, MatchObjects.PalletState.UP)
	if pallet >= 0 and (pallet != _baited_pallet or _clock > _baited_until) and apart < 8.5 and apart > 4.0 \
			and at.distance_to(objects.pallets[pallet]["center"]) < 4.0 * Rules.CELL_SIZE:
		var it: Dictionary = objects.pallets[pallet]
		var before := absf(PalletGame.depth(it, me.position))
		if before > Rules.PALLET_STUN_REACH + 0.5:
			_baited_pallet = pallet
			_baited_until = _clock + PALLET_AGAIN
			if randf() < _tuned("respect", 1.0):
				if _reader.is_still() and apart < 7.5:
					tricks["wait"] = {"way": [[me.position, _clock + randf_range(0.35, 0.55)]]}
				var back := me.position.direction_to(it["center"])
				var near: Vector2 = it["center"] - back * (Rules.PALLET_STUN_REACH + 0.9) * Rules.CELL_SIZE
				var in_time := _clock + maxf(before - Rules.PALLET_STUN_REACH - 0.9, 0.0) / Rules.CAT_SPEED
				tricks["fake_pallet"] = {"way": [[near, in_time], [near - back * 2.0 * Rules.CELL_SIZE, in_time + randf_range(0.2, 0.3)]]}
				var round_way := PalletGame.way_round(nav, it, me.position, at)
				if round_way[0] < apart + ROUND_DETOUR:
					var points: PackedVector2Array = round_way[2]
					var arc: Array = []
					var when := _clock
					for k in range(4, mini(points.size(), 17), 4):
						when += NavGrid.length_of(points.slice(k - 4, k + 1)) / Rules.CAT_SPEED
						arc.append([points[k], when])
					if not arc.is_empty():
						tricks["round_pallet"] = {"way": arc}
	if nav.clear_line(me.position, at):
		return tricks
	var round_it := ChaseReader.travel_time(nav.corners(me.position, at, true), Rules.Role.CAT, crossings)
	if round_it == INF:
		return tricks
	var sides := ChaseReader.both_sides(nav, me.position, at)
	sides.shuffle()
	# It stands on the far side to see which way the cat comes: set off one way, and once it runs turn
	# and meet it on the other.
	if _reader.is_still() and not sides.is_empty() and round_it * Rules.CAT_SPEED > apart * 1.5:
		var turn := _clock + randf_range(0.3, 0.6)
		tricks["turn_back"] = {"way": [[sides[0], turn], [sides[1], turn + 0.6]]}
	# It runs round something and looks back at nothing: meet it coming the other way, though that is
	# a gamble (where it is sure, _plan_chase() does it anyway).
	if not _reader.is_still():
		var direct := nav.corners(me.position, at, true)
		var ahead := _reader.expected_way(nav, _refuges(objects), 0.25, 9)
		for k in ahead.size():
			var way := nav.corners(me.position, ahead[k], true)
			if way.size() < 2 or direct.size() < 2 or (way[1] - way[0]).dot(direct[1] - direct[0]) > 0.0:
				continue
			var there := ChaseReader.travel_time(way, Rules.Role.CAT, crossings)
			if there <= 0.25 * (k + 1) + BotTuning.number("cut_late"):
				tricks["cut_back"] = {"way": [[ahead[k], _clock + there + 0.1]]}
				break
	# Its red stain falls where it looks. Looking back, it comes round the corner without any;
	# looking along the other side, it seems to come from there. It sees nothing itself meanwhile,
	# so only for a moment, and near a mouse it has just seen.
	if apart > 3.5 and round_it < BotTuning.number("blind_time") + 0.4:
		var until := _clock + minf(round_it, BotTuning.number("blind_time"))
		tricks["hide_stain"] = {"way": [[at, until]], "look": me.position * 2.0 - at}
		if not sides.is_empty():
			tricks["false_stain"] = {"way": [[sides[1], until]], "look": sides[0]}
	return tricks


func _drop_trick() -> void:
	_trick = ""
	_trick_way = []
	_trick_look = Vector2.INF


## The way it looks while it hides its stain: back, or where it does not go.
func _elsewhere() -> Vector2:
	return -input.direction if _trick == "hide_stain" and not input.direction.is_zero_approx() else me.position.direction_to(_trick_look)


## Runs on without seeing the mouse, to where that ought to be, and looks up in time.
func _run_blind(delta: float, world: WorldMap) -> bool:
	if _trick_look == Vector2.INF or _target == null or _trick_way.is_empty() or skill["knows_all"]:
		return false
	var nav := NavGrid.of(world)
	var guess := _target_at
	if not _reader.is_still() and not _reader.trail.is_empty():
		guess = _reader.expected_way(nav, [], maxf(_clock - _target_seen, 0.05), 1)[0]
	if _clock > _trick_way[0][1] or nav.clear_line(me.position, guess):
		_drop_trick()
		input.aim = me.position.direction_to(guess)
		_target_at = guess
		return false
	reason = "chase %s, %s" % [_target.display_name, _trick]
	_go(guess if _trick == "hide_stain" else _trick_way[0][0], delta, world)
	input.aim = _elsewhere()
	return true


func _seconds_behind(at: Vector2, nav: NavGrid) -> float:
	return minf(nav.way_length(me.position, at, true) / Rules.CAT_SPEED, 6.0)


## What the last trick brought: how much nearer it is now than then, and whether it has hit.
func _settle_bet(nav: NavGrid) -> void:
	if _bet.is_empty():
		return
	var mouse: PlayerCharacter = _bet[1] if is_instance_valid(_bet[1]) else null
	if mouse == null:
		_bet.clear()
		return
	var hit: bool = mouse.health > _bet[2] and mouse.health in [Rules.Health.INJURED, Rules.Health.DYING]
	if not hit and _clock - _bet[4] < TRICK_SHOWS:
		return
	var brought := TRICK_HIT
	if not hit:
		var unseen := _clock - _target_seen if mouse == _target or _target == null else TRICK_SHOWS
		brought = clampf(_bet[3] - _seconds_behind(_target_at, nav) - unseen * 0.5, -TRICK_HIT, TRICK_HIT)
		if me.posture == Rules.Posture.STUNNED:
			brought = -TRICK_HIT
		elif _bet[5] >= 0 and _bet[0] in ["wait", "fake_pallet"] and _objects_of(mouse).pallets[_bet[5]]["state"] != MatchObjects.PalletState.UP:
			brought = minf(brought + TRICK_PALLET, TRICK_HIT)
	_book.learn(mouse.peer_id, _bet[0], brought)
	_bet.clear()


func _objects_of(mouse: PlayerCharacter) -> MatchObjects:
	return mouse.get_tree().current_scene.get_node("MatchObjects")


## A dropped pallet between it and the mouse: break it, which takes long but rids it of it for good,
## or leave it and go round? A weak one it leaves, and any other if the mouse is running on anyway.
func _round_dropped(target: PlayerCharacter, nav: NavGrid, objects: MatchObjects) -> bool:
	var pallet := PalletGame.between(objects, me.position, target.position, MatchObjects.PalletState.DOWN)
	if pallet < 0 or skill["cunning"] < 0.3:
		return false
	var it: Dictionary = objects.pallets[pallet]
	if _down_plan[0] != pallet or _clock > _down_plan[2]:
		var away := target.position.distance_to(it["center"]) / Rules.CELL_SIZE
		var runs_on := away > 5.0 and not _reader.is_still() and _reader.velocity.dot(target.position - it["center"]) > 0.0
		var cells: float = PalletGame.way_round(nav, it, me.position, target.position)[0]
		_down_plan = [pallet, cells < INF and (PalletGame.loop_strength(nav, objects, it) < PalletGame.WEAK \
			or runs_on and cells / Rules.CAT_SPEED < away / Rules.CAT_SPEED + Rules.PALLET_BREAK_TIME * 0.7), _clock + 1.0]
	if not _down_plan[1]:
		return false
	var way := PalletGame.way_round(nav, it, me.position, target.position)
	if way[1] == Vector2.INF or me.position.distance_to(way[1]) < 0.3 * Rules.CELL_SIZE:
		return false
	_plan_spot = way[1]
	_plan_name = ", round the pallet"
	return true


## Before it bends down for `dying`: a friend of that one close by, who could blind or stun it
## meanwhile, is driven off first, for a few seconds.
func _drive_off(dying: PlayerCharacter, delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	if dying != _guarded:
		_guarded = dying
		_guard_until = _clock + 6.0 * skill["cunning"]
	if _clock > _guard_until or skill["cunning"] < 0.3:
		return false
	for c in _visible_mice(world):
		if c.health in [Rules.Health.HEALTHY, Rules.Health.INJURED] and c.carried_by == null and c.locker_index < 0 \
				and me.position.distance_to(c.position) < 8.0 * Rules.CELL_SIZE \
				and (c.item == Rules.Item.FLASHLIGHT and c.item_charge > 0.0 or objects.pallet_near(dying.position, MatchObjects.PalletState.UP) >= 0):
			_chase(c, delta, world, objects)
			reason = "drive off %s" % c.display_name
			return true
	return false


func _end_chase() -> void:
	if _target and _target == _tunnel and not _target.is_in_play():
		_tunnel = null
	_target = null
	_drop_trick()
	_baited_pallet = -1
	_chase_start = -INF


## It has just lost sight of the mouse: where that was going.
func _where_it_went(nav: NavGrid) -> Vector2:
	var run := _target_velocity.limit_length(Rules.MOUSE_RUN_SPEED * Rules.CELL_SIZE)
	for seconds in [0.9, 0.6, 0.3]:
		if nav.is_open(NavGrid.cell_of(_target_at + run * seconds)):
			return _target_at + run * seconds
	return _target_at


func _start_search(point: Vector2, seconds: float) -> void:
	_search_point = point
	_search_until = _clock + seconds
	_search_stood = 0.0
	_search_limit = _clock + MAX_SEARCH


## Lost sight of a mouse, or found its tracks: goes where it was heading, then
## from track to track (the freshest one near the last), as long as they are fresh.
func _search(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	_search_stood = _search_stood + delta if me.velocity.length() < Rules.CELL_SIZE and me.recovering() <= 0.0 else 0.0
	if me.position.distance_to(_search_point) < 1.5 * Rules.CELL_SIZE or _search_stood > 0.3: # there, or no way there
		_search_stood = 0.0
		var track := _freshest_mark_near(_search_point, 7.0, TRACK_AGE)
		if track == Vector2.INF:
			if _hunch: # it left no tracks: it walks, or stands round some corner near by
				_hunch = false
				var hidden := hidden_spot_near(_target_at, world) if _target_at != Vector2.INF else Vector2.INF
				if hidden != Vector2.INF:
					_search_point = hidden
					_search_until = minf(_clock + 3.0, _search_limit)
					return
			if randf() < _tuned("locker check", LOCKER_CHECK) * (0.7 + 0.6 * skill["cunning"]):
				_lockers_to_check = _lockers_near(objects, _search_point, 5.0)
			_search_point = Vector2.INF
			_search_until = -INF
			_target = null
			return
		_search_point = track
		_search_until = minf(_clock + 4.0, _search_limit) # fresh tracks keep it going
	_go(_search_point, delta, world)
	_sweep_aim(delta)
	reason = "follow tracks"


## A fresh scratch mark or drop of blood the cat can see (in its view cone, near).
func _visible_track() -> Vector2:
	var best := Vector2.INF
	var best_age := INF
	var half := deg_to_rad(Rules.view_angle(Rules.Role.CAT)) / 2.0
	for mark: Array in _marks():
		var at: Vector2 = mark[1]
		var distance := me.position.distance_to(at) / Rules.CELL_SIZE
		if mark[3] > TRACK_AGE or distance > 18.0 or distance < 2.0 or mark[3] >= best_age:
			continue
		if absf(angle_difference(input.aim.angle(), (at - me.position).angle())) > half:
			continue
		best = at
		best_age = mark[3]
	return best


func _freshest_mark_near(point: Vector2, cells: float, max_age: float) -> Vector2:
	var best := Vector2.INF
	var best_age := INF
	for mark: Array in _marks():
		var at: Vector2 = mark[1]
		if mark[3] < best_age and mark[3] <= max_age and at.distance_to(point) < cells * Rules.CELL_SIZE \
				and at.distance_to(me.position) > 1.5 * Rules.CELL_SIZE:
			best_age = mark[3]
			best = at
	return best


func _marks() -> Array:
	var tracks := me.get_tree().current_scene.get_node_or_null("ScratchMarks") as ScratchMarks
	# (the blood below a hook leads nowhere)
	return tracks.marks().filter(func(mark: Array) -> bool: return mark[0] != ScratchMarks.Kind.HOOK) if tracks else []


func _lockers_near(objects: MatchObjects, point: Vector2, cells: float) -> Array:
	var list: Array = []
	for i in objects.lockers.size():
		if objects.lockers[i]["center"].distance_to(point) < cells * Rules.CELL_SIZE:
			list.append(i)
	return list


func _check_lockers(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	var index: int = _lockers_to_check[0]
	reason = "check locker"
	if objects.locker_near(me.position) == index:
		input.aim = me.position.direction_to(objects.lockers[index]["center"])
		input.vault_presses += 1
		_lockers_to_check.pop_front()
		return
	_go(MatchObjects.front_spot(objects.lockers[index]), delta, world) # at its door


# --- Downed mice and hooks --------------------------------------------------------

func _go_pick_up(mouse: PlayerCharacter, delta: float, world: WorldMap) -> void:
	reason = "pick up %s" % mouse.display_name
	if me.position.distance_to(mouse.position) <= MatchRules._pick_up_reach() * 0.9:
		input.aim = me.position.direction_to(mouse.position)
		input.vault_presses += 1
		return
	_go(mouse.position, delta, world)


## Carrying: to the hook with the shortest path (the camper likes the basement).
func _carry(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	_end_chase()
	var hook := _best_hook(world, objects)
	if hook < 0:
		reason = "no hook!"
		return
	var spot := objects.hook_spot(hook)
	reason = "carry to hook %d" % hook
	if objects.hook_near(me.position, true) == hook:
		input.aim = me.position.direction_to(objects.hooks[hook]["center"])
		input.vault_presses += 1
		return
	_go(spot, delta, world)
	_hit_from_under(delta, world)


## With a mouse on its shoulder it can still strike. Every blow slows it down, which is what those
## who dance round it want: a good cat only hits one that is hurt, or that really stands in its way.
func _hit_from_under(delta: float, world: WorldMap) -> void:
	_blocked_for = _blocked_for + delta if me.velocity.length() < 2.5 * Rules.CELL_SIZE and not input.direction.is_zero_approx() else 0.0
	if not me.can_hit():
		return
	for c in _visible_mice(world):
		if c.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED] or c.carried_by or c.locker_index >= 0 \
				or me.position.distance_to(c.position) > me.hit_reach() * 0.95 * Rules.CELL_SIZE:
			continue
		if c.health == Rules.Health.INJURED or _blocked_for > 0.25 or randf() < (1.0 - skill["cunning"]) * 2.0 * delta:
			input.aim = me.position.direction_to(c.position)
			input.attack_presses += 1
			return


var _hook_choice := -1
var _hook_choice_until := -INF


func _best_hook(world: WorldMap, objects: MatchObjects) -> int:
	if _hook_choice >= 0 and _clock < _hook_choice_until and objects.hooks[_hook_choice]["occupant"] == 0:
		return _hook_choice
	var nav := NavGrid.of(world)
	var options: Array = [] # [straight distance, index]
	for i in objects.hooks.size():
		if objects.hooks[i]["occupant"] == 0:
			options.append([me.position.distance_to(objects.hook_spot(i)), i])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := -1
	var best_length := INF
	var watched := _visible_mice(world)
	for option: Array in options.slice(0, 5):
		var spot := objects.hook_spot(option[1])
		var length := nav.way_length(me.position, spot, true)
		if not MapGenerator.same_level(me.position, spot):
			length += 12.0 # the stairs are on the way, but take a moment
		if skill["cunning"] > 0.3: # not under a pallet that somebody waits at
			for pallet: Dictionary in objects.pallets:
				if pallet["state"] == MatchObjects.PalletState.UP and watched.any(func(c: PlayerCharacter) -> bool: return c.position.distance_to(pallet["center"]) < 3.0 * Rules.CELL_SIZE) \
						and absf(me.position.distance_to(pallet["center"]) + pallet["center"].distance_to(spot) - me.position.distance_to(spot)) < 3.0 * Rules.CELL_SIZE:
					length += 14.0
		if length < best_length:
			best_length = length
			best = option[1]
	_hook_choice = best
	_hook_choice_until = _clock + 2.0
	return best


## Stays near a hooked mouse for whoever comes to save it, as long as that pays (CatPlan.camping_pays()).
func _camp(delta: float, world: WorldMap, _objects: MatchObjects) -> bool:
	if _hooked_at.is_empty():
		return false
	var newest: Array = []
	for id: int in _hooked_at:
		if newest.is_empty() or _hooked_at[id][1] > newest[1]:
			newest = _hooked_at[id]
	var hook_at: Vector2 = newest[0]
	reason = "camp the hook"
	var distance := me.position.distance_to(hook_at) / Rules.CELL_SIZE
	if not _plan.camping_pays(_clock - newest[1]):
		return false # the others are repairing meanwhile
	if distance > CAMP_RANGE + 2.0:
		_go(hook_at, delta, world)
		return true
	if distance < CAMP_RANGE - 3.0:
		_go(me.position + hook_at.direction_to(me.position) * 4.0 * Rules.CELL_SIZE, delta, world)
		input.aim = me.position.direction_to(hook_at)
		return true
	_sweep_aim(delta, me.position.direction_to(hook_at)) # look around, mostly at the hook
	return true


## With a mouse in sight, but not at once within reach: a quick kick at the generator it stands at?
func _kick_first(target: PlayerCharacter, delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	if objects.powered or skill["cunning"] < 0.3 or me.position.distance_to(target.position) < 5.0 * Rules.CELL_SIZE:
		return false
	for i in objects.generators.size():
		if me.position.distance_to(objects.generators[i]["center"]) < 4.0 * Rules.CELL_SIZE and objects.can_kick(i) \
				and _progress.get(i, 0.0) >= KICK_FROM and _plan.kick_pays(i, objects, target):
			return _kick(delta, world, objects)
	return false


## Somebody has just been at a generator and there are no tracks: it did not run. So it stands
## behind something near by, or sits in a locker: a look round the things there.
func _expect_hiding(around: Vector2, world: WorldMap, objects: MatchObjects) -> void:
	_places.clear()
	if randf() > skill["cunning"] + 0.15 or _visible_track() != Vector2.INF:
		return
	var nav := NavGrid.of(world)
	var found: Array = [] # [how good, spot]
	for k in 24:
		var spot := around + Vector2.from_angle(TAU * k / 24.0) * (4.0 + 2.5 * (k % 3)) * Rules.CELL_SIZE
		if nav.is_open(NavGrid.cell_of(spot)) and not nav.clear_line(me.position, spot, 0.1) and nav.way_length(me.position, spot, true) < 16.0:
			found.append([me.position.distance_to(spot) / Rules.CELL_SIZE + randf() * 4.0, spot])
	found.sort()
	for entry: Array in found:
		if _places.size() < 3 and _places.all(func(other: Vector2) -> bool: return other.distance_to(entry[1]) > 4.0 * Rules.CELL_SIZE):
			_places.append(entry[1])
	_place_until = _clock + 7.0
	if randf() < LOCKER_CHECK:
		_lockers_to_check = _lockers_near(objects, around, 7.0).slice(0, 2)


func _look_behind_things(delta: float, world: WorldMap) -> bool:
	while not _places.is_empty() and (me.position.distance_to(_places[0]) < 1.5 * Rules.CELL_SIZE \
			or NavGrid.of(world).clear_line(me.position, _places[0], 0.1) and me.position.distance_to(_places[0]) < 5.0 * Rules.CELL_SIZE):
		_places.pop_front() # (seen: nobody there)
	if _places.is_empty() or _clock > _place_until:
		_places.clear()
		return false
	_go(_places[0], delta, world)
	_sweep_aim(delta)
	reason = "look behind things"
	return true


# --- Patrol -----------------------------------------------------------------------

## A loud noise or crows not checked yet, close enough: go and look.
func _follow_noise(delta: float, world: WorldMap) -> bool:
	var markers := me.get_tree().current_scene.get_node_or_null("WorldMarkers") as WorldMarkers
	if markers == null:
		return false
	var best := Vector2.INF
	for entry: Array in markers.recent_noises() + markers.recent_squeaks() + markers.recent_crows():
		var at: Vector2 = entry[0]
		var key := str(NavGrid.cell_of(at) / 4)
		if _noise_done.has(key):
			continue
		if me.position.distance_to(at) / Rules.CELL_SIZE < NOISE_RANGE \
				and (best == Vector2.INF or me.position.distance_to(at) < me.position.distance_to(best)):
			best = at
	if best == Vector2.INF:
		if _noise_point != Vector2.INF:
			if me.position.distance_to(_noise_point) > 2.0 * Rules.CELL_SIZE:
				_go(_noise_point, delta, world)
				_sweep_aim(delta)
				reason = "check a noise"
				return true
			_noise_point = Vector2.INF
			_trust = maxf(_trust * 0.75, 0.25) # (somebody makes noises to draw it away)
		return false
	_noise_done[str(NavGrid.cell_of(best) / 4)] = true
	if skill["learns"] and randf() > _trust:
		return false
	_noise_point = best
	_go(best, delta, world)
	reason = "check a noise"
	return true


## A generator close by, begun and not regressing: to its nearest side, and a kick.
func _kick(delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	if objects.powered:
		return false # (no more are needed)
	var best := -1
	var best_distance: float = _tuned("kick range", KICK_RANGE) * Rules.CELL_SIZE
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		var distance := me.position.distance_to(generator["center"])
		if objects.can_kick(i) and _progress.get(i, 0.0) >= KICK_FROM and distance < best_distance \
				and MapGenerator.same_level(me.position, generator["center"]) and _plan.kick_pays(i, objects, null):
			best = i
			best_distance = distance
	if best < 0:
		return false
	reason = "kick a generator"
	if MatchObjects.near(objects.generators[best], me.position):
		input.aim = me.position.direction_to(objects.generators[best]["center"])
		input.vault_presses += 1
		return true
	_go(_spot_by_generator(objects, best, world), delta, world)
	return true


## A generator heard being repaired lately: go there.
func _heard_repair(delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	var best := -1
	for i: int in _repairs:
		if _clock - _repairs[i] < 6.0 and not objects.generators[i]["done"] \
				and (best < 0 or _repairs[i] > _repairs[best]):
			best = i
	if best < 0:
		return false
	var center: Vector2 = objects.generators[best]["center"]
	if me.position.distance_to(center) < 3.0 * Rules.CELL_SIZE:
		var fresh: bool = _clock - _repairs[best] < 8.0
		_repairs.erase(best) # nobody here (any more)
		if fresh:
			_expect_hiding(center, world, objects)
		return false
	_go(_spot_by_generator(objects, best, world), delta, world)
	_sweep_aim(delta, me.position.direction_to(center))
	reason = "heard a generator"
	return true


func _close_hatch(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	reason = "close the hatch"
	if objects.hatch_near(me.position):
		input.aim = me.position.direction_to(NavGrid.center_of(objects.hatch_cell))
		input.vault_presses += 1
		return
	_go(NavGrid.center_of(objects.hatch_cell), delta, world)


## Walks between the places worth guarding: generators (by known progress, by
## how long since it looked, closeness; the patroller keeps to the best ones),
## the exit gates once powered.
func _patrol(delta: float, world: WorldMap, objects: MatchObjects) -> void:
	if _patrol_spot == Vector2.INF or _clock > _patrol_until or me.position.distance_to(_patrol_spot) < 4.0 * Rules.CELL_SIZE:
		_patrol_spot = _next_patrol_spot(world, objects)
		_patrol_until = _clock + 25.0
		_hesitate()
	if _clock < _stand_until:
		_sweep_aim(delta)
		reason = "hesitate"
		return
	_go(_patrol_spot, delta, world)
	_sweep_aim(delta)
	reason = "patrol"


func _next_patrol_spot(world: WorldMap, objects: MatchObjects) -> Vector2:
	var places: Array = [] # [score, spot]
	if objects.powered:
		for gate: Dictionary in objects.gates:
			places.append([3.0 + randf(), _spot_next_to([gate["switch"]], world)])
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		if generator["done"]:
			continue
		var center: Vector2 = generator["center"]
		var distance := me.position.distance_to(center) / Rules.CELL_SIZE
		var since: float = minf(_clock - _visited.get(i, -60.0), 90.0)
		var progress: float = _progress.get(i, 0.0)
		var score := since / 30.0 + progress * 2.0 - distance / 60.0
		score += _neighbours(objects, i) * 0.15 + randf() * 0.3
		if distance < 8.0:
			score -= 5.0 # just here
		places.append([score, _spot_by_generator(objects, i, world)])
	if places.is_empty():
		return _some_spot_around(NavGrid.of(world))
	places.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return places[0][1]


## A place 5 to 9 cells from `at` to lie in wait for whoever comes there, round a corner if there
## is one; Vector2.INF if there is no room.
func hidden_spot_near(at: Vector2, world: WorldMap) -> Vector2:
	var nav := NavGrid.of(world)
	var best := Vector2.INF
	var best_score := -INF
	for k in 16:
		var spot := at + Vector2.from_angle(TAU * k / 16.0) * randf_range(5.0, 9.0) * Rules.CELL_SIZE
		if not nav.is_open(NavGrid.cell_of(spot)):
			continue
		var score := (0.0 if nav.clear_line(at, spot) else 8.0) - me.position.distance_to(spot) / Rules.CELL_SIZE * 0.3 + randf() * 2.0
		if score > best_score and nav.way_length(spot, at, true) < 20.0:
			best_score = score
			best = spot
	return best


## Nothing to look after (a chase map): somewhere else on this level, not too near.
func _some_spot_around(nav: NavGrid) -> Vector2:
	var area: Rect2i = MapGenerator.level_at(NavGrid.cell_of(me.position))["area"]
	for attempt in 30:
		var cell := area.position + Vector2i(randi() % area.size.x, randi() % area.size.y)
		if nav.is_open(cell) and me.position.distance_to(NavGrid.center_of(cell)) > 15.0 * Rules.CELL_SIZE:
			return NavGrid.center_of(cell)
	return me.position


## Where to walk to look after generator `index`: its nearest side one can stand at.
func _spot_by_generator(objects: MatchObjects, index: int, world: WorldMap) -> Vector2:
	var side := objects.nearest_generator_side(index, me.position, [])
	return objects.generator_spot(index, side) if side != Vector2i.ZERO \
		else _spot_next_to(MatchObjects._rect_cells(objects.generators[index]["rect"]), world)


## Unfinished generators within 45 cells of generator `index`.
func _neighbours(objects: MatchObjects, index: int) -> int:
	var center: Vector2 = objects.generators[index]["center"]
	var count := 0
	for i in objects.generators.size():
		if i != index and not objects.generators[i]["done"] \
				and center.distance_to(objects.generators[i]["center"]) < 45.0 * Rules.CELL_SIZE:
			count += 1
	return count


# --- Moving and looking -----------------------------------------------------------

func _go(spot: Vector2, delta: float, world: WorldMap) -> void:
	var steer := follower.steer(me, spot, delta, world)
	input.direction = steer[0]
	if steer[1]:
		input.vault_presses += 1 # vault, or break a dropped pallet
		_climbs = true
	if not input.direction.is_zero_approx():
		input.aim = input.direction


## Looks around while walking: the view swings to either side of `ahead`.
func _sweep_aim(delta: float, ahead := Vector2.ZERO) -> void:
	_sweep += delta * 1.6
	var base := ahead if not ahead.is_zero_approx() else (input.direction if not input.direction.is_zero_approx() else input.aim)
	if base.is_zero_approx():
		base = Vector2.RIGHT
	input.aim = base.rotated(sin(_sweep) * deg_to_rad(55.0))


func _spot_next_to(cells: Array, world: WorldMap) -> Vector2:
	var nav := NavGrid.of(world)
	var best := NavGrid.center_of(cells[0])
	var best_distance := INF
	for cell: Vector2i in cells:
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + direction
			if cells.has(next) or not nav.is_open(next):
				continue
			var distance := me.position.distance_to(NavGrid.center_of(next))
			if distance < best_distance:
				best_distance = distance
				best = NavGrid.center_of(next)
	return best
