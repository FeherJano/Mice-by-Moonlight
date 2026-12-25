class_name PathFollower
extends RefCounted
## Walks a bot along a NavGrid path: finds the path again when the goal moves or
## now and then, cuts corners where the way is clear, presses Space in front of a
## vault (or a dropped pallet the cat has to break), and wriggles free when stuck.

const REPATH_TIME := 0.8
const STUCK_TIME := 0.7
const LOOK_AHEAD := 5

## Paths for the cat (it can't vault a dropped pallet, it breaks it).
var as_cat := false
## Length of the last path found, in cells (INF if none).
var last_length := INF

var _points := PackedVector2Array()
var _index := 0
var _goal := Vector2.INF
var _age := 0.0
var _stuck_time := 0.0
var _last_position := Vector2.INF
var _nudge_left := 0.0
var _nudge := Vector2.ZERO
var _space_wait := 0.0


func _init(for_cat := false) -> void:
	as_cat = for_cat


## The path being followed (world positions), from the next point on.
func points() -> PackedVector2Array:
	return _points.slice(_index)


func reset() -> void:
	_points = PackedVector2Array()
	_goal = Vector2.INF


## One frame toward `goal`: returns [direction (unit or zero), press Space (bool)].
func steer(me: PlayerCharacter, goal: Vector2, delta: float, world: WorldMap) -> Array:
	var nav := NavGrid.of(world)
	_age += delta
	_space_wait = maxf(_space_wait - delta, 0.0)
	var lost := _index < _points.size() and me.position.distance_to(_points[_index]) > 3.0 * Rules.CELL_SIZE
	if _goal == Vector2.INF or goal.distance_to(_goal) > 1.5 * Rules.CELL_SIZE or _age > REPATH_TIME \
			or _index >= _points.size() or lost:
		_points = nav.path(me.position, goal, as_cat)
		_index = 0
		_goal = goal
		_age = 0.0
		last_length = NavGrid.length_of(_points)
	if _points.is_empty():
		var straight := goal - me.position
		return [straight.normalized() if straight.length() > 4.0 else Vector2.ZERO, false]

	while _index < _points.size() - 1 and me.position.distance_to(_points[_index]) < 0.55 * Rules.CELL_SIZE:
		_index += 1
	var press := false
	if nav.is_vault_point(_points[_index]): # a vault (or a dropped pallet) right ahead
		if me.position.distance_to(_points[_index]) < 1.4 * Rules.CELL_SIZE and _space_wait <= 0.0:
			press = true
			_space_wait = 0.6
		return [(_points[_index] - me.position).normalized(), press]

	var target := _index
	for k in range(_index + 1, mini(_index + LOOK_AHEAD, _points.size())):
		if not nav.clear_line(me.position, _points[k]):
			break
		target = k
	var aim := _points[target]
	if target == _points.size() - 1 and NavGrid.cell_of(goal) == NavGrid.cell_of(aim):
		aim = goal # the last bit: to the exact spot
	var direction := aim - me.position
	if direction.length() < 0.15 * Rules.CELL_SIZE:
		return [Vector2.ZERO, false]
	direction = direction.normalized()

	# Stuck (on a corner, a character, a pallet being dropped): sidestep for a moment.
	if _last_position != Vector2.INF and me.position.distance_to(_last_position) < 0.4 * delta * Rules.CELL_SIZE:
		_stuck_time += delta
	else:
		_stuck_time = maxf(_stuck_time - delta, 0.0)
	_last_position = me.position
	if _stuck_time > STUCK_TIME:
		_stuck_time = 0.0
		_nudge_left = 0.35
		_nudge = Vector2(-direction.y, direction.x) * (1.0 if randf() < 0.5 else -1.0)
		_age = REPATH_TIME # find the way again afterwards
	if _nudge_left > 0.0:
		_nudge_left -= delta
		direction = (direction * 0.3 + _nudge).normalized()
	return [direction, press]
