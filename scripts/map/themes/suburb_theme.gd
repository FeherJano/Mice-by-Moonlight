class_name SuburbTheme
extends MapTheme
## Kertváros (suburb): the random maps (MapGenerator.random_layout()). Nothing is
## fixed: only the shape comes from a preset, everything on it is made up anew.
##
## The buildings (a big family house, a shack with the stairs to the basement,
## ordinary houses) are cut into rooms at random, on the cells; most houses have an
## upper floor, some a cellar.
## Everything else is a map scene made in the Godot editor (MapScene,
## maps/suburb/): open them there to change them. Ordinary tiles get one structure
## each, in the spirit of Dead by Daylight's tiles: fence loops with a vault and a
## pallet, a long wall with a window, a garage, hedge rows, a pool yard, a
## wheat field, a yard with washing on lines, a playground, a small hill; each is turned to one of
## the 8 directions and mirrored at
## random (one with an indoor floor only by quarter turns), and fences may become brick.
## Landmarks (one per map): a fountain plaza, playgrounds, a big wheat field, a
## community pool or a log yard. Set pieces (maps/suburb/props/) make the places
## recognizable: benches, picnic tables, parked cars, mailboxes ...; each map has
## its own mix ("props").
## Around them every tile gets clutter: heaps of crates, rocks and logs, straight
## or diagonal, a few trees and bushes, but most ground stays open.

const SUBURB_SCENES := "res://maps/suburb/"
const TILE_MARGIN := 3 ## Empty cells kept along every tile edge.
## The scenes a kind of tile picks from.
const TILE_SCENES := {
	"fence gym": ["fence_l", "fence_pen"], "long wall": ["long_wall"], "t-l walls": ["fence_t"], "garage": ["garage"],
	"hedge rows": ["hedges"], "pool yard": ["pool_yard"], "wheat field": ["wheat_field"], "laundry yard": ["laundry_yard"],
	"playground": ["playground"], "hill": HILLS,
}
const LANDMARK_SCENES := {"pool": "pool", "wheat field": "big_wheat_field", "fountain": "fountain", "log yard": "log_yard",
	"playground": "playground"}
## Set pieces (maps/suburb/props/).
const PROPS := ["bench", "picnic", "car", "mailbox", "pole", "bin", "dumpster", "logs", "bus_stop"]
## Kinds of tile whose wooden fence may be brick instead.
const BRICK_CHANCE := 0.4

## Chance of a curtain in a doorway, and of one hanging across part of a room.
const CURTAIN_CHANCE := 0.15

## Share of structures standing diagonally (everything faces one of 8 directions).
const TILT_CHANCE := 0.5

## Chance of a locker standing somewhere on an ordinary tile.
const TILE_LOCKER_CHANCE := 0.3

## A "filler" pallet between two rocks (filler_pallet), as on Dead by Daylight's tiles.
const FILLER_PALLET_CHANCE := 0.45

## Ordinary tiles; only "fence gym" and "long wall" have a vault.
const TILE_WEIGHTS := {
	"fence gym": 2.0, "long wall": 1.2, "t-l walls": 2.5, "garage": 1.5, "hedge rows": 0.8,
	"car park": 1.5, "pool yard": 0.4, "wheat field": 0.9, "laundry yard": 0.9, "house": 2.5, "playground": 1.0, "trees": 2.0,
	"hill": 2.0,
}


## Share of houses whose upper floor is reached by a fire escape outside.
const FIRE_ESCAPE_CHANCE := 0.4


## What the host may choose for a random map (MatchSetup.OPTIONS).
enum Setting { MIXED, OUTDOOR, INDOOR }
enum Amount { FEW, NORMAL, MANY }


# --- Slots -------------------------------------------------------------------------

## A big family house made up anew. An outdoor map has ordinary tiles there.
func build_main_building(c: MapCanvas, area: Rect2i) -> void:
	if option("setting", Setting.MIXED) == Setting.OUTDOOR:
		for y in range(area.position.y, area.end.y, MapLayouts.TILE_SIZE):
			for x in range(area.position.x, area.end.x, MapLayouts.TILE_SIZE):
				build_tile(c, Rect2i(x, y, MapLayouts.TILE_SIZE, MapLayouts.TILE_SIZE))
		return
	var rect := area.grow(-5)
	rect = rect.grow_individual(-c.rng.randi_range(0, 3), -c.rng.randi_range(0, 3),
		-c.rng.randi_range(0, 3), -c.rng.randi_range(0, 3))
	var size := rect.size.mini(56)
	rect = Rect2i(rect.get_center() - size / 2, size)
	_building(c, rect, 3, 3, 2, 12, 22, 2)
	var up := c.place_straight_stairs(rect)
	if not up.is_empty():
		c.request_level("upper", rect, up)


## The shack, anywhere in its tile, with the stairs to the basement in a corner.
func build_shack(c: MapCanvas, area: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(13, 13), area.grow(-6), 0)
	if spot.has_area():
		_building(c, spot, 2, 3, 1, 99, 99, 1)
		if not c.has_basement():
			var down := c.place_corner_stairs(spot, [0, 1, 2, 3], false, true)
			if not down.is_empty():
				c.request_level("basement", spot, down, MapCanvas.basement_footprint(down))
	_structure(c, "filler_pallet", area.grow(-TILE_MARGIN))
	_dress(c, area.grow(-TILE_MARGIN), 1, 2)


## A pallet between two rocks, or none; the host may want fewer or more of them.
func _filler_pallets(c: MapCanvas, area: Rect2i, chance: float) -> void:
	var amount := option("pallets", Amount.NORMAL)
	for k in 2 if amount == Amount.MANY else 1:
		if c.chance(chance * [0.3, 1.0, 1.7][amount]):
			_structure(c, "filler_pallet", area)


## The weights of the ordinary tiles for the setting and the hills the host chose.
func _tile_weights() -> Dictionary:
	var weights := TILE_WEIGHTS.duplicate()
	match option("setting", Setting.MIXED):
		Setting.OUTDOOR:
			weights.erase("house")
			weights.erase("garage")
		Setting.INDOOR:
			weights = {"house": 9.0, "garage": 1.0, "hill": 0.0}
	match option("hills", Amount.NORMAL):
		Amount.FEW:
			weights.erase("hill")
		Amount.MANY:
			weights["hill"] = 8.0
	return weights


func build_landmark(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	var landmark: String = layout.get("landmark", "pool")
	_structure(c, LANDMARK_SCENES[landmark], inner)
	if landmark == "playground": # two of them
		_structure(c, LANDMARK_SCENES[landmark], inner)
	_dress(c, inner, 1, 3)


var _tiles_built := 0
var _hill_tile := -1 ## Which of the first ordinary tiles gets a hill for sure.


func build_tile(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	var kind: String = c.pick_weighted(_tile_weights())
	var indoor := option("setting", Setting.MIXED) == Setting.INDOOR
	if _hill_tile < 0:
		_hill_tile = c.rng.randi_range(0, 5)
	if _tiles_built == _hill_tile and not indoor and option("hills", Amount.NORMAL) != Amount.FEW: # (every map has a hill)
		kind = "hill"
	_tiles_built += 1
	match kind:
		"car park":
			_car_park(c, inner)
		"trees":
			_trees(c, inner, c.rng.randi_range(6, 10))
		"house":
			_house(c, inner, indoor)
		_:
			_structure(c, c.pick(TILE_SCENES[kind]), inner)
	_filler_pallets(c, inner, FILLER_PALLET_CHANCE)
	if c.chance(TILE_LOCKER_CHANCE):
		against_wall(c, inner, WallKind.LOCKER)
	_dress(c, inner, 1, 2)


func build_open_tile(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	if option("setting", Setting.MIXED) == Setting.INDOOR:
		_house(c, inner, true)
	_trees(c, inner, c.rng.randi_range(2, 5))
	_filler_pallets(c, inner, FILLER_PALLET_CHANCE * 0.7)
	_dress(c, inner, 1, 2)


## A long brick wall with a few 45 degree bends along a tile edge with two wide gaps.
func build_divider(c: MapCanvas, from: Vector2i, to: Vector2i) -> void:
	var size := float(Rules.CELL_SIZE)
	var a := Vector2(from) * size
	var along := (Vector2(to) * size - a).normalized()
	var length := Vector2(from).distance_to(Vector2(to))
	var gaps: Array = [] # (as openings cut into the wall)
	var corners: Array[Vector2] = [a]
	var side := along.orthogonal()
	var off := 0.0
	var at := c.rng.randf_range(7.0, 10.0)
	while at < length - 9.0: # it steps aside and, the next time, back
		corners.append(a + (along * at + side * off) * size)
		var step := -off if off != 0.0 else (2.0 if c.chance(0.5) else -2.0)
		at += absf(step)
		off += step
		corners.append(a + (along * at + side * off) * size)
		at += c.rng.randf_range(7.0, 10.0)
	corners.append(Vector2(to) * size + side * off * size)
	for part in 2: # one in each half, in the middle of a stretch
		var k := 2 * c.rng.randi_range(0, corners.size() / 4 - 1) if part == 0 else corners.size() - 2 - 2 * c.rng.randi_range(0, corners.size() / 4 - 1)
		gaps.append([(corners[k] + corners[k + 1]) / 2.0, (corners[k + 1] - corners[k]).normalized(), 2.0 * size])
	for k in corners.size() - 1:
		# (Each part a wall of its own: nothing stands in the gaps to cut them again.)
		for part: Array in MapCanvas._around_openings(corners[k], corners[k + 1], WallKind.thickness(WallKind.BRICK), gaps):
			MapGenerator.add_free_wall(c, WallKind.BRICK, part[0], part[1])


## Against a wall placed freely if there is room by one, else against the cells'.
func against_wall(c: MapCanvas, area: Rect2i, kind: int) -> bool:
	if not layout.get("random", false):
		return super(c, area, kind)
	return c.place_by_free_wall(area, kind) or c.place_against_wall(area, kind, 1, 60, true) > 0


## Rooms of an upper floor or a cellar: smaller rooms, a locker or two against a
## wall, sometimes a chest.
func build_floor(c: MapCanvas, area: Rect2i, kind: String) -> void:
	if kind == "upper":
		c.mark_indoor(area.grow(-1))
	_split_rooms(c, area, 7, 14, 2)
	if kind == "upper": # windows to look down through, one to vault out of, a hole
		for opening: Array in [[WallKind.GLASS, 1], [WallKind.WINDOW, 1], [WallKind.EMPTY, 2]]:
			_open_upper_wall(c, area, opening[0], opening[1])
	c.place_against_wall(area.grow(-1), WallKind.LOCKER, c.rng.randi_range(1, 2))
	if c.chance(0.3):
		c.place_against_wall(area.grow(-1), WallKind.CHEST)


## Opens `width` cells of an upper floor's outer wall (to the open air) as `kind`,
## where the room inside is free.
func _open_upper_wall(c: MapCanvas, area: Rect2i, kind: int, width: int) -> void:
	for attempt in 30:
		var side: Vector2i = c.pick(MapCanvas.DIRECTIONS)
		var along := Vector2i(absi(side.y), absi(side.x))
		var length := area.size.x if along.x != 0 else area.size.y
		var at := c.rng.randi_range(2, length - 3 - width)
		var first := Vector2i(area.position.x + at, area.position.y if side.y < 0 else area.end.y - 1) if along.x != 0 \
			else Vector2i(area.position.x if side.x < 0 else area.end.x - 1, area.position.y + at)
		var ok := c.get_kind(first - along) == WallKind.BRICK and c.get_kind(first + along * width) == WallKind.BRICK
		for k in width:
			var cell := first + along * k
			if c.get_kind(cell) != WallKind.BRICK or not c.is_free(cell - side):
				ok = false
		if ok:
			for k in width:
				c.set_kind(first + along * k, kind)
			return


## A house with rooms, two doors and windows; most have an upper floor (stairs
## inside, or a fire escape outside), some a cellar (stairs by a corner). `big`: it
## fills most of the tile, on one floor (an indoor map).
func _house(c: MapCanvas, area: Rect2i, big := false) -> void:
	if big:
		var hall := c.find_spot(Vector2i(c.rng.randi_range(22, 28), c.rng.randi_range(20, 26)), area, 1)
		if hall.has_area():
			_building(c, hall, 4, 3, 2, 8, 14, 1)
		return
	var spot := c.find_spot(Vector2i(c.rng.randi_range(14, 20), c.rng.randi_range(12, 17)), area, 1)
	if not spot.has_area():
		return
	_building(c, spot, 2, 2, 2, 7, 12, 1)
	if c.chance(0.7):
		if c.chance(FIRE_ESCAPE_CHANCE):
			var escape := c.place_fire_escape(spot)
			if not escape.is_empty():
				c.request_level("upper", spot, escape, spot.grow(4))
		else:
			var up := c.place_straight_stairs(spot)
			if not up.is_empty():
				c.request_level("upper", spot, up)
	if c.chance(0.35):
		var down := c.place_corner_stairs(spot)
		if not down.is_empty():
			c.request_level("cellar", spot, down)


# --- Pieces --------------------------------------------------------------------------

## Scene `name` somewhere in `area`, mirrored and turned to one of 8 directions at
## random, a fence sometimes in brick. False if it does not fit.
func _structure(c: MapCanvas, name: String, area: Rect2i, margin := 2) -> bool:
	var brick := name.begins_with("fence_") and c.chance(BRICK_CHANCE)
	var tilt := PI / 4.0 if c.chance(TILT_CHANCE) else 0.0
	for angle: float in [tilt, 0.0]: # (straight, if it does not fit so)
		var scene := c.open_scene((SUBURB_SCENES if name not in HILLS else HILL_SCENES) + name + ".tscn", c.rng.randi_range(0, 3), c.chance(0.5))
		var hilly := scene.get_children().any(func(child: Node) -> bool: return child is MapArea and child.kind == "hill")
		if angle != 0.0 and not scene.indoor.has_area() and not hilly: # (a hill lies on the cells)
			scene.tilt(angle)
		var spot := c.find_spot(scene.size_cells, area, margin)
		if not spot.has_area():
			continue
		if brick:
			for child in scene.get_children():
				if child is MapWall and child.kind == "wooden fence":
					child.kind = "brick"
				elif child is MapPiece and child.kind == "fence gap":
					child.kind = "window"
		var before := MapGenerator.free_pieces.size()
		c.stamp_scene(scene, spot.position)
		for piece: Dictionary in MapGenerator.free_pieces.slice(before):
			if piece["kind"] in [WallKind.PALLET, WallKind.WINDOW, WallKind.FENCE_VAULT]:
				c.keep_clear(piece["position"], Vector2.RIGHT.rotated(piece["rotation"]), piece["half"].x)
		return true
	return false


## A few cars side by side, straight or all of them slantwise.
func _car_park(c: MapCanvas, area: Rect2i) -> void:
	var count := c.rng.randi_range(3, 5)
	var lying := c.chance(0.5)
	var turn := PI / 4.0 if c.chance(0.5) else 0.0
	var size := Vector2i(count * 6 + 1, 8)
	var spot := c.find_spot(Vector2i(size.y, size.x) if lying else size, area, 1)
	if not spot.has_area():
		return
	for k in count:
		var at := Vector2(3.5 + 6.0 * k, 4.0 + (c.rng.randf_range(-0.6, 0.6) if turn == 0.0 else 0.0))
		if lying:
			at = Vector2(at.y, at.x)
		MapGenerator.add_free_piece(c, WallKind.CAR, (Vector2(spot.position) + at) * Rules.CELL_SIZE,
			turn + (PI / 2.0 if lying else 0.0) + (PI if c.chance(0.5) else 0.0), Vector2i(3, 6))


## Filler around a tile's structure: `min_heaps` to `max_heaps` heaps of clutter
## or set pieces of the preset's kind, a few trees and bushes.
func _dress(c: MapCanvas, area: Rect2i, min_heaps: int, max_heaps: int) -> void:
	for i in c.rng.randi_range(min_heaps, max_heaps):
		_heap(c, area)
	for i in c.rng.randi_range(1, 2):
		_prop(c, area)
	_trees(c, area, c.rng.randi_range(1, 3))
	if c.chance(0.6):
		_bush(c, area)


## A bush with an uneven outline somewhere free in `area`.
func _bush(c: MapCanvas, area: Rect2i) -> void:
	var size := Vector2i(c.rng.randi_range(3, 5), c.rng.randi_range(2, 4))
	var spot := c.find_spot(size, area, 1)
	if spot.has_area():
		MapGenerator.add_free_area(c, WallKind.BUSH, _uneven(c, Rect2(spot)))


## An uneven outline (pixels) filling `rect` (cells), its corners cut at 45 degrees.
func _uneven(c: MapCanvas, rect: Rect2) -> PackedVector2Array:
	var outline := PackedVector2Array()
	var short := minf(rect.size.x, rect.size.y) / 2.0
	for corner: Array in [[Vector2(0, 0), Vector2.DOWN, Vector2.RIGHT], [Vector2(1, 0), Vector2.LEFT, Vector2.DOWN],
			[Vector2(1, 1), Vector2.UP, Vector2.LEFT], [Vector2(0, 1), Vector2.RIGHT, Vector2.UP]]:
		var cut := short * c.rng.randf_range(0.35, 0.9)
		var at: Vector2 = rect.position + rect.size * corner[0]
		outline.append((at + corner[1] * cut) * Rules.CELL_SIZE)
		outline.append((at + corner[2] * cut) * Rules.CELL_SIZE)
	return outline


## One set piece from the map's mix.
func _prop(c: MapCanvas, area: Rect2i) -> void:
	var weights: Dictionary = layout.get("props", {"bench": 1.0, "car": 1.0})
	_structure(c, "props/" + c.pick_weighted(weights), area, 1)


## Trees with trunks of 2 x 2 (sometimes 3 x 3) cells, apart from everything else.
func _trees(c: MapCanvas, area: Rect2i, count: int) -> void:
	for i in count:
		c.place_rect(Vector2i(3, 3) if c.chance(0.25) else Vector2i(2, 2), area, WallKind.TREE, 2)


## A heap of clutter in a small spot: crates (low and stacked high), rocks, a log
## pile, straight or diagonal. Straight ones may touch; the rest keep a cell apart, so
## that every gap between them is a way through.
func _heap(c: MapCanvas, area: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(8, 8), area, 1)
	if not spot.has_area():
		return
	for i in c.rng.randi_range(3, 5):
		match c.pick_weighted({"crates": 3.0, "stack": 1.5, "low rock": 1.5, "rock": 1.0, "logs": 1.0}):
			"crates":
				_block(c, c.pick([Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]), spot, WallKind.FURNITURE)
			"stack":
				_block(c, c.pick([Vector2i(2, 2), Vector2i(1, 2), Vector2i(2, 1)]), spot, WallKind.SHED)
			"low rock":
				_rock(c, c.pick([Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]), spot, WallKind.LOW_ROCK)
			"rock":
				_rock(c, c.pick([Vector2i(2, 2), Vector2i(3, 3)]), spot, WallKind.ROCK)
			"logs":
				_block(c, c.pick([Vector2i(1, 4), Vector2i(4, 1)]), spot, WallKind.LOG_PILE)


## A box of `kind`, `size` cells big, straight or diagonal, somewhere free in `area`.
func _block(c: MapCanvas, size: Vector2i, area: Rect2i, kind: int) -> void:
	var turn := PI / 4.0 if c.chance(0.35) else 0.0
	var taken := size if turn == 0.0 else Vector2i.ONE * ceili((size.x + size.y) * 0.7072)
	var spot := c.find_spot(taken, area, 0 if turn == 0.0 else 1)
	if not spot.has_area():
		return
	var half := Vector2(size) * Rules.CELL_SIZE / 2.0
	MapGenerator.add_free_area(c, kind, Transform2D(turn, (Vector2(spot.position) + Vector2(taken) / 2.0) * Rules.CELL_SIZE)
		* PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]))


func _rock(c: MapCanvas, size: Vector2i, area: Rect2i, kind: int) -> void:
	var spot := c.find_spot(size, area, 1)
	if spot.has_area():
		MapGenerator.add_free_area(c, kind, _uneven(c, Rect2(spot)))


## A brick building filling `rect`: rooms split by inner walls (doorways
## `door_width` wide, sometimes with a curtain; a curtain may divide a room), `doors` outer
## doors and `windows` windows, each on a different side where possible.
func _building(c: MapCanvas, rect: Rect2i, doors: int, door_width: int, windows: int,
		room_min: int, room_max: int, lockers := 0) -> void:
	c.outline(rect, WallKind.BRICK)
	c.mark_indoor(rect.grow(-1))
	_split_rooms(c, rect, room_min, room_max, door_width)
	# Lockers in inside corners, against the outer walls.
	var last := rect.end - Vector2i(2, 2)
	var corners: Array = [rect.position + Vector2i.ONE, Vector2i(last.x, rect.position.y + 1),
		Vector2i(rect.position.x + 1, last.y), last]
	c.shuffle(corners)
	for corner: Vector2i in corners.slice(0, lockers):
		if c.is_free(corner):
			c.set_kind(corner, WallKind.LOCKER)
	var sides := MapCanvas.DIRECTIONS.duplicate()
	c.shuffle(sides)
	for i in doors:
		_cut_outer_wall(c, rect, sides[i % 4], door_width, WallKind.EMPTY)
	for i in windows:
		_cut_outer_wall(c, rect, sides[(doors + i) % 4], 1, WallKind.WINDOW)


## Opens `width` cells of the outer wall on `side` (a door or a window) where both
## the floor inside and the ground outside are free.
func _cut_outer_wall(c: MapCanvas, rect: Rect2i, side: Vector2i, width: int, kind: int) -> void:
	var last := rect.end - Vector2i.ONE
	var cells: Array[Vector2i]
	if side == Vector2i.UP:
		cells = MapCanvas.line_cells(rect.position, Vector2i(last.x, rect.position.y))
	elif side == Vector2i.DOWN:
		cells = MapCanvas.line_cells(Vector2i(rect.position.x, last.y), last)
	elif side == Vector2i.LEFT:
		cells = MapCanvas.line_cells(rect.position, Vector2i(rect.position.x, last.y))
	else:
		cells = MapCanvas.line_cells(Vector2i(last.x, rect.position.y), last)
	for attempt in 30:
		var at := c.rng.randi_range(3, cells.size() - 3 - width)
		var ok := true
		for k in range(-1, width + 1):
			var cell := cells[at + k]
			var opening := k >= 0 and k < width
			if c.get_kind(cell) != WallKind.BRICK or (opening and (not c.is_free(cell - side) or not c.is_free(cell + side))):
				ok = false
				break
		if ok:
			for k in width:
				c.set_kind(cells[at + k], kind)
			if kind == WallKind.WINDOW: # (it may grow by a cell either way)
				c.keep_clear(NavGrid.center_of(cells[at]), Vector2(absi(side.y), absi(side.x)), Rules.CELL_SIZE * 1.5, 3.0)
			return


## A curtain (or strings of beads) across the middle of `room`, 3 to 5 cells long.
func _hang_curtain(c: MapCanvas, room: Rect2i) -> void:
	var length := c.rng.randi_range(3, 5)
	var across := c.chance(0.5)
	var spot := c.find_spot(Vector2i(length, 1) if across else Vector2i(1, length), room.grow(-2), 1)
	if spot.has_area():
		c.fill(spot, WallKind.CURTAIN)


## Splits a building into rooms with inner walls; rooms share their wall lines.
func _split_rooms(c: MapCanvas, room: Rect2i, room_min: int, room_max: int, door_width: int, tries := 8) -> void:
	var can_cut_x := room.size.x > room_max and room.size.x >= room_min * 2 - 1
	var can_cut_y := room.size.y > room_max and room.size.y >= room_min * 2 - 1
	if not can_cut_x and not can_cut_y:
		if room.size.x >= 7 and room.size.y >= 7:
			for i in c.rng.randi_range(0, 2):
				c.place_rect(c.pick([Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 2)]), room.grow(-2), WallKind.FURNITURE)
			if c.chance(CURTAIN_CHANCE):
				_hang_curtain(c, room)
		return
	var cut_x := can_cut_x and (not can_cut_y or room.size.x >= room.size.y)
	var length := room.size.x if cut_x else room.size.y
	var cut := c.rng.randi_range(room_min - 1, length - room_min)
	var a: Rect2i
	var b: Rect2i
	var wall: Array[Vector2i]
	if cut_x:
		var x := room.position.x + cut
		wall = MapCanvas.line_cells(Vector2i(x, room.position.y + 1), Vector2i(x, room.end.y - 2))
		a = Rect2i(room.position, Vector2i(cut + 1, room.size.y))
		b = Rect2i(Vector2i(x, room.position.y), Vector2i(room.size.x - cut, room.size.y))
	else:
		var y := room.position.y + cut
		wall = MapCanvas.line_cells(Vector2i(room.position.x + 1, y), Vector2i(room.end.x - 2, y))
		a = Rect2i(room.position, Vector2i(room.size.x, cut + 1))
		b = Rect2i(Vector2i(room.position.x, y), Vector2i(room.size.x, room.size.y - cut))
	if [wall[0] - (wall[-1] - wall[0]).sign(), wall[-1] + (wall[-1] - wall[0]).sign()].any(func(end: Vector2i) -> bool:
			return c.is_free(end) or WallKind.is_passable(c.get_kind(end))): # it would end in a doorway
		if tries > 0:
			_split_rooms(c, room, room_min, room_max, door_width, tries - 1)
		return
	for cell in wall:
		c.set_kind(cell, WallKind.INTERIOR)
	var door := WallKind.CURTAIN if c.chance(CURTAIN_CHANCE) else WallKind.EMPTY
	var at := c.rng.randi_range(1, maxi(wall.size() - 1 - door_width, 1))
	for k in door_width:
		if at + k < wall.size():
			c.set_kind(wall[at + k], door)
	_split_rooms(c, a, room_min, room_max, door_width)
	_split_rooms(c, b, room_min, room_max, door_width)
