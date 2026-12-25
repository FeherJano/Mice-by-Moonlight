class_name ChaseReader
extends RefCounted
## What a bot works out about the one it chases, or runs from. It only knows what its
## owner tells it (follow(): where the other one was seen), never more.
##
## The one question behind every trick is who gets where first. A mouse that reaches a
## corner before the cat can is safe there; a cat that reaches it first has cut the mouse
## off. travel_time() answers that, vaults and pallets included.

const STEP := 0.1 ## Seconds between two remembered spots.
const REMEMBERED := 80
const CLOSED_LOOP := 2.2 ## Cells: back this near to where it was, it runs in circles.

## Where the other one was seen, oldest first: [position, clock] each.
var trail: Array = []
var velocity := Vector2.ZERO ## Pixels a second.
var reaction := 0.0 ## Seconds this bot lags behind.

var _last := Vector2.INF
var _last_clock := -INF


## The other one is seen at `position` now.
func follow(position: Vector2, clock: float) -> void:
	var passed := clock - _last_clock
	if passed > 0.5: # lost for a while: its way until then says nothing any more
		trail.clear()
		velocity = Vector2.ZERO
	elif passed > 0.0:
		var weight := 1.0 - exp(-passed / maxf(0.05 + reaction, 0.01))
		velocity = velocity.lerp((position - _last) / passed, weight)
	_last = position
	_last_clock = clock
	if trail.is_empty() or clock - trail[-1][1] >= STEP:
		trail.append([position, clock])
		if trail.size() > REMEMBERED:
			trail.pop_front()


func is_still() -> bool:
	return velocity.length() < 2.5 * Rules.CELL_SIZE


## Where in its trail it ran by the place it is at now, the same way round; -1 if it does
## not run in circles. What it did from there on it will likely do again.
func lap_start() -> int:
	if trail.size() < 14 or is_still():
		return -1
	var now: Vector2 = trail[-1][0]
	for k in range(trail.size() - 12, 0, -1):
		var at: Vector2 = trail[k][0]
		if at.distance_to(now) < CLOSED_LOOP * Rules.CELL_SIZE \
				and (at - trail[k - 1][0]).normalized().dot(velocity.normalized()) > 0.5:
			return k
	return -1


## Where it will likely be every `every` seconds from now, `count` times: once more round
## the same loop, or on the way to whichever of `refuges` (pallets and windows) it is
## heading for, or straight on.
func expected_way(nav: NavGrid, refuges: Array, every: float, count: int) -> PackedVector2Array:
	var now: Vector2 = trail[-1][0]
	var ahead := PackedVector2Array([now])
	var lap := lap_start()
	if lap >= 0:
		for k in range(lap, trail.size()):
			ahead.append(trail[k][0])
	else:
		var heading := velocity.normalized()
		var best := INF
		var goal := now + heading * 8.0 * Rules.CELL_SIZE
		for refuge: Vector2 in refuges:
			var off := absf(heading.angle_to(refuge - now))
			var far := now.distance_to(refuge) / Rules.CELL_SIZE
			if off > deg_to_rad(50.0) or far < 1.5:
				continue
			if far * (1.0 + off * 2.0) < best:
				best = far * (1.0 + off * 2.0)
				goal = refuge + heading * 2.0 * Rules.CELL_SIZE # (it will not stop there)
		ahead.append_array(nav.corners(now, goal, false))
	return walk_along(ahead, maxf(velocity.length(), 4.0 * Rules.CELL_SIZE) * every, count)


## `count` points on `way`, `gap` pixels apart; the last ones may all be its end.
static func walk_along(way: PackedVector2Array, gap: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var left := gap
	for k in range(1, way.size()):
		var from := way[k - 1]
		var length := from.distance_to(way[k])
		while left <= length and points.size() < count:
			points.append(from.lerp(way[k], left / length) if length > 0.0 else from)
			left += gap
		left -= length
	while points.size() < count:
		points.append(way[-1])
	return points


## Seconds `role` needs along `way` (NavGrid.corners()): running, and climbing through the
## `crossings` on it (crossings_near()). INF if there is no way.
static func travel_time(way: PackedVector2Array, role: Rules.Role, crossings: Array) -> float:
	if way.size() < 2:
		return INF
	var cat := role == Rules.Role.CAT
	var time := NavGrid.length_of(way) / (Rules.CAT_SPEED if cat else Rules.MOUSE_RUN_SPEED)
	for crossing: Array in crossings:
		for k in range(1, way.size()):
			if Geometry2D.get_closest_point_to_segment(crossing[0], way[k - 1], way[k]).distance_squared_to(crossing[0]) < 100.0:
				time += crossing[1 if cat else 2]
				break
	return time


## The windows, gaps and dropped pallets within `cells` of `point`: [middle, seconds they
## cost the cat, seconds they cost a mouse].
static func crossings_near(objects: MatchObjects, point: Vector2, cells: float) -> Array:
	var found: Array = []
	var reach := cells * Rules.CELL_SIZE
	for vault: Dictionary in objects.vaults:
		if point.distance_to(vault["center"]) < reach:
			found.append([vault["center"], Rules.VAULT_TIME_CAT, Rules.VAULT_TIME_MEDIUM])
	for pallet: Dictionary in objects.pallets:
		if pallet["state"] == MatchObjects.PalletState.DOWN and point.distance_to(pallet["center"]) < reach:
			found.append([pallet["center"], Rules.PALLET_BREAK_TIME, Rules.VAULT_TIME_MEDIUM])
	return found


## The two ways round whatever stands between `from` and `to`: a spot to go by on either
## side. Empty if one side has no way.
static func both_sides(nav: NavGrid, from: Vector2, to: Vector2) -> Array:
	var side := (to - from).orthogonal().normalized() * Rules.CELL_SIZE
	var middle := (from + to) / 2.0
	var spots: Array = []
	for way in [-1.0, 1.0]:
		for far in [5.0, 9.0, 13.0]:
			var spot: Vector2 = middle + side * way * far
			if nav.is_open(NavGrid.cell_of(spot)) and nav.clear_line(from, spot):
				spots.append(spot)
				break
	return spots if spots.size() == 2 else []
