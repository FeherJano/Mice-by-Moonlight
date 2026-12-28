class_name WoodlandTheme
extends NeighborhoodTheme
## Erdő (the forest style): nothing lies on tiles here. First come the places people made: a lake at
## the edge of the map with a jetty, a camp of tents or of log cabins (round a fire or in a row; by
## the lake, if there is one), the forester's house with the basement, a log yard, a hunter's hut.
## Trodden ways join them. What is left are glades: thickets, fallen trees, rocks, hills, walls to
## run round (NeighborhoodTheme.GYMS); and trees everywhere, in groves of one kind.
## The things are those of tools/nature_sprites.py. A place is only a possibility: a small map
## has few of them.

const CABIN := [
	"WWWWwwWWWW",
	"WbbbbbbbbW",
	"WbbbbbbbbW",
	"WbbbbbbbbW",
	"+bbbbbbbbW",
	"+bbbbbbbbW",
	"WbbbbbbbbW",
	"WWWW++WWWW",
	" rrppppppr",
	"  pppppp  "]
const HUT := [
	"WWWWWWWWW",
	"WsssssssW",
	"WsssssssW",
	"wsssssssW",
	"wsssssssW",
	"WsssssssW",
	"WWWW++WWW"]
## Kind of grove -> its trees and how often each.
const GROVES := {
	"oak": {"oak_huge": 0.7, "oak_large": 1.6, "oak_wide": 2.0, "oak_young": 2.0, "maple_large": 0.5, "maple_young": 0.6, "dead_tree": 0.25},
	"pine": {"pine_tall": 2.4, "pine_wide": 2.2, "pine_young": 2.0, "pine_small": 2.0, "dead_young": 0.4},
	"birch": {"birch_large": 2.5, "birch_young": 2.5, "pine_small": 0.6, "oak_young": 0.5},
	"mixed": {"oak_wide": 1.0, "maple_large": 1.2, "maple_young": 1.0, "birch_large": 0.8, "pine_wide": 0.8, "pine_tall": 0.6, "oak_young": 0.8, "dead_tree": 0.3, "dead_young": 0.3},
	"shore": {"willow_large": 2.0, "willow_young": 2.4, "birch_young": 0.8},
}
const TREES_A_TILE := 5.5 ## Of 40 x 40 cells, besides
const OLD_TREES_A_TILE := 3.2 ## the big ones,
const OLD := 4 ## which are at least so many cells wide.
const GLADES := {"thicket": 1.7, "fallen": 1.6, "gym": 2.4, "rocks": 1.2, "hill": 1.3, "clearing": 1.0, "hut": 0.7, "trees": 1.6}
const LOOP_BESIDE := 0.3 ## How often there is a loop as well beside what a glade is.
const MEADOWS_A_TILE := 0.24 ## Open spaces with nothing in the way.
const MEADOW_SIZES := [Vector2i(24, 18), Vector2i(22, 17), Vector2i(20, 16)] ## (not so big that one sees nothing else)
const MAZES_A_TILE := 0.17 ## The big loops (MazeTiles).
const BETWEEN_MAZES := [72.0, 60.0, 48.0, 36.0, 0.0] ## Cells between the middles of two of them, tried in this order.
const TRAIL := 4 ## Cells: how wide the ways are.
const JETTY_OUT := 12 ## Cells: how far the jetty goes into the lake.
const TENTS := ["tent_green", "tent_orange", "tent_blue"]
const CANOES := ["canoe_red", "canoe_green", "canoe_yellow"]
const FIRE_LIGHT := Color(1.0, 0.58, 0.24)

var _places: Array[Vector2] = [] ## (cells) What the ways join.
var _glades := 0
var _house_middle := Vector2(-999, -999) ## (cells) The forester's.
var _lake: Frame ## Its top is the edge of the map; null without one.
var _jetty := 0 ## Where on the shore the jetty begins,
var _shore := 0 ## and how deep the lake is there.
var _groves := {} ## 30 x 30 cells -> the grove there


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	many_fences = true
	_basement_in_shack = c.chance(SHACK_BASEMENT)
	_basement_done = _basement_in_shack # (then the forester's house has none)
	_pallets_wanted = [0.4, 1.0, 1.7][option("pallets", Amount.NORMAL)]
	for attempt in 5:
		if cut_out(c, Callable(), attempt):
			break
	var whole := Rect2i(0, 0, MapGenerator.width, MapGenerator.height)
	var inner := whole.grow(-3)
	var tiles := tiles_here()
	var kinds := ["tents", "cabins"]
	c.shuffle(kinds)
	if c.chance(0.72) and _make_lake(c, whole):
		_camp(c, kinds[0], _lake.rect(Rect2i(maxi(_jetty - 22, 0), _shore + 1, mini(44, _lake.size.x), 40)).intersection(inner))
	else:
		_camp(c, kinds[0], inner)
	_forester(c, inner)
	var shack: Frame = null
	for part in _far_from(_house_middle, inner): # (the two big buildings on two sides of the map)
		shack = _shack(c, part, "W")
		if shack:
			break
	if shack:
		_places.append(shack.point(Vector2(11.5, 19)).clamp(Vector2(4, 4), Vector2(whole.size) - Vector2(4, 4)))
	if tiles >= 11:
		_log_yard(c, inner)
	if tiles >= 18:
		_camp(c, kinds[1], inner)
	if tiles >= 32:
		_log_yard(c, inner)
		_camp(c, kinds[0], inner)
	var across := roundi(inner.size.x / 34.0)
	var down := roundi(inner.size.y / 34.0)
	var parts: Array[Rect2i] = []
	for y in down:
		for x in across:
			var from := inner.position + Vector2i(inner.size.x * x / across, inner.size.y * y / down)
			parts.append(Rect2i(from, inner.position + Vector2i(inner.size.x * (x + 1) / across, inner.size.y * (y + 1) / down) - from))
	parts = parts.filter(func(part: Rect2i) -> bool: return MapShape.share(part) > MapShape.FEW)
	c.shuffle(parts)
	var mazes := maxi(roundi(tiles * MAZES_A_TILE), 1)
	var least := mazes - 1
	for apart: float in BETWEEN_MAZES: # (before the ways and the trees; well apart, or else fewer)
		for part in parts:
			if mazes > 0 and (apart == BETWEEN_MAZES[0] or mazes > least) and _far_enough(part, apart) and _maze(c, part):
				mazes -= 1
	var meadows := maxi(roundi(tiles * MEADOWS_A_TILE), 1)
	c.shuffle(parts)
	for attempt in 40: # (the biggest first, wherever there is room)
		if MapGenerator.meadows.size() >= meadows:
			break
		_meadow(c, inner.grow(-2), MEADOW_SIZES.slice(0, 1 + attempt / 6))
	_trails(c, whole)
	for part in parts: # (the old trees were there first)
		_forest(c, part, roundi(part.get_area() / 1600.0 * OLD_TREES_A_TILE), {}, OLD)
	for part in parts: # (a part that is mostly meadow stays so)
		if not MapGenerator.meadows.any(func(meadow: Rect2i) -> bool: return meadow.intersection(part).get_area() > part.get_area() * 0.3):
			_glade(c, part)
	_top_up_pallets(c, PALLETS_A_TILE)
	_thin_vaults(c)
	for part in parts:
		_forest(c, part, roundi(part.get_area() / 1600.0 * TREES_A_TILE))
	_fill_wastes(c)
	var by_tile := MapLayouts.tiles_by_kind(layout)
	place_by_match(c)
	place_objectives(c, by_tile)
	ensure_basement(c, by_tile)


## The parts of `area` (three by three), the one farthest from `from` (cells) first.
static func _far_from(from: Vector2, area: Rect2i) -> Array[Rect2i]:
	var found: Array[Rect2i] = []
	var size := (area.size / 3).max(Vector2i(26, 28))
	for y in 3:
		for x in 3:
			found.append(Rect2i(area.position + (area.size - size) * Vector2i(x, y) / 2, size))
	found.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return from.distance_to(a.get_center()) > from.distance_to(b.get_center()))
	return found


## True if no big loop is nearer than `apart` cells to the middle of `part`, nor a big building much nearer.
func _far_enough(part: Rect2i, apart: float) -> bool:
	var middle := Vector2(part.get_center())
	return _maze_middles.all(func(other: Vector2) -> bool: return middle.distance_to(other) >= apart) and middle.distance_to(_house_middle) >= apart * 0.6


# --- The lake ------------------------------------------------------------------------------------

## A lake along one edge of the map, with a jetty that widens at its end, boats, reeds and lilies.
## False if no edge has room for one.
func _make_lake(c: MapCanvas, whole: Rect2i) -> bool:
	var turns := 0
	var wide := 0
	var deep := 20
	for attempt in 60:
		turns = c.rng.randi_range(0, 3)
		var edge := whole.size.x if turns % 2 == 0 else whole.size.y
		wide = mini(c.rng.randi_range(54, 76), edge - 24)
		var at := c.rng.randi_range(8, edge - wide - 8)
		var corner: Vector2i = [Vector2i(at, 0), Vector2i(whole.end.x - deep, at), Vector2i(at, whole.end.y - deep), Vector2i(0, at)][turns]
		_lake = Frame.new(corner, Vector2i(wide, deep), turns)
		if MapShape.share(_lake.rect(Rect2i(-8, 0, wide + 16, deep + 24)).intersection(whole)) == 1.0:
			break
		_lake = null
	if _lake == null:
		return false
	_jetty = c.rng.randi_range(18, wide - 18)
	_shore = c.rng.randi_range(16, 18)
	# The shore, from the right to the left; it bends at 45 degrees. (Beyond the map the lake goes on: MapWater.)
	var shore: Array[Vector2] = [Vector2(wide, -2), Vector2(wide, 5)]
	var x := float(wide)
	var y := 5.0
	while x > _jetty + 13:
		var step := minf(c.rng.randi_range(2, 5), x - _jetty - 12)
		var goal := clampf(y + step * (1.0 if y < _shore - 3 or c.chance(0.4) else -1.0), 6.0, _shore + 1.0)
		x -= absf(goal - y)
		y = goal
		shore.append(Vector2(x, y))
		x -= c.rng.randi_range(2, 6)
		shore.append(Vector2(x, y))
	shore.append(Vector2(x - absf(_shore - y), _shore))
	# Round the jetty the water ends in a straight line (MapBlocks: points half a pixel off).
	var off := 0.5 / Rules.CELL_SIZE
	for corner_at: Vector2 in [Vector2(2, 0), Vector2(2, -7), Vector2(4, -7), Vector2(4, -JETTY_OUT), Vector2(-4, -JETTY_OUT), Vector2(-4, -7), Vector2(-2, -7), Vector2(-2, 0)]:
		shore.append(Vector2(_jetty, _shore) + corner_at + Vector2(off, off))
	x = _jetty - 7.0
	y = _shore
	shore.append(Vector2(x, y))
	while x > 9.0:
		var step := float(c.rng.randi_range(2, 4))
		var goal := clampf(y + step * (-1.0 if x < 16.0 or c.chance(0.55) else 1.0), 5.0, _shore + 1.0)
		x -= absf(goal - y)
		y = goal
		shore.append(Vector2(x, y))
		x -= c.rng.randi_range(1, 4)
		shore.append(Vector2(x, y))
	x = maxf(x, 0.0)
	shore.append(Vector2(x, -2))
	var outline := PackedVector2Array()
	for point in shore:
		outline.append(_half_off(_lake.point(point) * Rules.CELL_SIZE, point))
	MapGenerator.add_free_area(c, WallKind.WATER, outline)
	# The jetty.
	var middle := Vector2(_jetty, _shore)
	MapGenerator.flats.append({"look": "jetty", "at": _lake.point(middle + Vector2(0, -5)) * Rules.CELL_SIZE, "turn": _lake.turned(0.0)})
	for board: Rect2i in [Rect2i(_jetty - 2, _shore - 7, 4, 9), Rect2i(_jetty - 4, _shore - JETTY_OUT, 8, 5)]:
		_paint(_lake, board, "deck")
	if c.chance(0.75):
		c.fill(_lake.rect(Rect2i(_jetty - 1, _shore - JETTY_OUT + 1, 2, 2)), WallKind.GENERATOR)
	_reserve(c, _lake.rect(Rect2i(_jetty - 4, _shore - JETTY_OUT, 8, JETTY_OUT + 4)))
	for side: float in [-1.0, 1.0]:
		_torch(c, _lake.point(middle + Vector2(side * 3.5, 1.5)))
		if c.chance(0.8):
			_afloat(c, "rowboat" if c.chance(0.4) else c.pick(CANOES), middle + Vector2(side * 6.4, -9.0 + c.rng.randf_range(-1.0, 1.0)), 0.0)
	if c.chance(0.6):
		_afloat(c, c.pick(CANOES), middle + Vector2((-1.0 if c.chance(0.5) else 1.0) * 11.5, -6.5), PI / 4.0)
	_places.append(_lake.point(middle + Vector2(0, 4)))
	_along_the_shore(c)
	return true


## Half a pixel off whole cells marks a straight edge, whichever way the lake lies.
static func _half_off(at: Vector2, seen: Vector2) -> Vector2:
	return at.floor() + Vector2(0.5, 0.5) if absf(seen.x - roundf(seen.x)) > 0.01 else at.round()


func _afloat(c: MapCanvas, look: String, at: Vector2, turn: float) -> void:
	for along: float in [-3.0, 0.0, 3.0]: # (only where there is water under all of it)
		for across: float in [-1.4, 1.4]:
			var cell := Vector2i(_lake.point(at + Vector2(across, along).rotated(turn)).floor())
			if not MapGenerator.is_inside(cell) or c.get_kind(cell) != WallKind.WATER:
				return
	MapGenerator.flats.append({"look": look, "at": (_lake.point(at) * Rules.CELL_SIZE).round(), "turn": _lake.turned(turn)})


## True if `at` (cells) is on a boat afloat or less than `margin` cells from it.
static func on_a_boat(at: Vector2, margin := 0.0) -> bool:
	return MapGenerator.flats.any(func(flat: Dictionary) -> bool:
		if not (flat["look"] == "rowboat" or flat["look"].begins_with("canoe")):
			return false
		var off: Vector2 = (at - flat["at"] / Rules.CELL_SIZE).rotated(-flat["turn"]).abs()
		var half := Vector2(SpriteBank.thing_size(flat["look"])) / 2.0
		return off.x < half.x + margin and off.y < half.y + margin)


## Reeds where the land begins, lilies before them, a canoe pulled ashore.
func _along_the_shore(c: MapCanvas) -> void:
	var salt := c.rng.randi_range(0, 9999)
	var wet := func(cell: Vector2i) -> bool: return MapGenerator.is_inside(cell) and c.get_kind(cell) == WallKind.WATER
	for y in range(0, _lake.size.y + 3):
		for x in range(-3, _lake.size.x + 3):
			var cell := _lake.cell(Vector2i(x, y))
			if not MapGenerator.is_inside(cell):
				continue
			var thick := GroundCover._drift(x / 5.0, y / 9.0, salt)
			if absi(x - _jetty) < 7:
				continue
			if wet.call(cell):
				if c.chance(0.05) and thick > 0.35 and MapCanvas.DIRECTIONS.all(func(way: Vector2i) -> bool: return wet.call(cell + way * 2) or not MapGenerator.is_inside(cell + way * 2)) \
						and not on_a_boat(Vector2(cell) + Vector2(0.5, 0.5), 1.5):
					MapGenerator.flats.append({"look": "lily_%d" % c.rng.randi_range(1, 3), "at": Vector2(cell) * Rules.CELL_SIZE + Vector2(8, 8), "turn": c.rng.randi_range(0, 3) * PI / 2.0})
			elif c.is_free(cell) and thick > 0.52 and (MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS).any(func(way: Vector2i) -> bool: return wet.call(cell + way) or thick > 0.68 and wet.call(cell + way * 2)):
				c.set_kind(cell, WallKind.WHEAT)
	var land := _lake.rect(Rect2i(0, _shore, _lake.size.x, 9))
	if c.chance(0.8):
		_drop(c, c.pick(CANOES), land)


# --- Places -----------------------------------------------------------------------------------------

func _torch(c: MapCanvas, at: Vector2) -> void:
	var cell := Vector2i(at.floor())
	if MapPieces.rect_cells(Rect2i(cell, Vector2i.ONE).grow(1)).all(func(near: Vector2i) -> bool: return MapGenerator.is_inside(near) and c.is_free(near)):
		var middle := Vector2(cell) + Vector2(0.5, 0.5)
		if [4.0, 6.0, 8.0].any(func(half: float) -> bool: return TightGaps.squeezes(MapWalls.body_of(middle * Rules.CELL_SIZE, 0.0, Vector2.ONE * half))):
			return
		MapGenerator.add_thing(c, "torch", middle * Rules.CELL_SIZE)
		MapGenerator.decor.append(["lamp", middle * Rules.CELL_SIZE, FIRE_LIGHT, "torch", "fire"])


## A fire of stones with logs to sit on round it. `at` in cells.
func _fire(c: MapCanvas, at: Vector2, seats := 4) -> void:
	MapGenerator.add_thing(c, "campfire", at * Rules.CELL_SIZE)
	MapGenerator.decor.append(["hearth", at * Rules.CELL_SIZE, Vector2.DOWN])
	_trodden(at, 5)
	var turn := c.rng.randi_range(0, 1) * PI / 4.0
	for k in seats:
		if c.chance(0.85):
			var angle := turn + k * TAU / seats
			_stand_at(c, "log_bench", at + Vector2.from_angle(angle) * (4.5 if turn == 0.0 else 5.4), angle + PI / 2.0)


## Bare earth, `reach` cells round `at`.
func _trodden(at: Vector2, reach: int) -> void:
	for half: Vector2i in [Vector2i(reach, reach - 2), Vector2i(reach - 2, reach)]:
		MapGenerator.floors.append({"rect": Rect2i(Vector2i(at.round()) - half, half * 2).intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)), "kind": "trail"})


## Puts `look` with its middle at `at` (cells) if its place is free.
func _stand_at(c: MapCanvas, look: String, at: Vector2, turn: float) -> bool:
	var half := Vector2(SpriteBank.thing_size(look)) / 2.0
	var turned := Transform2D(turn, at) * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	var box := Rect2(turned[0], Vector2.ZERO)
	for point in turned:
		box = box.expand(point)
	var cells := Rect2i(Vector2i((box.position + Vector2(0.05, 0.05)).floor()), Vector2i.ZERO)
	cells.end = Vector2i((box.end - Vector2(0.05, 0.05)).ceil())
	if not Rect2i(1, 1, MapGenerator.width - 2, MapGenerator.height - 2).encloses(cells) or not c.is_empty(cells) \
			or TightGaps.squeezes(MapWalls.body_of(at * Rules.CELL_SIZE, turn, half * Rules.CELL_SIZE)):
		return false
	MapGenerator.add_thing(c, look, at * Rules.CELL_SIZE, turn)
	return true


func _camp(c: MapCanvas, kind: String, area: Rect2i) -> void:
	if kind == "tents":
		_tent_camp(c, area)
	elif c.chance(0.5) or not _cabins_round(c, area):
		_cabins_in_a_row(c, area)


## Tents round a fire, their ways in toward it, and what campers leave about.
func _tent_camp(c: MapCanvas, area: Rect2i) -> void:
	var spot := Rect2i()
	var side := 32
	while side >= 26 and not spot.has_area():
		spot = c.find_spot(Vector2i(side, side), area, 0, 80)
		side -= 2
	if not spot.has_area():
		return
	var middle := Vector2(spot.position) + Vector2(spot.size) / 2.0
	middle = middle.round()
	_places.append(middle)
	_fire(c, middle, 4)
	var first := c.rng.randi_range(0, 7)
	var count := 5 if spot.size.x >= 28 else 4
	var directions := range(8)
	directions = directions.map(func(k: int) -> int: return (first + k * 3) % 8) # (never two next to each other at first)
	for k: int in directions:
		if count == 0:
			break
		var out := Vector2.from_angle(k * PI / 4.0)
		var reach := maxf(spot.size.x / 2.0 - 3.6, 10.4)
		count -= 1 if _stand_at(c, c.pick(TENTS), middle + (out * reach * (1.0 if k % 2 == 0 else 1.08)).snapped(Vector2(0.5, 0.5)), Vector2.DOWN.angle_to(-out)) else 0
	for k in 2:
		_torch(c, middle + Vector2.from_angle(PI / 8.0 + PI * k + first * PI / 4.0) * 7.5)
	for look: String in ["cooler", "backpack", "backpack", "cauldron", "picnic_table", "wood_rack", "chopping_block"]:
		if c.chance(0.65):
			_drop(c, look, spot)
	_filler_pallets(c, spot, 0.7)


## Log cabins round a fire, their porches toward it.
func _cabins_round(c: MapCanvas, area: Rect2i) -> bool:
	const SIDE := 38
	var spot := c.find_spot(Vector2i(SIDE, SIDE), area, 0, 120)
	if not spot.has_area():
		return false
	var middle := Vector2(spot.position) + Vector2.ONE * SIDE / 2.0
	_places.append(middle)
	_fire(c, middle, 4)
	var sides := [0, 1, 2, 3]
	c.shuffle(sides)
	for turns: int in sides.slice(0, c.rng.randi_range(3, 4)):
		var ring := Frame.new(spot.position, Vector2i(SIDE, SIDE), turns)
		_cabin(c, ring.inside(Vector2i(c.pick([9, 14, 19]), 1), Vector2i(10, 10), c.chance(0.5)))
	for k in 4:
		_torch(c, middle + Vector2(7.5, 7.5) * Vector2([1, 1, -1, -1][k], [1, -1, 1, -1][k]))
	for look: String in ["picnic_table", "wood_rack", "chopping_block", "barrel"]:
		if c.chance(0.6):
			_drop(c, look, spot)
	return true


## Cabins side by side along a way, a fire before them.
func _cabins_in_a_row(c: MapCanvas, area: Rect2i) -> void:
	for count: int in [4, 3, 2]:
		var row := _free_frame(c, Vector2i(count * 15 - 5, 22), area, 1)
		if row == null:
			continue
		for k in count:
			_cabin(c, row.inside(Vector2i(k * 15, 0), Vector2i(10, 10), c.chance(0.5)))
		var middle := row.point(Vector2(roundi(row.size.x / 2.0), 16))
		_places.append(middle)
		_fire(c, middle, 4)
		for k in count - 1:
			var between := Vector2(k * 15 + 12.5, 4.0)
			_stand_at(c, c.pick(["wood_rack", "chopping_block", "stump_wide", "barrel"]), row.point(between), row.turned(0.0))
		for x: float in [2.5, row.size.x - 2.5]:
			_torch(c, row.point(Vector2(x, 12.5)))
		return


## One room of logs: a bed, a chest of drawers, a candle, now and then a locker.
func _cabin(c: MapCanvas, frame: Frame) -> void:
	if not c.is_empty(frame.rect(Rect2i(Vector2i.ZERO, frame.size))):
		return
	var room := _log_house(c, frame, CABIN, 8)
	for look: String in [c.pick(["bed_fur", "bed_fur", "bed_green", "bed_gold"]), c.pick(["wardrobe", "dresser", "shelf_small"]), c.pick(["barrel", "carton", "armchair_rust", "bookshelf_small"])]:
		_by_the_wall(c, room, look)
	_light(Vector2(room.area.position) + Vector2(room.area.size) / 2.0, WARM, "candle", c)
	if c.chance(0.35):
		c.place_against_wall(room.area, WallKind.LOCKER)


## Draws `rows`, whose first `walls` rows are the house, its floors and its roof. The room in it.
func _log_house(c: MapCanvas, frame: Frame, rows: Array, walls: int) -> Room:
	var plan := _draw_plan(c, frame, rows)
	var building := frame.rect(Rect2i(0, 0, frame.size.x, walls))
	c.mark_indoor(building.grow(-1))
	for cell: Vector2i in plan["doors"]:
		if not WallKind.is_vault(c.get_kind(cell)):
			c.mark_indoor(Rect2i(cell, Vector2i.ONE))
	MapGenerator.floors.append({"rect": building.grow(-1), "kind": "wood_floor", "inside": true})
	if walls < rows.size():
		for y in range(walls, rows.size()): # (under its railing too)
			var row: String = rows[y]
			var from := row.length() - row.lstrip(" ").length()
			_paint(frame, Rect2i(from, y, row.strip_edges().length(), 1), "deck")
	_keep_doors(c, plan["doors"])
	var room := Room.new()
	room.letter = "b"
	room.area = building.grow(-1)
	return room


## The forester's rooms: a hunter lives here, with a hearth, hides, rifles and what was shot.
func _furnish(c: MapCanvas, room: Room) -> void:
	if room.house.get("kind", "") != "forester" or room.letter == "p":
		super(c, room)
		return
	var middle := Vector2(room.area.position) + Vector2(room.area.size) / 2.0
	match room.letter:
		"h":
			for look: String in ["coat_rack", "trophy", "shoes"]:
				_by_the_wall(c, room, look)
		"m":
			var hearth := _by_the_wall(c, room, "fireplace")
			if hearth.has_area():
				var out := Vector2(_open_side(c, hearth))
				var at := Vector2(hearth.position) + Vector2(hearth.size) / 2.0
				MapGenerator.decor.append(["hearth", (at + out * 0.5) * Rules.CELL_SIZE, out])
				_under(c, "pelt_bear", at + out * 3.6, Vector2.DOWN.angle_to(out), room.area)
			_table(c, room, "plank_table")
			for look: String in ["gun_rack", "trophy", "armchair_rust", "trophy", "gun_rack", "barrel"]:
				_by_the_wall(c, room, look)
			_by_the_wall(c, room, "fur_pile", true)
			_lay(c, "pelt_wolf", room.area)
		"x":
			for look: String in ["workbench", "hide_frame", "shelf_small", "fur_pile", "barrel"]:
				_by_the_wall(c, room, look)
			if c.chance(0.6):
				_by_the_wall(c, room, "cauldron", true)
		"n":
			var bed := _by_the_wall(c, room, "bed_fur")
			if bed.has_area():
				var out := Vector2(_open_side(c, bed))
				_under(c, c.pick(["pelt_deer", "pelt_wolf"]), Vector2(bed.position) + Vector2(bed.size) / 2.0 + out * 3.4, Vector2.DOWN.angle_to(out), room.area)
			for look: String in ["trophy", "shelf_small", "barrel"]:
				_by_the_wall(c, room, look)
	_light(middle, FIRE_LIGHT, "candle", c)


## The forester's house: a great hall with a hearth, a workroom, a room to sleep in, stairs to the basement.
func _forester(c: MapCanvas, area: Rect2i) -> void:
	var frame := _free_frame(c, Vector2i(24, 24), area, 2)
	if frame == null:
		frame = _free_frame(c, Vector2i(24, 24), area, 1)
	if frame == null:
		return
	_house_at(c, frame, "forester")
	_house_middle = frame.point(Vector2(frame.size) / 2.0)
	_reserve(c, frame.rect(Rect2i(1, 22, 8, 2)))
	_places.append(frame.point(Vector2(4, 26)).clamp(Vector2(4, 4), Vector2(MapGenerator.width, MapGenerator.height) - Vector2(4, 4)))
	var around := frame.rect(Rect2i(Vector2i(-9, -9), frame.size + Vector2i(18, 18))).intersection(Rect2i(2, 2, MapGenerator.width - 4, MapGenerator.height - 4))
	for look: String in ["wood_rack", "chopping_block", "cut_logs", "doghouse", "barrel", "pickup_black", "garden_bench"]:
		if c.chance(0.7):
			_drop(c, look, around)
	if c.chance(0.4):
		_vegetable_beds(c, around)
	_torch(c, frame.point(Vector2(0.0, 23.0)))
	_torch(c, frame.point(Vector2(9.5, 23.0)))


## Where the felled trees wait: stacks of trunks side by side, sawn pieces, stumps.
func _log_yard(c: MapCanvas, area: Rect2i) -> void:
	var frame := _free_frame(c, Vector2i(32, 24), area, 1)
	if frame == null:
		frame = _free_frame(c, Vector2i(26, 20), area, 1)
	if frame == null:
		return
	_places.append(frame.point(Vector2(frame.size) / 2.0))
	_trodden(_places[-1], 8)
	var x := 1.0
	while x < frame.size.x - 6: # the row of stacks, a pallet between two of them now and then
		var look: String = c.pick_weighted({"log_stack_long": 2.0, "log_stack": 1.5, "birch_stack": 1.0})
		var size := SpriteBank.thing_size(look)
		_put(c, frame, look, Vector2(x + size.x / 2.0, 1.0 + size.y / 2.0))
		x += size.x + 3
		if x < frame.size.x - 6 and c.chance(0.6 * _pallets_wanted):
			var gap := Rect2i(int(x) - 3, 3, 3, 1)
			c.fill(frame.rect(gap), WallKind.PALLET)
			c.keep_clear(frame.point(Vector2(gap.position) + Vector2(1.5, 0.5)) * Rules.CELL_SIZE, Vector2(frame.way(Vector2.RIGHT)), Rules.CELL_SIZE * 1.5)
	var yard := frame.rect(Rect2i(0, 10, frame.size.x, frame.size.y - 10))
	for look: String in ["log_stack", "cut_logs", "cut_logs", "chopping_block", "stump_wide", "stump_wide", "stump", "wood_rack", "fallen_pine"]:
		if c.chance(0.75):
			_drop(c, look, yard, 2 if look == "log_stack" else 1)
	_filler_pallets(c, yard, 0.8)
	_torch(c, frame.point(Vector2(frame.size.x / 2.0, 13.0)))


# --- The ways ------------------------------------------------------------------------------------------

## Each place is joined to the nearest one that has a way already, and two go on to the edge of the map.
func _trails(c: MapCanvas, whole: Rect2i) -> void:
	if _places.is_empty():
		return
	var joined: Array[Vector2] = [_places[0]]
	var left := _places.slice(1)
	var ends: Array[Vector2] = [Vector2(whole.size.x * c.rng.randf_range(0.2, 0.8), 2 if _lake == null or _lake.turns != 0 else whole.size.y - 3),
		Vector2(2 if _lake == null or _lake.turns != 3 else whole.size.x - 3, whole.size.y * c.rng.randf_range(0.2, 0.8))]
	left.append_array(ends.filter(func(end: Vector2) -> bool: return not MapShape.is_outside(Vector2i(end))))
	while not left.is_empty():
		var best := [INF, 0, 0]
		for i in left.size():
			for k in joined.size():
				var far: float = left[i].distance_to(joined[k])
				if far < best[0]:
					best = [far, i, k]
		var place: Vector2 = left.pop_at(best[1])
		var from := place
		for turn in MapShape.way(place, joined[best[2]]):
			_trail(c, from, turn)
			from = turn
		joined.append(place)
	for place in _places:
		if c.chance(0.6):
			_drop(c, "signpost", Rect2i(Vector2i(place) - Vector2i(9, 9), Vector2i(18, 18)).intersection(whole.grow(-3)))


## A trodden way, crooked, in steps to one of the eight directions; it goes round what stands there.
func _trail(c: MapCanvas, from: Vector2, to: Vector2) -> void:
	var at := Vector2i(from)
	var goal := Vector2i(to)
	var walked := 0
	while (goal - at).length() > 3.0 and walked < 200:
		var way := Vector2i(Vector2.from_angle(roundf(Vector2(goal - at).angle() / (PI / 4.0)) * PI / 4.0).round())
		if c.chance(0.25):
			way = Vector2i(Vector2(way).rotated(PI / 4.0 if c.chance(0.5) else -PI / 4.0).sign())
		for step in 3:
			at += way
			var rect := Rect2i(at - Vector2i.ONE * (TRAIL / 2), Vector2i.ONE * TRAIL)
			if c.is_free(at) and not c.grid[MapGenerator.index(at.x, at.y)] & WallKind.INDOOR if MapGenerator.is_inside(at) else false:
				if step % 2 == 0:
					MapGenerator.floors.append({"rect": rect.intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)), "kind": "trail"})
				for cell in MapPieces.rect_cells(rect.grow(-1)):
					c.kept_clear[cell] = true
		walked += 3


# --- Between them -------------------------------------------------------------------------------------------

func _gym_walls() -> Dictionary:
	return {WallKind.LOG_WALL: 2.0, WallKind.WOOD_FENCE: 1.4}


func _glade(c: MapCanvas, area: Rect2i) -> void:
	var weights := GLADES.duplicate()
	match option("hills", Amount.NORMAL):
		Amount.FEW:
			weights.erase("hill")
		Amount.MANY:
			weights["hill"] = 9.0
	var kind: String = c.pick_weighted(weights)
	if _glades == 0 and weights.has("hill"): # (every map has one)
		kind = "hill"
	_glades += 1
	match kind:
		"thicket":
			_thicket(c, area)
		"fallen":
			for look: String in ["fallen_oak", "fallen_pine", "fallen_birch", "fallen_oak"]:
				if c.chance(0.7):
					_drop_slanted(c, look, area)
			_drop(c, "cut_logs", area)
		"gym":
			_gym(c, area)
		"rocks":
			for k in c.rng.randi_range(2, 4):
				_rock(c, Vector2i(c.rng.randi_range(3, 7), c.rng.randi_range(3, 6)), area, WallKind.ROCK if c.chance(0.6) else WallKind.LOW_ROCK)
		"hill":
			if not _structure(c, c.pick(HILLS), area):
				_glades -= 1 if _glades == 1 else 0
		"clearing":
			var spot := c.find_spot(Vector2i(13, 13), area, 1)
			if spot.has_area():
				if c.chance(0.5):
					_fire(c, Vector2(spot.position) + Vector2(6.5, 6.5).floor())
				else:
					for k in 5:
						_drop(c, c.pick(["stump", "stump_wide", "cut_logs", "chopping_block"]), spot)
		"hut":
			var frame := _free_frame(c, Vector2i(9, 7), area, 2)
			if frame:
				var room := _log_house(c, frame, HUT, 7)
				for look: String in ["shelf_small", "workbench", "barrel"]:
					_by_the_wall(c, room, look)
				c.place_against_wall(room.area, WallKind.LOCKER)
				_light(Vector2(room.area.position) + Vector2(room.area.size) / 2.0, WARM, "candle", c)
				_reserve(c, frame.rect(Rect2i(Vector2i.ZERO, frame.size)).grow(1))
	if kind != "gym" and c.chance(LOOP_BESIDE):
		_gym(c, area)
	_filler_pallets(c, area, 0.4)
	if c.chance(0.2):
		_drop_slanted(c, c.pick(["fallen_oak", "fallen_pine", "fallen_birch"]), area)
	if c.chance(0.6):
		_drop(c, c.pick(["stump", "stump_wide", "stump"]), area)
	if c.chance(0.6):
		_bush(c, area)
	if c.chance(0.2):
		_rock(c, c.pick([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 3)]), area, WallKind.LOW_ROCK)


func _fill_waste(c: MapCanvas, area: Rect2i, round: int) -> void:
	match c.rng.randi_range(0, 4) if round == 0 else 5:
		0:
			_gym(c, area)
		1:
			_filler_pallets(c, area, 1.0)
		2:
			_drop_slanted(c, c.pick(["fallen_oak", "fallen_pine", "fallen_birch"]), area)
			_forest(c, area, 1)
		3:
			_rock(c, c.pick([Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 4)]), area, WallKind.ROCK)
			_bush(c, area)
		_:
			_forest(c, area, 2)


## As _drop(), but turned any of the eight ways.
func _drop_slanted(c: MapCanvas, look: String, area: Rect2i) -> void:
	if c.chance(0.5):
		_drop(c, look, area)
		return
	var size := SpriteBank.thing_size(look)
	var side := ceili((size.x + size.y) * 0.7072)
	var spot := c.find_spot(Vector2i(side, side), area, 1)
	if spot.has_area():
		MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, PI / 4.0 + c.rng.randi_range(0, 3) * PI / 2.0)


## Bushes and thorny thickets close together, with ways between them, and young trees.
func _thicket(c: MapCanvas, area: Rect2i) -> void:
	for size: Vector2i in [Vector2i(6, 4), Vector2i(3, 5), Vector2i(4, 3)]:
		_bush_of(c, size, area, WallKind.THICKET)
	for size: Vector2i in [Vector2i(4, 3), Vector2i(3, 4)]:
		_bush_of(c, size, area)
	_forest(c, area, 3, {"birch_young": 1.0, "oak_young": 1.0, "pine_young": 1.0, "pine_small": 1.5, "dead_young": 0.6})


func _trees(c: MapCanvas, area: Rect2i, count: int) -> void:
	_forest(c, area, count)


## `count` trees somewhere in `area`, of the kinds of the grove each stands in (or of `kinds`), at least `least` cells wide.
func _forest(c: MapCanvas, area: Rect2i, count: int, kinds := {}, least := 1) -> void:
	for k in count:
		var at := Vector2i(c.rng.randi_range(area.position.x, area.end.x - 1), c.rng.randi_range(area.position.y, area.end.y - 1))
		var here: Dictionary = kinds if not kinds.is_empty() else GROVES[_grove(c, at)]
		if least > 1:
			here = here.duplicate()
			for kind: String in here.keys():
				if SpriteBank.thing_size(kind).x < least:
					here.erase(kind)
		var look: String = c.pick_weighted(here)
		var spot := c.find_spot(SpriteBank.thing_size(look), area, 1, 14)
		if spot.has_area():
			MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE)


func _grove(c: MapCanvas, cell: Vector2i) -> String:
	if _lake and _lake.rect(Rect2i(-6, 0, _lake.size.x + 12, _lake.size.y + 12)).has_point(cell):
		return "shore"
	var part := cell / 30
	if not _groves.has(part):
		_groves[part] = c.pick_weighted({"oak": 1.2, "pine": 1.4, "birch": 0.8, "mixed": 1.4})
	return _groves[part]


func _good_gates(_c: MapCanvas, options: Array) -> Array:
	return options


func filler_kind() -> int:
	return WallKind.ROCK
