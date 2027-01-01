class_name MatchObjects
extends Node2D
## The interactive objects of a match: pallets, generators, hooks and exit gates.
##
## Every peer finds them in the same generated map (setup()), in the same order, so
## an object is known everywhere by its index. The server changes their state
## (MatchRules) and tells every peer with the RPCs below. Pallets and gates change
## the map itself: this node keeps WorldMap's cells up to date and gives them
## collision; it also draws all objects with their progress.

enum PalletState { UP, DOWN, BROKEN }
enum HatchState { HIDDEN, OPEN, CLOSED }

const PROGRESS_COLOR := Color(1.0, 0.85, 0.3)
const REGRESS_COLOR := Color(0.95, 0.4, 0.25)
const DONE_COLOR := Color(0.4, 0.95, 0.5)
const USED_UP := -1 ## "occupant" of a hook a mouse has died on.
const SYNC_INTERVAL := 0.2

## Generator `index` was finished just now (on every peer).
signal generator_finished(index: int)

var world: WorldMap
## {cells: Array[Vector2i], axis: Vector2i (the way across it), state: PalletState}
var pallets: Array = []
## {rect: Rect2i, progress: float 0..1, done: bool}
var generators: Array = []
## One entry per side of a hook a mouse can hang on: {cell: Vector2i, side:
## Vector2i, occupant: int (character id, 0 if free, USED_UP)}. A hook against a wall has one
## side (away from the wall), a free-standing one two opposite sides, the
## basement's four-sided hook four. The cat hooks from the side it stands on.
var hooks: Array = []
## {cell: Vector2i, occupant: int (character id, 0 if empty)}. Who hides where is
## known to the server only.
var lockers: Array = []
## {cell: Vector2i, progress: float 0..1, opened: bool}
var chests: Array = []
## Windows and fence gaps: {cell: Vector2i, axis: Vector2i (the way across)}.
var vaults: Array = []
## {cells: Array[Vector2i], switch: Vector2i, progress: float 0..1, open: bool}
var gates: Array = []
## Wide doors that open when their generator is done: {cells: Array[Vector2i], generator: index, center,
## across: Vector2 (the way through), half: pixels, rolled: 0 shut .. 1 up}. Each peer rolls them up by itself.
var rollers: Array = []
var required_generators := 0
var powered := false
## Seconds left of the endgame collapse, or -1 before it starts.
var collapse_left := -1.0
## This peer only: until when (seconds, Time.get_ticks_msec() / 1000) mice see the
## generators and the exit gates without looking at them.
var reveal_gates_until := -1.0
## The hatch: one cell, hidden until only one mouse is left (see MatchRules).
var hatch_cell := Vector2i(-1, -1)
var hatch_state := HatchState.HIDDEN

## This peer only: pallets just tipping over (ObjectMotion draws them), by index.
var tipping := {}

var _bodies := {} # "pallet 3" / "gate 1" -> StaticBody2D
var _dirty := {} # objects whose progress changed since the last sync, server
var _sync_timer := 0.0


## Forgets every object (the map editor builds them again after a change).
func clear() -> void:
	for body: Node in _bodies.values():
		body.queue_free()
	_bodies.clear()
	_dirty.clear()
	for list: Array in [pallets, generators, hooks, lockers, chests, vaults, gates, rollers]:
		list.clear()
	powered = false
	collapse_left = -1.0
	hatch_cell = Vector2i(-1, -1)
	hatch_state = HatchState.HIDDEN
	queue_redraw()


## Finds the objects in the world's grid. Call on every peer after the map is built.
func setup(map: WorldMap) -> void:
	world = map
	var seen := {}
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			if seen.has(cell) or MapGenerator.free_piece_cells.has(cell):
				continue
			var kind := world.kind_at(cell)
			if kind == WallKind.PALLET:
				var cells := _run(cell, WallKind.PALLET, seen)
				# A row of pallet cells is crossed up and down, a column left and right.
				var row := cells[1].y == cell.y if cells.size() > 1 \
					else world.blocks_movement(cell + Vector2i.LEFT) and world.blocks_movement(cell + Vector2i.RIGHT)
				# It stands leaning against one end of the gap (the same on every peer).
				var lean := (Vector2i.DOWN if row else Vector2i.LEFT) * (1 if (cell.x * 7 + cell.y * 13) % 2 == 0 else -1)
				_add_pallet(cells, (Vector2(cells[0]) + Vector2(cells[-1]) + Vector2.ONE) * 0.5 * Rules.CELL_SIZE, row, lean, 0.0,
					cells.size() * Rules.CELL_SIZE / 2.0)
			elif kind == WallKind.GATE:
				var cells := _run(cell, WallKind.GATE, seen)
				gates.append({"cells": cells, "switch": _nearest_switch(cells), "progress": 0.0, "open": false})
			elif kind == WallKind.GENERATOR:
				var rect := Rect2i(cell, Vector2i.ONE)
				for dy in 2:
					for dx in 2:
						if world.kind_at(cell + Vector2i(dx, dy)) == WallKind.GENERATOR:
							rect = rect.expand(cell + Vector2i(dx, dy) + Vector2i.ONE)
							seen[cell + Vector2i(dx, dy)] = true
				_add_thing(world.piece_at(cell), rect)
			elif kind == WallKind.HOOK or kind == WallKind.HOOK_QUAD:
				_add_thing(world.piece_at(cell), Rect2i(cell, Vector2i.ONE))
			elif kind == WallKind.HATCH:
				hatch_cell = cell
			elif kind == WallKind.LOCKER:
				var piece := world.piece_at(cell) # two cells along its wall, its back against the wall
				var rect: Rect2i = piece["cells"]
				for other in _rect_cells(rect):
					seen[other] = true
				_add_thing(piece, rect)
			elif kind == WallKind.CHEST:
				_add_thing(world.piece_at(cell), Rect2i(cell, Vector2i.ONE))
			elif WallKind.is_vault(kind) and world.vault_axis(cell) != Vector2i.ZERO:
				vaults.append({"cell": cell, "axis": world.vault_axis(cell), "center": NavGrid.center_of(cell),
					"across": Vector2(world.vault_axis(cell)).normalized()})
	for piece: Dictionary in world.free_pieces(): # placed at any spot and angle
		_add_thing(piece, piece["cells"])
	for opening: Dictionary in world.openings:
		if opening["kind"] != WallKind.PALLET:
			vaults.append({"cell": opening["key"], "axis": Vector2i.ZERO, "center": opening["center"], "across": opening["across"]})
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece["kind"] == WallKind.PALLET: # leaning on the end to the left of its front
			var facing: Vector2i = piece["facing"]
			_add_pallet(piece["on"], piece["position"], facing.y != 0, facing, piece["turn"], piece["half"].x)
	for i in gates.size():
		_set_body("gate %d" % i, gates[i]["cells"])
	for door: Dictionary in MapGenerator.rollers:
		var powered_by := generators.find_custom(func(one: Dictionary) -> bool: return one["rect"].has_point(door["generator"]))
		if powered_by < 0 or world.kind_at(door["cells"][0]) != WallKind.ROLLER:
			continue
		var cells: Array = door["cells"]
		rollers.append({"cells": cells, "generator": powered_by, "center": (Vector2(cells[0]) + Vector2(cells[-1]) + Vector2.ONE) / 2.0 * Rules.CELL_SIZE,
			"across": Vector2(cells[-1] - cells[0]).normalized().orthogonal().abs(), "half": cells.size() * Rules.CELL_SIZE / 2.0, "rolled": 0.0})
		_set_body("roller %d" % (rollers.size() - 1), cells)
	for i in pallets.size():
		_set_pallet_body(i)
	queue_redraw()


## A pallet gap over `cells`, its middle at `center` (pixels). `row`: it runs along x
## and is crossed up and down; `turn`: turned that far from there (a gap at any
## angle); `half`: half its length in pixels. `across`: the way through (unit).
func _add_pallet(cells: Array, center: Vector2, row: bool, lean: Vector2i, turn: float, half: float) -> void:
	var axis := Vector2i(0, 1) if row else Vector2i(1, 0)
	pallets.append({"cells": cells, "axis": axis, "state": PalletState.UP, "lean": lean, "center": center, "turn": turn,
		"across": Vector2(axis).rotated(turn), "half": half,
		"box": Vector2(half, Rules.CELL_SIZE / 2.0) if row else Vector2(Rules.CELL_SIZE / 2.0, half)})


## A generator, hook, locker or chest from its piece, standing on `rect` (cells).
## Each keeps its `center` and `turn` (its sides and front are straight directions
## turned by it), and `box`: half the size of what one has to come near to use it.
func _add_thing(piece: Dictionary, rect: Rect2i) -> void:
	var center: Vector2 = piece["position"]
	var thing := {"rect": rect, "cell": rect.position, "piece": piece, "turn": piece["turn"], "center": center,
		"box": Vector2(rect.size) * Rules.CELL_SIZE / 2.0}
	if piece["free"]:
		var half: Vector2 = piece["half"]
		thing["box"] = half if (piece["facing"] as Vector2i).y != 0 else Vector2(half.y, half.x)
	match piece["kind"]:
		WallKind.GENERATOR:
			thing.merge({"progress": 0.0, "done": false, "regressing": false, "sides": MapPieces.sides(world, piece)})
			generators.append(thing)
		WallKind.HOOK, WallKind.HOOK_QUAD:
			for side: Vector2i in MapPieces.sides(world, piece):
				hooks.append(thing.merged({"side": side, "occupant": 0}))
		WallKind.LOCKER:
			thing.merge({"occupant": 0, "front": piece["facing"], "reach": piece["reach"]})
			lockers.append(thing)
		WallKind.CHEST:
			thing.merge({"progress": 0.0, "opened": false, "front": piece["facing"], "reach": piece["reach"]})
			chests.append(thing)


## A straight run of `kind` cells starting at `cell`, going right or down.
func _run(cell: Vector2i, kind: int, seen: Dictionary) -> Array[Vector2i]:
	var step := Vector2i.RIGHT if world.kind_at(cell + Vector2i.RIGHT) == kind else Vector2i.DOWN
	var cells: Array[Vector2i] = []
	var next := cell
	while world.kind_at(next) == kind:
		cells.append(next)
		seen[next] = true
		next += step
	return cells


func _nearest_switch(cells: Array[Vector2i]) -> Vector2i:
	for radius in range(1, 4):
		for cell in cells:
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if world.kind_at(cell + Vector2i(x, y)) == WallKind.GATE_SWITCH:
						return cell + Vector2i(x, y)
	return cells[0]


# --- Queries (server) ---------------------------------------------------------------

## Distance in pixels from `point` to the nearest cell of `cells`' squares.
static func distance_to_cells(point: Vector2, cells: Array) -> float:
	var best := INF
	for cell: Vector2i in cells:
		var rect := Rect2(Vector2(cell) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE)
		best = minf(best, point.distance_to(point.clamp(rect.position, rect.end)))
	return best


## True if a character at `point` is close enough to use something covering `cells`.
static func in_reach(point: Vector2, cells: Array) -> bool:
	return distance_to_cells(point, cells) <= (Rules.PLAYER_RADIUS + Rules.INTERACT_REACH) * Rules.CELL_SIZE


## True if a character at `point` is close enough to use `thing` (a generator,
## hook, locker or chest, however it is turned).
static func near(thing: Dictionary, point: Vector2) -> bool:
	var local: Vector2 = (point - thing["center"]).rotated(-thing["turn"])
	var box: Vector2 = thing["box"]
	return local.distance_to(local.clamp(-box, box)) <= (Rules.PLAYER_RADIUS + Rules.INTERACT_REACH) * Rules.CELL_SIZE


## Whether someone at `point` looking along `look` looks at `thing`: within USE_HALF_ANGLE
## of its middle or of its nearest point. Vector2.ZERO looks everywhere (a mouse faces
## where it walks, only the cat has a look of its own).
static func looks_at(look: Vector2, point: Vector2, thing: Dictionary) -> bool:
	if look.is_zero_approx():
		return true
	var box: Vector2 = thing["box"]
	var local: Vector2 = (point - thing["center"]).rotated(-thing["turn"])
	var nearest: Vector2 = thing["center"] + local.clamp(-box, box).rotated(thing["turn"])
	return looks_toward(look, point, thing["center"]) or looks_toward(look, point, nearest)


static func looks_toward(look: Vector2, point: Vector2, at: Vector2) -> bool:
	return look.is_zero_approx() or point.distance_to(at) < 2.0 \
		or absf(look.angle_to(at - point)) <= deg_to_rad(Rules.USE_HALF_ANGLE)


## (`look` here and below: see looks_at().)
func pallet_near(point: Vector2, state: int, look := Vector2.ZERO) -> int:
	for i in pallets.size():
		if pallets[i]["state"] == state and near(pallets[i], point) and looks_at(look, point, pallets[i]):
			return i
	return -1


func generator_near(point: Vector2) -> int:
	for i in generators.size():
		if not generators[i]["done"] and near(generators[i], point):
			return i
	return -1


## A generator at `point` the cat can kick: begun, not done, not regressing yet; or -1.
func kickable_generator_near(point: Vector2, look := Vector2.ZERO) -> int:
	for i in generators.size():
		if can_kick(i) and near(generators[i], point) and looks_at(look, point, generators[i]):
			return i
	return -1


func can_kick(index: int) -> bool:
	var generator: Dictionary = generators[index]
	return generator["progress"] > 0.0 and not generator["done"] and not generator["regressing"]


## The hook side `point` is at (close enough, and on that side of the hook), or -1.
func hook_near(point: Vector2, free_only: bool, look := Vector2.ZERO) -> int:
	for i in hooks.size():
		var hook: Dictionary = hooks[i]
		if (free_only and hook["occupant"] != 0) or not near(hook, point) or not looks_at(look, point, hook):
			continue
		if side_of(hook, point) == hook["side"]:
			return i
	return -1


## The cells of the hooks a mouse hangs on or is just being hung on by one of `characters` (as a set). They are drawn
## under them, so that one sees it happen; the others one walks under.
func hooks_in_use(characters: Node) -> Dictionary:
	var used := {}
	for hook: Dictionary in hooks:
		if hook["occupant"] != 0:
			used[hook["cell"]] = true
	for cat: PlayerCharacter in characters.get_children() if characters else []:
		if cat.action_name == "hook":
			for hook: Dictionary in hooks:
				if hook["center"].distance_to(cat.position) < 3.0 * Rules.CELL_SIZE:
					used[hook["cell"]] = true
	return used


## Where a mouse hangs on hook side `index`: in front of that side.
func hook_spot(index: int) -> Vector2:
	return hooks[index]["center"] + Vector2(hooks[index]["side"]).rotated(hooks[index]["turn"]) * Rules.CELL_SIZE


## Which side of `thing` (a direction, before its turn) `point` is on.
static func side_of(thing: Dictionary, point: Vector2) -> Vector2i:
	var offset: Vector2 = (point - thing["center"]).rotated(-thing["turn"])
	if absf(offset.x) >= absf(offset.y):
		return Vector2i.RIGHT if offset.x > 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if offset.y > 0.0 else Vector2i.UP


func gate_switch_near(point: Vector2) -> int:
	for i in gates.size():
		if not gates[i]["open"] and in_reach(point, [gates[i]["switch"]]):
			return i
	return -1


## The open gate whose exit `point` stands in, or -1.
func exit_at(point: Vector2) -> int:
	var cell := Vector2i((point / Rules.CELL_SIZE).floor())
	for i in gates.size():
		if gates[i]["open"] and gates[i]["cells"].has(cell):
			return i
	return -1


## The locker whose door `point` is at (close enough, in front of it), or -1.
func locker_near(point: Vector2, look := Vector2.ZERO) -> int:
	for i in lockers.size():
		if near(lockers[i], point) and in_front(lockers[i], point) and looks_at(look, point, lockers[i]):
			return i
	return -1


## The unopened chest whose lock `point` is at (close enough, in front of it), or -1.
func chest_near(point: Vector2) -> int:
	for i in chests.size():
		if not chests[i]["opened"] and near(chests[i], point) and in_front(chests[i], point):
			return i
	return -1


## Whether `point` is on the front side of a thing that is used from its front
## only (`thing`: a locker or a chest: {center, front, reach}).
static func in_front(thing: Dictionary, point: Vector2) -> bool:
	return (point - thing_center(thing)).dot(front_way(thing)) > thing["reach"] * 0.75 # (beside it is not in front, not even pushed back to a wall)


## The way the front of a locker or a chest looks (unit vector).
static func front_way(thing: Dictionary) -> Vector2:
	return Vector2(thing["front"]).rotated(thing["turn"])


## The middle of a locker or a chest (its piece's position), in pixels.
static func thing_center(thing: Dictionary) -> Vector2:
	return thing["center"]


## Where one stands to use a locker or a chest: in front of its middle, against
## its body (its front face is `reach` pixels from its middle).
static func front_spot(thing: Dictionary) -> Vector2:
	return thing["center"] + front_way(thing) * (thing["reach"] + (Rules.PLAYER_RADIUS + 0.12) * Rules.CELL_SIZE)


# --- Where to stand to use something ------------------------------------------------
# Characters are pulled to the right spot of what they use: a side of a generator
# (only straight up, down, left or right, one mouse per side), of a gate switch,
# the front of a locker or a chest, their side of a pallet or a window, the hook's
# side. Healing and unhooking work from any angle.

## The sides of `rect` (cells) one can stand at: every cell along the side is open.
func open_sides(rect: Rect2i) -> Array:
	return world.open_sides(rect)


## Where a character stands at side `side` of `rect` (cells): just off its middle,
## off the cells' edge.
static func side_spot(rect: Rect2i, side: Vector2i) -> Vector2:
	var center := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE
	var half := Vector2(rect.size) * Rules.CELL_SIZE / 2.0
	var reach := (half.x if side.x != 0 else half.y) + (Rules.PLAYER_RADIUS + 0.12) * Rules.CELL_SIZE
	return center + Vector2(side) * reach


## Where a mouse repairs generator `index` from side `side`: against its body.
func generator_spot(index: int, side: Vector2i) -> Vector2:
	return MapPieces.side_spot(generators[index]["piece"], side)


## The side of generator `index` nearest to `point` that nobody else stands at
## (`taken`: spots in use); Vector2i.ZERO if none.
func nearest_generator_side(index: int, point: Vector2, taken: Array) -> Vector2i:
	return _nearest_side(generators[index]["sides"], point, taken, func(side: Vector2i) -> Vector2: return generator_spot(index, side))


## The nearest open side of `rect` to `point` that nobody else stands at (`taken`:
## spots in use); Vector2i.ZERO if none.
func nearest_free_side(rect: Rect2i, point: Vector2, sides: Array, taken: Array) -> Vector2i:
	return _nearest_side(sides, point, taken, func(side: Vector2i) -> Vector2: return side_spot(rect, side))


static func _nearest_side(sides: Array, point: Vector2, taken: Array, spot_of: Callable) -> Vector2i:
	var best := Vector2i.ZERO
	var best_distance := INF
	for side: Vector2i in sides:
		var spot: Vector2 = spot_of.call(side)
		if taken.any(func(other: Vector2) -> bool: return other.distance_to(spot) < 4.0):
			continue
		if point.distance_to(spot) < best_distance:
			best_distance = point.distance_to(spot)
			best = side
	return best


## Server: adds search progress; returns true when this opened the chest.
func add_chest_progress(index: int, amount: float) -> bool:
	var chest: Dictionary = chests[index]
	chest["progress"] = clampf(chest["progress"] + amount, 0.0, 1.0)
	if chest["progress"] >= 1.0 and not chest["opened"]:
		_chest_state.rpc(index)
		return true
	return false


func hatch_near(point: Vector2) -> bool:
	return hatch_state == HatchState.OPEN and in_reach(point, _rect_cells(hatch_rect()))


## The cells its frame covers, three by three (one walks over it); only its own where there is no room.
func hatch_rect() -> Rect2i:
	var rect := Rect2i(hatch_cell, Vector2i.ONE).grow(1)
	return rect if _rect_cells(rect).all(func(cell: Vector2i) -> bool: return cell == hatch_cell or world.is_open_floor(cell)) else Rect2i(hatch_cell, Vector2i.ONE)


func gates_revealed() -> bool:
	return Time.get_ticks_msec() / 1000.0 < reveal_gates_until


func done_generators() -> int:
	return generators.filter(func(generator: Dictionary) -> bool: return generator["done"]).size()


static func _rect_cells(rect: Rect2i) -> Array[Vector2i]:
	return MapPieces.rect_cells(rect)


# --- Changes (server) ---------------------------------------------------------------

func set_pallet(index: int, state: PalletState) -> void:
	_pallet_state.rpc(index, state)


func set_hook(index: int, occupant: int) -> void:
	if occupant == 0 and _sides_of(index).any(func(i: int) -> bool: return hooks[i]["occupant"] == USED_UP):
		occupant = USED_UP # (it broke while this one hung on another side of it)
	_hook_state.rpc(index, occupant)


## Server: a mouse died on it. No side of this hook can be used again; who hangs on another
## side goes on hanging there.
func use_up_hook(index: int) -> void:
	for i in _sides_of(index):
		if i == index or hooks[i]["occupant"] == 0:
			_hook_state.rpc(i, USED_UP)


## All sides (indices in `hooks`) of the hook that side `index` belongs to.
func _sides_of(index: int) -> Array:
	return range(hooks.size()).filter(func(i: int) -> bool: return hooks[i]["center"] == hooks[index]["center"])


## Adds repair progress (a share of the whole job, may be negative). Returns true
## when this finished the generator.
func add_generator_progress(index: int, amount: float) -> bool:
	var generator: Dictionary = generators[index]
	if generator["done"]:
		return false
	generator["progress"] = clampf(generator["progress"] + amount, 0.0, 1.0)
	if generator["progress"] >= 1.0:
		_generator_done.rpc(index)
		if not powered and done_generators() >= required_generators:
			_objectives_state.rpc(required_generators, true, collapse_left)
		return true
	_dirty["generator %d" % index] = true
	return false


## Server: the cat kicked generator `index`: it loses `loss` of the whole job and regresses,
## `times` as fast as usual.
func kick_generator(index: int, loss := Rules.GENERATOR_KICK_LOSS, times := 1.0) -> void:
	if not can_kick(index):
		return
	add_generator_progress(index, -loss)
	generators[index]["regress_times"] = times
	SoundBoard.event_from(self, "generator_kick", generators[index]["center"])
	if generators[index]["progress"] > 0.0:
		_generator_regress.rpc(index, true)


## Server: a mouse touched generator `index`: it regresses no more.
func hold_generator(index: int) -> void:
	if generators[index]["regressing"]:
		_generator_regress.rpc(index, false)


## Server: kicked generators lose progress until a mouse touches them, or none is left.
func _regress(delta: float) -> void:
	for i in generators.size():
		if generators[i]["regressing"]:
			add_generator_progress(i, -Rules.GENERATOR_REGRESS * generators[i].get("regress_times", 1.0) * delta)
			if generators[i]["progress"] <= 0.0:
				_generator_regress.rpc(i, false)


## Adds gate opening progress. Returns true when this opened the gate.
func add_gate_progress(index: int, amount: float) -> bool:
	var gate: Dictionary = gates[index]
	if gate["open"] or not powered:
		return false
	gate["progress"] = clampf(gate["progress"] + amount, 0.0, 1.0)
	if gate["progress"] >= 1.0:
		_gate_state.rpc(index, 1.0, true)
		SoundBoard.event_from(self, "gate", (Vector2(gate["cells"][2]) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE)
		if collapse_left < 0.0:
			set_collapse(Rules.COLLAPSE_TIME)
		return true
	_dirty["gate %d" % index] = true
	return false


func set_hatch(state: HatchState) -> void:
	_hatch_state.rpc(state)


## Powers the exit gates now (when the cat closes the hatch).
func power_gates() -> void:
	_objectives_state.rpc(required_generators, true, collapse_left)


func set_required_generators(count: int) -> void:
	_objectives_state.rpc(count, powered, collapse_left)


func set_collapse(seconds: float) -> void:
	_objectives_state.rpc(required_generators, powered, seconds)


func _physics_process(delta: float) -> void:
	if collapse_left > 0.0:
		collapse_left = maxf(collapse_left - delta, 0.0) # every peer counts down for the HUD
	_roll_doors(delta)
	if not multiplayer.is_server():
		return
	_regress(delta)
	if _dirty.is_empty():
		return
	_sync_timer += delta
	if _sync_timer < SYNC_INTERVAL:
		return
	_sync_timer = 0.0
	for key: String in _dirty:
		var index := key.get_slice(" ", 1).to_int()
		if key.begins_with("generator"):
			_generator_state.rpc(index, generators[index]["progress"], generators[index]["done"])
		else:
			_gate_state.rpc(index, gates[index]["progress"], gates[index]["open"])
	_dirty.clear()


## A door whose generator is done rolls up, on every peer by itself; from half way (Rules.ROLLER_PASSABLE) one can
## see and go through.
func _roll_doors(delta: float) -> void:
	for i in rollers.size():
		var door: Dictionary = rollers[i]
		var done: bool = generators[door["generator"]]["done"]
		if done and door["rolled"] < 1.0:
			if door["rolled"] == 0.0:
				var board := get_tree().get_first_node_in_group(SoundBoard.GROUP) as SoundBoard
				if board:
					board.play_at("roller", door["center"])
			var before: float = door["rolled"]
			door["rolled"] = minf(before + delta / Rules.ROLLER_TIME, 1.0)
			if before < Rules.ROLLER_PASSABLE and door["rolled"] >= Rules.ROLLER_PASSABLE:
				_set_roller(i, WallKind.EMPTY)
			queue_redraw()
		elif not done and door["rolled"] > 0.0: # (a dev test put the generator back)
			door["rolled"] = 0.0
			_set_roller(i, WallKind.ROLLER)
			queue_redraw()


func _set_roller(index: int, kind: int) -> void:
	world.set_cells(rollers[index]["cells"], kind)
	_set_body("roller %d" % index, rollers[index]["cells"])


# --- Dev test (offline: this peer is the only one) ------------------------------

## Puts objects of one kind ("pallets", "generators", "gates", "hooks", "chests",
## "hatch") back as they were when the match started. Characters on hooks or in
## lockers are freed by the caller (see PlayerCharacter.dev_reset()).
func dev_reset(what: String) -> void:
	match what:
		"pallets":
			for i in pallets.size():
				if pallets[i]["state"] != PalletState.UP:
					set_pallet(i, PalletState.UP)
		"generators":
			for i in generators.size():
				_reset_state("generator", i)
			_objectives_state(required_generators, false, -1.0)
		"gates":
			for i in gates.size():
				_reset_state("gate", i)
			_objectives_state(required_generators, done_generators() >= required_generators, -1.0)
		"hooks":
			for hook: Dictionary in hooks:
				hook["occupant"] = 0
			for i in hooks.size():
				_show_hook(i)
		"chests":
			for i in chests.size():
				_reset_state("chest", i)
		"hatch":
			hatch_state = HatchState.HIDDEN
	queue_redraw()


## Server, cheats: one thing ("generator", "gate", "chest", "pallet", "hatch") as at the start.
## The gates lose their power again if it was the last generator, and the collapse ends with
## the last open gate.
func reset_one(kind: String, index: int) -> void:
	if kind == "pallet":
		set_pallet(index, PalletState.UP)
		return
	if kind == "hatch":
		set_hatch(HatchState.HIDDEN)
		return
	_reset_state.rpc(kind, index)
	if kind in ["generator", "gate"]:
		var collapse := collapse_left if gates.any(func(gate: Dictionary) -> bool: return gate["open"]) else -1.0
		_objectives_state.rpc(required_generators, done_generators() >= required_generators, collapse)


@rpc("authority", "call_local", "reliable")
func _reset_state(kind: String, index: int) -> void:
	_dirty.erase("%s %d" % [kind, index])
	match kind:
		"generator":
			generators[index]["progress"] = 0.0
			generators[index]["done"] = false
			generators[index]["regressing"] = false
		"gate":
			var gate: Dictionary = gates[index]
			gate["progress"] = 0.0
			if gate["open"]:
				gate["open"] = false
				world.set_cells(gate["cells"], WallKind.GATE)
				_set_body("gate %d" % index, gate["cells"])
		"chest":
			chests[index]["progress"] = 0.0
			chests[index]["opened"] = false
	queue_redraw()


## Dev test: finishes the first unfinished generator.
func dev_finish_generator() -> void:
	for i in generators.size():
		if not generators[i]["done"]:
			add_generator_progress(i, 1.0)
			return


# --- State on every peer ------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _pallet_state(index: int, state: int) -> void:
	var pallet: Dictionary = pallets[index]
	pallet["state"] = state
	var kind: int = [WallKind.PALLET, WallKind.PALLET_DOWN, WallKind.EMPTY][state]
	_set_pallet_body(index)
	world.set_cells(pallet["cells"], kind)
	queue_redraw()


@rpc("authority", "call_local", "reliable")
func _hook_state(index: int, occupant: int) -> void:
	hooks[index]["occupant"] = occupant
	if occupant == USED_UP:
		get_tree().create_timer(Rules.HOOK_DEATH_TIME).timeout.connect(_show_hook.bind(index))


## Draws it whole, or broken.
func _show_hook(index: int) -> void:
	var hook: Dictionary = hooks[index]
	world.set_object_sprite(hook["cell"], hook["piece"]["base_sprite"] + "_used" if hook["occupant"] == USED_UP else "")


@rpc("authority", "call_local", "unreliable_ordered")
func _generator_state(index: int, progress: float, done: bool) -> void:
	if generators[index]["done"]:
		return # a late progress update must not undo a finished generator
	generators[index]["progress"] = progress
	generators[index]["done"] = done
	if done:
		generators[index]["regressing"] = false
	queue_redraw()


## (Reliable, unlike its progress. That may tell a peer first; the news come from here.)
@rpc("authority", "call_local", "reliable")
func _generator_done(index: int) -> void:
	_generator_state(index, 1.0, true)
	generator_finished.emit(index)


@rpc("authority", "call_local", "reliable")
func _generator_regress(index: int, regressing: bool) -> void:
	generators[index]["regressing"] = regressing and not generators[index]["done"]
	queue_redraw()


@rpc("authority", "call_local", "unreliable_ordered")
func _gate_state(index: int, progress: float, open: bool) -> void:
	var gate: Dictionary = gates[index]
	if gate["open"]:
		return
	gate["progress"] = progress
	if open:
		gate["open"] = true
		world.set_cells(gate["cells"], WallKind.EXIT)
		_set_body("gate %d" % index, gate["cells"])
	queue_redraw()


@rpc("authority", "call_local", "reliable")
func _chest_state(index: int) -> void:
	chests[index]["opened"] = true
	chests[index]["progress"] = 1.0
	queue_redraw()


@rpc("authority", "call_local", "reliable")
func _hatch_state(state: int) -> void:
	hatch_state = state
	queue_redraw()


@rpc("authority", "call_local", "reliable")
func _objectives_state(required: int, is_powered: bool, collapse: float) -> void:
	required_generators = required
	if is_powered and not powered:
		reveal_gates_until = Time.get_ticks_msec() / 1000.0 + Rules.GATE_REVEAL_TIME
	powered = is_powered
	if collapse > 0.0 and collapse_left < 0.0: # (everybody hears it, wherever they are)
		SoundBoard.ui_from(self, "endgame")
	collapse_left = collapse
	queue_redraw()


## The middle of a pallet's gap, in pixels.
static func pallet_center(pallet: Dictionary) -> Vector2:
	return pallet["center"]


## Where the standing end of a pallet's gap is, in pixels: it leans there and falls from there.
static func standing_end(pallet: Dictionary) -> Vector2:
	return pallet["center"] + Vector2.LEFT.rotated(SpriteBank.object_frame(pallet["lean"]) * PI / 2.0 + pallet["turn"]) * pallet["half"]


## Draws a pallet as it lies or stands (nothing if broken) on `canvas`.
static func draw_pallet(canvas: CanvasItem, pallet: Dictionary, modulate := Color.WHITE) -> void:
	var sprite := pallet_sprite(pallet)
	if sprite[0] == "":
		return
	canvas.draw_set_transform(pallet["center"], pallet["turn"])
	SpriteBank.draw_object(canvas, sprite[0], Vector2.ZERO, sprite[1], modulate)
	canvas.draw_set_transform(Vector2.ZERO)


## The sprite and facing a pallet is drawn with in its state ("" when broken).
static func pallet_sprite(pallet: Dictionary) -> Array:
	match pallet["state"]:
		PalletState.UP:
			return ["pallet", pallet["lean"]]
		PalletState.DOWN:
			return ["pallet_down", Vector2i.DOWN if pallet["axis"] == Vector2i(0, 1) else Vector2i.LEFT]
	return ["", Vector2i.DOWN]


## A pallet's hitbox is its sprite: standing, it blocks where it leans; dropped,
## the whole gap, and sight over it like any low wall.
func _set_pallet_body(index: int) -> void:
	var pallet: Dictionary = pallets[index]
	var key := "pallet %d" % index
	if _bodies.has(key):
		_bodies[key].queue_free()
		_bodies.erase(key)
	var sprite := pallet_sprite(pallet)
	var boxes: Array = [] # turned with it
	if sprite[0] != "":
		for rect in SpriteBank.object_rects(sprite[0], Vector2.ZERO, sprite[1]):
			boxes.append([pallet["center"] + rect.get_center().rotated(pallet["turn"]), Vector2.RIGHT.rotated(pallet["turn"]), rect.size / 2.0])
	world.set_sight_shape(key, boxes if pallet["state"] == PalletState.DOWN else [], WallKind.height(WallKind.PALLET_DOWN))
	if boxes.is_empty():
		return
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.collision_layer = 1 << (WorldMap.MOVEMENT_LAYER - 1)
	if pallet["state"] == PalletState.DOWN:
		body.collision_layer |= 1 << (WorldMap.FIRST_SIGHT_LAYER + WallKind.height(WallKind.PALLET_DOWN) - 2)
	for box: Array in boxes:
		WorldMap._add_shape(body, box[0], box[1].angle(), box[2] * 2.0)
	add_child(body)
	_bodies[key] = body


func _set_body(key: String, cells: Array) -> void:
	if _bodies.has(key):
		_bodies[key].queue_free()
		_bodies.erase(key)
	var body := world.dynamic_body(cells)
	if body.get_child_count() == 0:
		body.free()
		return
	add_child(body)
	_bodies[key] = body


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	_sync_world_sprites()
	var size := float(Rules.CELL_SIZE)
	for i in pallets.size():
		var pallet: Dictionary = pallets[i]
		if tipping.has(i):
			continue
		var cells: Array = pallet["cells"]
		var color := WallKind.color(WallKind.PALLET)
		match pallet["state"]:
			PalletState.UP, PalletState.DOWN:
				draw_pallet(self, pallet)
			PalletState.BROKEN:
				for cell: Vector2i in cells: # splinters
					var at := (Vector2(cell) + Vector2(0.5, 0.5)) * size
					draw_line(at - Vector2(3, 2), at + Vector2(3, 2), Color(color, 0.7), 1.0)
					draw_line(at + Vector2(-2, 3), at + Vector2(2, 1), Color(color, 0.5), 1.0)
	for generator: Dictionary in generators:
		var rect := Rect2(Vector2(generator["rect"].position) * size, Vector2(generator["rect"].size) * size)
		var center: Vector2 = generator["center"]
		if not generator["done"] and generator["progress"] > 0.0:
			draw_arc(center, size * 1.4, -PI / 2.0, -PI / 2.0 + TAU * generator["progress"], 32,
				REGRESS_COLOR if generator["regressing"] else PROGRESS_COLOR, 2.0)
	for gate: Dictionary in gates:
		var color := DONE_COLOR if gate["open"] else (PROGRESS_COLOR if powered else WallKind.color(WallKind.GATE))
		var cells_of_gate: Array = gate["cells"]
		for cell: Vector2i in cells_of_gate:
			var rect := Rect2(Vector2(cell) * size, Vector2.ONE * size)
			var mask := 0
			for k in 4:
				if cells_of_gate.has(cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]):
					mask |= 1 << k
			var tiles := SpriteBank.tiles(WallKind.EXIT if gate["open"] else WallKind.GATE)
			if tiles:
				draw_texture_rect_region(tiles, rect, SpriteBank.tile_region(mask))
			if not gate["open"] and powered: # powered: a green glow along it
				draw_rect(rect.grow(-6.0), Color(color, 0.6))
	for door: Dictionary in rollers:
		if door["rolled"] < 1.0:
			_draw_roller(self, door)
	if hatch_state != HatchState.HIDDEN:
		var center := (Vector2(hatch_cell) + Vector2(0.5, 0.5)) * size
		SpriteBank.draw_object(self, "hatch_open" if hatch_state == HatchState.OPEN else "hatch_closed", center, Vector2i.DOWN)


## A roller door from above: its slats, less and less of them as they wind up onto the drum on one
## side; a red lamp at both ends, an orange one flashing while it moves.
func _draw_roller(canvas: CanvasItem, door: Dictionary) -> void:
	var half: float = door["half"]
	var moving: bool = door["rolled"] > 0.0
	var rolled := smoothstep(0.12, 1.0, door["rolled"])
	canvas.draw_set_transform(door["center"] + (Vector2(0, randf_range(-0.6, 0.6)) if moving else Vector2.ZERO), 0.0 if door["across"].y != 0.0 else PI / 2.0)
	var deep := roundf(lerpf(14.0, 3.0, rolled))
	canvas.draw_rect(Rect2(-half, -8, half * 2.0, deep + 2.0), Color(0.07, 0.07, 0.09))
	canvas.draw_rect(Rect2(-half, -7, half * 2.0, deep), Color(0.44, 0.47, 0.52))
	if deep < 14.0: # (light comes in where it is up)
		canvas.draw_rect(Rect2(-half, deep - 7.0, half * 2.0, 14.0 - deep), Color(0.98, 0.93, 0.76, 0.25 + 0.5 * rolled))
	var y := fposmod(rolled * 60.0, 4.0)
	while y < deep:
		canvas.draw_rect(Rect2(-half, -7 + floorf(y), half * 2.0, 1), Color(0.62, 0.66, 0.72))
		if y + 1.0 < deep:
			canvas.draw_rect(Rect2(-half, -6 + floorf(y), half * 2.0, 1), Color(0.28, 0.3, 0.34))
		y += 4.0
	for k in ceili(half * 2.0 / 8.0): # the rubber at its lower edge, striped
		canvas.draw_rect(Rect2(-half + k * 8.0, -9 + deep, 8, 2), Color(0.86, 0.68, 0.16) if k % 2 == 0 else Color(0.12, 0.11, 0.12))
	var lamp := Color(0.75, 0.1, 0.08) if not moving else Color(1.0, 0.62, 0.12) if fmod(door["rolled"] * 12.0, 1.0) < 0.5 else Color(0.4, 0.2, 0.05)
	for side: float in [-1.0, 1.0]:
		canvas.draw_rect(Rect2(side * (half - 4.0) - 2.0, -9, 4, 4), Color(0.05, 0.05, 0.06))
		canvas.draw_rect(Rect2(side * (half - 4.0) - 1.0, -8, 2, 2), lamp)
	canvas.draw_set_transform(Vector2.ZERO)


## Draws the doors that the cells `seen` belong to (keys) on `canvas`, above the fog: one sees them
## whole, and how they go up.
func draw_seen_rollers(canvas: CanvasItem, seen: Dictionary) -> void:
	for door: Dictionary in rollers:
		if door["rolled"] < 1.0 and _is_among(door, seen):
			_draw_roller(canvas, door)


## True if one of the doors of the cells `seen` is going up.
func is_rolling(seen: Dictionary) -> bool:
	return rollers.any(func(door: Dictionary) -> bool: return door["rolled"] > 0.0 and door["rolled"] < 1.0 and _is_among(door, seen))


static func _is_among(door: Dictionary, seen: Dictionary) -> bool:
	return door["cells"].any(func(cell: Vector2i) -> bool: return seen.has(cell))


## The map draws opened chests and running generators (green lights) with their
## own sprites, so they look right above the fog too (WorldMap.draw_tops()).
func _sync_world_sprites() -> void:
	if world == null:
		return
	for generator: Dictionary in generators:
		world.set_object_sprite(generator["cell"], "generator_done" if generator["done"] else "")
	for chest: Dictionary in chests:
		world.set_object_sprite(chest["cell"], "chest_open" if chest["opened"] else "")
