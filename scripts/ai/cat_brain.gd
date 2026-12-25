class_name CatBrain
extends RefCounted
## The cat bot. Each frame it fills in its PlayerInput like a player would (move,
## aim, attack, lunge, Space), from what a cat can know: mice it sees in its view
## cone (and its short all-round sight), loud noises (fast vaults, pallets, failed
## skill checks, rushing into a locker), crows, scratch marks and blood, which
## generators are done (the HUD), and the hum of generators being repaired
## nearby. It does not know where unseen mice are.
##
## It patrols generators (and the exit gates once powered), goes after noises,
## crows and fresh scratch marks, chases what it sees (aiming its swing and lunge
## ahead of the mouse, breaking dropped pallets, sometimes waiting out a mouse at
## a standing pallet), kicks half repaired generators close by, follows the tracks of a mouse it
## lost, checks lockers, picks
## up downed mice and hooks them on the nearest hook by path.
## The styles:
## - BALANCED: a bit of everything; leaves the hook and gives up long chases.
## - PATROLLER: guards the generators with the most progress and those close
##   together; drops chases sooner to get back to them.
## - HUNTER: always on the move, chases hard and long, lunges early, hooks and
##   leaves at once; doesn't care much about pallets (gets stunned more).
## - CAMPER: stays near a hooked mouse to catch the rescuer, then goes after the
##   one just unhooked (tunnels); prefers the basement hook.

enum Style { BALANCED, PATROLLER, HUNTER, CAMPER }
const STYLE_NAMES := ["Balanced", "Patroller", "Hunter", "Camper"]

## Gives up a chase without a hit after this long (seconds).
const GIVE_UP := {Style.BALANCED: 30.0, Style.PATROLLER: 22.0, Style.HUNTER: 60.0, Style.CAMPER: 30.0}
## Lunges from this far (cells, centre to centre).
const LUNGE_FROM := {Style.BALANCED: 3.6, Style.PATROLLER: 3.4, Style.HUNTER: 4.0, Style.CAMPER: 3.4}
## Chance of waiting out a mouse at a standing pallet instead of running in.
const PALLET_RESPECT := {Style.BALANCED: 0.5, Style.PATROLLER: 0.6, Style.HUNTER: 0.15, Style.CAMPER: 0.5}
## Chance of checking the lockers where a mouse vanished.
const LOCKER_CHECK := {Style.BALANCED: 0.5, Style.PATROLLER: 0.6, Style.HUNTER: 0.3, Style.CAMPER: 0.7}
## Follows a loud noise or crows this far away (cells).
const NOISE_RANGE := {Style.BALANCED: 70.0, Style.PATROLLER: 50.0, Style.HUNTER: 110.0, Style.CAMPER: 40.0}
## Goes this far (cells) to kick a generator with enough done to be worth it.
const KICK_RANGE := {Style.BALANCED: 14.0, Style.PATROLLER: 22.0, Style.HUNTER: 7.0, Style.CAMPER: 9.0}
const KICK_FROM := 0.04 ## The least progress worth a kick.
const SWING_REACH := 1.75 ## Cells, centre to centre: a swing reaches (see Rules.ATTACK_REACH).
const HEAR_GENERATORS := 32.0 ## Cells: a generator being repaired is heard this far.
const CAMP_RANGE := 9.0 ## Cells from the hook the camper waits at.
const MAX_SEARCH := 30.0 ## Seconds of following one trail at most.
const TRACK_AGE := 5.0 ## Tracks younger than this (seconds) are worth following.

var me: PlayerCharacter
var input: PlayerInput
var style := Style.BALANCED
## How good it is (a row of BotSkill.TRAITS).
var skill: Dictionary = BotSkill.TRAITS[BotSkill.Level.HARD]:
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
var _lunge_after := 0.0 # seconds until it makes use of a chance to lunge
var _press_until := 0.0 # holds the button until then, whatever it thinks (the lunge is starting)
var _aim_error := 0.0 # radians its next swing goes wide
var _baited_pallet := -1 # the last pallet it tried to have dropped
var _plan_spot := Vector2.INF # where it runs to catch the mouse
var _plan_until := -INF
var _plan_name := ""
var _bluff: Array = [] # the way round it pretends to take, then the one it takes
var _bluff_turn := -INF # when it turns round
var _next_bluff := -INF
var _search_point := Vector2.INF
var _search_until := -INF
var _search_stood := 0.0 # seconds it has not got any further
var _search_limit := -INF
var _noise_point := Vector2.INF
var _repairs := {} # generator index -> clock when it was heard being repaired
var _respect_until := -INF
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


func _init(character: PlayerCharacter, character_input: PlayerInput, play_style: Style) -> void:
	me = character
	input = character_input
	style = play_style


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
	if skill["thinks_ahead"]:
		ChaseMap.of(world, objects).warm_up()
	if me.carrying:
		_carry(delta, world, objects)
		return
	var dying := _dying_mouse_in_view(world)
	if dying:
		_end_chase()
		_search_point = Vector2.INF
		_go_pick_up(dying, delta, world)
		return
	var seen := _visible_mice(world)
	var target := _pick_target(seen)
	if target:
		_search_point = Vector2.INF
		_chase(target, delta, world, objects)
		return
	if _target and _search_point == Vector2.INF:
		_start_search(_where_it_went(NavGrid.of(world)), 5.0)
	if _search_point != Vector2.INF and _clock < _search_until:
		_search(delta, world, objects)
		return
	_end_chase()
	_search_point = Vector2.INF
	if not _lockers_to_check.is_empty():
		_check_lockers(delta, world, objects)
		return
	if style == Style.CAMPER and _camp(delta, world, objects):
		return
	var lead := _visible_track()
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
		if _known(c) and c.is_in_play() and not c.ghost and Sight.can_see(me, c, world, input.aim):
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
			if c.is_in_play() and style == Style.CAMPER:
				_tunnel = c # unhooked: after it


func _pick_target(seen: Array[PlayerCharacter]) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_score := -INF
	for c in seen:
		if c.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED] or c.carried_by or c.locker_index >= 0:
			continue
		var distance := me.position.distance_to(c.position) / Rules.CELL_SIZE
		var score := -distance
		if c.health == Rules.Health.INJURED:
			score += 12.0 # one more hit downs it
		if c == _target:
			score += 15.0 # stay on the one being chased
		if c == _tunnel:
			score += 40.0
		if style == Style.CAMPER and c.hook_count > 0:
			score += 8.0 * c.hook_count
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
	_target_velocity = _target_velocity.lerp((target.position - _target_last) / maxf(delta, 0.001), 0.3)
	_target_last = target.position
	_target_at = target.position
	_target_seen = _clock
	_lockers_to_check.clear()
	var hits_left := 1 if target.health == Rules.Health.INJURED else 2
	if _clock - _chase_start > _tuned("give up", GIVE_UP[style]) * (0.7 if hits_left == 2 else 1.0) and target != _tunnel:
		reason = "give up the chase"
		_end_chase()
		_patrol_until = -INF
		_patrol(delta, world, objects)
		return
	var distance := me.position.distance_to(target.position) / Rules.CELL_SIZE
	# Aim a little ahead of a mouse running across the view.
	var lead := target.position + _target_velocity * Rules.ATTACK_WINDUP
	var to_target := me.position.direction_to(lead).rotated(_aim_error if me.attacking else 0.0)
	if _waiting_at_pallet(target, objects, distance):
		input.aim = to_target
		reason = "wait at pallet"
		return
	var spot := target.position
	if skill["thinks_ahead"]:
		_reader.follow(target.position, _clock)
		if _clock >= _plan_until and (ChaseMap.my_turn() or _clock > _plan_until + MouseBrain.MOST_LATE):
			_plan_until = _clock + 0.12 + skill["reaction"]
			_plan_chase(target, world, objects)
		spot = _plan_spot if _plan_spot != Vector2.INF else _head_off(target, NavGrid.of(world))
	elif distance > 6.0:
		spot -= _target_velocity * skill["reaction"] # runs to where it was a moment ago
	_go(spot, delta, world)
	if distance < 6.0 or skill["thinks_ahead"]: # (it never lets the mouse out of its sight)
		input.aim = to_target
	if me.can_hit() and Sight.can_see(me, target, world, input.aim):
		_aim_error = deg_to_rad(skill["aim_error"]) * randf_range(-1.0, 1.0)
		if distance < SWING_REACH:
			input.aim = to_target
			input.attack_presses += 1
		elif distance < LUNGE_FROM[style] and _clear_between(world, target):
			_lunge_after -= delta
			if _lunge_after <= 0.0:
				_lunge_after = maxf(skill["reaction"] - 0.1, 0.0)
				input.aim = to_target
				input.attack_presses += 1
				_press_until = _clock + 0.05
		else:
			_lunge_after = maxf(skill["reaction"] - 0.1, 0.0)
	elif me.attacking:
		input.attack_held = distance > SWING_REACH # keep lunging until in reach
	if _clock < _press_until:
		input.attack_held = true
	reason = "chase %s (%.0fs)%s" % [target.display_name, _clock - _chase_start, _plan_name]


## Where to run to catch `target`: at it, to where it will come by (cutting its way off),
## or, with something between the two that has a way round on either side, a bluff.
func _plan_chase(target: PlayerCharacter, world: WorldMap, objects: MatchObjects) -> void:
	var nav := NavGrid.of(world)
	_plan_spot = Vector2.INF
	_plan_name = ""
	var apart := me.position.distance_to(target.position) / Rules.CELL_SIZE
	if apart < 3.0 and nav.clear_line(me.position, target.position):
		_bluff.clear()
		return
	var crossings := ChaseReader.crossings_near(objects, target.position, 22.0)
	if _play_bluff(target, nav, crossings, apart):
		return
	if nav.clear_line(me.position, target.position, 0.3):
		return # (nothing to be clever about: _head_off())
	var chase_map := ChaseMap.of(world, objects)
	var mine := chase_map.starts(me.position, Rules.Role.CAT)
	var theirs := chase_map.starts(target.position, Rules.Role.MOUSE, 7)
	if mine.is_empty() or theirs.is_empty():
		return
	# It runs somewhere it can be met on the way?
	var refuges := objects.vaults.map(func(vault: Dictionary) -> Vector2: return vault["center"])
	for pallet: Dictionary in objects.pallets:
		if pallet["state"] != MatchObjects.PalletState.BROKEN:
			refuges.append(pallet["center"])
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


## The mouse waits on the far side of something to see which way the cat comes. So the cat
## sets off one way, and once the mouse runs, turns and meets it on the other side.
func _play_bluff(target: PlayerCharacter, nav: NavGrid, crossings: Array, apart: float) -> bool:
	if not _bluff.is_empty():
		if _clock < _bluff_turn:
			_plan_spot = _bluff[0]
			_plan_name = ", bluffing"
			return true
		if _clock < _bluff_turn + 0.6:
			_plan_spot = _bluff[1]
			_plan_name = ", turning back"
			return true
		_bluff.clear()
	if _clock < _next_bluff or apart > 14.0 or nav.clear_line(me.position, target.position):
		return false
	var round_it := ChaseReader.travel_time(nav.corners(me.position, target.position, true), Rules.Role.CAT, crossings)
	if round_it * Rules.CAT_SPEED < apart * 1.5 or not _reader.is_still():
		return false
	_next_bluff = _clock + randf_range(1.0, 2.0)
	if randf() > skill["cunning"]:
		return false
	_bluff = ChaseReader.both_sides(nav, me.position, target.position)
	if _bluff.is_empty():
		return false
	_bluff.shuffle()
	_bluff_turn = _clock + randf_range(0.3, 0.6)
	_plan_spot = _bluff[0]
	return true


## True if the straight line to the mouse has no wall (a lunge into a wall wastes it).
func _clear_between(world: WorldMap, target: PlayerCharacter) -> bool:
	return NavGrid.of(world).clear_line(me.position, target.position)


## Mind game at a standing pallet: the mouse waits next to it for the cat to come
## close enough to drop it on; the cat stops short and waits a moment instead.
func _waiting_at_pallet(target: PlayerCharacter, objects: MatchObjects, distance: float) -> bool:
	if _clock < _respect_until:
		return true
	var index := objects.pallet_near(target.position, MatchObjects.PalletState.UP)
	if skill["thinks_ahead"]:
		# It waits behind a standing pallet to drop it on the cat: run at it, stop short of it,
		# and the pallet falls on nobody.
		if index < 0 or index == _baited_pallet or not _reader.is_still() or distance > 7.5 or distance < 4.0:
			return false
		_baited_pallet = index
		if randf() < _tuned("respect", skill["cunning"]):
			_respect_until = _clock + randf_range(0.35, 0.55)
			return true
		return false
	if index < 0 or distance > 5.0 or distance < 2.6:
		return false
	if randf() < _tuned("respect", PALLET_RESPECT[style]) * 0.05: # decided over a few frames, not every one
		_respect_until = _clock + randf_range(0.6, 1.2)
		return true
	return false


func _end_chase() -> void:
	if _target and _target == _tunnel and not _target.is_in_play():
		_tunnel = null
	_target = null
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
			if randf() < _tuned("locker check", LOCKER_CHECK[style]):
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
	for option: Array in options.slice(0, 5):
		var spot := objects.hook_spot(option[1])
		var length := nav.way_length(me.position, spot, true)
		if not MapGenerator.same_level(me.position, spot):
			length += 12.0 # the stairs are on the way, but take a moment
		if style == Style.CAMPER and objects.hooks.filter(func(h: Dictionary) -> bool: return h["cell"] == objects.hooks[option[1]]["cell"]).size() == 4:
			length *= 0.6 # the basement hook
		if length < best_length:
			best_length = length
			best = option[1]
	_hook_choice = best
	_hook_choice_until = _clock + 2.0
	return best


## The camper stays near a hooked mouse, looking at it, until it is gone.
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
	if distance > CAMP_RANGE + 2.0:
		_go(hook_at, delta, world)
		return true
	if distance < CAMP_RANGE - 3.0:
		_go(me.position + hook_at.direction_to(me.position) * 4.0 * Rules.CELL_SIZE, delta, world)
		input.aim = me.position.direction_to(hook_at)
		return true
	_sweep_aim(delta, me.position.direction_to(hook_at)) # look around, mostly at the hook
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
		if me.position.distance_to(at) / Rules.CELL_SIZE < NOISE_RANGE[style] \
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
		return false
	_noise_done[str(NavGrid.cell_of(best) / 4)] = true
	_noise_point = best
	_go(best, delta, world)
	reason = "check a noise"
	return true


## A generator close by, begun and not regressing: to its nearest side, and a kick.
func _kick(delta: float, world: WorldMap, objects: MatchObjects) -> bool:
	if objects.powered:
		return false # (no more are needed)
	var best := -1
	var best_distance: float = _tuned("kick range", KICK_RANGE[style]) * Rules.CELL_SIZE
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		var distance := me.position.distance_to(generator["center"])
		if objects.can_kick(i) and _progress.get(i, 0.0) >= KICK_FROM and distance < best_distance \
				and MapGenerator.same_level(me.position, generator["center"]):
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
		_repairs.erase(best) # nobody here (any more)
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
		var score := since / 30.0 + progress * (3.0 if style == Style.PATROLLER else 1.5) - distance / 60.0
		if style == Style.PATROLLER:
			score -= distance / 60.0 # keeps close: a tight loop around its generators
			score += _neighbours(objects, i) * 0.4
		if style == Style.HUNTER:
			score += randf() * 1.5 # roams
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
