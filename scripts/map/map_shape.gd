class_name MapShape
extends RefCounted
## The outline of a random map: seldom a plain rectangle, mostly one with pieces missing at its
## corners and sides (an L, a T, a U, a Z, steps). What is missing are rectangles on a coarse grid
## (its units), solid like all that lies beyond the map (MapGenerator.outside, WallKind.BORDER);
## the map types fill what is left. The presets keep the shape they were thought out with.

const PLAIN := 0.15 ## How often a map stays a rectangle.
const NEAR := 0.1 ## How far the size may be from the one wanted.
const TRIES := 150
const FEW := 0.35 ## Of a part of the map: with less ground than this it counts as outside.


## The units missing from a map of `size` units, unit -> true, so that about `wanted` are left and no
## part is narrower than `neck` units. `fits` (Callable(missing) -> bool) may refuse one. Empty if none was found.
static func missing(rng: RandomNumberGenerator, size: Vector2i, wanted: int, neck: int, fits := Callable(), near := NEAR) -> Dictionary:
	for attempt in TRIES:
		var gone := {}
		for k in rng.randi_range(1, 4):
			_bite(rng, size, gone)
		var left := size.x * size.y - gone.size()
		if absi(left - wanted) <= maxi(roundi(wanted * near), 1) and _reaches_all_sides(gone, size) and _in_one_piece(gone, size, neck) and (not fits.is_valid() or fits.call(gone)):
			return gone
	return {}


## False if a whole side of the rectangle is missing (it would only be a smaller one).
static func _reaches_all_sides(gone: Dictionary, size: Vector2i) -> bool:
	for side: Rect2i in [Rect2i(0, 0, size.x, 1), Rect2i(0, size.y - 1, size.x, 1), Rect2i(0, 0, 1, size.y), Rect2i(size.x - 1, 0, 1, size.y)]:
		if MapPieces.rect_cells(side).all(func(unit: Vector2i) -> bool: return gone.has(unit)):
			return false
	return true


## Takes a corner, a corner in steps, or a piece out of a side.
static func _bite(rng: RandomNumberGenerator, size: Vector2i, gone: Dictionary) -> void:
	var most := (size / 2).max(Vector2i.ONE)
	var piece := Vector2i(rng.randi_range(1, most.x), rng.randi_range(1, most.y))
	var corner := Vector2i(rng.randi_range(0, 1), rng.randi_range(0, 1))
	var rects: Array[Rect2i] = []
	match rng.randi_range(0, 2):
		0:
			rects.append(Rect2i((size - piece) * corner, piece))
		1:
			var second := Vector2i(maxi(piece.x / 2, 1), mini(piece.y * 2, size.y - 1))
			rects.append(Rect2i((size - piece) * corner, piece))
			rects.append(Rect2i((size - second) * corner, second))
		_:
			var at := (size - piece) * corner
			var axis := rng.randi_range(0, 1)
			at[axis] = rng.randi_range(0, size[axis] - piece[axis])
			rects.append(Rect2i(at, piece))
	for rect in rects:
		for unit in MapPieces.rect_cells(rect):
			gone[unit] = true


## True if what is left hangs together, everywhere at least `neck` units wide.
static func _in_one_piece(gone: Dictionary, size: Vector2i, neck: int) -> bool:
	var covered := {}
	var starts := {} # where a square of `neck` units fits
	for y in size.y - neck + 1:
		for x in size.x - neck + 1:
			var square := MapPieces.rect_cells(Rect2i(x, y, neck, neck))
			if not square.any(func(unit: Vector2i) -> bool: return gone.has(unit)):
				starts[Vector2i(x, y)] = true
				for unit: Vector2i in square:
					covered[unit] = true
	if starts.is_empty() or covered.size() != size.x * size.y - gone.size():
		return false
	var open: Array = [starts.keys()[0]] # (such a square can be pushed from any place to any other)
	var seen := {open[0]: true}
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		for way in MapCanvas.DIRECTIONS:
			if starts.has(at + way) and not seen.has(at + way):
				seen[at + way] = true
				open.append(at + way)
	return seen.size() == starts.size()


## The units of `gone` as rectangles of cells, `unit` cells each.
static func rects(gone: Dictionary, size: Vector2i, unit: int) -> Array[Rect2i]:
	var found: Array[Rect2i] = []
	for y in size.y:
		var x := 0
		while x < size.x:
			var wide := 0
			while gone.has(Vector2i(x + wide, y)):
				wide += 1
			if wide > 0:
				var row := Rect2i(x * unit, y * unit, wide * unit, unit)
				var above := found.find_custom(func(other: Rect2i) -> bool: return other.position.x == row.position.x and other.size.x == row.size.x and other.end.y == row.position.y)
				if above >= 0:
					found[above] = found[above].merge(row)
				else:
					found.append(row)
			x += maxi(wide, 1)
	return found


## Rows of tiles ("t", "." outside) of about `wanted` tiles for the map types that are built tile by tile.
static func rows(rng: RandomNumberGenerator, wanted: int, neck: int) -> Array:
	var size := Vector2i.ZERO
	var gone := {}
	var plain := rng.randf() < PLAIN
	for attempt in 12:
		if gone.is_empty() and not plain:
			size = box(rng, wanted)
			gone = missing(rng, size, wanted, neck)
	if gone.is_empty(): # (a plain one, no larger than it should be)
		size = Vector2i(roundi(sqrt(wanted)), 0)
		size.y = roundi(float(wanted) / size.x)
	var made: Array = []
	for y in size.y:
		var row := ""
		for x in size.x:
			row += "." if gone.has(Vector2i(x, y)) else "t"
		made.append(row)
	return made


## Tiles across and down of a rectangle to cut a map of `wanted` tiles from: a third larger or so.
static func box(rng: RandomNumberGenerator, wanted: int) -> Vector2i:
	var area := wanted * rng.randf_range(1.2, 1.5)
	var across := clampi(roundi(sqrt(area) * rng.randf_range(0.85, 1.2)), 3, 8)
	return Vector2i(across, maxi(roundi(area / across), 3))


## `rows` with places for the big things: "M" (`house` tiles), the shack "S" far from it, "o" an open tile or
## some in the middle, and with `landmark` an "L".
static func dressed(rng: RandomNumberGenerator, plain: Array, house: Vector2i, landmark: bool) -> Array:
	var free: Array[Vector2i] = []
	for y in plain.size():
		for x in (plain[y] as String).length():
			if plain[y][x] == "t":
				free.append(Vector2i(x, y))
	var middle := Vector2.ZERO
	for tile in free:
		middle += Vector2(tile) / free.size()
	var kinds := {}
	var places: Array = free.filter(func(tile: Vector2i) -> bool: return MapPieces.rect_cells(Rect2i(tile, house)).all(func(at: Vector2i) -> bool: return at in free))
	var main: Vector2i = places[rng.randi_range(0, places.size() - 1)]
	for tile in MapPieces.rect_cells(Rect2i(main, house)):
		kinds[tile] = "M"
	var ordinary := func() -> Array: return free.filter(func(tile: Vector2i) -> bool: return not kinds.has(tile))
	var far: Array = ordinary.call()
	far.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(main) > b.distance_squared_to(main))
	kinds[far[rng.randi_range(0, mini(2, far.size() - 1))]] = "S"
	if landmark:
		var some: Array = ordinary.call()
		kinds[some[rng.randi_range(0, some.size() - 1)]] = "L"
	var near: Array = ordinary.call()
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return middle.distance_squared_to(a) < middle.distance_squared_to(b))
	for tile: Vector2i in near.slice(0, free.size() / 7):
		kinds[tile] = "o"
	var made: Array = []
	for y in plain.size():
		var row := ""
		for x in (plain[y] as String).length():
			row += kinds.get(Vector2i(x, y), plain[y][x])
		made.append(row)
	return made


# --- On the map being built (MapGenerator.outside) ---------------------------------------------------------

## The parts of `rect` that belong to the map, as few and large as may be.
static func parts(rect: Rect2i) -> Array[Rect2i]:
	var taken: Array[Rect2i] = []
	for other in MapGenerator.outside:
		if other.intersects(rect):
			taken.append(other.intersection(rect))
	var found: Array[Rect2i] = []
	if taken.is_empty():
		found.append(rect)
		return found
	while true:
		var xs := {rect.position.x: true, rect.end.x: true}
		var ys := {rect.position.y: true, rect.end.y: true}
		for other in taken:
			for x: int in [other.position.x, other.end.x]:
				xs[x] = true
			for y: int in [other.position.y, other.end.y]:
				ys[y] = true
		var best := Rect2i()
		for left: int in xs:
			for top: int in ys:
				for right: int in xs:
					for bottom: int in ys:
						var one := Rect2i(left, top, right - left, bottom - top)
						if right > left and bottom > top and one.get_area() > best.get_area() and not taken.any(func(other: Rect2i) -> bool: return other.intersects(one)):
							best = one
		if not best.has_area():
			return found
		found.append(best)
		taken.append(best)
	return found


## How much of `rect` belongs to the map, 0..1.
static func share(rect: Rect2i) -> float:
	var left := rect.get_area()
	for other in MapGenerator.outside: # (they do not overlap)
		left -= other.intersection(rect).get_area() if other.intersects(rect) else 0
	return float(left) / rect.get_area()


static func is_outside(cell: Vector2i) -> bool:
	return MapGenerator.outside.any(func(rect: Rect2i) -> bool: return rect.has_point(cell))


## The way from `from` to `to` (cells) round the corners of what is outside: the points where it turns, `to` the last.
static func way(from: Vector2, to: Vector2) -> Array[Vector2]:
	const STEP := 10
	var found: Array[Vector2] = []
	if not MapGenerator.outside.is_empty():
		var net := AStarGrid2D.new()
		net.region = Rect2i(0, 0, MapGenerator.width / STEP, MapGenerator.height / STEP)
		net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		net.update()
		for rect in MapGenerator.outside:
			net.fill_solid_region(Rect2i(rect.position / STEP, rect.size / STEP))
		var points := net.get_id_path((Vector2i(from) / STEP).clamp(Vector2i.ZERO, net.region.size - Vector2i.ONE), (Vector2i(to) / STEP).clamp(Vector2i.ZERO, net.region.size - Vector2i.ONE))
		for k in range(1, points.size() - 1):
			if points[k] - points[k - 1] != points[k + 1] - points[k]:
				found.append((Vector2(points[k]) + Vector2(0.5, 0.5)) * STEP)
	found.append(to)
	return found
