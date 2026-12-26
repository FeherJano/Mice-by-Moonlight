class_name MapTheme
extends RefCounted
## Base class of the map types (suburb, later hospital, prison, lab, forest,
## farmland ...). The layout preset (MapLayouts) decides the shape of the map and
## where the slots are; a map type decides what goes into each slot. Register new
## map types in MapGenerator.THEME_SCRIPTS.

## The hills (MapHill): map scenes with something on top each, for every map type.
const HILL_SCENES := "res://maps/hills/"
const HILLS := ["generator", "hook", "chest", "two_ways_hook", "two_ways_generator"]


## The layout preset being built (MapLayouts.LAYOUTS entry).
var layout: Dictionary = {}


## Paints the whole map onto `canvas` for `preset`. MapCanvas.finish() runs afterwards.
func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	var tiles := MapLayouts.tiles_by_kind(layout)
	for tile: Vector2i in tiles.get(".", []):
		canvas.fill(MapLayouts.tile_rect(tile), WallKind.BORDER)
	for wall: Array in layout.get("walls", []):
		build_divider(canvas, wall[0] * MapLayouts.TILE_SIZE, wall[1] * MapLayouts.TILE_SIZE)
	if tiles.has("M"):
		build_main_building(canvas, MapLayouts.region_rect(tiles["M"]))
	for tile: Vector2i in tiles.get("S", []):
		build_shack(canvas, MapLayouts.tile_rect(tile))
	for tile: Vector2i in tiles.get("L", []):
		build_landmark(canvas, MapLayouts.tile_rect(tile))
	for tile: Vector2i in tiles.get("t", []):
		build_tile(canvas, MapLayouts.tile_rect(tile))
	for tile: Vector2i in tiles.get("o", []):
		build_open_tile(canvas, MapLayouts.tile_rect(tile))
	place_objectives(canvas, tiles)
	ensure_basement(canvas, tiles)


## Every map has a basement: if no building took it, stairs down in the open.
func ensure_basement(canvas: MapCanvas, tiles: Dictionary) -> void:
	if not canvas.has_basement():
		for kind: String in ["S", "t", "o", "L", "j", "l", "r", "f"]:
			var stairs := {}
			for tile: Vector2i in tiles.get(kind, []):
				stairs = canvas.place_straight_stairs(MapLayouts.tile_rect(tile).grow(-5))
				if not stairs.is_empty():
					var footprint := MapCanvas.basement_footprint(stairs)
					canvas.request_level("basement", footprint, stairs, footprint)
					break
			if not stairs.is_empty():
				break


## The main building, filling (most of) `area`.
func build_main_building(_canvas: MapCanvas, _area: Rect2i) -> void:
	pass


## The shack, somewhere in its tile.
func build_shack(_canvas: MapCanvas, _area: Rect2i) -> void:
	pass


## A landmark typical of the map type.
func build_landmark(_canvas: MapCanvas, _area: Rect2i) -> void:
	pass


## An ordinary tile: one structure from the map type's pool, plus light filler.
func build_tile(_canvas: MapCanvas, _area: Rect2i) -> void:
	pass


## An open middle tile: light filler only.
func build_open_tile(_canvas: MapCanvas, _area: Rect2i) -> void:
	pass


## A long dividing wall from `from` to `to` (cells, on tile edges).
func build_divider(_canvas: MapCanvas, _from: Vector2i, _to: Vector2i) -> void:
	pass


## Generators, hooks and exit gates, spread over the map. Shared by all map types;
## override to place them differently.
func place_objectives(c: MapCanvas, tiles: Dictionary) -> void:
	if c.markers.has("%"):
		_place_marked_objectives(c, tiles)
		return
	var spots: Array[Vector2i] = []
	for key in ["t", "o", "L", "S"]:
		for tile: Vector2i in tiles.get(key, []):
			spots.append(tile)
	c.shuffle(spots)
	var placed := _count(c, WallKind.GENERATOR) / 4 # a building plan may hold one already
	for tile in _spread(spots, spots.size()):
		if placed >= Rules.GENERATOR_COUNT:
			break
		if _holds(c, MapLayouts.tile_rect(tile), WallKind.GENERATOR): # (on a hill)
			continue
		if _place_generator(c, MapLayouts.tile_rect(tile).grow(-4)):
			placed += 1
	c.shuffle(spots)
	var hooks := 0
	for tile in _spread(spots, spots.size()):
		if hooks >= maxi(4, spots.size() / 2):
			break
		# Most hooks stand against a wall (one side); some stand free (two sides).
		var area := MapLayouts.tile_rect(tile).grow(-4)
		if c.chance(0.7) and against_wall(c, area, WallKind.HOOK):
			hooks += 1
		elif c.place_rect(Vector2i.ONE, area, WallKind.HOOK, 2).has_area():
			hooks += 1
	_place_gates(c, tiles)
	c.shuffle(spots)
	_place_chests(c, spots)
	c.shuffle(spots)
	for tile in spots:
		if c.place_rect(Vector2i.ONE, MapLayouts.tile_rect(tile).grow(-6), WallKind.HATCH, 2).has_area():
			break


## Puts one `kind` with its back to a wall somewhere in `area`; false if it finds no
## room.
func against_wall(c: MapCanvas, area: Rect2i, kind: int) -> bool:
	return c.place_against_wall(area, kind) > 0


## What the host chose for a random map (MatchSetup), or `otherwise`.
func option(key: String, otherwise: int) -> int:
	return layout.get("options", {}).get(key, otherwise)


## The chests (up to Rules.CHEST_COUNT on the map, if the host did not choose), spread over `spots` (tiles):
## always against a wall, their lock toward the open side; only where no tile has
## a wall spot left, in the open.
func _place_chests(c: MapCanvas, spots: Array[Vector2i]) -> void:
	var chests := _count(c, WallKind.CHEST)
	for by_wall in [true, false]:
		for tile in _spread(spots, spots.size()):
			if chests >= option("chests", Rules.CHEST_COUNT):
				return
			var area := MapLayouts.tile_rect(tile).grow(-4)
			if by_wall and against_wall(c, area, WallKind.CHEST):
				chests += 1
			elif not by_wall and c.place_rect(Vector2i.ONE, area, WallKind.CHEST, 2).has_area():
				chests += 1


## A fixed preset: generators and hooks only where the stamps mark a place for
## them ('%' 2 x 2, '^'), picked at random but spread evenly over the map; chests,
## the gates and the hatch as usual.
func _place_marked_objectives(c: MapCanvas, tiles: Dictionary) -> void:
	var marked := {}
	for cell: Vector2i in c.markers.get("%", []):
		marked[cell] = true
	var places: Array = []
	for cell: Vector2i in marked:
		if not marked.has(cell + Vector2i.LEFT) and not marked.has(cell + Vector2i.UP):
			# A block's top left cell. (A bush that stands freely may reach into it, the way the tile is turned.)
			if c.free_marks.has(cell) or c.is_empty(Rect2i(cell, Vector2i(2, 2))):
				places.append(cell)
	var free := places.filter(func(cell: Vector2i) -> bool: # (not beside one a scene brought)
		return not _holds(c, Rect2i(cell, Vector2i(2, 2)).grow(20), WallKind.GENERATOR))
	if free.size() >= Rules.GENERATOR_COUNT:
		places = free
	var wanted := Rules.GENERATOR_COUNT - _count(c, WallKind.GENERATOR) / 4
	for cell: Vector2i in _spread_points(c, places, wanted):
		if c.free_marks.has(cell):
			MapGenerator.add_free_piece(c, WallKind.GENERATOR, c.free_marks[cell][0], c.free_marks[cell][1])
		else:
			c.fill(Rect2i(cell, Vector2i(2, 2)), WallKind.GENERATOR)
	var hooks: Array = c.markers.get("^", [])
	for cell: Vector2i in _spread_points(c, hooks, maxi(6, hooks.size() * 2 / 3)):
		if c.free_marks.has(cell):
			MapGenerator.add_free_piece(c, WallKind.HOOK, c.free_marks[cell][0], c.free_marks[cell][1])
		else:
			c.set_kind(cell, WallKind.HOOK)
	_place_gates(c, tiles)
	var spots: Array[Vector2i] = []
	for key in ["t", "o", "L", "S", "j", "l", "r", "h", "f"]:
		for tile: Vector2i in tiles.get(key, []):
			spots.append(tile)
	c.shuffle(spots)
	_place_chests(c, spots)
	c.shuffle(spots)
	for tile in spots:
		if c.place_rect(Vector2i.ONE, MapLayouts.tile_rect(tile).grow(-6), WallKind.HATCH, 2).has_area():
			break


## `count` of `cells`, spread out: the first at random, then each time one of the
## three farthest from those already picked.
static func _spread_points(c: MapCanvas, cells: Array, count: int) -> Array:
	var left := cells.duplicate()
	var picked: Array = []
	if left.is_empty():
		return picked
	picked.append(left.pop_at(c.rng.randi_range(0, left.size() - 1)))
	while picked.size() < count and not left.is_empty():
		var scored: Array = []
		for i in left.size():
			var nearest := INF
			for other: Vector2i in picked:
				nearest = minf(nearest, Vector2(left[i]).distance_to(Vector2(other)))
			scored.append([nearest, i])
		scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var choice: int = scored[c.rng.randi_range(0, mini(2, scored.size() - 1))][1]
		picked.append(left.pop_at(choice))
	return picked


## How many sides a generator may be repaired from, and how often: out in the
## open (4), against a wall (3), in a corner (2), in a nook (1).
const GENERATOR_SIDES := {4: 0.4, 3: 0.35, 2: 0.2, 1: 0.05}


## Puts a generator (2 x 2) somewhere in `area` with the number of open sides
## picked from GENERATOR_SIDES (or the closest it finds); false if none fits.
func _place_generator(c: MapCanvas, area: Rect2i) -> bool:
	var wanted: int = c.pick_weighted(GENERATOR_SIDES)
	var best := Rect2i()
	var best_gap := 99
	# Every spot of the area, from a random place on (walls are where they are:
	# a corner or a nook has to be found, not hit by chance).
	var count := (area.size.x - 1) * (area.size.y - 1)
	var start := c.rng.randi_range(0, maxi(count - 1, 0))
	for k in count:
		var n := (start + k * 7919) % count # a scattered order
		var spot := Rect2i(area.position + Vector2i(n % (area.size.x - 1), n / (area.size.x - 1)), Vector2i(2, 2))
		if not c.is_empty(spot) or c.beside_thing(spot) or MapPieces.rect_cells(spot.grow(1)).any(
				func(cell: Vector2i) -> bool: return c.touched.has(cell)):
			continue
		if MapGenerator.building != "" and _by_an_edge(c, spot):
			continue
		var open := open_sides_of(c, spot)
		if open == 0 or absi(open - wanted) >= best_gap:
			continue
		var middle := Vector2(spot.get_center()) * Rules.CELL_SIZE
		if TightGaps.squeezes(MapWalls.body_of(middle, 0.0, MapPieces.HALF[WallKind.GENERATOR])):
			continue
		best_gap = absi(open - wanted)
		best = spot
		if best_gap == 0:
			break
	if not best.has_area():
		return false
	c.fill(best, WallKind.GENERATOR)
	return true


## True if the end or the corner of a wall is diagonally beside `rect`: thin walls leave a slit there.
static func _by_an_edge(c: MapCanvas, rect: Rect2i) -> bool:
	for way in MapCanvas.DIAGONALS:
		var corner := Vector2i(rect.position.x - 1 if way.x < 0 else rect.end.x, rect.position.y - 1 if way.y < 0 else rect.end.y)
		if not c.is_free(corner) and c.is_free(corner - Vector2i(way.x, 0)) and c.is_free(corner - Vector2i(0, way.y)):
			return true
	return false


## Open sides (all cells along the side free, and the row beyond it, room to stand);
## 0 where a side only looks free, as something lying at an angle reaches into it.
static func open_sides_of(c: MapCanvas, rect: Rect2i) -> int:
	var count := 0
	for side in MapCanvas.DIRECTIONS:
		var ok := true
		for k in 2:
			for step in [1, 2]:
				var cell := Vector2i(rect.position.x + k, rect.position.y - step if side == Vector2i.UP else rect.end.y - 1 + step) \
					if side.y != 0 else Vector2i(rect.position.x - step if side == Vector2i.LEFT else rect.end.x - 1 + step, rect.position.y + k)
				if not c.is_free(cell):
					ok = false
				elif step == 1 and c.touched.has(cell):
					return 0 # (it would count as a side to use, but there is no room to stand)
		if ok:
			count += 1
	return count


static func _holds(c: MapCanvas, area: Rect2i, kind: int) -> bool:
	return MapPieces.rect_cells(area).any(func(cell: Vector2i) -> bool: return c.get_kind(cell) == kind)


static func _count(c: MapCanvas, kind: int) -> int:
	var count := 0
	for value in c.grid:
		if value & WallKind.KIND_MASK == kind:
			count += 1
	return count


## `tiles` reordered so each next one is as far as possible from those before it.
func _spread(tiles: Array[Vector2i], count: int) -> Array[Vector2i]:
	var left := tiles.duplicate()
	var picked: Array[Vector2i] = []
	while picked.size() < count and not left.is_empty():
		var best := 0
		var best_distance := -1.0
		for i in left.size():
			var nearest := INF
			for other in picked:
				nearest = minf(nearest, Vector2(left[i]).distance_to(Vector2(other)))
			if nearest > best_distance:
				best_distance = nearest
				best = i
		picked.append(left.pop_at(best))
	return picked


## Two exit gates on the edge of the map, far apart. A gate is a row of GATE cells
## along the edge with open ground in front, and a switch next to it.
func _place_gates(c: MapCanvas, tiles: Dictionary) -> void:
	# The map's edge always runs along tile edges: only those need checking.
	var playable := {}
	for key: String in tiles:
		if key != ".":
			for tile: Vector2i in tiles[key]:
				playable[tile] = true
	var options: Array = [] # [first cell, along, outward]
	for tile: Vector2i in playable:
		var rect := MapLayouts.tile_rect(tile)
		for outward in MapCanvas.DIRECTIONS:
			if playable.has(tile + outward):
				continue
			var along := Vector2i(-outward.y, outward.x)
			for k in MapLayouts.TILE_SIZE:
				var cell := _edge_cell(rect, outward, k)
				if _gate_fits(c, cell, along, outward):
					options.append([cell, along, outward])
	if options.is_empty():
		return
	var first: Array = c.pick(options)
	var second: Array = first
	for option: Array in options:
		if Vector2(option[0]).distance_to(Vector2(first[0])) > Vector2(second[0]).distance_to(Vector2(first[0])):
			second = option
	for gate: Array in [first, second]:
		for k in Rules.GATE_WIDTH:
			c.set_kind(gate[0] + gate[1] * k, WallKind.GATE)
		c.set_kind(gate[0] - gate[1], WallKind.GATE_SWITCH) # on the edge, next to the gate


## The `k`-th cell of `rect`'s edge on side `outward`.
static func _edge_cell(rect: Rect2i, outward: Vector2i, k: int) -> Vector2i:
	var last := rect.end - Vector2i.ONE
	if outward == Vector2i.UP:
		return Vector2i(rect.position.x + k, rect.position.y)
	if outward == Vector2i.DOWN:
		return Vector2i(rect.position.x + k, last.y)
	if outward == Vector2i.LEFT:
		return Vector2i(rect.position.x, rect.position.y + k)
	return Vector2i(last.x, rect.position.y + k)


## A gate fits where GATE_WIDTH + 2 cells along the map edge are free (the gate and
## its switch at one end), with free ground 4 cells deep in front and the outside
## (or solid void) behind.
func _gate_fits(c: MapCanvas, start: Vector2i, along: Vector2i, outward: Vector2i) -> bool:
	for k in range(-1, Rules.GATE_WIDTH + 1):
		var cell := start + along * k
		if c.get_kind(cell + outward) != WallKind.BORDER:
			return false
		for depth in 4:
			if not c.is_free(cell - outward * depth):
				return false
	return true


## Builds one extra level in `area` (see MapCanvas.request_level()); `offset`
## moves a ground cell to the same spot on it. The basement always has the same
## layout; other floors are up to the map type (build_floor()). Outside the
## building the level is solid, except a fire escape's top and its landing.
func build_level(c: MapCanvas, request: Dictionary, area: Rect2i, offset: Vector2i) -> void:
	var shape: Dictionary = request["stairs"]
	if request["kind"] == "basement":
		c.fill(area, WallKind.EMPTY)
		c.outline(area, WallKind.BRICK)
		c.draw_stairs(shape, offset, true)
		_build_basement(c, area)
		return
	# Around a building's upper floor is open air (the ground shows below);
	# around a cellar, earth.
	c.fill(area, WallKind.AIR if request["kind"] == "upper" else WallKind.BORDER)
	var building := Rect2i(request["building"].position + offset, request["building"].size)
	c.fill(building, WallKind.EMPTY)
	if request["plan"] is MapScene: # made in the editor: its own walls (and openings) and indoor floor
		c.stamp_scene(request["plan"], building.position)
		c.draw_stairs(shape, offset, true)
		return
	c.outline(building, WallKind.BRICK)
	if not request["plan"].is_empty(): # drawn by hand, room for the stairs included
		c.stamp(request["plan"], building.position)
		if request["kind"] == "upper":
			c.mark_indoor(building.grow(-1))
		c.draw_stairs(shape, offset, true)
		return
	build_floor(c, building, request["kind"])
	# Room around the stairs (rooms and furniture give way), and behind a fire
	# escape's door.
	var bounds := MapCanvas._bounds(shape["rails"])
	var room := Rect2i(bounds.position + offset, bounds.size).grow(1)
	if not shape.has("deck"):
		var before := MapCanvas._bounds(MapCanvas.landing(shape, true))
		room = room.merge(Rect2i(before.position + offset, before.size))
	room = room.intersection(building.grow(-1))
	c.fill(room, WallKind.EMPTY)
	for door: Vector2i in shape["door_b"]:
		for direction in MapCanvas.DIRECTIONS:
			if building.grow(-1).has_point(door + offset + direction):
				c.fill(Rect2i(door + offset + direction - Vector2i.ONE, Vector2i(3, 3)).intersection(building.grow(-1)),
					WallKind.EMPTY)
	c.draw_stairs(shape, offset, true)
	for cell in MapPieces.rect_cells(room.grow(1)): # a chest whose wall gave way goes too
		if c.get_kind(cell) == WallKind.CHEST and not MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool:
				return MapGenerator.is_wallish(c.grid, cell + way)):
			c.set_kind(cell, WallKind.EMPTY)


## The basement, always the same: a four-sided hook in the middle, two lockers
## against each long wall, a chest against the far end's wall (the stairs from the shack come
## down in one corner).
func _build_basement(c: MapCanvas, area: Rect2i) -> void:
	var middle := area.position + area.size / 2
	_put_near(c, middle, WallKind.HOOK_QUAD, area, true)
	for x in [middle.x - 4, middle.x + 3]:
		_put_near(c, Vector2i(x, area.position.y + 1), WallKind.LOCKER, area, false, Vector2i.UP)
		_put_near(c, Vector2i(x, area.end.y - 2), WallKind.LOCKER, area, false, Vector2i.DOWN)
	var chest := Vector2i(area.end.x - 2, middle.y) # against a side wall, the one without the stairs
	if not c.is_free(chest) or c.kept_clear.has(chest):
		chest.x = area.position.x + 1
	_put_near(c, chest, WallKind.CHEST, area)


## Puts `kind` at `cell`, or the nearest free cell along the same row if the
## stairs are there; `open_around`: only where all four sides are free too (a hook
## used from every side); `back`: a locker's wall, only where its other half and the
## room before both fit too (as MapGenerator.pair_lockers() needs them).
func _put_near(c: MapCanvas, cell: Vector2i, kind: int, area: Rect2i, open_around := false, back := Vector2i.ZERO) -> void:
	for shift in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6]:
		var at: Vector2i = cell + Vector2i(shift, 0)
		if not area.grow(-1).has_point(at) or not c.is_free(at) or c.kept_clear.has(at):
			continue
		if open_around and (MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS).any(func(direction: Vector2i) -> bool: return not c.is_free(at + direction)):
			continue
		if back != Vector2i.ZERO and [0, 1, 2].any(func(depth: int) -> bool:
				return c.kept_clear.has(at + Vector2i(-back.y, back.x)) or not c.is_free(at - back * depth) or not c.is_free(at + Vector2i(-back.y, back.x) - back * depth)):
			continue
		if back != Vector2i.ZERO and [-1, 2].any(func(aside: int) -> bool: # (nor squeezing the way past it)
				return c.is_free(at + Vector2i(aside * -back.y, 0)) and not c.is_free(at + Vector2i(aside * -back.y, 0) - back) \
					or c.is_free(at + Vector2i(aside * -back.y, 0) - back) and not c.is_free(at + Vector2i(aside * -back.y, 0) - back * 2)):
			continue
		c.set_kind(at, kind)
		return


## The rooms of an upper floor or a cellar in `area` (outer walls are drawn).
func build_floor(_canvas: MapCanvas, _area: Rect2i, _kind: String) -> void:
	pass


## Solid kind used to fill pockets that can't be reached.
func filler_kind() -> int:
	return WallKind.SHED
