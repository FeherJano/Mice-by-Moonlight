class_name ChaseMap
extends RefCounted
## The map as somebody who has played it for years sees it: not cells, but the corners one
## runs round, the windows and the pallets, and how many seconds it is from one to the
## next. On this small net a chase can be played through in the head, many steps ahead
## (escape(), hunt()), which on the cells themselves would be far too slow.
##
## Everything is worked out when it is first needed and kept. warm_up() does it ahead of time,
## from the countdown on: the links a little every frame, the shortest ways on worker threads,
## so that nothing is left to do when a chase begins and the game never waits for it.

const MOST_STEPS := 14
const CORNER_GAP := 2.5 ## Cells: two corners closer than this are one spot.
const OPEN_GROUND := 7 ## Cells between spots where there is nothing to run round.
const LINK_REACH := 14.0
const MOST_LINKS := 10
const SAME_WAY := 0.97 ## Cosine: a spot behind another one in this direction is left out.
const FAR := 6.0 ## Seconds: further than this the cat is not followed.
const TICK := 0.05
const NEVER := 99.0
const WINDOW := -2 ## In a link, instead of the number of a pallet.
const CAT_CORNERS := 0.94 ## The cat cuts corners the net doesn't know: its times count this much.

const LINK_BUDGET := 1500 ## Microseconds a frame for the links.
const JOB_PARTS := 4 ## Worker threads at once, and how many goals each takes.
const JOB_GOALS := 24

const CAUGHT_LEAD := 0.5 ## Seconds: with the cat this close behind, a lunge lands.
const STANDING_LEAD := 0.8 ## ... and on one that stands from this far.
const SAFE_LEAD := 3.0 ## More than this is not worth anything any more.
const DROP_TIME := Rules.PALLET_DROP_TIME
const DROP_LEAD := 2.0 ## With the cat further behind than this no pallet is wasted.
const TO_REFUGE := 0.4 ## What a second of running to the nearest refuge costs, in seconds of lead.
const PALLET_WORTH := 0.6 ## What a pallet used up costs, in seconds of lead.

## What escape() knows of a way the mouse may run. Clocks are seconds from now.
enum {
	LEAD, ## Seconds the cat is behind at SPOT.
	SPOT,
	CLOCK,
	CAT_SPOT, ## The spot the cat comes to next, and when.
	CAT_CLOCK,
	CAT_FROM, ## The one it comes from (-1: from where it is now), and when it left.
	CAT_LEFT,
	FIRST, ## The first two spots of the way.
	SECOND,
	WAIT, ## Seconds the mouse stands still at first.
	PALLETS, ## Dropped on the way.
}

static var _current: ChaseMap
static var _planned_in := -1 # the frame somebody last made a plan in, see my_turn()

var spots := PackedVector2Array()
var _nav: NavGrid
var _objects: MatchObjects
var _by_block := {} # block of 8 x 8 cells -> spots in it
var _refuge_ways := {} # as _way_to, to the nearest window or standing pallet: {picky or not: ways}
var _picky := false # whether the one who plans now tells good places from bad ones
var _weakness := {} # spot beside an opening -> 0 (one can run round there for ever) to 1 (the cat is round at once)
var _rated := 0 # openings looked at for that
var _links: Array = [] # spot -> [[other spot, seconds (mouse), seconds (cat), pallet, -1 or WINDOW], ...], null until needed
var _crossings: Array = [] # spot -> the same, through a window or a pallet gap
var _way_to := {} # spot -> [seconds the cat needs from every spot, its next spot], see _ways_to()
var _pallet_states := PackedInt32Array()
var _outdated: Array = [] # spots whose ways a fallen or broken pallet has changed, nearest last
var _warm := 0
var _looked_in := -1 # the frame of the last _look_at_pallets()
var _warmed_in := -1 # the frame of the last warm_up()
var _linked := 0 # so many spots have their links
## All links one after another, for _spread(): those of spot k from first[k] to first[k + 1].
var _first := PackedInt32Array()
var _to := PackedInt32Array()
var _cat_time := PackedFloat32Array()
var _by_pallet := PackedInt32Array()
var _changes := 0 # how often pallets have changed
var _job := -1 # the WorkerThreadPool group at work
var _job_changes := 0
var _job_done: Array = [] # per part: [[goal, its ways], ...]


static func of(world: WorldMap, objects: MatchObjects) -> ChaseMap:
	var nav := NavGrid.of(world)
	if _current == null or _current._nav != nav or _current._objects != objects:
		if _current:
			_current._end_job()
		_current = ChaseMap.new(nav, objects)
		var gone := forget.bind(world)
		if not world.tree_exiting.is_connected(gone): # (the map itself knows nothing of the bots)
			world.tree_exiting.connect(gone)
	if _current._looked_in != Engine.get_process_frames():
		_current._looked_in = Engine.get_process_frames()
		_current._look_at_pallets()
	return _current


## Drops the net of `world`, which is going away.
static func forget(world: WorldMap) -> void:
	if _current and _current._nav.world == world:
		_current._end_job()
		_current = null


## True for the first who asks in a frame: planning takes milliseconds, so the bots do it
## one after another and not all in the same frame.
static func my_turn() -> bool:
	if _planned_in == Engine.get_process_frames():
		return false
	_planned_in = Engine.get_process_frames()
	return true


func _init(nav: NavGrid, objects: MatchObjects) -> void:
	_nav = nav
	_objects = objects
	for vault: Dictionary in objects.vaults:
		_add_opening(vault, Rules.VAULT_TIME_MEDIUM, Rules.VAULT_TIME_CAT, WINDOW)
	for k in objects.pallets.size():
		_pallet_states.append(objects.pallets[k]["state"])
		_add_opening(objects.pallets[k], 0.0, 0.0, k)
	for y in range(1, MapGenerator.height - 1):
		for x in range(1, MapGenerator.width - 1):
			if nav.is_open(Vector2i(x, y)) and _is_corner(Vector2i(x, y)):
				_add_spot(NavGrid.center_of(Vector2i(x, y)), CORNER_GAP)
	for y in range(OPEN_GROUND / 2, MapGenerator.height, OPEN_GROUND):
		for x in range(OPEN_GROUND / 2, MapGenerator.width, OPEN_GROUND):
			if _is_free(Vector2i(x, y)):
				_add_spot(NavGrid.center_of(Vector2i(x, y)), OPEN_GROUND * 0.7)


func _is_free(cell: Vector2i) -> bool:
	return _nav.is_open(cell) and not _nav.grid_for(true).is_point_solid(cell)


## A cell one runs round: only the one across its corner is blocked.
func _is_corner(cell: Vector2i) -> bool:
	if not _is_free(cell):
		return false
	for way: Vector2i in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		if not _is_free(cell + way) and _is_free(cell + Vector2i(way.x, 0)) and _is_free(cell + Vector2i(0, way.y)):
			return true
	return false


func _add_spot(at: Vector2, gap: float) -> int:
	var block := Vector2i((at / Rules.CELL_SIZE / 8.0).floor())
	if gap > 0.0:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				for other: int in _by_block.get(block + Vector2i(dx, dy), []):
					if spots[other].distance_to(at) < gap * Rules.CELL_SIZE:
						return other
	spots.append(at)
	_links.append(null)
	_crossings.append([])
	_by_block.get_or_add(block, []).append(spots.size() - 1)
	return spots.size() - 1


## Both sides of a window or a pallet gap, and the way through between them.
func _add_opening(opening: Dictionary, mouse_time: float, cat_time: float, pallet: int) -> void:
	var sides: Array[int] = []
	for side in [-1.5, 1.5]:
		var at: Vector2 = opening["center"] + opening["across"] * side * Rules.CELL_SIZE
		if not _nav.is_open(NavGrid.cell_of(at)):
			return
		sides.append(_add_spot(at, 1.6)) # (a window two cells wide is one window)
	for k in 2:
		if _crossings[sides[k]].any(func(link: Array) -> bool: return link[0] == sides[1 - k]):
			continue
		var run := 3.0 if pallet >= 0 else 1.5 # (the rest of the way is part of the vault)
		_crossings[sides[k]].append([sides[1 - k], mouse_time + run / Rules.MOUSE_RUN_SPEED,
			cat_time + run / Rules.CAT_SPEED, pallet])


## Where one can run to straight from spot `k`, and how long it takes.
func links(k: int) -> Array:
	if _links[k] != null:
		return _links[k]
	var found: Array = []
	for near: Array in _in_reach(spots[k], MOST_LINKS, Rules.PLAYER_RADIUS):
		if near[1] != k:
			found.append([near[1], near[0] / Rules.MOUSE_RUN_SPEED, near[0] / Rules.CAT_SPEED * CAT_CORNERS, -1])
	found.append_array(_crossings[k])
	_links[k] = found
	return found


## The spots in a straight line from `at`, nearest first: [cells, spot] each. Of several in
## the same direction only the nearest, since the way to the others leads by it.
func _in_reach(at: Vector2, most: int, radius: float) -> Array:
	var block := Vector2i((at / Rules.CELL_SIZE / 8.0).floor())
	var near: Array = []
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			for other: int in _by_block.get(block + Vector2i(dx, dy), []):
				var cells := spots[other].distance_to(at) / Rules.CELL_SIZE
				if cells < LINK_REACH:
					near.append([cells, other])
	near.sort()
	var found: Array = []
	var taken: Array[Vector2] = []
	for entry: Array in near:
		var way := at.direction_to(spots[entry[1]])
		if entry[0] > 1.0 and taken.any(func(other: Vector2) -> bool: return other.dot(way) > SAME_WAY):
			continue
		if _nav.clear_line(at, spots[entry[1]], radius) and not _through_pallet(at, spots[entry[1]]):
			found.append(entry)
			if entry[0] > 1.0:
				taken.append(way)
			if found.size() >= most:
				break
	return found


## A pallet may fall there, so the way through its gap is a link of its own.
func _through_pallet(from: Vector2, to: Vector2) -> bool:
	for pallet: Dictionary in _objects.pallets:
		if pallet["center"].distance_squared_to(from) > (LINK_REACH + 2.0) ** 2 * Rules.CELL_SIZE ** 2:
			continue
		var across: Vector2 = pallet["across"]
		var a: float = (from - pallet["center"]).dot(across)
		var b: float = (to - pallet["center"]).dot(across)
		if a * b < 0.0:
			var crossed := from.lerp(to, a / (a - b))
			if crossed.distance_to(pallet["center"]) < 2.0 * Rules.CELL_SIZE:
				return true
	return false


## A pallet that fell or broke changes the ways round it: they are worked out again one by
## one (warm_up()), the nearest first, and until then the old ones have to do.
func _look_at_pallets() -> void:
	for k in _objects.pallets.size():
		var state: int = _objects.pallets[k]["state"]
		if _pallet_states[k] == state:
			continue
		_pallet_states[k] = state
		_refuge_ways = {}
		_changes += 1
		var center: Vector2 = _objects.pallets[k]["center"]
		var old: Array = _way_to.keys().map(func(spot: int) -> Array: return [-spots[spot].distance_squared_to(center), spot])
		old.sort()
		_outdated = old.map(func(entry: Array) -> int: return entry[1])


## Goes on with the work ahead of time; every bot may ask for it, it is done once a frame.
func warm_up() -> void:
	if _warmed_in == Engine.get_process_frames():
		return
	_warmed_in = Engine.get_process_frames()
	if not _is_rated() and _nav.mesh_ready() and _warmed_in % 2 == 0:
		_rate_next()
		return
	if _first.is_empty():
		var enough := Time.get_ticks_usec() + LINK_BUDGET
		while _linked < spots.size() and Time.get_ticks_usec() < enough:
			links(_linked)
			_linked += 1
		if _linked == spots.size():
			_line_up_links()
		return
	if _job >= 0:
		if WorkerThreadPool.is_group_task_completed(_job):
			_end_job()
			_take_over()
		return
	var parts: Array = []
	for part in JOB_PARTS:
		var goals := PackedInt32Array()
		while goals.size() < JOB_GOALS:
			if not _outdated.is_empty():
				goals.append(_outdated.pop_back())
			elif _warm < spots.size():
				if not _way_to.has(_warm):
					goals.append(_warm)
				_warm += 1
			else:
				break
		if not goals.is_empty():
			parts.append(goals)
	if parts.is_empty():
		return
	_job_changes = _changes
	_job_done = parts.map(func(_goals: PackedInt32Array) -> Array: return [])
	_job = WorkerThreadPool.add_group_task(_work.bind(parts, _job_done, _first, _to, _cat_time, _by_pallet, _down()),
		parts.size(), -1, false, "chase map")


## On a worker thread: the ways to the goals of one part. It only touches what it was given.
static func _work(part: int, parts: Array, done: Array, first: PackedInt32Array, to: PackedInt32Array,
		cat_time: PackedFloat32Array, by_pallet: PackedInt32Array, down: PackedByteArray) -> void:
	for goal: int in parts[part]:
		done[part].append([goal, _spread(PackedInt32Array([goal]), first, to, cat_time, by_pallet, down)])


func _end_job() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_job)
	_job = -1


func _take_over() -> void:
	for part: Array in _job_done:
		for found: Array in part:
			if _job_changes == _changes:
				_way_to[found[0]] = found[1]
				continue
			if not _way_to.has(found[0]): # (a pallet fell meanwhile: better than nothing)
				_way_to[found[0]] = found[1]
			_outdated.append(found[0])
	_job_done = []


func _line_up_links() -> void:
	while _linked < spots.size():
		links(_linked)
		_linked += 1
	for k in spots.size():
		_first.append(_to.size())
		for link: Array in _links[k]:
			_to.append(link[0])
			_cat_time.append(link[2])
			_by_pallet.append(link[3])
	_first.append(_to.size())


## Per pallet: 1 if it lies in the way.
func _down() -> PackedByteArray:
	var down := PackedByteArray()
	for pallet: Dictionary in _objects.pallets:
		down.append(1 if pallet["state"] == MatchObjects.PalletState.DOWN else 0)
	return down


func _ways_to(goal: int) -> Array:
	if not _way_to.has(goal):
		_way_to[goal] = _find_ways_to(goal)
	return _way_to[goal]


## For every spot, how many seconds the cat needs from there to spot `goal`, and where it
## goes next: the shortest ways, spreading out from the goal.
func _find_ways_to(goal: int) -> Array:
	return _spread_from(PackedInt32Array([goal]))


## Seconds of running from spot `k` to the nearest window or standing pallet.
## (For who is picky a weak place counts as farther off: BotTuning "weak_loop".)
func _refuge_away(k: int) -> float:
	var picky := _picky and _is_rated()
	if not _refuge_ways.has(picky):
		var refuges := PackedInt32Array()
		var starts_at := PackedFloat32Array()
		for spot in spots.size():
			for link: Array in _crossings[spot]:
				if link[3] == WINDOW or _objects.pallets[link[3]]["state"] == MatchObjects.PalletState.UP:
					refuges.append(spot)
					starts_at.append(_weakness.get(spot, 0.5) * BotTuning.number("weak_loop") if picky else 0.0)
					break
		_refuge_ways[picky] = _spread_from(refuges, starts_at)
	return minf(_refuge_ways[picky][0][k], FAR)


func _is_rated() -> bool:
	return _rated >= _objects.vaults.size() + _objects.pallets.size()


## How good the next window or pallet is for running round and round.
func _rate_next() -> void:
	var openings: Array = _objects.vaults + _objects.pallets
	var opening: Dictionary = openings[_rated]
	_rated += 1
	var weak := 1.0 - PalletGame.loop_strength(_nav, _objects, opening)
	for side: float in [-1.5, 1.5]:
		for near: Array in _in_reach(opening["center"] + opening["across"] * side * Rules.CELL_SIZE, 1, 0.1):
			_weakness[near[1]] = minf(_weakness.get(near[1], 1.0), weak)
	_refuge_ways.erase(true)


func _spread_from(goals: PackedInt32Array, starts_at := PackedFloat32Array()) -> Array:
	if _first.is_empty():
		_line_up_links()
	return _spread(goals, _first, _to, _cat_time, _by_pallet, _down(), starts_at)


## [seconds from every spot to the nearest of `goals`, the next spot on the way]. `starts_at`: seconds
## each goal counts for by itself.
static func _spread(goals: PackedInt32Array, first: PackedInt32Array, to: PackedInt32Array, cat_time: PackedFloat32Array,
		by_pallet: PackedInt32Array, down: PackedByteArray, starts_at := PackedFloat32Array()) -> Array:
	var seconds := PackedFloat32Array()
	seconds.resize(first.size() - 1)
	seconds.fill(NEVER)
	var next := PackedInt32Array()
	next.resize(first.size() - 1)
	next.fill(-1)
	var waiting: Array = [] # spots by the tick they are reached in
	waiting.resize(ceili(FAR / TICK) + 1)
	for k in goals.size():
		var at := starts_at[k] if not starts_at.is_empty() else 0.0
		seconds[goals[k]] = at
		if waiting[int(at / TICK)] == null:
			waiting[int(at / TICK)] = []
		waiting[int(at / TICK)].append(goals[k])
	for tick in waiting.size():
		if waiting[tick] == null:
			continue
		var here: Array = waiting[tick]
		var i := 0
		while i < here.size():
			var k: int = here[i]
			i += 1
			var from := seconds[k]
			if int(from / TICK) != tick:
				continue # (a shorter way was found since)
			for link in range(first[k], first[k + 1]):
				var time := from + cat_time[link]
				if by_pallet[link] >= 0 and down[by_pallet[link]] == 1:
					time += Rules.PALLET_BREAK_TIME
				var other := to[link]
				if time < seconds[other] - 0.001 and time < FAR:
					seconds[other] = time
					next[other] = k
					var then := int(time / TICK)
					if waiting[then] == null:
						waiting[then] = []
					waiting[then].append(other)
	return [seconds, next]


## The spots someone at `at` can start for: [spot, seconds until there] each.
func starts(at: Vector2, role: Rules.Role, most := 12) -> Array:
	var speed := Rules.CAT_SPEED if role == Rules.Role.CAT else Rules.MOUSE_RUN_SPEED
	return _in_reach(at, most, 0.2).map(func(near: Array) -> Array: return [near[1], near[0] / speed])


## Plays the chase through for a mouse that can start for `mouse_starts` with the cat able
## to start for `cat_starts`, `horizon` seconds ahead, keeping the `width` best ways at each step.
## The cat always knows where the mouse is going and takes the shortest way there: a plan
## that works against it works against any cat. `blocked`: windows this mouse can't use.
## `keep`: the spot it is running to already, changed only for something really better.
## `crowd`: [way, seconds of lead it gives up not to go that way] each (the teammates close by).
## `picky`: it makes for places where it can run round for long, and for weak ones only in need.
## Returns [seconds of lead at the end (less than 0: caught on the way), first spot, second
## spot, how long it waits before starting].
func escape(mouse_starts: Array, cat_starts: Array, horizon: float, width: int, waits: Array = [0.0],
		keep := -1, crowd: Array = [], picky := false) -> Array:
	var best := [-INF, -1, -1, 0.0]
	_picky = picky
	var from_here := spots[mouse_starts[0][0]]
	var shy := {} # first spot -> what it costs that others go that way
	for start: Array in mouse_starts if not crowd.is_empty() else []:
		shy[start[0]] = crowd.reduce(func(sum: float, other: Array) -> float:
			return sum + other[1] * 0.5 * maxf(other[0].dot(from_here.direction_to(spots[start[0]])), 0.0), 0.0)
	# With the cat right behind it already, a mouse has to make do with less.
	var behind: float = seconds_from(nearest_start(cat_starts, mouse_starts[0][0]), mouse_starts[0][0]) - mouse_starts[0][1]
	var caught := clampf(behind - 0.2, 0.12, CAUGHT_LEAD)
	var ways: Array = [] # (arrays, not objects: this runs hundreds of times a second)
	var states := _pallet_states
	_refuge_away(0)
	var refuge: PackedFloat32Array = _refuge_ways[picky and _is_rated()][0]
	if _first.is_empty():
		_line_up_links()
	for wait: float in waits:
		for start: Array in mouse_starts:
			var time: float = start[1] + wait
			var first: Array = nearest_start(cat_starts, start[0])
			var lead: float = minf(seconds_from(first, start[0]) - time, FAR)
			if lead < caught or wait > 0.0 and lead < STANDING_LEAD:
				_keep_better(best, _when_caught(time + lead, start[0], start[0], -1, wait, keep, shy))
				continue
			ways.append([lead, start[0], time, first[0], first[1], -1, 0.0, start[0], -1, wait, 0])
	for step in MOST_STEPS:
		var further := {}
		for way: Array in ways:
			var from: int = way[SPOT]
			var now: float = way[CLOCK]
			var stuck := true
			for link: Array in _links[from]:
				var to: int = link[0]
				var pallet: int = link[3]
				var down: bool = pallet >= 0 and states[pallet] == MatchObjects.PalletState.DOWN
				var time: float = now + link[1] + (Rules.VAULT_TIME_MEDIUM if down else 0.0)
				var ways_there: Array = _way_to[to] if _way_to.has(to) else _ways_to(to)
				var seconds: PackedFloat32Array = ways_there[0]
				var cat: int = way[CAT_SPOT]
				var cat_at: float = way[CAT_CLOCK]
				var cat_from: int = way[CAT_FROM]
				var cat_left: float = way[CAT_LEFT]
				if cat_at > now: # between two spots: it can turn round there as well
					if cat_from >= 0:
						var back: float = now + (now - cat_left)
						if back + seconds[cat_from] < cat_at + seconds[cat]:
							cat_left = cat_at - 2.0 * (cat_at - now)
							cat = cat_from
							cat_from = way[CAT_SPOT]
							cat_at = back
					else:
						for start: Array in cat_starts:
							var there: float = start[1] + now * (0.0 if start[0] == cat else 1.6)
							if there + seconds[start[0]] < cat_at + seconds[cat]:
								cat = start[0]
								cat_at = there
				while cat_at < time and cat != to: # the cat comes on while the mouse runs
					var next: int = ways_there[1][cat]
					if next < 0:
						break
					cat_from = cat
					cat_left = cat_at
					cat_at += seconds[cat] - seconds[next]
					cat = next
				var lead: float = cat_at + seconds[cat] - time
				var used: int = way[PALLETS]
				if pallet >= 0 and used == 0 and lead < DROP_LEAD and lead > 0.0 \
						and states[pallet] == MatchObjects.PalletState.UP:
					# Dropping it behind itself, if the cat is coming through here.
					if _ways_to(from)[0][way[CAT_SPOT]] + link[2] < seconds[way[CAT_SPOT]] + 0.1:
						var gain := Rules.PALLET_BREAK_TIME - DROP_TIME + (Rules.PALLET_STUN_TIME if lead < 0.8 else 0.0)
						lead += gain
						cat_at += gain
						used = 1
				if lead < caught:
					continue
				stuck = false
				lead = minf(lead, FAR)
				var second: int = way[SECOND] if way[SECOND] >= 0 else to
				if time >= horizon or step == MOST_STEPS - 1: # still free: how good is that?
					var worth: float = minf(lead, SAFE_LEAD) + lead * 0.1 - used * PALLET_WORTH - way[WAIT] * 0.1
					if way[FIRST] == keep:
						worth += 0.3
					worth -= _refuge_away(to) * TO_REFUGE
					for other: Array in crowd:
						worth -= other[1] * 0.5 * maxf(other[0].dot(from_here.direction_to(spots[to])), 0.0)
					worth -= shy.get(way[FIRST], 0.0)
					if worth > best[0]:
						best = [worth, way[FIRST], second, way[WAIT]]
				elif not further.has(to) or further[to][LEAD] < lead:
					further[to] = [lead, to, time, cat, cat_at, cat_from, cat_left, way[FIRST], second, way[WAIT], used]
			if stuck:
				_keep_better(best, _when_caught(now + way[LEAD], from, way[FIRST], way[SECOND], way[WAIT], keep, shy))
		if further.is_empty():
			return best
		ways = further.values()
		if ways.size() > width: # the best ones go on
			var order: Array = [] # [how bad, which] (sorted without a call back into the script)
			for k in ways.size():
				order.append([minf(refuge[ways[k][SPOT]], FAR) * TO_REFUGE - ways[k][LEAD], k])
			order.sort()
			ways = order.slice(0, width).map(func(entry: Array) -> Array: return ways[entry[1]])
	return best


## The answer of escape() for a way on which the cat has the mouse at `time`, near spot `at`: the later the better.
func _when_caught(time: float, at: int, first: int, second: int, wait: float, keep: int, shy: Dictionary) -> Array:
	return [time - 20.0 - _refuge_away(at) * TO_REFUGE + (0.4 if first == keep else 0.0) - shy.get(first, 0.0), first, second, wait]


## Where to stand behind the standing pallet `index` if a cat at `cat_starts`, on its way to
## `from`, comes through its gap in the next `soon` seconds; Vector2.INF if it does not.
func ambush(index: int, from: Vector2, cat_starts: Array, soon: float) -> Vector2:
	var center: Vector2 = _objects.pallets[index]["center"]
	var here := -1
	var gap: Array = []
	for near: Array in _in_reach(from, 4, 0.2):
		for link: Array in _crossings[near[1]]:
			if link[3] == index:
				here = near[1]
				gap = link
	if here < 0:
		return Vector2.INF
	var first: Array = nearest_start(cat_starts, here)
	var time := seconds_from(first, here)
	if time > soon or seconds_from(first, gap[0]) + gap[2] > time + 0.1:
		return Vector2.INF
	return center + (spots[here] - center) * 0.9


## Where a cat at `cat_starts` should run so that a mouse at `mouse_starts`, however well it
## plays, gets away the least: [how well it can still do (see escape()), spot].
func hunt(cat_starts: Array, mouse_starts: Array, horizon: float, width: int) -> Array:
	var best := [INF, -1]
	for start: Array in cat_starts:
		var answer: Array = escape(mouse_starts, [start], horizon, width)
		if answer[0] < best[0]:
			best = [answer[0], start[0]]
	return best


## The cat's seconds to spot `goal` by way of `start`.
func seconds_from(start: Array, goal: int) -> float:
	return start[1] + _ways_to(goal)[0][start[0]]


## The one of `mine` from which spot `goal` is reached first.
func nearest_start(mine: Array, goal: int) -> Array:
	var seconds: PackedFloat32Array = _ways_to(goal)[0]
	var best: Array = mine[0]
	for start: Array in mine:
		if start[1] + seconds[start[0]] < best[1] + seconds[best[0]]:
			best = start
	return best


static func _keep_better(best: Array, other: Array) -> void:
	if other[0] > best[0]:
		for k in 4:
			best[k] = other[k]
