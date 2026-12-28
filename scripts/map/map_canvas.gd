class_name MapCanvas
extends RefCounted
## A map grid being generated, with the painting helpers the map themes share.
## Use `rng` for every random choice (never randi() or Array.shuffle()), so the same
## seed always gives the same map on every peer.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const DIAGONALS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]

## Characters of ASCII stamps (see stamp()). A space leaves the cell as it is.
const STAMP_KINDS := {
	".": WallKind.EMPTY,
	"#": WallKind.BRICK,
	"i": WallKind.INTERIOR,
	"w": WallKind.WINDOW,
	"f": WallKind.WOOD_FENCE,
	"p": WallKind.PICKET_FENCE,
	"v": WallKind.FENCE_VAULT,
	"h": WallKind.HEDGE,
	"H": WallKind.TALL_HEDGE,
	"b": WallKind.BUSH,
	"C": WallKind.CURTAIN,
	"g": WallKind.GLASS,
	"a": WallKind.WHEAT,
	"u": WallKind.LAUNDRY,
	"~": WallKind.WATER,
	"c": WallKind.CAR,
	"s": WallKind.SHED,
	"T": WallKind.TREE,
	"n": WallKind.FURNITURE,
	"r": WallKind.ROCK,
	"q": WallKind.LOW_ROCK,
	"l": WallKind.LOG_PILE,
	"P": WallKind.PALLET,
	"L": WallKind.LOCKER,
	"G": WallKind.GENERATOR,
	"X": WallKind.CHEST,
	"|": WallKind.POLE,
	"Z": WallKind.EMPTY, # stairs: the bottom end (see tools/plan_to_scene.gd)
	"z": WallKind.EMPTY, # stairs: the rest
	"W": WallKind.LOG_WALL,
	"%": WallKind.EMPTY, # a place a generator may spawn (2 x 2), see markers
	"^": WallKind.EMPTY, # a place a hook may spawn, see markers
}
## Scenes stamped on this map (stamp_scene()), freed once the map is built.
var scene_nodes: Array[Node] = []

## Stamp characters that only mark places (see markers).
const MARKERS := "%^"
## Walls placed freely that things may stand against (place_by_free_wall()).
const BACKING_WALLS := [WallKind.BRICK, WallKind.INTERIOR, WallKind.LOG_WALL, WallKind.WOOD_FENCE, WallKind.PICKET_FENCE]

var grid := PackedByteArray()
var rng := RandomNumberGenerator.new()
## Places marked in stamps (MARKERS character -> Array of cells): where generators
## and hooks may spawn on a fixed preset (MapTheme.place_marked_objectives()).
var markers := {}
## Levels a map type asked for (see request_level()), built after the ground floor.
var level_requests: Array = []
## Markers standing freely in map scenes (MapMarker): their cell -> [position
## (pixels), rotation], for the thing to stand exactly there.
var free_marks := {}
## Cells to leave free though nothing stands there: before a window or a pallet
## (keep_clear()). The random placing (find_spot() and the like) stays off them.
var kept_clear := {}
## Cells something placed freely reaches into without standing on them (the corner of
## a crate lying diagonally): they count as free ground, but nothing is put there.
var touched := {}


var _outside := {} # the cells of close_outside()
var match_seed := 0 ## What the map is built for (rng may follow a fixed plan: MapLayouts.LAYOUTS).


func _init(map_seed: int) -> void:
	match_seed = map_seed
	rng.seed = map_seed
	grid.resize(MapGenerator.width * MapGenerator.height) # zero filled, so all EMPTY


## Asks for another level: "basement" (the fixed basement), "upper" (a floor above
## `building`) or "cellar" (a floor below it), reached by `stairs` (a stairs shape,
## see below). The level mirrors `footprint` (the building, or a bit more for a
## fire escape) cell for cell: the stairs are at the same place on both.
## `plan`: the level's own building plan (rows as for stamp(), already turned),
## instead of rooms made up by the map type.
func request_level(kind: String, building: Rect2i, stairs: Dictionary, footprint := Rect2i(), plan: Variant = []) -> void:
	var mirrored := footprint if footprint.has_area() else building
	if kind == "upper": # with the open air around, to look down on the ground
		mirrored = mirrored.merge(building.grow(MapGenerator.VIEW_MARGIN))
	level_requests.append({"kind": kind, "building": building, "stairs": stairs, "footprint": mirrored, "plan": plan})


func has_basement() -> bool:
	return level_requests.any(func(request: Dictionary) -> bool: return request["kind"] == "basement")


# --- Stairs ------------------------------------------------------------------------
# A staircase is a strip of STAIRS cells with railings along its sides: it can only
# be entered at its bottom end on one level and at its top end on the other. Its
# cells are split in two halves: walking from half A into half B on level A takes
# a character to level B at the same spot (the levels mirror each other), and back
# the other way. A shape is a Dictionary:
#   cells, half_a, half_b: Array[Vector2i] (the halves listed from the middle out)
#   dir_a, dir_b: Vector2i, the way one walks along half A / half B going from A to B
#   rails: the cells around it; open_a / open_b: those that stay open (the way on)
#   on level A / B; outline: those on the building's outer wall (always wall);
#   door_b: wall cells opened on level B (a fire escape's door)

const STAIRS_LENGTH := 6
const STAIRS_LENGTHS := [6, 5, 4] ## Tried in this order where room is short.
const STAIRS_WIDTH := 2
const CORNER_LEG := 4
## Cells of open floor kept before both ends of a staircase.
const LANDING := 4


## The cells before an end of a staircase (`on_b`: the one stepped off on level B; as
## on level A), LANDING rows of STAIRS_WIDTH, the nearest first.
static func landing(shape: Dictionary, on_b: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if shape.has("at"): # placed freely
		var size := float(Rules.CELL_SIZE)
		var way: Vector2 = shape["dir_a"]
		var end: Vector2 = shape["at"] + (way * shape["length"] * size if on_b else Vector2.ZERO)
		for k in LANDING:
			for aside in [-0.5, 0.5]:
				cells.append(Vector2i(((end + (way if on_b else -way) * (k + 0.5) * size + way.orthogonal() * aside * size) / size).floor()))
		return cells
	var out: Vector2i = shape["dir_b"] if on_b else -shape["dir_a"]
	for k in LANDING:
		for cell: Vector2i in shape["open_b" if on_b else "open_a"]:
			cells.append(cell + out * k)
	return cells


## A straight staircase from `origin` (first cell, A end) along `along`, `width`
## cells toward `side`.
static func straight_stairs(origin: Vector2i, along: Vector2i, side: Vector2i, length := STAIRS_LENGTH,
		width := STAIRS_WIDTH) -> Dictionary:
	var half_a: Array = []
	var half_b: Array = []
	for i in range(length / 2 - 1, -1, -1):
		for j in width:
			half_a.append(origin + along * i + side * j)
	for i in range(length / 2, length):
		for j in width:
			half_b.append(origin + along * i + side * j)
	var shape := _stairs_shape(half_a, half_b, along, along)
	shape["width"] = width
	return shape


## An L-shaped staircase in a building's inner corner `corner`, with `along` and
## `side` pointing away from the walls: it is entered at the end of the leg along
## `along`, turns in the corner and leaves along `side`. The turn is the middle.
static func corner_stairs(corner: Vector2i, along: Vector2i, side: Vector2i, leg := CORNER_LEG, width := STAIRS_WIDTH) -> Dictionary:
	var half_a: Array = []
	var half_b: Array = []
	for i in width + leg:
		for j in width:
			half_a.append(corner + along * i + side * j)
	for j in range(width, width + leg):
		for i in width:
			half_b.append(corner + along * i + side * j)
	var shape := _stairs_shape(half_a, half_b, -along, side)
	shape["width"] = width
	shape["legs"] = [[StairShapes._rect(corner + along * width, along, side, leg, width), -along, "a"],
		[StairShapes._rect(corner, along, side, width, width), side, "a", true],
		[StairShapes._rect(corner + side * width, side, along, leg, width), side, "b"]]
	return shape


static func _stairs_shape(half_a: Array, half_b: Array, dir_a: Vector2i, dir_b: Vector2i) -> Dictionary:
	var cells: Array = half_a + half_b
	var inside := {}
	for cell: Vector2i in cells:
		inside[cell] = true
	var rails: Array = []
	for cell: Vector2i in cells:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var next := cell + Vector2i(dx, dy)
				if not inside.has(next) and not rails.has(next):
					rails.append(next)
	var open_a: Array = []
	for cell: Vector2i in half_a:
		if not inside.has(cell - dir_a):
			open_a.append(cell - dir_a)
	var open_b: Array = []
	for cell: Vector2i in half_b:
		if not inside.has(cell + dir_b):
			open_b.append(cell + dir_b)
	return {"cells": cells, "half_a": half_a, "half_b": half_b, "dir_a": dir_a, "dir_b": dir_b,
		"rails": rails, "open_a": open_a, "open_b": open_b, "outline": [], "door_b": []}


## A straight staircase placed freely: from `at` (the middle of its bottom end,
## pixels), turned `turn` (0 goes up toward the top of the map), `length` cells
## long. Its cells are those whose middle it covers; its railings are free walls.
static func free_stairs(at: Vector2, turn: float, length: int) -> Dictionary:
	var size := float(Rules.CELL_SIZE)
	var way := Vector2.UP.rotated(turn)
	var long := length * size
	var middle := at + way * long / 2.0
	var cells: Array = []
	var around: Array = []
	var reach := ceili(length / 2.0) + 3
	var center := Vector2i((middle / size).floor())
	for y in range(center.y - reach, center.y + reach + 1):
		for x in range(center.x - reach, center.x + reach + 1):
			var cell := Vector2i(x, y)
			var from := (Vector2(cell) + Vector2(0.5, 0.5)) * size - middle
			var past := Vector2(absf(from.dot(way)) - long / 2.0, absf(from.cross(way)) - STAIRS_WIDTH * size / 2.0)
			if past.x < 0.0 and past.y < 0.0:
				cells.append(cell)
			elif past.x < size and past.y < size:
				around.append(cell)
	var along := func(cell: Vector2i) -> float: return ((Vector2(cell) + Vector2(0.5, 0.5)) * size - middle).dot(way)
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return absf(along.call(p)) < absf(along.call(q)))
	return {"at": at, "turn": turn, "length": length, "cells": cells, "dir_a": way, "dir_b": way,
		"half_a": cells.filter(func(cell: Vector2i) -> bool: return along.call(cell) < 0.0),
		"half_b": cells.filter(func(cell: Vector2i) -> bool: return along.call(cell) >= 0.0),
		"rails": around, "open_a": [Vector2i(((at - way * size / 2.0) / size).floor())],
		"open_b": [Vector2i(((at + way * (long + size / 2.0)) / size).floor())], "outline": [], "door_b": []}


## Builds a free staircase on one level (see draw_stairs()): its cells, a railing
## along both sides and across the end that is on the other level.
func _draw_free_stairs(shape: Dictionary, offset: Vector2i, on_b: bool) -> void:
	for cell: Vector2i in shape["cells"]:
		set_kind(cell + offset, WallKind.STAIRS)
		MapGenerator.free_stairs_cells[cell + offset] = true
	var size := float(Rules.CELL_SIZE)
	var thick := WallKind.thickness(WallKind.RAILING)
	var way: Vector2 = shape["dir_a"]
	var side := way.orthogonal() * (STAIRS_WIDTH * size + thick) / 2.0
	var low: Vector2 = shape["at"] + Vector2(offset) * size
	var high: Vector2 = low + way * shape["length"] * size
	var closed: Vector2 = low - way * thick / 2.0 if on_b else high + way * thick / 2.0
	for line: Array in [[low + side, high + side], [low - side, high - side], [closed - side, closed + side]]:
		MapGenerator.add_free_wall(self, WallKind.RAILING, line[0], line[1])
		MapGenerator.free_walls[-1]["stairs"] = true


## Draws a staircase on level A (`on_b` false, `offset` zero) or B (moved by
## `offset`): the steps, railings, the open end, building walls kept as walls.
func draw_stairs(shape: Dictionary, offset: Vector2i, on_b: bool) -> void:
	LoadTick.tick()
	if shape.has("at"):
		_draw_free_stairs(shape, offset, on_b)
		return
	var open: Array = shape["open_b"] if on_b else shape["open_a"]
	for cell: Vector2i in shape["rails"]:
		if shape["outline"].has(cell) and not _solid_wall(get_kind(cell + offset)):
			set_kind(cell + offset, WallKind.BRICK)
		elif shape["outline"].has(cell):
			pass # the building's wall stays as it is
		elif open.has(cell) or shape.get("open", false) or shape.has("spiral"):
			if not _solid_wall(get_kind(cell + offset)) or open.has(cell):
				set_kind(cell + offset, WallKind.EMPTY)
		elif not _solid_wall(get_kind(cell + offset)): # a wall it runs along is its railing
			set_kind(cell + offset, WallKind.RAILING)
	for cell: Vector2i in open:
		set_kind(cell + offset, WallKind.EMPTY)
	if on_b and shape.has("deck"): # a fire escape's landing, railed off
		for cell: Vector2i in shape["deck"]:
			for step in DIRECTIONS + DIAGONALS:
				if get_kind(cell + step + offset) == WallKind.AIR:
					set_kind(cell + step + offset, WallKind.RAILING)
			set_kind(cell + offset, WallKind.EMPTY)
		for cell: Vector2i in shape["door_b"]:
			set_kind(cell + offset, WallKind.EMPTY)
	for cell: Vector2i in shape["cells"]:
		set_kind(cell + offset, WallKind.STAIRS)
	draw_stair_rails(shape, offset, on_b)
	for cell in landing(shape, on_b):
		kept_clear[cell + offset] = true
	for cell: Vector2i in shape["rails"]: # (nor is there a slit beside the railings)
		for step in DIRECTIONS + DIAGONALS:
			kept_clear[cell + step + offset] = true


## The railings that don't follow the cells: between the two flights of a double staircase, and
## round a spiral one that is not open.
func draw_stair_rails(shape: Dictionary, offset: Vector2i, on_b: bool) -> void:
	var lines: Array = []
	if shape.has("divider"):
		lines.append(shape["divider"].map(func(at: Vector2) -> Vector2: return at * Rules.CELL_SIZE))
	if shape.has("spiral") and not shape.get("open", false):
		var edges := StairShapes.edges(shape, StairShapes.steps(shape))
		lines.append(edges["end_a" if on_b else "end_b"])
		for side: Array in edges["sides"]:
			if side[0].distance_to(Vector2(shape["spiral"][0]) * Rules.CELL_SIZE) > StairShapes.POST * 2.0:
				lines.append([side[0] + side[4], side[1] + side[4]])
	for line: Array in lines:
		var moved := Vector2(offset) * Rules.CELL_SIZE
		MapGenerator.add_free_wall(self, WallKind.RAILING, line[0] + moved, line[1] + moved)
		MapGenerator.free_walls[-1]["stairs"] = true


## A plain wall (not a railing, a vault, a pallet gap or an object).
static func _solid_wall(kind: int) -> bool:
	return WallKind.is_support(kind) and kind not in [WallKind.RAILING, WallKind.BORDER, WallKind.AIR] \
		and not WallKind.is_vault(kind) and not WallKind.is_dynamic(kind) and kind not in WorldMap.OBJECT_KINDS


## A straight staircase from its two bottom cells `bottom` (in reading order)
## up along `along`, `length` cells long, drawn on level A; returns its shape.
## Planned with a free cell all round; beside a wall, the stairs move up against
## it (the wall is their railing there).
func place_stairs(bottom: Array, along: Vector2i, length: int) -> Dictionary:
	var side: Vector2i = bottom[1] - bottom[0]
	var shape := straight_stairs(bottom[0], along, side, length)
	for toward: Vector2i in [side, -side]:
		var by_wall := true
		for cell: Vector2i in shape["cells"]:
			var rail: Vector2i = cell + toward
			if not shape["cells"].has(rail) and not _solid_wall(get_kind(rail + toward)):
				by_wall = false
		if by_wall:
			shape = _moved_shape(shape, toward)
			break
	draw_stairs(shape, Vector2i.ZERO, false)
	return shape


## `shape` (a stairs shape) moved by `by` cells.
static func _moved_shape(shape: Dictionary, by: Vector2i) -> Dictionary:
	var moved := shape.duplicate()
	for key in ["cells", "half_a", "half_b", "rails", "open_a", "open_b", "outline", "door_b"]:
		moved[key] = shape[key].map(func(cell: Vector2i) -> Vector2i: return cell + by)
	StairShapes.move(moved, by)
	return moved


## True if nothing of an earlier staircase is in `rect`.
func _no_stairs_in(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var kind := get_kind(Vector2i(x, y))
			if kind == WallKind.STAIRS or kind == WallKind.RAILING:
				return false
	return true


## True if a pallet gap is in `rect` (stairs clearing their room there would cut
## the wall at its end away).
func _has_pallet(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if get_kind(Vector2i(x, y)) == WallKind.PALLET:
				return true
	return false


## The smallest rectangle covering `cells`.
static func _bounds(cells: Array) -> Rect2i:
	var low: Vector2i = cells[0]
	var high: Vector2i = cells[0]
	for cell: Vector2i in cells:
		low = low.min(cell)
		high = high.max(cell)
	return Rect2i(low, high - low + Vector2i.ONE)


## The room a staircase needs on level A, in cells: the steps, the way past its
## railings, and the floor before its lower end (with `both`, before the upper one too:
## where level B is as big as this one).
static func _stairs_room(shape: Dictionary, both: bool) -> Rect2i:
	var room := _bounds(shape["rails"]).grow(1).merge(_bounds(landing(shape, false)))
	return room.merge(_bounds(landing(shape, true))) if both else room


## A straight staircase somewhere inside `building` (its walls are the outline),
## clear of its outer walls if there is room, else along one, drawn on level A;
## whatever stood there (inner walls, furniture) gives way. A small building gets a
## shorter one rather than less floor before it. Empty if there is no room.
## Between two floors (not `plain`) it may turn out another kind (_other_stairs()).
func place_straight_stairs(building: Rect2i, plain := false) -> Dictionary:
	var interior := building.grow(-1)
	for length: int in STAIRS_LENGTHS:
		for attempt in 30:
			var along: Vector2i = pick([Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP])
			var side := Vector2i(-along.y, along.x)
			var origin := Vector2i(rng.randi_range(interior.position.x, interior.end.x - 1),
				rng.randi_range(interior.position.y, interior.end.y - 1))
			var shape := straight_stairs(origin, along, side, length)
			var room := _stairs_room(shape, true)
			if not interior.encloses(room) or not _no_stairs_in(room) or _has_pallet(room.grow(1)):
				continue
			if not plain:
				shape = _other_stairs(interior, shape)
				room = _stairs_room(shape, true)
			fill(room, WallKind.EMPTY)
			draw_stairs(shape, Vector2i.ZERO, false)
			return shape
		var by_wall := _place_wall_stairs(building, length, true, false)
		if not by_wall.is_empty():
			return by_wall
	return {}


## The kinds of staircases: [form, width, length (of a leg)].
const STAIRS_KINDS := {
	"narrow": ["straight", 2, 6], "long": ["straight", 2, 9], "wide": ["straight", 3, 6], "broad": ["straight", 4, 8],
	"corner": ["corner", 2, 4], "wide corner": ["corner", 3, 4], "broad corner": ["corner", 4, 4],
	"double": ["double", 2, 5], "wide double": ["double", 3, 5], "spiral": ["spiral", 3, 0]}


## A staircase of `kind` (STAIRS_KINDS) with its first cell (or its corner, or its post) at
## `origin`, going up along `along`, with its other side toward `side`.
static func stairs_of(kind: String, origin: Vector2i, along: Vector2i, side: Vector2i, open := false) -> Dictionary:
	var plan: Array = STAIRS_KINDS[kind]
	var shape: Dictionary
	match plan[0]:
		"corner":
			shape = corner_stairs(origin, along, side, plan[2], plan[1])
		"double":
			shape = StairShapes.double_stairs(origin, along, side, plan[2], plan[1])
		"spiral":
			shape = StairShapes.spiral_stairs(origin, along, side)
		_:
			shape = straight_stairs(origin, along, side, plan[2], plan[1])
	shape["open"] = open
	return shape


## In place of `plain`, a staircase of some other kind that has room in `interior`, as near it as
## may be; half of them without railings. (With luck of its own: the map's stays the same.)
func _other_stairs(interior: Rect2i, plain: Dictionary) -> Dictionary:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([interior, plain["cells"][0]])
	var kinds: Array = ["long", "wide", "wide", "corner", "wide corner", "double", "spiral", "narrow"]
	for attempt in 40:
		var along: Vector2i = DIRECTIONS[luck.randi_range(0, 3)]
		var side := Vector2i(-along.y, along.x) * (1 if luck.randf() < 0.5 else -1)
		var reach := 2 + attempt / 5
		var origin: Vector2i = plain["cells"][0] + Vector2i(luck.randi_range(-reach, reach), luck.randi_range(-reach, reach))
		var shape := stairs_of(kinds[luck.randi_range(0, kinds.size() - 1)], origin, along, side, luck.randf() < 0.5)
		var room := _stairs_room(shape, true)
		if interior.encloses(room) and _no_stairs_in(room) and not _has_pallet(room.grow(1)):
			return shape
	return plain


## Stairs down along an inside wall of `building`, as near a corner as they fit:
## straight ones, or, where there is no room for those, L-shaped ones in one of the
## `corners` (0 top left, 1 top right, 2 bottom left, 3 bottom right). Drawn on level
## A; empty if none fit. The walls along them have no opening (a building keeps its
## doors). `to_basement`: they lead to the basement, which has room of its own below
## (basement_footprint()); else to a floor just like this one. With `fixed` nothing is
## left to chance. `near` (cells): not in just any corner, but as near to there as they fit.
func place_corner_stairs(building: Rect2i, corners: Array = [0, 1, 2, 3], fixed := false, to_basement := false, near := Vector2.INF) -> Dictionary:
	for length: int in STAIRS_LENGTHS:
		var straight := _place_wall_stairs(building, length, not to_basement, fixed, near)
		if not straight.is_empty():
			return straight
	var interior := building.grow(-1)
	var last := interior.end - Vector2i.ONE
	var choices := corners.duplicate()
	if not fixed:
		shuffle(choices)
	for k: int in choices:
		var corner: Vector2i = [interior.position, Vector2i(last.x, interior.position.y),
			Vector2i(interior.position.x, last.y), last][k]
		var inward := Vector2i(1 if k in [0, 2] else -1, 1 if k in [0, 1] else -1)
		for flip: bool in [false, true]:
			var along := Vector2i(0, inward.y) if flip else Vector2i(inward.x, 0)
			var side := Vector2i(inward.x, 0) if flip else Vector2i(0, inward.y)
			var shape := corner_stairs(corner, along, side)
			var landings := landing(shape, false) + ([] as Array[Vector2i] if to_basement else landing(shape, true))
			if landings.all(interior.has_point) and _build_by_wall(shape, building, not to_basement):
				return shape
	return {}


## A straight staircase of `length` cells along one of `building`'s outer walls,
## nearest to a corner, with room before its lower end and, with `both`, its upper one.
func _place_wall_stairs(building: Rect2i, length: int, both: bool, fixed: bool, near := Vector2.INF) -> Dictionary:
	var interior := building.grow(-1)
	var options: Array = [] # [cells from the corner, origin, along, side]
	for wall: Vector2i in DIRECTIONS:
		var axis := Vector2i(absi(wall.y), absi(wall.x))
		var long := interior.size.x if axis.x != 0 else interior.size.y
		var first := interior.position if wall.x < 0 or wall.y < 0 else (interior.end - Vector2i.ONE) - axis * (long - 1)
		for at in long - length + 1:
			for along: Vector2i in [axis, -axis]:
				var before := at if along == axis else long - at - length # free cells before its lower end
				var after := long - length - before
				if before >= LANDING and (after >= LANDING or not both):
					var far := float(mini(before, after)) if near == Vector2.INF else near.distance_to(Vector2(first) + Vector2(axis) * (at + length / 2.0))
					options.append([far, first + axis * (at if along == axis else at + length - 1), along, -wall])
	if not fixed:
		shuffle(options)
	var from_corner := range(options.size())
	from_corner.sort_custom(func(a: int, b: int) -> bool: # (in the order given where they are as near)
		return options[a][0] < options[b][0] or options[a][0] == options[b][0] and a < b)
	for k: int in from_corner:
		var shape := straight_stairs(options[k][1], options[k][2], options[k][3], length)
		if _build_by_wall(shape, building, both):
			return shape
	return {}


## Draws `shape` (against `building`'s outer wall) on level A if nothing is in its
## way there but inner walls and furniture: those give way. False if it can't stand there.
func _build_by_wall(shape: Dictionary, building: Rect2i, both: bool) -> bool:
	var interior := building.grow(-1)
	var room := _stairs_room(shape, both).intersection(interior)
	if not _no_stairs_in(room) or _has_pallet(room.grow(1)):
		return false
	var beside := {} # the outer wall along the steps is their railing
	for cell: Vector2i in shape["cells"]:
		for step in DIRECTIONS:
			if not interior.has_point(cell + step) and not shape["open_b"].has(cell + step):
				beside[cell + step] = true
	for cell: Vector2i in shape["rails"]:
		if not interior.has_point(cell):
			if get_kind(cell) not in [WallKind.BRICK, WallKind.LOG_WALL]:
				return false
			var in_line := [0, 1].any(func(k: int) -> bool: return beside.keys().any(func(other: Vector2i) -> bool: return other[k] == cell[k] \
				and beside.has(other + (Vector2i(0, 1) if k == 0 else Vector2i(1, 0)))))
			if beside.has(cell) or in_line:
				shape["outline"].append(cell)
	fill(room, WallKind.EMPTY)
	draw_stairs(shape, Vector2i.ZERO, false)
	for cell in landing(shape, false) + (landing(shape, true) if both else []):
		kept_clear[cell] = true
	return true


## Where the basement (Basement) lies under the stairs `shape` that lead to it.
static func basement_footprint(shape: Dictionary) -> Rect2i:
	return Basement.new(shape).footprint()


## A straight staircase outside along one of `building`'s outer walls, a fire
## escape: entered from the yard on level A, it leads to a landing outside with a door
## in the wall on level B. Drawn on level A. Empty if no side has room.
func place_fire_escape(building: Rect2i) -> Dictionary:
	var sides := DIRECTIONS.duplicate()
	shuffle(sides)
	for outward: Vector2i in sides:
		var along := Vector2i(absi(outward.y), absi(outward.x))
		var length := building.size.x if along.x != 0 else building.size.y
		if length < STAIRS_LENGTH + LANDING * 2:
			continue
		var wall_row := building.position if outward.x < 0 or outward.y < 0 else building.end - Vector2i.ONE
		var start := rng.randi_range(LANDING, length - STAIRS_LENGTH - LANDING)
		var first := Vector2i(building.position.x + start if along.x != 0 else wall_row.x,
			building.position.y + start if along.y != 0 else wall_row.y) + outward
		if chance(0.5): # up the other way
			first += along * (STAIRS_LENGTH - 1)
			along = -along
		var shape := straight_stairs(first, along, outward)
		var outside: Array = []
		for cell: Vector2i in shape["rails"] + shape["open_a"]:
			if building.has_point(cell):
				shape["outline"].append(cell)
			else:
				outside.append(cell)
		if not (shape["cells"] + outside + landing(shape, false)).all(func(cell: Vector2i) -> bool:
				return MapGenerator.is_inside(cell) and is_free(cell)):
			continue
		# On level B: the landing, and the door in the wall beside its middle.
		shape["deck"] = landing(shape, true)
		for k in [1, 2]:
			shape["door_b"].append(first + along * (STAIRS_LENGTH + k) - outward)
		draw_stairs(shape, Vector2i.ZERO, false)
		return shape
	return {}


## Makes the grid bigger (the new space is solid), keeping what is drawn.
func extend(new_size: Vector2i) -> void:
	var old_width := MapGenerator.width
	var old_height := MapGenerator.height
	var old := grid
	grid = PackedByteArray()
	grid.resize(new_size.x * new_size.y)
	grid.fill(WallKind.BORDER)
	for y in old_height:
		for x in old_width:
			grid[y * new_size.x + x] = old[y * old_width + x]
	MapGenerator.width = new_size.x
	MapGenerator.height = new_size.y


## Makes what the shape of the map leaves out (MapGenerator.outside) solid, for good.
func close_outside() -> void:
	for rect in MapGenerator.outside:
		fill(rect, WallKind.BORDER)
		for cell in MapPieces.rect_cells(rect):
			_outside[cell] = true


func get_kind(cell: Vector2i) -> int:
	return MapGenerator.kind_in(grid, cell)


func set_kind(cell: Vector2i, kind: int, diagonal := false) -> void:
	if MapGenerator.is_inside(cell) and not _outside.has(cell):
		var i := MapGenerator.index(cell.x, cell.y)
		grid[i] = kind | (WallKind.DIAGONAL if diagonal and kind != WallKind.EMPTY else 0) | (grid[i] & WallKind.INDOOR)


## Marks every cell of `rect` as indoors (floor colour only).
func mark_indoor(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if MapGenerator.is_inside(Vector2i(x, y)):
				grid[MapGenerator.index(x, y)] |= WallKind.INDOOR


## The opposite: `rect` lies under the open sky.
func mark_outdoor(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if MapGenerator.is_inside(Vector2i(x, y)):
				grid[MapGenerator.index(x, y)] &= ~WallKind.INDOOR


func is_diagonal(cell: Vector2i) -> bool:
	return MapGenerator.is_diagonal_in(grid, cell)


func is_free(cell: Vector2i) -> bool:
	return get_kind(cell) == WallKind.EMPTY


# --- Random helpers -------------------------------------------------------------

func chance(probability: float) -> bool:
	return rng.randf() < probability


func pick(items: Array) -> Variant:
	return items[rng.randi_range(0, items.size() - 1)]


## Picks a key of `weights` (key -> relative weight).
func pick_weighted(weights: Dictionary) -> Variant:
	var total := 0.0
	for weight: float in weights.values():
		total += weight
	var roll := rng.randf() * total
	for key: Variant in weights:
		roll -= weights[key]
		if roll < 0.0:
			return key
	return weights.keys()[-1]


func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap


# --- Painting -------------------------------------------------------------------

func fill(rect: Rect2i, kind: int) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			set_kind(Vector2i(x, y), kind)


## Paints the cells on the edge of `rect`.
func outline(rect: Rect2i, kind: int) -> void:
	for x in range(rect.position.x, rect.end.x):
		set_kind(Vector2i(x, rect.position.y), kind)
		set_kind(Vector2i(x, rect.end.y - 1), kind)
	for y in range(rect.position.y, rect.end.y):
		set_kind(Vector2i(rect.position.x, y), kind)
		set_kind(Vector2i(rect.end.x - 1, y), kind)


## Paints a straight horizontal or vertical line, both ends included.
func line(from: Vector2i, to: Vector2i, kind: int) -> void:
	for cell in line_cells(from, to):
		set_kind(cell, kind)


static func line_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var step := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var cell := from
	cells.append(cell)
	while cell != to:
		cell += step
		cells.append(cell)
	return cells


## True if every cell of `rect` is inside the map and empty.
func is_empty(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not is_free(Vector2i(x, y)) or kept_clear.has(Vector2i(x, y)) or touched.has(Vector2i(x, y)):
				return false
	return true


## Keeps the ground free on both sides of an opening at `middle` (pixels), `half`
## (pixels) long either way along `along`, `depth` cells deep.
func keep_clear(middle: Vector2, along: Vector2, half: float, depth := 3.5) -> void:
	var size := float(Rules.CELL_SIZE)
	var reach := ceili(maxf(half / size, depth)) + 1
	var center := Vector2i((middle / size).floor())
	for y in range(center.y - reach, center.y + reach + 1):
		for x in range(center.x - reach, center.x + reach + 1):
			var from := (Vector2(x, y) + Vector2(0.5, 0.5)) * size - middle
			if absf(from.dot(along)) < half + size / 2.0 and absf(from.cross(along)) < depth * size:
				kept_clear[Vector2i(x, y)] = true


## Keeps the cells around `outline` (pixels) free: what has slanted or uneven edges
## would leave a slit beside another thing, too narrow to walk through.
func keep_ring(outline: PackedVector2Array) -> void:
	var size := float(Rules.CELL_SIZE)
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	for y in range(floori(bounds.position.y / size) - 1, ceili(bounds.end.y / size) + 1):
		for x in range(floori(bounds.position.x / size) - 1, ceili(bounds.end.x / size) + 1):
			if not Geometry2D.intersect_polygons(outline, SightShapes.square_outline(x, y, size - 1.0)).is_empty():
				kept_clear[Vector2i(x, y)] = true


## A random spot for a `size` rectangle inside `area` with `margin` empty cells
## around it. Returns an empty Rect2i if none was found.
func find_spot(size: Vector2i, area: Rect2i, margin := 1, attempts := 40) -> Rect2i:
	if size.x > area.size.x or size.y > area.size.y:
		return Rect2i()
	for i in attempts:
		var spot := Rect2i(area.position + Vector2i(
			rng.randi_range(0, area.size.x - size.x), rng.randi_range(0, area.size.y - size.y)), size)
		if is_empty(spot.grow(margin)):
			return spot
	return Rect2i()


## Places a rectangle of `kind` somewhere in `area`; returns where (or an empty Rect2i).
func place_rect(size: Vector2i, area: Rect2i, kind: int, margin := 1) -> Rect2i:
	var spot := find_spot(size, area, margin)
	if spot.has_area():
		fill(spot, kind)
		if kind == WallKind.TREE: # (round)
			for cell in MapPieces.rect_cells(spot.grow(1)):
				kept_clear[cell] = true
	return spot


## Paints an ASCII stamp (rows of STAMP_KINDS characters) with its top left corner
## at `origin`, mirrored left to right if `mirror`, then turned `turns` times by
## 90 degrees clockwise.
func stamp(rows: Array, origin: Vector2i, turns := 0, mirror := false) -> void:
	LoadTick.tick()
	var size := Vector2i(rows[0].length(), rows.size())
	for y in size.y:
		var row: String = rows[y]
		for x in size.x:
			var key := row[x]
			if key == " ":
				continue
			var cell := Vector2i(size.x - 1 - x if mirror else x, y)
			var turned_size := size
			for turn in turns % 4:
				cell = Vector2i(turned_size.y - 1 - cell.y, cell.x)
				turned_size = Vector2i(turned_size.y, turned_size.x)
			set_kind(origin + cell, STAMP_KINDS[key])
			if MARKERS.contains(key):
				if not markers.has(key):
					markers[key] = []
				markers[key].append(origin + cell)


## A map scene from the file `path`, turned and mirrored (MapScene.turn()); kept
## until the map is built.
func open_scene(path: String, turns := 0, mirror := false) -> MapScene:
	LoadTick.tick()
	var scene: MapScene = (load(path) as PackedScene).instantiate()
	scene_nodes.append(scene)
	scene.turn(turns, mirror)
	return scene


## Puts a map scene made in the editor (MapScene) with its top left corner at
## `origin` (a cell): its terrain, walls (on cells, or placed freely), things,
## indoor floor and stairs. Returns its stairs: [{shape, leads_to, upper (the
## floor above, a MapScene, or null)}], for the map type to ask for the levels.
func stamp_scene(scene: MapScene, origin: Vector2i) -> Array:
	LoadTick.tick()
	var size := float(Rules.CELL_SIZE)
	for child in scene.get_children():
		if child is MapArea and not child.is_free():
			for cell: Vector2i in child.cells():
				set_kind(origin + cell, child.wall_kind())
	var openings := _stamp_openings(scene, Vector2(origin) * size)
	for child in scene.get_children():
		if child is MapWall:
			_stamp_wall(child, origin, openings)
	for child in scene.get_children():
		if child is MapPiece and not child.is_free():
			for cell: Vector2i in child.cells():
				set_kind(origin + cell, child.wall_kind())
	_stamp_free(scene, Vector2(origin) * size)
	for child in scene.get_children():
		if not child is MapMarker:
			continue
		var key := "%" if child.kind == "generator" else "^"
		if not markers.has(key):
			markers[key] = []
		if child.is_free():
			var place: Vector2 = Vector2(origin) * size + child.position
			var cell := Vector2i((place / size).floor())
			free_marks[cell] = [place, child.rotation]
			markers[key].append(cell)
		else:
			for cell: Vector2i in child.cells():
				markers[key].append(origin + cell)
	if scene.indoor.has_area():
		mark_indoor(Rect2i(origin + scene.indoor.position, scene.indoor.size))
	var upper: MapScene = null
	for child in scene.get_children():
		if child is MapScene and child.level == "upper":
			upper = child
	var stairs: Array = []
	for child in scene.get_children():
		if child is MapStairs:
			if child.is_free():
				var shape := free_stairs(Vector2(origin) * size + child.position, child.rotation, child.length)
				draw_stairs(shape, Vector2i.ZERO, false)
				stairs.append({"shape": shape, "leads_to": child.leads_to, "upper": upper})
				continue
			var placement: Array = child.bottom_and_way()
			var bottom: Array = placement[0].map(func(cell: Vector2i) -> Vector2i: return origin + cell)
			stairs.append({"shape": place_stairs(bottom, placement[1], child.length), "leads_to": child.leads_to,
				"upper": upper})
	return stairs


## What stands freely in a map scene (its top left corner at `at`, pixels): turned
## or off the cells, and terrain with its own outline. After the rest, so that it
## only takes cells nothing else stands on.
func _stamp_free(scene: MapScene, at: Vector2) -> void:
	for child in scene.get_children():
		if child is MapPiece and child.is_free() and not child.is_opening():
			MapGenerator.add_free_piece(self, child.wall_kind(), at + child.position, child.rotation)
		elif child is MapArea and child.is_free():
			var kind: int = child.wall_kind()
			var full := Vector2(child.size) * Rules.CELL_SIZE
			if kind == WallKind.HILL:
				MapGenerator.add_free_piece(self, kind, at + child.transform * (full / 2.0), child.rotation, child.size, child.ramps)
				continue
			if kind == WallKind.CAR or kind == WallKind.TREE: # drawn whole; a car along its long side
				var lying: bool = child.size.x > child.size.y
				MapGenerator.add_free_piece(self, kind, at + child.transform * (full / 2.0),
					child.rotation - (PI / 2.0 if lying else 0.0),
					Vector2i(child.size.y, child.size.x) if lying else child.size)
				continue
			MapGenerator.add_free_area(self, kind, _placed(child.transform, at,
				PackedVector2Array([Vector2.ZERO, Vector2(full.x, 0.0), full, Vector2(0.0, full.y)])))
		elif child is MapTerrain and child.polygon.size() >= 3:
			MapGenerator.add_free_area(self, child.wall_kind(), _placed(child.transform, at, child.polygon))


static func _placed(transform: Transform2D, at: Vector2, points: PackedVector2Array) -> PackedVector2Array:
	var placed := PackedVector2Array()
	for point in points:
		placed.append(at + transform * point)
	return placed


## The windows, fence gaps and pallet gaps placed freely in a map scene, first of
## all: the walls leave room for them. One near a wall settles onto its line, at its
## angle. Returns [middle, unit vector along it, half its length] each (pixels in
## the scene), to cut the walls by.
func _stamp_openings(scene: MapScene, at: Vector2) -> Array:
	var openings: Array = []
	for piece in scene.get_children():
		if not (piece is MapPiece and piece.is_free() and piece.is_opening()):
			continue
		var lines: Array = []
		for wall in scene.get_children():
			if wall is MapWall:
				for i in wall.points.size() - 1:
					lines.append([wall.transform * wall.points[i], wall.transform * wall.points[i + 1]])
		var settled := settle_opening(piece.position, piece.rotation, lines)
		var middle: Vector2 = settled[0]
		var rotation: float = settled[1]
		MapGenerator.add_free_piece(self, piece.wall_kind(), at + middle, rotation)
		openings.append([middle, Vector2.RIGHT.rotated(rotation), MapPieces.HALF[piece.wall_kind()].x])
	return openings


## An opening at `position` turned `rotation`, moved onto the nearest of the walls
## `lines` ([a, b] each) within a cell, at its angle: [position, rotation].
static func settle_opening(position: Vector2, rotation: float, lines: Array) -> Array:
	var result := [position, rotation]
	var nearest := float(Rules.CELL_SIZE)
	for line: Array in lines:
		var on_line := Geometry2D.get_closest_point_to_segment(position, line[0], line[1])
		if line[0] != line[1] and on_line.distance_to(position) < nearest:
			nearest = on_line.distance_to(position)
			var angle: float = (line[1] - line[0]).angle()
			if absf(angle_difference(angle, rotation)) > PI / 2.0:
				angle += PI # keeps facing the side it was made to face
			result = [on_line, angle]
	return result


## The parts of the wall from `a` to `b` (`thickness` thick) left standing beside
## `openings` (see _stamp_openings()): [[a, b] ...].
static func _around_openings(a: Vector2, b: Vector2, thickness: float, openings: Array) -> Array:
	var parts: Array = [[0.0, 1.0]]
	for opening: Array in openings:
		var along: Vector2 = opening[1]
		var from := Vector2((a - opening[0]).dot(along), (a - opening[0]).cross(along))
		var way := Vector2((b - a).dot(along), (b - a).cross(along))
		var enter := 0.0
		var leave := 1.0
		# (Half its thickness more: a wall reaches that far past its end points.)
		for side: Array in [[from.x, way.x, opening[2] + thickness / 2.0], [from.y, way.y, 10.0]]:
			if absf(side[1]) < 0.01:
				if absf(side[0]) > side[2] - 0.5: # (the wall across its end is only touched)
					leave = -1.0
				continue
			var one: float = (-side[2] - side[0]) / side[1]
			var other: float = (side[2] - side[0]) / side[1]
			enter = maxf(enter, minf(one, other))
			leave = minf(leave, maxf(one, other))
		if leave <= enter:
			continue
		var left: Array = []
		for part: Array in parts:
			if part[0] < enter:
				left.append([part[0], minf(part[1], enter)])
			if part[1] > leave:
				left.append([maxf(part[0], leave), part[1]])
		parts = left
	if parts == [[0.0, 1.0]]:
		return [[a, b]] # (whole)
	parts = parts.filter(func(part: Array) -> bool: return (part[1] - part[0]) * a.distance_to(b) > 1.0) # (no crumbs)
	return parts.map(func(part: Array) -> Array: return [a.lerp(b, part[0]), a.lerp(b, part[1])])


## A free wall from `a` to `b` (pixels), with room for the `openings` in it.
func add_cut_wall(kind: int, a: Vector2, b: Vector2, openings: Array) -> void:
	for part: Array in _around_openings(a, b, WallKind.thickness(kind), openings):
		MapGenerator.add_free_wall(self, kind, part[0], part[1])
		MapGenerator.free_walls[-1]["whole"] = [a, b]


## A MapWall onto the map: each stretch on cell middles, straight or at 45 degrees,
## as wall cells; any other stretch, or one with an opening placed freely in it, as
## free walls.
func _stamp_wall(wall: MapWall, origin: Vector2i, openings: Array = []) -> void:
	var size := float(Rules.CELL_SIZE)
	var points: Array[Vector2] = []
	for point in wall.points:
		points.append(wall.transform * point)
	if points.size() == 1:
		points.append(points[0])
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var delta := b - a
		var on_cells := _on_middle(a) and _on_middle(b) \
			and (is_zero_approx(delta.x) or is_zero_approx(delta.y) or is_equal_approx(absf(delta.x), absf(delta.y)))
		var parts := _around_openings(a, b, WallKind.thickness(wall.wall_kind()), openings)
		if not on_cells or parts != [[a, b]]:
			for part: Array in parts:
				MapGenerator.add_free_wall(self, wall.wall_kind(), Vector2(origin) * size + part[0],
					Vector2(origin) * size + part[1])
				MapGenerator.free_walls[-1]["whole"] = [Vector2(origin) * size + a, Vector2(origin) * size + b]
			continue
		var from := origin + Vector2i((a / size).floor())
		var to := origin + Vector2i((b / size).floor())
		var step := (to - from).sign()
		var diagonal := step.x != 0 and step.y != 0
		for k in maxi(absi(to.x - from.x), absi(to.y - from.y)) + 1:
			set_kind(from + step * k, wall.wall_kind(), diagonal)


static func _on_middle(point: Vector2) -> bool:
	var half := Rules.CELL_SIZE / 2.0
	return is_zero_approx(fposmod(point.x - half, Rules.CELL_SIZE)) and is_zero_approx(fposmod(point.y - half, Rules.CELL_SIZE))


## Puts one `kind` (a locker, a hook, a chest) with its back to a wall placed freely
## in `area`, at the wall's angle, where its body and the ground before it are free.
## False if there is no such place.
func place_by_free_wall(area: Rect2i, kind: int, attempts := 24) -> bool:
	var size := float(Rules.CELL_SIZE)
	var half: Vector2 = MapPieces.HALF[kind]
	var pixels := Rect2(Vector2(area.position) * size, Vector2(area.size) * size)
	var walls := MapGenerator.free_walls.filter(func(wall: Dictionary) -> bool:
		return not wall.has("outline") and wall["kind"] in BACKING_WALLS and pixels.has_point((wall["a"] + wall["b"]) / 2.0) \
			and wall["a"].distance_to(wall["b"]) > half.x * 2.0 + 8.0)
	if walls.is_empty():
		return false
	for attempt in attempts:
		var wall: Dictionary = pick(walls)
		var along: Vector2 = wall["dir"]
		var out := along.orthogonal() * (1.0 if chance(0.5) else -1.0)
		var at := rng.randf_range(half.x + 4.0, wall["a"].distance_to(wall["b"]) - half.x - 4.0)
		var middle: Vector2 = wall["a"] + along * at + out * (wall["thickness"] / 2.0 + half.y + 0.5)
		var own := {}
		for cell: Vector2i in wall["cells"]:
			own[cell] = true
		var clear := true
		for deep in range(int(-half.y), int(half.y + size * 2.5), 6): # its body, then room to stand
			for wide in range(int(-half.x - size), int(half.x + size) + 1, 6): # (and to pass it)
				var cell := Vector2i(((middle + out * deep + along * wide) / size).floor())
				if kept_clear.has(cell) or touched.has(cell) and deep >= half.y + size or not is_free(cell) and not (own.has(cell) and deep < half.y + 4.0):
					clear = false
		if not clear or not area.has_point(Vector2i((middle / size).floor())):
			continue
		var rotation := Vector2.DOWN.angle_to(out)
		if TightGaps.squeezes(MapWalls.body_of(middle, rotation, half)):
			continue
		for cell: Vector2i in MapPieces.free_piece(kind, middle, rotation)["on"]: # its cells are its own, not the wall's
			if own.has(cell):
				set_kind(cell, WallKind.EMPTY)
				MapGenerator.free_wall_cells.erase(cell)
				for other: Dictionary in MapGenerator.free_walls:
					other["cells"].erase(cell)
		MapGenerator.add_free_piece(self, kind, middle, rotation)
		return true
	return false


## Places a row of up to `count` cells of `kind` against a wall somewhere in
## `area`: each with a solid wall behind it and two free cells in front, the row
## running along the wall. Returns how many it placed (0 if no spot was found).
## `cells_only`: not against what stands freely (its cells do not show its edge).
func place_against_wall(area: Rect2i, kind: int, count := 1, attempts := 60, cells_only := false) -> int:
	for attempt in attempts:
		var cell := Vector2i(rng.randi_range(area.position.x, area.end.x - 1), rng.randi_range(area.position.y, area.end.y - 1))
		var directions := DIRECTIONS.duplicate()
		shuffle(directions)
		for back: Vector2i in directions:
			if not _wall_spot(cell, back) or cells_only and _stands_freely(cell + back):
				continue
			var along := Vector2i(-back.y, back.x)
			var row: Array[Vector2i] = [cell]
			while row.size() < count and _wall_spot(row[-1] + along, back) \
					and not (cells_only and _stands_freely(row[-1] + along + back)):
				row.append(row[-1] + along)
			if row.any(func(spot: Vector2i) -> bool: return _squeezed_at(spot, kind, back)):
				continue
			if kind == WallKind.CHEST: # wider than its cell
				if [1, 2, -1, -2].any(func(step: int) -> bool: return not is_free(cell + along * step)) \
						or is_free(cell + back + along) or is_free(cell + back - along) or beside_thing(Rect2i(cell - along.abs(), Vector2i.ONE + along.abs() * 2)):
					continue
				for step: int in [1, 2, -1, -2]:
					touched[cell + along * step] = true
			for spot in row:
				set_kind(spot, kind)
			return row.size()
	return 0


## True if a thing of `kind` in `cell` would leave a slit beside what stands freely.
static func _squeezed_at(cell: Vector2i, kind: int, back := Vector2i.UP) -> bool:
	if kind == WallKind.CHEST: # wider than its cell
		var half: Vector2 = MapPieces.HALF[kind]
		return TightGaps.squeezes(MapWalls.body_of((Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE - Vector2(back) * (half.y - Rules.CELL_SIZE / 2.0),
			Vector2.UP.angle_to(Vector2(back)), half))
	return TightGaps.squeezes(MapWalls.body_of((Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, 0.0,
		(MapPieces.HALF.get(kind, Vector2(8, 8)) as Vector2).min(Vector2(8, 8))))


static func _stands_freely(cell: Vector2i) -> bool:
	return MapGenerator.free_wall_cells.has(cell) or MapGenerator.free_piece_cells.has(cell)


## A free cell with a real wall behind it (`back`) and free ground in front.
func _wall_spot(cell: Vector2i, back: Vector2i) -> bool:
	if beside_thing(Rect2i(cell, Vector2i.ONE)):
		return false
	var along := Vector2i(back.y, back.x)
	for step in [Vector2i.ZERO, along, -along, along * 2, along * -2]: # (what lies there at an angle reaches in)
		if touched.has(cell + step) or touched.has(cell + step - back):
			return false
	for step in [along, -along]: # nor may it squeeze the way past a wall's end
		if is_free(cell + step) and not is_free(cell + step - back):
			return false
	var wall := get_kind(cell + back)
	return is_free(cell) and not kept_clear.has(cell) and wall not in [WallKind.BORDER, WallKind.TREE, WallKind.CAR, WallKind.LOCKER] \
		and WallKind.is_support(wall) \
		and not WallKind.is_vault(wall) and not WallKind.is_dynamic(wall) \
		and is_free(cell - back) and is_free(cell - back * 2) and not touched.has(cell - back)


## True if a hook, a chest, a generator or the like stands in the cells around `rect`:
## smaller than their cells, there would be a slit between them.
func beside_thing(rect: Rect2i) -> bool:
	var things := [WallKind.HOOK, WallKind.CHEST, WallKind.GENERATOR, WallKind.POLE, WallKind.GATE_SWITCH, WallKind.FURNITURE]
	if MapGenerator.look() != "": # (there more of it stands on the cells)
		things.append_array([WallKind.SHED, WallKind.ROCK, WallKind.LOW_ROCK, WallKind.LOG_PILE])
	return MapPieces.rect_cells(rect.grow(1)).any(func(cell: Vector2i) -> bool:
		return not rect.has_point(cell) and get_kind(cell) in things)


## Grows an organic blob of about `count` cells of `kind` inside `area`, keeping
## one empty cell between it and anything else. Returns the number of cells painted.
func blob(area: Rect2i, count: int, kind: int) -> int:
	var start := find_spot(Vector2i.ONE, area, 1)
	if not start.has_area():
		return 0
	var cells: Array[Vector2i] = [start.position]
	var own := {start.position: true}
	for attempt in count * 6:
		if cells.size() >= count:
			break
		var next: Vector2i = pick(cells) + pick(DIRECTIONS)
		if own.has(next) or not area.has_point(next) or not _is_clear_around(next, own):
			continue
		cells.append(next)
		own[next] = true
	for cell in cells:
		set_kind(cell, kind)
	return cells.size()


func _is_clear_around(cell: Vector2i, own: Dictionary) -> bool:
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var other := Vector2i(x, y)
			if not own.has(other) and not is_free(other):
				return false
	return true


# --- Finishing ------------------------------------------------------------------

## Runs after a theme painted the map: drops vaults that can't be used and opens
## walls until every walkable area is connected. Areas that still can't be reached
## (cut off by walls thicker than two cells) are filled with `filler`.
func finish(filler: int) -> void:
	_drop_broken_vaults()
	_connect_regions(filler)
	_drop_broken_vaults()


## A vault that can't be crossed becomes the wall around it (or floor if there is none).
func _drop_broken_vaults() -> void:
	var vault_kinds := _kind_table(WallKind.is_vault)
	for i in grid.size():
		var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
		if vault_kinds[grid[i] & WallKind.KIND_MASK] == 0 or MapGenerator.free_piece_cells.has(cell):
			continue
		if MapGenerator.vault_axis(grid, cell) == Vector2i.ZERO:
			var diagonal := is_diagonal(cell)
			var replacement := WallKind.EMPTY
			for direction in DIAGONALS if diagonal else DIRECTIONS:
				var kind := get_kind(cell + direction)
				if MapGenerator.is_inside(cell + direction) and WallKind.blocks_movement(kind) and not WallKind.is_vault(kind):
					replacement = kind
					break
			set_kind(cell, replacement, diagonal)


## 1 for every kind (index) `test` is true for, else 0: a fast lookup on raw grid values.
static func _kind_table(test: Callable) -> PackedByteArray:
	var table := PackedByteArray()
	table.resize(WallKind.KIND_MASK + 1)
	for kind in WallKind.KIND_MASK + 1:
		table[kind] = 1 if WallKind._DATA.has(kind) and test.call(kind) else 0
	return table


## Labels the walkable regions; returns [labels (PackedInt32Array, -1 = blocked), sizes].
func _label_regions() -> Array:
	var labels := PackedInt32Array()
	labels.resize(grid.size())
	labels.fill(-1)
	var passable := _kind_table(WallKind.is_passable)
	var width := MapGenerator.width
	var height := MapGenerator.height
	var sizes: Array[int] = []
	for start in grid.size():
		if labels[start] != -1 or passable[grid[start] & WallKind.KIND_MASK] == 0:
			continue
		var region := sizes.size()
		var count := 0
		var stack: Array[int] = [start]
		labels[start] = region
		while not stack.is_empty():
			var i: int = stack.pop_back()
			count += 1
			var x := i % width
			var y := i / width
			for j in [i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1,
					i - width if y > 0 else -1, i + width if y < height - 1 else -1]:
				if j >= 0 and labels[j] == -1 and passable[grid[j] & WallKind.KIND_MASK] == 1:
					labels[j] = region
					stack.append(j)
		sizes.append(count)
	return [labels, sizes]


func _connect_regions(filler: int) -> void:
	for attempt in 100:
		var labelled := _label_regions()
		var labels: PackedInt32Array = labelled[0]
		var sizes: Array[int] = labelled[1]
		_leave_corners(labels, sizes)
		if sizes.filter(func(size: int) -> bool: return size > 0).size() <= 1:
			return
		var main := sizes.find(sizes.max())
		# Openings that join a region to the main one, per region; else any two regions.
		var to_main := {}
		var others: Array = []
		for y in MapGenerator.height:
			LoadTick.tick()
			for x in MapGenerator.width:
				var cell := Vector2i(x, y)
				var kind := get_kind(cell)
				if WallKind.is_passable(kind) or WallKind.is_vault(kind):
					continue
				for axis: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					for depth in [1, 2]:
						var opening := _opening(labels, cell, axis, depth)
						if opening.is_empty():
							continue
						var a: int = opening[0]
						var b: int = opening[1]
						if a == main or b == main:
							var region := b if a == main else a
							if not to_main.has(region):
								to_main[region] = []
							to_main[region].append(opening[2])
						else:
							others.append(opening[2])
		if to_main.is_empty() and others.is_empty():
			break
		if to_main.is_empty():
			to_main[0] = [pick(others)]
		for region: int in to_main:
			for opened: Vector2i in pick(to_main[region]):
				set_kind(opened, WallKind.EMPTY)

	# Whatever is still cut off can't be reached: fill it.
	var labelled := _label_regions()
	var labels: PackedInt32Array = labelled[0]
	var sizes: Array[int] = labelled[1]
	_leave_corners(labels, sizes)
	var main := sizes.find(sizes.max())
	for i in grid.size():
		if labels[i] != -1 and labels[i] != main:
			grid[i] = filler


## The corner behind a locker that stands across it is nowhere to go: no wall is opened to it.
func _leave_corners(labels: PackedInt32Array, sizes: Array[int]) -> void:
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece["kind"] != WallKind.LOCKER:
			continue
		for on: Vector2i in piece["on"]:
			for way: Vector2i in DIRECTIONS:
				var cell := on + way
				var i := MapGenerator.index(cell.x, cell.y)
				if not MapGenerator.is_inside(cell) or labels[i] == -1 or sizes[labels[i]] > 3:
					continue
				var region := labels[i]
				sizes[region] = 0
				for k in labels.size():
					if labels[k] == region:
						labels[k] = -1


## If the wall at `cell` (and `depth - 1` more cells along `axis`) separates two
## different regions, returns [region before, region after, cells to open].
func _opening(labels: PackedInt32Array, cell: Vector2i, axis: Vector2i, depth: int) -> Array:
	var before := cell - axis
	var after := cell + axis * depth
	if not MapGenerator.is_inside(before) or not MapGenerator.is_inside(after):
		return []
	var cells: Array[Vector2i] = []
	for k in depth:
		var wall := cell + axis * k
		var kind := get_kind(wall)
		if WallKind.is_passable(kind) or WallKind.is_vault(kind) or kind == WallKind.GENERATOR or _stands_freely(wall):
			return []
		cells.append(wall)
	var a := labels[MapGenerator.index(before.x, before.y)]
	var b := labels[MapGenerator.index(after.x, after.y)]
	if a == -1 or b == -1 or a == b:
		return []
	return [a, b, cells]
