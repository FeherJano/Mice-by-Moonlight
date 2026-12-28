class_name IndoorTheme
extends MapTheme
## Beltéri pálya (indoor): the whole map is the inside of one building, made up anew from
## the seed (MapGenerator.indoor_layout()). The kinds of building are in BUILDINGS: each
## has rooms, furniture, floors and pictures of its own (SpriteBank.skinned(),
## tools/indoor_sprites.py), while the rules see the same wall kinds as everywhere: a rack
## is a "shed", a school desk "furniture", bars are "glass".
##
## Every tile of the layout's rows is a block of rooms, with corridors between the blocks
## and along the outer wall; some reach out to that wall, some share a wall:
##   t  a block of an ordinary kind ("rooms")
##   M  together one big hall ("hall")
##   S  a block with the stairs to the basement
##   o  a wide place in the corridors ("open")
## First all walls are drawn, then the doors are cut, then the rooms are furnished, so
## nothing stands in a doorway. Straight lines only: it is a building.
##
## One block (on a large map two) has no roof: a yard under the open sky ("yard", YARDS), with
## grass, trees and what else fits the building.

const CORRIDOR := 3 ## Cells of corridor on each side of a tile's edge.
const EDGE_CORRIDOR := 4 ## Along the outer wall (an exit gate needs that much before it).
const SHARE_WALL := 0.35 ## Chance that a block shares a wall with the next one.
const TO_THE_EDGE := 0.45 ## Chance that a block reaches out to the outer wall.
const DOOR := 3 ## Cells: a doorway, the same as a pallet gap.
const PALLET_DOOR := 0.3 ## Chance of a pallet in a doorway.
const SOFT_DOOR := 0.1 ## Chance of a curtain or plastic strips in one.
const FIRE_DOOR := 0.4 ## Chance of a wall with a pallet across a corridor.
const YELLOW := Color(0.85, 0.68, 0.2, 0.55) ## Lines painted on the floor.
const WHITE := Color(0.85, 0.85, 0.82, 0.5)

## "rooms", "hall", "stairs", "open": kinds of block -> how common (see _furnish()).
## "wide", "long": the big thing (a car, a bed ...; tools/indoor_sprites.py, BIG), in cells.
const BUILDINGS := {
	"warehouse": {"name": "Warehouse", "corridor": "concrete", "wide": 3, "long": 8,
		"rooms": {"racks": 3.0, "stores": 1.5, "loading": 1.5, "offices": 1.0}, "hall": {"racks": 2.0, "loading": 1.0}},
	"garage": {"name": "Parking garage", "corridor": "parking", "wide": 3, "long": 6,
		"rooms": {"parking": 3.0, "workshop": 2.0, "stores": 1.0, "offices": 0.7}, "hall": {"parking": 1.0}},
	"laboratory": {"name": "Laboratory", "corridor": "lab_tiles", "wide": 3, "long": 6,
		"rooms": {"benches": 3.0, "servers": 1.5, "scanner": 1.2, "wards": 1.2, "offices": 0.8}, "hall": {"tanks": 1.0}},
	"apartments": {"name": "Apartment house", "corridor": "carpet", "wide": 3, "long": 4,
		"rooms": {"flat": 5.0, "laundry": 0.8, "lobby": 0.8}, "hall": {"lobby": 1.0}},
	"school": {"name": "School", "corridor": "linoleum", "wide": 3, "long": 5,
		"rooms": {"classrooms": 4.0, "library": 1.2, "canteen": 1.0, "offices": 0.6, "showers": 0.5}, "hall": {"gym": 1.0}},
	"prison": {"name": "Prison", "corridor": "cell_floor", "wide": 2, "long": 4,
		"rooms": {"cells": 3.5, "canteen": 1.0, "showers": 0.8, "stores": 0.8, "offices": 0.7}, "hall": {"cells": 1.0}},
}
## The yards: "ground", "trees" (how many), "hedges", "bushes", "path": a way across it, "loops":
## what the walls with a pallet in them are made of, "rows": things in even rows [kind, size, gap].
const YARDS := {
	"warehouse": {"ground": "gravel", "trees": 3, "hedges": 0, "bushes": 3, "loops": [WallKind.LOG_PILE, WallKind.SHED], "rows": [WallKind.CAR, Vector2i(3, 8), 5]},
	"garage": {"ground": "gravel", "trees": 4, "hedges": 1, "bushes": 3, "loops": [WallKind.LOG_PILE, WallKind.LOW_ROCK], "rows": [WallKind.CAR, Vector2i(3, 6), 5]},
	"laboratory": {"ground": "lawn", "path": "paving", "trees": 5, "hedges": 5, "bushes": 3, "loops": [WallKind.HEDGE], "rows": [WallKind.WATER, Vector2i(5, 5), 9]},
	"apartments": {"ground": "lawn", "path": "paving", "trees": 5, "hedges": 4, "bushes": 4, "loops": [WallKind.WOOD_FENCE], "rows": [WallKind.LAUNDRY, Vector2i(6, 1), 5]},
	"school": {"ground": "paving", "trees": 6, "hedges": 3, "bushes": 1, "loops": [WallKind.WOOD_FENCE, WallKind.LOG_PILE], "rows": [WallKind.LOG_PILE, Vector2i(4, 1), 6]},
	"prison": {"ground": "mud", "trees": 1, "hedges": 0, "bushes": 3, "loops": [WallKind.WOOD_FENCE, WallKind.SHED], "rows": [WallKind.FURNITURE, Vector2i(4, 2), 5]},
}
## Rooms of a flat: their floors.
const FLAT_ROOMS := {"living": "parquet", "bedroom": "carpet_blue", "kitchen": "checker", "bathroom": "bathroom"}
## Floors one hears as wood (SoundBoard).
const WOODEN := ["parquet", "carpet", "carpet_blue", "wood_floor", "deck"]

var kind := "" ## Of building.
var _own: Dictionary ## Its row in BUILDINGS.
var _glass := 0 ## Fronts of glass so far.
var _blocks: Array = [] ## {rect: Rect2i with its walls, what: String, rooms: Array of Rect2i (likewise)}


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	kind = layout["building"]
	_own = BUILDINGS[kind]
	var tiles := MapLayouts.tiles_by_kind(layout)
	for tile: Vector2i in tiles.get(".", []):
		c.fill(MapLayouts.tile_rect(tile), WallKind.BORDER)
	var whole := Rect2i(0, 0, MapGenerator.width, MapGenerator.height)
	c.mark_indoor(whole)
	_floor(whole, _own["corridor"])
	_plan(c, tiles)
	_open_yards(c)
	for block: Dictionary in _blocks:
		_walls(c, block["rect"])
		block["rooms"] = _rooms_of(c, block)
		LoadTick.tick()
	for block: Dictionary in _blocks:
		for room: Rect2i in block["rooms"]:
			_doors(c, room, block["rooms"].size() == 1)
	_fire_doors(c, tiles)
	for block: Dictionary in _blocks:
		if block["stairs"] and not c.has_basement():
			var down := c.place_corner_stairs(block["rect"], [0, 1, 2, 3], false, true)
			if not down.is_empty():
				c.request_level("basement", block["rect"], down, MapCanvas.basement_footprint(down))
		for room: Rect2i in block["rooms"]:
			_furnish(c, room, block["what"])
		for k in c.rng.randi_range(1, 2):
			c.place_against_wall(block["rect"].grow(-1), WallKind.LOCKER)
		LoadTick.tick()
	for tile: Vector2i in tiles.get("o", []):
		_open_place(c, MapLayouts.tile_rect(tile).grow(-CORRIDOR))
	_line_corridors(c, tiles)
	# (The big hall's tiles get their share of the generators and hooks, too.)
	var spots := tiles.duplicate()
	spots["t"] = tiles.get("t", []) + tiles.get("M", [])
	place_objectives(c, spots)
	ensure_basement(c, tiles)


## Takes the roof off one of the ordinary blocks (of two on a large map).
func _open_yards(c: MapCanvas) -> void:
	var some := _blocks.filter(func(block: Dictionary) -> bool: return not block["stairs"] and block["rect"].size.x < MapLayouts.TILE_SIZE * 1.5)
	c.shuffle(some)
	for block: Dictionary in some.slice(0, 2 if option("size", 1) == 2 else 1):
		block["what"] = "yard"


func _yard(c: MapCanvas, inner: Rect2i) -> void:
	var own: Dictionary = YARDS[kind]
	c.mark_outdoor(inner)
	_floor(inner, own["ground"])
	if own.has("path"):
		var middle := inner.get_center()
		_floor(Rect2i(Vector2i(inner.position.x, middle.y - 2), Vector2i(inner.size.x, 4)), own["path"])
		_floor(Rect2i(Vector2i(middle.x - 2, inner.position.y), Vector2i(4, inner.size.y)), own["path"])
	if kind == "school": # a court to play on
		_frame(Rect2(inner.grow(-5)), WHITE)
		_frame(Rect2(Vector2(inner.get_center()) - Vector2(4, 4), Vector2(8, 8)), WHITE)
	if kind == "prison": # the round they walk
		_frame(Rect2(inner.grow(-3)), WHITE)
		_frame(Rect2(inner.grow(-6)), WHITE)
	MapGenerator.decor.append(["yard", Vector2(inner.get_center()) * Rules.CELL_SIZE])
	for k in 2:
		_loop(c, inner.grow(-3), c.pick(own["loops"]))
	var rows: Array = own["rows"]
	_rows(c, inner.grow(-3), rows[1] if c.chance(0.5) else Vector2i(rows[1].y, rows[1].x), Vector2i.ONE * rows[2], rows[0], 0.5)
	for k in own["trees"]:
		c.place_rect(Vector2i(3, 3) if c.chance(0.35) else Vector2i(2, 2), inner.grow(-1), WallKind.TREE, 2)
	for k in own["hedges"]:
		c.place_rect(Vector2i(6, 1) if c.chance(0.5) else Vector2i(1, 6), inner.grow(-1), WallKind.HEDGE, 2)
	for k in own["bushes"]:
		c.place_rect(Vector2i(3, 2) if c.chance(0.5) else Vector2i(2, 3), inner.grow(-1), WallKind.BUSH, 1)


# --- The plan: blocks and corridors ----------------------------------------------------

func _plan(c: MapCanvas, tiles: Dictionary) -> void:
	_blocks.clear()
	var playable := {}
	for key: String in tiles:
		if key != ".":
			for tile: Vector2i in tiles[key]:
				playable[tile] = key
	if tiles.has("M"):
		var region := MapLayouts.region_rect(tiles["M"])
		_blocks.append({"rect": region.grow(-CORRIDOR), "what": c.pick_weighted(_own["hall"]), "stairs": false})
	var shared := {} # tile -> the way to the one it shares a wall with
	for tile: Vector2i in playable:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if playable[tile] == "t" and playable.get(tile + way, "") == "t" and not shared.has(tile) \
					and not shared.has(tile + way) and c.chance(SHARE_WALL):
				shared[tile] = way
				shared[tile + way] = -way
	for tile: Vector2i in playable:
		if playable[tile] not in ["t", "S"]:
			continue
		var stairs: bool = playable[tile] == "S"
		var less := {} # way -> cells between the block and the tile's edge
		for way: Vector2i in MapCanvas.DIRECTIONS:
			less[way] = CORRIDOR
			if shared.get(tile, Vector2i.ZERO) == way:
				less[way] = 0 if way in [Vector2i.LEFT, Vector2i.UP] else -1 # (the wall is the next one's)
			elif not playable.has(tile + way):
				less[way] = -1 if not stairs and c.chance(TO_THE_EDGE) else EDGE_CORRIDOR
		var rect := MapLayouts.tile_rect(tile).grow_individual(-less[Vector2i.LEFT], -less[Vector2i.UP],
			-less[Vector2i.RIGHT], -less[Vector2i.DOWN])
		_blocks.append({"rect": rect, "what": c.pick_weighted(_own["rooms"]), "stairs": stairs})


## The walls around `rect`; where it reaches out to the outer wall that is its wall.
func _walls(c: MapCanvas, rect: Rect2i) -> void:
	var last := rect.end - Vector2i.ONE
	for cell: Vector2i in MapCanvas.line_cells(rect.position, Vector2i(last.x, rect.position.y)) \
			+ MapCanvas.line_cells(Vector2i(rect.position.x, last.y), last) \
			+ MapCanvas.line_cells(rect.position, Vector2i(rect.position.x, last.y)) \
			+ MapCanvas.line_cells(Vector2i(last.x, rect.position.y), last):
		if c.get_kind(cell) != WallKind.BORDER:
			c.set_kind(cell, WallKind.BRICK)


## The rooms (with their walls) the block is cut into.
func _rooms_of(c: MapCanvas, block: Dictionary) -> Array:
	var rect: Rect2i = block["rect"]
	match block["what"]:
		"flat":
			return _split(c, rect, 10, 17)
		"offices", "stores":
			return _split(c, rect, 11, 19)
		"classrooms", "benches", "scanner", "workshop":
			return _split(c, rect, 15, 26)
	return [rect]


## Cuts `room` in two again and again, until no side is longer than `most`; each wall gets
## a doorway, a long one also a window or a second door.
func _split(c: MapCanvas, room: Rect2i, least: int, most: int, tries := 8) -> Array:
	var can := [room.size.x > most and room.size.x >= least * 2 - 1, room.size.y > most and room.size.y >= least * 2 - 1]
	if not can[0] and not can[1]:
		return [room]
	var k := 0 if can[0] and (not can[1] or room.size.x >= room.size.y) else 1
	var way := Vector2i(1, 0) if k == 0 else Vector2i(0, 1)
	var along := Vector2i(way.y, way.x)
	var cut := c.rng.randi_range(least - 1, room.size[k] - least)
	var first := room.position + way * cut
	var wall := MapCanvas.line_cells(first + along, first + along * (room.size[1 - k] - 2))
	if WallKind.is_passable(c.get_kind(first)) or WallKind.is_passable(c.get_kind(first + along * (room.size[1 - k] - 1))):
		return _split(c, room, least, most, tries - 1) if tries > 0 else [room] # (it would end in a doorway)
	for cell in wall:
		c.set_kind(cell, WallKind.INTERIOR)
	_cut(c, wall, way, _door_kind(c), DOOR, WallKind.INTERIOR)
	if wall.size() >= 14:
		if c.chance(0.2):
			_cut(c, wall, way, WallKind.WINDOW, 2, WallKind.INTERIOR)
		else:
			_cut(c, wall, way, WallKind.PALLET if c.chance(minf(0.4 * _pallets(), 0.8)) else WallKind.EMPTY, DOOR, WallKind.INTERIOR)
	var a := Rect2i(room.position, room.size)
	a.size[k] = cut + 1
	var b := Rect2i(first, room.size)
	b.size[k] = room.size[k] - cut
	return _split(c, a, least, most) + _split(c, b, least, most)


func _door_kind(c: MapCanvas) -> int:
	if c.chance(minf(PALLET_DOOR * _pallets(), 0.8)):
		return WallKind.PALLET
	return WallKind.CURTAIN if c.chance(SOFT_DOOR) else WallKind.EMPTY


## How many times as many pallets as usual the host wants.
func _pallets() -> float:
	return [0.4, 1.0, 1.7][option("pallets", SuburbTheme.Amount.NORMAL)]


## Opens `width` cells of `wall` (its cells in a row, `of` a kind, `way` across it) as `kind`
## where there is free ground on both sides. False if there is no such place.
func _cut(c: MapCanvas, wall: Array[Vector2i], way: Vector2i, opened: int, width: int, of: int) -> bool:
	if wall.size() < width + 4:
		return false
	for attempt in 24:
		var at := c.rng.randi_range(2, wall.size() - 2 - width)
		var ok := true
		for k in range(-1, width + 1):
			var cell := wall[at + k]
			if c.get_kind(cell) != of:
				ok = false
			for depth: int in [-2, -1, 1, 2]:
				if k >= 0 and k < width and (not c.is_free(cell + way * depth) or c.kept_clear.has(cell + way * depth) and absi(depth) == 1):
					ok = false
		if not ok:
			continue
		for k in width:
			c.set_kind(wall[at + k], opened)
		c.keep_clear((Vector2(wall[at] + wall[at + width - 1]) / 2.0 + Vector2(0.5, 0.5)) * Rules.CELL_SIZE,
			Vector2(absi(way.y), absi(way.x)), width * Rules.CELL_SIZE / 2.0, 3.5)
		return true
	return false


## The cells of the wall of `room` toward `side`, without its corners.
static func _wall_line(room: Rect2i, side: Vector2i) -> Array[Vector2i]:
	var last := room.end - Vector2i.ONE
	if side.y != 0:
		var y := room.position.y if side.y < 0 else last.y
		return MapCanvas.line_cells(Vector2i(room.position.x + 1, y), Vector2i(last.x - 1, y))
	var x := room.position.x if side.x < 0 else last.x
	return MapCanvas.line_cells(Vector2i(x, room.position.y + 1), Vector2i(x, last.y - 1))


## Doors (and a window) from `room` to the corridors or into the next block. A block that is
## one room (`whole`) gets one on every side it can.
func _doors(c: MapCanvas, room: Rect2i, whole: bool) -> void:
	var sides := MapCanvas.DIRECTIONS.duplicate()
	c.shuffle(sides)
	var made := 0
	for side: Vector2i in sides:
		var wall := _wall_line(room, side)
		if made >= (3 if whole else 1):
			if c.chance(0.2): # a window rather
				_cut(c, wall, side, WallKind.WINDOW, 2, WallKind.BRICK)
			continue
		if _cut(c, wall, side, _door_kind(c), DOOR, WallKind.BRICK):
			made += 1
			if whole and wall.size() > 40: # (the big hall)
				_cut(c, wall, side, _door_kind(c), DOOR, WallKind.BRICK)


## Walls with a pallet across some of the corridors.
func _fire_doors(c: MapCanvas, tiles: Dictionary) -> void:
	for key: String in ["t", "S", "M"]:
		for tile: Vector2i in tiles.get(key, []):
			for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if not c.chance(minf(FIRE_DOOR * _pallets(), 0.8)):
					continue
				var along := Vector2i(way.y, way.x)
				var corner := (tile + way) * MapLayouts.TILE_SIZE - way * CORRIDOR # the corridor's first cell across
				for attempt in 12:
					var row := corner + along * c.rng.randi_range(8, MapLayouts.TILE_SIZE - 9)
					if not _is_corridor(c, row, way, along):
						continue
					var flip := c.chance(0.5)
					for k in CORRIDOR * 2:
						var at := CORRIDOR * 2 - 1 - k if flip else k
						c.set_kind(row + way * at, WallKind.PALLET if k in [2, 3, 4] else WallKind.INTERIOR)
					c.keep_clear((Vector2(row) + Vector2(way) * (2.0 if flip else 3.0) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE,
						Vector2(way), CORRIDOR * Rules.CELL_SIZE, 3.5)
					break


## True if a wall can go across the corridor from `row` on, `way` across it: walls at both
## ends, nothing before or behind.
func _is_corridor(c: MapCanvas, row: Vector2i, way: Vector2i, along: Vector2i) -> bool:
	for aside in range(-3, 4):
		for end: Vector2i in [row - way, row + way * CORRIDOR * 2]:
			if absi(aside) <= 2 and c.get_kind(end + along * aside) != WallKind.BRICK:
				return false
		for k in CORRIDOR * 2:
			var cell := row + way * k + along * aside
			if not c.is_free(cell) or c.kept_clear.has(cell):
				return false
	return true


## Lockers and a few things along the walls of the corridors.
func _line_corridors(c: MapCanvas, tiles: Dictionary) -> void:
	for key: String in ["t", "S", "M", "o"]:
		for tile: Vector2i in tiles.get(key, []):
			var area := MapLayouts.tile_rect(tile)
			if kind == "school" or c.chance(0.3):
				c.place_against_wall(area, WallKind.LOCKER)
			for k in c.rng.randi_range(1, 3):
				_by_wall(c, area, c.pick([WallKind.FURNITURE, WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.SHED]), 1, 2, 3)


# --- Placing -----------------------------------------------------------------------------

func _floor(rect: Rect2i, picture: String) -> void:
	MapGenerator.floors.append({"rect": rect.intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)), "kind": picture})


func _mark(from: Vector2, size: Vector2, color: Color) -> void:
	MapGenerator.floor_marks.append([Rect2(from * Rules.CELL_SIZE, size * Rules.CELL_SIZE), color])


## A line two pixels wide around `area` (cells).
func _frame(area: Rect2, color: Color) -> void:
	var line := 2.0 / Rules.CELL_SIZE
	_mark(area.position, Vector2(area.size.x, line), color)
	_mark(Vector2(area.position.x, area.end.y - line), Vector2(area.size.x, line), color)
	_mark(area.position, Vector2(line, area.size.y), color)
	_mark(Vector2(area.end.x - line, area.position.y), Vector2(line, area.size.y), color)


## Things of `what`, `item` cells big, in even rows in the middle of `area`, `gap` cells
## apart. Returns those that found room.
func _rows(c: MapCanvas, area: Rect2i, item: Vector2i, gap: Vector2i, what: int, share := 1.0) -> Array[Rect2i]:
	var placed: Array[Rect2i] = []
	var count := (area.size + gap) / (item + gap)
	var from := area.position + (area.size - (count * (item + gap) - gap)) / 2
	for y in count.y:
		for x in count.x:
			var rect := Rect2i(from + Vector2i(x, y) * (item + gap), item)
			if c.is_empty(rect.grow(1)) and c.chance(share):
				c.fill(rect, what)
				placed.append(rect)
	return placed


## Pallets between neighbours in a row (`placed` by _rows(), `gap` 3 along `along`).
func _pallets_between(c: MapCanvas, placed: Array[Rect2i], along: Vector2i, share: float) -> void:
	for rect in placed:
		var gap := Rect2i(rect.position + along * (rect.size.x if along.x != 0 else rect.size.y), rect.size)
		gap.size = Vector2i(DOOR, rect.size.y) if along.x != 0 else Vector2i(rect.size.x, DOOR)
		var beyond := gap.position + along * DOOR
		if not placed.any(func(other: Rect2i) -> bool: return other.position == beyond) or not c.is_empty(gap) or not c.chance(share * _pallets()):
			continue
		var line := Rect2i(gap.position, Vector2i(DOOR, 1) if along.x != 0 else Vector2i(1, DOOR))
		c.fill(line, WallKind.PALLET)
		c.keep_clear(Vector2(line.position * 2 + line.size) / 2.0 * Rules.CELL_SIZE, Vector2(along), DOOR * Rules.CELL_SIZE / 2.0)


## A thing with its back to a wall somewhere in `area`, `deep` cells deep and `short` to
## `long` cells long, with room to pass before it.
func _by_wall(c: MapCanvas, area: Rect2i, what: int, deep: int, short: int, long: int) -> Rect2i:
	for attempt in 60:
		var back: Vector2i = c.pick(MapCanvas.DIRECTIONS)
		var along := Vector2i(absi(back.y), absi(back.x))
		var length := c.rng.randi_range(short, long)
		var cell := area.position + Vector2i(c.rng.randi_range(0, area.size.x - 1), c.rng.randi_range(0, area.size.y - 1))
		var last := cell + along * (length - 1) - back * (deep - 1)
		var rect := Rect2i(cell.min(last), (last - cell).abs() + Vector2i.ONE)
		if not area.encloses(rect) or not c.is_empty(rect) or not _backed(c, cell, back, along, length):
			continue
		var before := Rect2i((cell - back * deep - along).min(cell - back * (deep + 1) + along * length), Vector2i.ZERO)
		before.size = (cell - back * deep - along).max(cell - back * (deep + 1) + along * length) - before.position + Vector2i.ONE
		var ends := [Rect2i(rect.position - along, rect.size), Rect2i(rect.position + along, rect.size)]
		if not c.is_empty(before) or ends.any(func(end: Rect2i) -> bool: return not _free_or_wall(c, end, rect)):
			continue
		if what == WallKind.CAR:
			MapGenerator.add_free_piece(c, what, (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE,
				Vector2.UP.angle_to(Vector2(back)), Vector2i(length, deep))
		else:
			c.fill(rect, what)
		return rect
	return Rect2i()


func _backed(c: MapCanvas, cell: Vector2i, back: Vector2i, along: Vector2i, length: int) -> bool:
	for k in length:
		if c.get_kind(cell + along * k + back) not in [WallKind.BRICK, WallKind.INTERIOR]:
			return false
	return true


func _free_or_wall(c: MapCanvas, area: Rect2i, but: Rect2i) -> bool:
	return MapPieces.rect_cells(area).all(func(cell: Vector2i) -> bool:
		return but.has_point(cell) or c.is_free(cell) or c.get_kind(cell) in [WallKind.BRICK, WallKind.INTERIOR, WallKind.BORDER])


## A few things along the walls of `inner`: `weights` as for pick_weighted(), kind -> weight.
func _along_walls(c: MapCanvas, inner: Rect2i, weights: Dictionary, count: int) -> void:
	for k in count:
		var what: int = c.pick_weighted(weights)
		_by_wall(c, inner, what, 2 if what in [WallKind.SHED, WallKind.LOW_ROCK] and c.chance(0.4) else 1, 2, 4)


## A row of `what` with a pallet gap in it, a loop to run around.
func _loop(c: MapCanvas, area: Rect2i, what: int) -> void:
	var before := c.rng.randi_range(3, 5)
	var length := before + DOOR + c.rng.randi_range(3, 5)
	var lying := c.chance(0.5)
	var spot := c.find_spot(Vector2i(length, 1) if lying else Vector2i(1, length), area, 2)
	if not spot.has_area():
		return
	var along := Vector2i.RIGHT if lying else Vector2i.DOWN
	var gap := c.chance(minf(0.6 * _pallets(), 1.0)) and WallKind.is_support(what) # (none leans on a hedge)
	for k in length:
		c.set_kind(spot.position + along * k, what if k < before or k >= before + DOOR else (WallKind.PALLET if gap else WallKind.EMPTY))
	c.keep_clear((Vector2(spot.position) + Vector2(along) * (before + 1.0) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, Vector2(along),
		DOOR * Rules.CELL_SIZE / 2.0)


## A piece of wall with a window in it, bent at one end.
func _screen(c: MapCanvas, area: Rect2i) -> void:
	var length := c.rng.randi_range(8, 11)
	var bend := c.rng.randi_range(4, 6)
	var lying := c.chance(0.5)
	var spot := c.find_spot(Vector2i(length, bend) if lying else Vector2i(bend, length), area, 2)
	if not spot.has_area():
		return
	var along := Vector2i.RIGHT if lying else Vector2i.DOWN
	var aside := Vector2i(along.y, along.x)
	var far := c.chance(0.5) # which end is bent, and which side the long part is on
	var low := c.chance(0.5)
	var from := spot.position + (aside * (bend - 1) if low else Vector2i.ZERO)
	for k in length:
		c.set_kind(from + along * k, WallKind.INTERIOR)
	for k in bend:
		c.set_kind(spot.position + along * (length - 1 if far else 0) + aside * k, WallKind.INTERIOR)
	for k in 2:
		c.set_kind(from + along * (length / 2 - 1 + k), WallKind.WINDOW)
	c.keep_clear((Vector2(from) + Vector2(along) * (length / 2 - 0.5) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, Vector2(along), Rules.CELL_SIZE)


## The posts that hold the ceiling of a big room.
func _pillars(c: MapCanvas, inner: Rect2i) -> void:
	_rows(c, inner.grow(-3), Vector2i(2, 2), Vector2i(10, 10), WallKind.ROCK)


# --- Rooms -------------------------------------------------------------------------------

func _furnish(c: MapCanvas, room: Rect2i, what: String) -> void:
	var inner := room.grow(-1)
	var lying := inner.size.x >= inner.size.y
	match what:
		"racks", "servers", "library":
			_racks(c, inner, what)
		"loading":
			_frame(Rect2(inner.grow(-2)), YELLOW)
			_loop(c, inner.grow(-3), WallKind.LOG_PILE)
			var size := Vector2i(_own["wide"], _own["long"])
			_rows(c, inner.grow(-3), size if not lying else Vector2i(size.y, size.x), Vector2i(4, 4), WallKind.CAR, 0.6)
			_along_walls(c, inner, {WallKind.LOW_ROCK: 1.0, WallKind.FURNITURE: 1.0, WallKind.LOG_PILE: 1.0}, 3)
		"stores":
			_floor(inner, "concrete")
			_rows(c, inner.grow(-2), c.pick([Vector2i(2, 4), Vector2i(4, 2), Vector2i(2, 2)]), Vector2i(3, 3), WallKind.FURNITURE, 0.6)
			_along_walls(c, inner, {WallKind.SHED: 2.0, WallKind.LOW_ROCK: 1.0, WallKind.LOG_PILE: 1.0}, 3)
		"offices":
			_floor(inner, {"school": "wood_floor", "laboratory": "carpet_blue"}.get(kind, "linoleum"))
			_rows(c, inner.grow(-2), Vector2i(3, 1) if lying else Vector2i(1, 3), Vector2i(3, 3), WallKind.FURNITURE, 0.8)
			_along_walls(c, inner, {WallKind.SHED: 2.0, WallKind.LOW_ROCK: 0.7}, 2)
		"parking":
			_parking(c, inner)
		"workshop":
			_floor(inner, "concrete")
			for rect in _rows(c, inner.grow(-4), Vector2i(3, 6) if not lying else Vector2i(6, 3), Vector2i(6, 6), WallKind.CAR, 0.8):
				_frame(Rect2(rect.grow(1)), YELLOW)
			_along_walls(c, inner, {WallKind.FURNITURE: 2.0, WallKind.SHED: 1.5, WallKind.LOW_ROCK: 1.0, WallKind.LOG_PILE: 1.0}, 5)
		"benches":
			_floor(inner, "vinyl")
			_rows(c, inner.grow(-3), Vector2i(2, 5) if c.chance(0.5) else Vector2i(5, 2), Vector2i(3, 3), WallKind.FURNITURE, 0.85)
			_along_walls(c, inner, {WallKind.LOW_ROCK: 2.0, WallKind.LOG_PILE: 1.0, WallKind.SHED: 1.0}, 3)
		"scanner":
			var middle := inner.get_center()
			var big := Rect2i(middle - Vector2i(1, 3), Vector2i(3, 6))
			_frame(Rect2(big.grow(2)), YELLOW)
			if c.is_empty(big):
				c.fill(big, WallKind.CAR)
			_along_walls(c, inner, {WallKind.LOW_ROCK: 2.0, WallKind.LOG_PILE: 1.0, WallKind.FURNITURE: 1.0}, 3)
		"tanks":
			_floor(inner, "raised")
			_tanks(c, inner)
		"wards", "cells":
			_cells(c, inner)
		"flat":
			var small := inner.size.x * inner.size.y < 130
			var part: String = c.pick_weighted({"living": 2.0, "bedroom": 2.0, "kitchen": 1.0, "bathroom": 1.5 if small else 0.0})
			_floor(inner, FLAT_ROOMS[part])
			_flat_room(c, inner, part)
		"laundry":
			_floor(inner, "bathroom")
			_rows(c, inner.grow(-3), Vector2i(7, 1) if lying else Vector2i(1, 7), Vector2i(3, 4) if lying else Vector2i(4, 3), WallKind.LAUNDRY, 0.8)
			_along_walls(c, inner, {WallKind.LOG_PILE: 2.0, WallKind.FURNITURE: 1.0}, 4)
		"lobby":
			_floor(inner, "parquet")
			var rug := Rect2i(inner.get_center() - inner.size / 6, inner.size / 3)
			_floor(rug, "carpet")
			_pillars(c, inner)
			for k in 2 if inner.size.x < 40 else 5:
				_screen(c, inner.grow(-2))
				_loop(c, inner.grow(-2), WallKind.SHED)
			_rows(c, inner.grow(-3), Vector2i(2, 4), Vector2i(6, 6), WallKind.LOW_ROCK, 0.4)
			_along_walls(c, inner, {WallKind.SHED: 2.0, WallKind.LOW_ROCK: 1.0, WallKind.FURNITURE: 1.0}, 5)
		"classrooms":
			_floor(inner, "wood_floor" if c.chance(0.5) else "linoleum")
			_rows(c, inner.grow(-3), Vector2i(2, 1) if c.chance(0.5) else Vector2i(1, 2), Vector2i(2, 3), WallKind.FURNITURE, 0.8)
			_along_walls(c, inner, {WallKind.SHED: 2.0, WallKind.LOG_PILE: 1.0}, 3)
		"canteen":
			_floor(inner, "checker")
			_loop(c, inner.grow(-2), WallKind.LOG_PILE)
			_screen(c, inner.grow(-2))
			_rows(c, inner.grow(-3), Vector2i(2, 6) if lying else Vector2i(6, 2), Vector2i(3, 3), WallKind.FURNITURE, 0.75)
			_along_walls(c, inner, {WallKind.LOG_PILE: 2.0, WallKind.SHED: 1.0}, 3)
		"gym":
			_gym(c, inner)
		"showers":
			_showers(c, inner)
		"yard":
			_yard(c, inner)


## High racks (servers, bookcases) in rows, some of them low; pallets between the ends.
func _racks(c: MapCanvas, inner: Rect2i, what: String) -> void:
	if what == "library":
		_floor(inner, "carpet")
	elif what == "servers":
		_floor(inner, "raised")
	var lying := c.chance(0.5)
	var long := c.rng.randi_range(5, 8)
	var item := Vector2i(long, 2) if lying else Vector2i(2, long)
	var placed := _rows(c, inner.grow(-3), item, Vector2i(3, 4) if lying else Vector2i(4, 3), WallKind.SHED, 0.9)
	for rect in placed: # some lower, to look over
		if c.chance(0.3):
			c.fill(rect, WallKind.FURNITURE)
		if kind == "warehouse":
			_frame(Rect2(rect).grow(0.4), YELLOW)
	_pallets_between(c, placed, Vector2i.RIGHT if lying else Vector2i.DOWN, 0.3)
	_along_walls(c, inner, {WallKind.LOG_PILE: 1.0, WallKind.LOW_ROCK: 1.0, WallKind.FURNITURE: 1.0}, 3)


## Cars in marked bays along two walls, more in the middle, posts between them.
func _parking(c: MapCanvas, inner: Rect2i) -> void:
	_floor(inner, "parking")
	var lying := inner.size.x >= inner.size.y
	_loop(c, inner.grow(-9), WallKind.LOG_PILE)
	var across := Vector2i(5, 8) if lying else Vector2i(8, 5) # a bay
	var count: int = (inner.size.x if lying else inner.size.y) / 5
	var rows: Array[int] = [0, (inner.size.y if lying else inner.size.x) - 8]
	if rows[1] > 30: # (the big hall)
		rows.append(rows[1] / 2)
	for row in rows:
		for k in count:
			var bay := Rect2i(inner.position + (Vector2i(k * 5, row) if lying else Vector2i(row, k * 5)), across)
			if k > 0:
				_mark(Vector2(bay.position), Vector2(0.125, 8) if lying else Vector2(8, 0.125), WHITE)
			var car := Rect2i(bay.position + Vector2i.ONE, Vector2i(3, c.pick([5, 6, 6])) if lying else Vector2i(c.pick([5, 6, 6]), 3))
			if k % 4 == 3:
				var post := Rect2i(bay.position + (Vector2i(1, 3) if lying else Vector2i(3, 1)), Vector2i(2, 2))
				if c.is_empty(post):
					c.fill(post, WallKind.ROCK)
			elif c.is_empty(car) and c.chance(0.55):
				c.fill(car, WallKind.CAR)
	_along_walls(c, inner, {WallKind.LOW_ROCK: 1.0, WallKind.LOG_PILE: 1.0}, 2)


## Tanks around a pool of something that glows.
func _tanks(c: MapCanvas, inner: Rect2i) -> void:
	var middle := Rect2i(inner.get_center() - inner.size / 8, inner.size / 4)
	if c.is_empty(middle):
		c.fill(middle, WallKind.WATER)
		_frame(Rect2(middle.grow(1)), YELLOW)
	for k in 3:
		_screen(c, inner.grow(-3))
		_loop(c, inner.grow(-3), WallKind.SHED)
	_rows(c, inner.grow(-4), Vector2i(3, 3), Vector2i(6, 6), WallKind.ROCK, 0.7)
	_along_walls(c, inner, {WallKind.LOW_ROCK: 2.0, WallKind.LOG_PILE: 1.0, WallKind.FURNITURE: 1.0}, 8)


## Cells along the two long walls, their fronts bars (or glass) and an open door, a bed in
## each; between them a way with something to run around.
func _cells(c: MapCanvas, inner: Rect2i) -> void:
	var lying := inner.size.x >= inner.size.y
	var along := Vector2i.RIGHT if lying else Vector2i.DOWN
	var way := Vector2i(along.y, along.x)
	var length := inner.size.x if lying else inner.size.y
	var depth := inner.size.y if lying else inner.size.x
	const WIDE := 7 # a cell and one of its walls
	const DEEP := 7
	var count := (length + 1) / WIDE
	var starts: Array = [[0, 1], [depth - 1, -1]] # where the back is, the way to the front
	if depth > 50: # (the big hall: two more rows, back to back in the middle)
		starts.append_array([[depth / 2 - 1, -1], [depth / 2 + 1, 1]])
		var spine := MapCanvas.line_cells(inner.position + way * (depth / 2) + along * 4, inner.position + way * (depth / 2) + along * (length - 5))
		for cell in spine:
			c.set_kind(cell, WallKind.INTERIOR)
	for start: Array in starts:
		for k in count:
			var from: Vector2i = inner.position + along * (k * WIDE) + way * int(start[0])
			var to: Vector2i = way * int(start[1])
			var room := Rect2i(from, Vector2i.ONE).merge(Rect2i(from + along * (WIDE - 2) + to * DEEP, Vector2i.ONE))
			if starts.size() > 2 and (k == 0 or k == count - 1) and start[0] != 0 and start[0] != depth - 1:
				continue # (a way around the middle rows)
			if not MapPieces.rect_cells(room.grow(1).intersection(inner)).all(func(cell: Vector2i) -> bool:
					return not c.kept_clear.has(cell) and (c.is_free(cell) or c.get_kind(cell) == WallKind.INTERIOR)):
				continue # (a door is there)
			for side: int in [-1, WIDE - 1]:
				for step in DEEP + 1:
					var cell := from + along * side + to * step
					if inner.has_point(cell):
						c.set_kind(cell, WallKind.INTERIOR)
			# Bars, then the door. (Of glass, in a laboratory, there are only a few: one sees through it.)
			var front := WallKind.GLASS if kind == "prison" or _glass < 2 else WallKind.INTERIOR
			_glass += 1
			for step in WIDE - 1:
				c.set_kind(from + along * step + to * DEEP, front if step < WIDE - 1 - DOOR else WallKind.EMPTY)
			c.keep_clear((Vector2(from + along * (WIDE - 1 - DOOR + 1) + to * DEEP) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, Vector2(along),
				DOOR * Rules.CELL_SIZE / 2.0, 2.5)
			if c.chance(0.85):
				var bed := Vector2i(2, 4) if kind == "prison" else Vector2i(2, 3)
				var at := Vector2(from) + Vector2(0.5, 0.5) + Vector2(along) * (bed.x / 2.0 - 0.5) + Vector2(to) * (bed.y / 2.0 - 0.5)
				var rect := Rect2i(from, Vector2i.ONE).merge(Rect2i(from + along * (bed.x - 1) + to * (bed.y - 1), Vector2i.ONE))
				if not c.is_empty(rect):
					continue
				if kind == "prison":
					MapGenerator.add_free_piece(c, WallKind.CAR, at * Rules.CELL_SIZE, Vector2.UP.angle_to(-Vector2(to)), bed)
				else:
					c.fill(rect, WallKind.LOW_ROCK)
	var hall := inner.grow_individual(-DEEP - 2, -2, -DEEP - 2, -2) if not lying else inner.grow_individual(-2, -DEEP - 2, -2, -DEEP - 2)
	for k in 1 if depth < 50 else 3:
		_loop(c, hall, WallKind.FURNITURE)
	_rows(c, hall.grow(-1), Vector2i(4, 2) if lying else Vector2i(2, 4), Vector2i(5, 5), WallKind.FURNITURE, 0.6)


func _flat_room(c: MapCanvas, inner: Rect2i, part: String) -> void:
	match part:
		"living":
			var rug := Rect2i(inner.get_center() - Vector2i(2, 2), Vector2i(5, 4))
			_floor(rug, "carpet")
			if c.is_empty(rug.grow(-1)):
				c.fill(rug.grow(-1), WallKind.FURNITURE)
			_by_wall(c, inner, WallKind.LOW_ROCK, 2, 4, 5)
			_along_walls(c, inner, {WallKind.SHED: 1.0}, 2)
		"bedroom":
			_by_wall(c, inner, WallKind.CAR, _own["long"], _own["wide"], _own["wide"])
			_along_walls(c, inner, {WallKind.SHED: 2.0, WallKind.FURNITURE: 1.0}, 2)
		"kitchen":
			_by_wall(c, inner, WallKind.LOG_PILE, 1, 4, 6)
			_along_walls(c, inner, {WallKind.LOG_PILE: 1.0, WallKind.SHED: 1.0}, 1)
			_rows(c, inner.grow(-3), Vector2i(2, 2), Vector2i(8, 8), WallKind.FURNITURE)
		"bathroom":
			_by_wall(c, inner, WallKind.LOG_PILE, 1, 2, 3)
			_by_wall(c, inner, WallKind.CURTAIN, 1, 3, 3)


## A court with its lines, mats and benches around, tables and walls to run around.
func _gym(c: MapCanvas, inner: Rect2i) -> void:
	_floor(inner, "parquet")
	var court := Rect2(inner.grow(-6))
	_frame(court, WHITE)
	var lying := court.size.x >= court.size.y
	var middle := court.get_center()
	_mark(Vector2(middle.x, court.position.y) if lying else Vector2(court.position.x, middle.y),
		Vector2(0.125, court.size.y) if lying else Vector2(court.size.x, 0.125), WHITE)
	_frame(Rect2(middle - Vector2(4, 4), Vector2(8, 8)), WHITE)
	for end in 2: # the areas under the baskets
		var area := Vector2(8, 10) if lying else Vector2(10, 8)
		var at := court.position + (Vector2(0 if end == 0 else court.size.x - area.x, (court.size.y - area.y) / 2.0) if lying
			else Vector2((court.size.x - area.x) / 2.0, 0 if end == 0 else court.size.y - area.y))
		_frame(Rect2(at, area), YELLOW)
	for k in 4:
		_screen(c, inner.grow(-3))
	for k in 5:
		_loop(c, inner.grow(-3), c.pick([WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.SHED]))
	_rows(c, inner.grow(-5), Vector2i(_own["wide"], _own["long"]), Vector2i(8, 7), WallKind.CAR, 0.35)
	_along_walls(c, inner, {WallKind.LOW_ROCK: 2.0, WallKind.LOG_PILE: 2.0}, 10)


## Stalls along the walls, benches between them.
func _showers(c: MapCanvas, inner: Rect2i) -> void:
	_floor(inner, "bathroom")
	for side: Vector2i in MapCanvas.DIRECTIONS:
		var wall := _wall_line(inner.grow(1), side)
		var at := 4
		while at < wall.size() - 5:
			var stall := MapCanvas.line_cells(wall[at] - side, wall[at] - side * 4)
			var around := Rect2i(stall[0], Vector2i.ONE).merge(Rect2i(stall[-1], Vector2i.ONE))
			if WallKind.is_support(c.get_kind(wall[at])) and not WallKind.is_vault(c.get_kind(wall[at])) \
					and c.is_empty(around.grow_individual(2 * absi(side.y), 2 * absi(side.x), 2 * absi(side.y), 2 * absi(side.x))):
				for cell in stall:
					c.set_kind(cell, WallKind.INTERIOR)
			at += 5
	_screen(c, inner.grow(-7))
	_loop(c, inner.grow(-6), WallKind.LOG_PILE)
	_rows(c, inner.grow(-7), Vector2i(4, 1), Vector2i(3, 3), WallKind.LOG_PILE, 0.7)


## A wide place where corridors meet: posts, a wall with a window, something with a pallet.
func _open_place(c: MapCanvas, area: Rect2i) -> void:
	_pillars(c, area)
	_screen(c, area)
	_screen(c, area)
	_loop(c, area, WallKind.SHED)
	_loop(c, area, WallKind.FURNITURE)
	_rows(c, area.grow(-2), Vector2i(2, 2), Vector2i(7, 7), WallKind.FURNITURE, 0.35)


func filler_kind() -> int:
	return WallKind.ROCK
