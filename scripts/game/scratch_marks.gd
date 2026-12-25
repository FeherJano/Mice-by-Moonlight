class_name ScratchMarks
extends Node2D
## Tracks only the cat sees: scratch marks behind a running mouse and drops of blood
## from an injured, dying or carried mouse. They fade over Rules.SCRATCH_TIME and
## Rules.BLOOD_TIME, and lie under the fog: the cat sees them where it sees the ground.
##
## The server makes them and sends them only to the cats' peers (so a mouse's
## client never gets them). In a dev test run they are kept on this peer and drawn
## whenever the controlled character is the cat.

enum Kind { SCRATCH, BLOOD }

const SCRATCH_COLOR := Color(0.95, 0.35, 0.3)
const BLOOD_COLOR := Color(0.55, 0.02, 0.05)
const MAX_MARKS := 800

## Characters node of the game scene, set by game.gd.
var characters: Node

var _marks: Array = [] # [kind, position, angle, age, lifetime]
var _timers := {} # "kind id" -> seconds until the next mark, server


## Dev test: wipe every mark.
func clear() -> void:
	_marks.clear()
	queue_redraw()


## The marks on this peer: [kind, position, angle, age, lifetime] each (for the cat bot).
func marks() -> Array:
	return _marks


func count(kind := -1) -> int:
	return _marks.filter(func(mark: Array) -> bool: return kind < 0 or mark[0] == kind).size()


func _process(delta: float) -> void:
	for mark: Array in _marks:
		mark[3] += delta
	_marks = _marks.filter(func(mark: Array) -> bool: return mark[3] < mark[4])
	if characters and multiplayer.is_server():
		_make_marks(delta)
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	visible = me != null and me.role == Rules.Role.CAT
	if visible:
		queue_redraw()


## Server: new marks for running and bleeding mice.
func _make_marks(delta: float) -> void:
	for node in characters.get_children():
		var mouse := node as PlayerCharacter
		if mouse.role != Rules.Role.MOUSE:
			continue
		var bleeding := (mouse.health == Rules.Health.INJURED or mouse.health == Rules.Health.DYING) \
			and mouse.posture != Rules.Posture.HIDING
		_tick(Kind.SCRATCH, mouse, mouse.running and not mouse.on_socks(), Rules.SCRATCH_INTERVAL, delta)
		_tick(Kind.BLOOD, mouse, bleeding, Rules.BLOOD_INTERVAL, delta)


## Server: a mark of something that runs like a mouse (ToyMice) at `at`, on its way `way`.
func mark_run(at: Vector2, way: Vector2) -> void:
	_send(Kind.SCRATCH, _scratch_spot(at, way), randf() * TAU, Rules.SCRATCH_TIME)


func _tick(kind: Kind, mouse: PlayerCharacter, active: bool, interval: float, delta: float) -> void:
	var key := "%d %d" % [kind, mouse.peer_id]
	if not active:
		_timers.erase(key)
		return
	var left: float = _timers.get(key, 0.0) - delta
	if left <= 0.0:
		left += interval
		var at := _scratch_spot(mouse.position, mouse.facing) if kind == Kind.SCRATCH else \
			mouse.position + (Vector2(-mouse.facing.y, mouse.facing.x) * randf_range(-0.3, 0.3)
				- mouse.facing * randf_range(0.0, 0.8)) * Rules.CELL_SIZE
		_send(kind, at, randf() * TAU, Rules.SCRATCH_TIME if kind == Kind.SCRATCH else Rules.BLOOD_TIME)
	_timers[key] = left


## Where a scratch mark of a mouse running along `way` at `from` appears: scattered around its path,
## sometimes straying into a way it did not take (so at a fork the cat can't tell
## at a glance where it went). Always on open ground the mouse could reach in a
## straight line, on its level.
func _scratch_spot(from: Vector2, way: Vector2) -> Vector2:
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	var side := Vector2(-way.y, way.x)
	for attempt in 8:
		var offset: Vector2
		if randf() < Rules.SCRATCH_STRAY_CHANCE:
			offset = Vector2.from_angle(randf() * TAU) * randf_range(1.2, Rules.SCRATCH_STRAY_REACH)
		else:
			offset = side * randf_range(-Rules.SCRATCH_SPREAD, Rules.SCRATCH_SPREAD) \
				+ way * randf_range(-1.4, 0.8)
		var at := from + offset * Rules.CELL_SIZE
		if world == null or _open_line(world, from, at):
			return at
	return from - way * randf_range(0.0, 0.6) * Rules.CELL_SIZE


## True if the straight way from `from` to `to` is open ground (nothing that stops
## walking), on one level.
static func _open_line(world: WorldMap, from: Vector2, to: Vector2) -> bool:
	if not MapGenerator.same_level(from, to):
		return false
	var steps := maxi(ceili(from.distance_to(to) / 4.0), 1)
	for k in steps + 1:
		var cell := NavGrid.cell_of(from.lerp(to, float(k) / steps))
		if not MapGenerator.is_inside(cell) or world.blocks_movement(cell) or world.kind_at(cell) == WallKind.AIR:
			return false
	return true


## Server: to every cat's peer (this one included, if it plays a cat).
func _send(kind: Kind, at: Vector2, angle: float, lifetime: float) -> void:
	var peers := {}
	if Network.test_mode:
		peers[multiplayer.get_unique_id()] = true
	else:
		for node in characters.get_children():
			if (node as PlayerCharacter).role == Rules.Role.CAT:
				peers[(node as PlayerCharacter).home_peer()] = true
	for peer: int in peers:
		if peer == multiplayer.get_unique_id():
			_add_mark(kind, at, angle, lifetime)
		else:
			_add_mark.rpc_id(peer, kind, at, angle, lifetime)


@rpc("authority", "call_remote", "unreliable")
func _add_mark(kind: int, at: Vector2, angle: float, lifetime: float) -> void:
	_marks.append([kind, at, angle, 0.0, lifetime])
	if _marks.size() > MAX_MARKS:
		_marks.pop_front()


## Scratch marks are three short claw lines; blood is a couple of drops.
func _draw() -> void:
	for mark: Array in _marks:
		var at: Vector2 = mark[1]
		if mark[0] == Kind.SCRATCH:
			var fade: float = 1.0 - mark[3] / mark[4]
			var color := Color(SCRATCH_COLOR, 0.85 * fade)
			var along := Vector2.from_angle(mark[2]) * 5.0
			var across := Vector2(-along.y, along.x) * 0.45
			for k in range(-1, 2):
				var start: Vector2 = at + across * k - along
				draw_line(start, start + along * 2.0, color, 1.5)
		else:
			var fade: float = 1.0 - mark[3] / mark[4]
			var color := Color(BLOOD_COLOR, 0.9 * fade)
			draw_circle(at, 2.2, color)
			draw_circle(at + Vector2.from_angle(mark[2]) * 3.0, 1.3, color)
