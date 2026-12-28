class_name ScratchMarks
extends Node2D
## Tracks: scratch marks behind a running mouse, which only a cat sees, and puddles of blood
## for everyone: from an injured mouse, whether it runs, walks or creeps, and far more from one
## that is down (crawling or carried). They fade over Rules.SCRATCH_TIME and Rules.BLOOD_TIME,
## and lie under the fog: one sees them where one sees the ground.
##
## The server makes them and sends scratch marks only to the cats' peers (so a mouse's client
## never gets them). In a dev test run this peer keeps them all, and shows what the controlled
## character may see.

const HOOK_REACH := 48.0 ## Pixels: blood this near to a hook may lie under it.

enum Kind { SCRATCH, BLOOD, POOL, HOOK } ## POOL: the large spots of a mouse that is down; HOOK: below one on a hook.

const SCRATCH_COLOR := Color(0.95, 0.35, 0.3)
## decals/blood_drops.png: a row for each size, so many shapes in it, each so large.
const BLOOD_LOOKS := 6
const BLOOD_SIDE := 48.0
## The rows a spot is picked from: of a hurt mouse, and of one that is down.
const BLOOD_ROWS := {Kind.BLOOD: [0, 0, 1, 1, 1, 2, 2], Kind.POOL: [1, 2, 2, 3, 3, 3], Kind.HOOK: [0, 1, 1, 2]}
const LAST_POOLS := 7 ## Left for LAST_TIME seconds where one died on a hook.
const LAST_TIME := 60.0
const FALL_TIME := 0.25 ## Seconds in which a drop spreads on the ground.
const MAX_MARKS := 800

## Characters node of the game scene, set by game.gd.
var characters: Node
var objects: MatchObjects ## For the hooks, which stand above the blood below them.

var _marks: Array = [] # [kind, position, angle, age, lifetime]
var _bled_out := {} # server: ids of those that died on a hook, whose last pools are there
var _shows_scratches := false # whose eyes these are: a cat's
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
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	visible = me != null
	_shows_scratches = me != null and me.role == Rules.Role.CAT
	if visible:
		queue_redraw()


## (Not once a picture: a slow machine would leave gaps.)
func _physics_process(delta: float) -> void:
	if characters and multiplayer.is_server():
		_make_marks(delta)


## Server: new marks for running and bleeding mice.
func _make_marks(delta: float) -> void:
	for node in characters.get_children():
		var mouse := node as PlayerCharacter
		if mouse.role != Rules.Role.MOUSE:
			continue
		var down := mouse.health == Rules.Health.DYING
		var bleeding := (mouse.health == Rules.Health.INJURED or down) and mouse.posture != Rules.Posture.HIDING
		var pause := Rules.BLOOD_INTERVAL_DOWN if down else \
			Rules.BLOOD_INTERVAL if mouse.velocity.length() > 0.5 * Rules.CELL_SIZE else Rules.BLOOD_INTERVAL_STILL
		_tick(Kind.SCRATCH, mouse, mouse.running and not mouse.on_socks(), Rules.SCRATCH_INTERVAL, delta)
		_tick(Kind.BLOOD, mouse, bleeding and not down, pause, delta)
		_tick(Kind.POOL, mouse, bleeding and down, pause, delta)
		_tick(Kind.HOOK, mouse, mouse.health == Rules.Health.HOOKED, Rules.BLOOD_INTERVAL_DOWN, delta)
		if mouse.health != Rules.Health.DEAD:
			_bled_out.erase(mouse.peer_id)
		elif mouse.hook_stage == PlayerCharacter.DEAD_ON_HOOK and not _bled_out.has(mouse.peer_id):
			_bled_out[mouse.peer_id] = true
			for k in LAST_POOLS:
				_send(Kind.HOOK, _below_hook(mouse), randf() * TAU, LAST_TIME)


## Server: a mark of something that runs like a mouse (ToyMice) at `at`, on its way `way`.
func mark_run(at: Vector2, way: Vector2) -> void:
	_send(Kind.SCRATCH, _scratch_spot(at, way), randf() * TAU, Rules.SCRATCH_TIME)


func _tick(kind: Kind, mouse: PlayerCharacter, active: bool, interval: float, delta: float) -> void:
	var key := "%d %d" % [kind, mouse.peer_id]
	if not active:
		_timers.erase(key)
		return
	var left := minf(_timers.get(key, 0.0), interval) - delta
	if left <= 0.0:
		left += interval
		var wide := 0.6 if kind == Kind.POOL else 0.35
		var at := _scratch_spot(mouse.position, mouse.facing) if kind == Kind.SCRATCH else \
			_below_hook(mouse) if kind == Kind.HOOK else \
			mouse.position + (Vector2(-mouse.facing.y, mouse.facing.x) * randf_range(-wide, wide)
				- mouse.facing * randf_range(0.0, 0.8)) * Rules.CELL_SIZE
		_send(kind, at, randf() * TAU, Rules.SCRATCH_TIME if kind == Kind.SCRATCH else Rules.BLOOD_TIME)
	_timers[key] = left


func _below_hook(mouse: PlayerCharacter) -> Vector2:
	return mouse.position + mouse.facing * PlayerCharacter.HANG + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 0.9) * Rules.CELL_SIZE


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
		if world == null or open_line(world, from, at):
			return at
	return from - way * randf_range(0.0, 0.6) * Rules.CELL_SIZE


## True if the straight way from `from` to `to` is open ground (nothing that stops
## walking), on one level.
static func open_line(world: WorldMap, from: Vector2, to: Vector2) -> bool:
	if not MapGenerator.same_level(from, to):
		return false
	var steps := maxi(ceili(from.distance_to(to) / 4.0), 1)
	for k in steps + 1:
		var cell := NavGrid.cell_of(from.lerp(to, float(k) / steps))
		if not MapGenerator.is_inside(cell) or world.blocks_movement(cell) or world.kind_at(cell) == WallKind.AIR:
			return false
	return true


## Server: to every peer (this one included) that may see it.
func _send(kind: Kind, at: Vector2, angle: float, lifetime: float) -> void:
	var peers := {}
	if Network.test_mode:
		peers[multiplayer.get_unique_id()] = true
	else:
		for node in characters.get_children():
			if kind != Kind.SCRATCH or (node as PlayerCharacter).role == Rules.Role.CAT:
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


## Scratch marks are three short claw lines; blood is a spot from decals/blood_drops.png.
func _draw() -> void:
	var drops := SpriteBank.texture("decals/blood_drops.png")
	var hooks := {} # cells of those with fresh blood below
	for mark: Array in _marks:
		var at: Vector2 = mark[1]
		if mark[0] == Kind.SCRATCH:
			if not _shows_scratches:
				continue
			var fade: float = 1.0 - mark[3] / mark[4]
			var color := Color(SCRATCH_COLOR, 0.85 * fade)
			var along := Vector2.from_angle(mark[2]) * 5.0
			var across := Vector2(-along.y, along.x) * 0.45
			for k in range(-1, 2):
				var start: Vector2 = at + across * k - along
				draw_line(start, start + along * 2.0, color, 1.5)
		else:
			if mark[0] == Kind.HOOK and objects:
				for hook: Dictionary in objects.hooks:
					if at.distance_squared_to(hook["center"]) < HOOK_REACH * HOOK_REACH:
						hooks[hook["cell"]] = true
			var fade: float = 1.0 - mark[3] / mark[4]
			var pick: float = mark[2] / TAU * BLOOD_LOOKS # its angle says which one it is
			var look := int(pick) % BLOOD_LOOKS
			var rows: Array = BLOOD_ROWS[mark[0]]
			var row: int = rows[int(fposmod(pick, 1.0) * rows.size()) % rows.size()]
			var side := BLOOD_SIDE * clampf(mark[3] / FALL_TIME, 0.3, 1.0)
			draw_texture_rect_region(drops, Rect2((at - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side),
				Rect2(look * BLOOD_SIDE, row * BLOOD_SIDE, BLOOD_SIDE, BLOOD_SIDE), Color(1, 1, 1, minf(fade * 1.4, 1.0)))
	for cell: Vector2i in hooks:
		objects.world.draw_object_at(self, cell)
