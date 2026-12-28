class_name MapWalls
extends RefCounted
## Walls as lines, not tied to the cell grid. A wall is a segment: a
## centre line from `a` to `b` in pixels, any angle, the thickness of its kind, square
## ends reaching half the thickness past its end points. Segments join exactly where
## they meet (their ends overlap, and a thin wall's end reaches on to what it runs
## into: _reach()), so corners, T-joins and the ends of a railing at a wall close
## without gaps. A wall is drawn as one strip with its pattern
## running along it, outlined only on the outside of all the walls together, and
## it collides and hides as that strip (see WorldMap).
##
## The map builders paint walls into the grid; from_grid() turns each
## straight or diagonal run of cells into one segment. Free walls (any angle, see
## MapGenerator.free_walls) are added as they are; the cells they
## cross are painted into the grid only for path finding and the line of sight
## data. The grid keeps which cells a wall stands on.
##
## A segment is a Dictionary: kind (WallKind), a, b (Vector2, pixels), dir
## (unit Vector2 from a to b, or the wall's way for a one cell wall), thickness
## (pixels), cells (Array[Vector2i]: the cells it stands on), and, where it meets
## another wall at an angle, `cuts`: Array of [point, normal, at b (bool)]: its end is
## cut there, so that the two fit together like a mitred frame (join()).

## Terrain with a free outline (a rock, a pond, bushes: MapGenerator.add_free_area())
## goes the same way, as a segment with an `outline` (a simple polygon in pixels)
## and its `convex` parts instead of a line. Rocks, ponds and bushes are built of
## small square blocks filling the outline they were given (`blocks`, see MapBlocks).

## The kinds drawn and built as lines (the rest are tiles: rocks, water, bushes ...).
const KINDS := [WallKind.BRICK, WallKind.INTERIOR, WallKind.LOG_WALL, WallKind.WOOD_FENCE, WallKind.PICKET_FENCE,
	WallKind.HEDGE, WallKind.TALL_HEDGE, WallKind.CURTAIN, WallKind.GLASS, WallKind.RAILING,
	WallKind.WHEAT, WallKind.LAUNDRY]
const OUTLINE := Color8(12, 10, 14)
## A wall's end closer than this (pixels) to what it runs into reaches on to it: a
## mouse (Rules.PLAYER_RADIUS) does not fit through.
const CLOSED := 14.0
const _BUCKET := 128.0


## The segments of the walls of the grid `world` is built from, and the free walls.
## Thinner ones come first, so that the thicker are drawn over their ends. `bodies`:
## the outlines of the things on the map.
static func from_grid(world: WorldMap, bodies: Array = []) -> Array:
	var segments: Array = []
	var free: Dictionary = MapGenerator.free_wall_cells
	# The cells of each kind, straight and diagonal, in reading order.
	var cells_of := {}
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := world.kind_at(cell)
			if kind in KINDS and not free.has(cell):
				if not cells_of.has(kind):
					cells_of[kind] = [{}, {}]
				cells_of[kind][1 if world.is_diagonal(cell) else 0][cell] = true
	for kind: int in KINDS:
		if not cells_of.has(kind):
			continue
		var covered := {} # cells in a run of two or more
		for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(1, -1)]:
			var cells: Dictionary = cells_of[kind][1 if along.x != 0 and along.y != 0 else 0]
			for cell: Vector2i in cells:
				if cells.has(cell - along) or not cells.has(cell + along):
					continue # not the first cell of a run this way
				var run: Array[Vector2i] = [cell]
				while cells.has(run[-1] + along):
					run.append(run[-1] + along)
				segments.append(_run_segment(world, kind, run, Vector2(along).normalized()))
				for c in run:
					covered[c] = true
		# A cell in no run: a wall one cell long.
		for diagonal in [0, 1]:
			for cell: Vector2i in cells_of[kind][diagonal]:
				if not covered.has(cell):
					segments.append(_run_segment(world, kind, [cell], _way_of(world, cell, diagonal == 1)))
		# A wall running across the line of a window or a fence gap beside it: a stub closes the slit between them.
		for cell: Vector2i in cells_of[kind][0]:
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if not covered.has(cell) or cells_of[kind][0].has(cell - along) or cells_of[kind][0].has(cell + along):
					continue
				if [cell - along, cell + along].any(func(next: Vector2i) -> bool:
						return MapGenerator.is_inside(next) and WallKind.is_vault(world.kind_at(next)) and not free.has(next) \
							and not world.is_diagonal(next) and world.vault_axis(next).abs() == Vector2i(along.y, along.x)):
					segments.append(_run_segment(world, kind, [cell], Vector2(along)))
	for wall: Dictionary in MapGenerator.free_walls:
		segments.append(wall.duplicate())
	join(segments, bodies)
	var order := range(segments.size())
	order.sort_custom(func(i: int, j: int) -> bool:
		var one: float = segments[i].get("thickness", 99.0)
		var other: float = segments[j].get("thickness", 99.0)
		return one < other or one == other and i < j)
	return order.map(func(i: int) -> Dictionary: return segments[i])


## The way a wall one cell long runs: on from the walls beside it.
static func _way_of(world: WorldMap, cell: Vector2i, diagonal: bool) -> Vector2:
	var ways: Array = [Vector2i(1, 1), Vector2i(1, -1)] if diagonal else [Vector2i.RIGHT, Vector2i.DOWN]
	var met := ways.map(func(way: Vector2i) -> int:
		return int(_runs_into(world, cell + way)) + int(_runs_into(world, cell - way)))
	return Vector2(ways[1] if met[1] > met[0] else ways[0]).normalized()


## Something in `cell` a wall beside it ends at (its end reaches to the cell's edge).
static func _runs_into(world: WorldMap, cell: Vector2i) -> bool:
	var kind := world.kind_at(cell)
	return MapGenerator.is_inside(cell) and (WallKind.blocks_movement(kind) or kind in KINDS or kind == WallKind.PALLET)


## Fits the ends of `segments` together: two walls meeting at an angle are cut along
## the line halfway between them, a wall running into another's side at an angle ends
## on that one's middle, and railings at a corner end where their lines cross. (Walls
## at right angles are only drawn so, see _miter(): their square ends cover each other.)
## Last, the ends that stop just short of a wall or of one of `bodies` (outlines of
## things, pixels) reach on to it.
static func join(segments: Array, bodies: Array = []) -> void:
	var lines := segments.filter(func(segment: Dictionary) -> bool: return not segment.has("outline"))
	var rails := lines.filter(func(segment: Dictionary) -> bool: return segment["kind"] == WallKind.RAILING)
	for rail: Dictionary in rails:
		for other: Dictionary in rails:
			if absf(rail["dir"].dot(other["dir"])) > 0.1:
				continue
			var cross: Variant = Geometry2D.line_intersects_line(rail["a"], rail["dir"], other["a"], other["dir"])
			var along: float = (cross - other["a"]).dot(other["dir"])
			if along < -Rules.CELL_SIZE or along > other["a"].distance_to(other["b"]) + Rules.CELL_SIZE:
				continue
			for end in ["a", "b"]:
				if rail[end].distance_to(cross) < Rules.CELL_SIZE and rail["a" if end == "b" else "b"].distance_to(cross) > 1.0:
					rail[end] = cross
	for one: Dictionary in lines:
		if _is_square(one["dir"]):
			continue # (a joint at an angle has a diagonal wall in it)
		for other: Dictionary in lines:
			if is_same(one, other) or WallKind.is_soft(one["kind"]) != WallKind.is_soft(other["kind"]):
				continue
			var reach: float = one["thickness"] + other["thickness"]
			if not Rect2(other["a"], Vector2.ZERO).expand(other["b"]).grow(reach).intersects(
					Rect2(one["a"], Vector2.ZERO).expand(one["b"]).grow(reach)):
				continue
			if absf(one["dir"].dot(other["dir"])) > 0.99 or absf(one["dir"].dot(other["dir"])) < 0.01:
				continue
			_fit(one, other)
	_reach(lines, segments, bodies)
	_miter(lines)


const MITERED := [WallKind.BRICK, WallKind.LOG_WALL, WallKind.INTERIOR]


## Where two walls of a kind meet at a right corner each is drawn up to the line from the corner's
## inside to its outside ("miters": as "cuts", but only for polygon(.., drawn)).
static func _miter(lines: Array) -> void:
	var ends := {} # [kind, place] -> [[segment, end] ...]
	for line: Dictionary in lines:
		if line["kind"] in MITERED and _is_square(line["dir"]) and line["a"].distance_to(line["b"]) > 1.0:
			for end: String in ["a", "b"]:
				ends.get_or_add([line["kind"], Vector2i((line[end] as Vector2).round())], []).append([line, end])
	for met: Array in ends.values():
		if met.size() != 2 or absf(met[0][0]["dir"].dot(met[1][0]["dir"])) > 0.1:
			continue
		var into: Array = met.map(func(entry: Array) -> Vector2: return entry[0]["dir"] * (1.0 if entry[1] == "a" else -1.0))
		for k in 2:
			met[k][0].get_or_add("miters", []).append([met[k][0][met[k][1]], (into[k] - into[1 - k]).normalized(), met[k][1] == "b"])


## The outline of a thing's body, for join().
static func body_of(position: Vector2, rotation: float, half: Vector2) -> PackedVector2Array:
	return Transform2D(rotation, position) * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


## Lengthens each end of `lines` that has something less than CLOSED ahead: into the
## middle of another wall (under it, if that is thicker), up to anything else.
static func _reach(lines: Array, segments: Array, bodies: Array) -> void:
	var things: Array = [] # [outline, how far to go in, the segment]
	for segment: Dictionary in segments:
		if segment.has("blocks"):
			for rect: Rect2 in MapBlocks.rects(segment["blocks"]):
				things.append([body_of(rect.get_center(), 0.0, rect.size / 2.0), 0.0, segment])
		else:
			things.append([polygon(segment), segment.get("thickness", 0.0) / 2.0, segment])
	for body: PackedVector2Array in bodies:
		things.append([body, 0.0, {}])
	var buckets := {}
	for thing: Array in things:
		var bounds := Rect2(thing[0][0], Vector2.ZERO)
		for point: Vector2 in thing[0]:
			bounds = bounds.expand(point)
		for y in range(floori(bounds.position.y / _BUCKET), floori(bounds.end.y / _BUCKET) + 1):
			for x in range(floori(bounds.position.x / _BUCKET), floori(bounds.end.x / _BUCKET) + 1):
				buckets.get_or_add(Vector2i(x, y), []).append([thing, bounds])
	var longer: Array = []
	for line: Dictionary in lines:
		var half: float = line["thickness"] / 2.0
		for end in ["a", "b"]:
			if line.get("cuts", []).any(func(cut: Array) -> bool: return cut[2] == (end == "b")):
				continue
			var out: Vector2 = line["dir"] * (-1.0 if end == "a" else 1.0)
			var face: Vector2 = line[end] + out * half
			var side := out.orthogonal() * (half - 0.5)
			var ahead := PackedVector2Array([face + side, face - side, face - side + out * CLOSED, face + side + out * CLOSED])
			var area := Rect2(ahead[0], Vector2.ZERO).expand(ahead[1]).expand(ahead[2]).expand(ahead[3])
			var found := {}
			for y in range(floori(area.position.y / _BUCKET), floori(area.end.y / _BUCKET) + 1):
				for x in range(floori(area.position.x / _BUCKET), floori(area.end.x / _BUCKET) + 1):
					for entry: Array in buckets.get(Vector2i(x, y), []):
						if entry[1].intersects(area) and not is_same(entry[0][2], line):
							found[entry[0]] = true
			var nearest := INF
			var into := 0.0
			for thing: Array in found:
				for part in Geometry2D.intersect_polygons(ahead, thing[0]):
					for point in part:
						var far := (point - face).dot(out)
						if far < nearest:
							nearest = far
							into = thing[1]
			if nearest > 0.01 and nearest < CLOSED - 0.01:
				longer.append([line, end, out * (nearest + into)])
	for entry: Array in longer:
		entry[0][entry[1]] += entry[2]


static func _is_square(dir: Vector2) -> bool:
	return absf(dir.x) < 0.01 or absf(dir.y) < 0.01


static func _fit(one: Dictionary, other: Dictionary) -> void:
	for end in ["a", "b"]:
		for with in ["a", "b"]:
			if one[end].distance_to(other[with]) < 2.0: # end to end
				var into: Vector2 = one["dir"] * (1.0 if end == "a" else -1.0)
				var into_other: Vector2 = other["dir"] * (1.0 if with == "a" else -1.0)
				var normal := (into - into_other).normalized()
				_cut(one, one[end], normal, end == "b")
				_cut(other, one[end], -normal, with == "b")
				return
	for pair: Array in [[one, other], [other, one]]: # an end in the other's side
		var ending: Dictionary = pair[0]
		var side: Dictionary = pair[1]
		var normal: Vector2 = side["dir"].orthogonal()
		for end in ["a", "b"]:
			var along: float = (ending[end] - side["a"]).dot(side["dir"])
			var off: float = (ending[end] - side["a"]).dot(normal)
			if absf(off) <= side["thickness"] / 2.0 and along > 0.0 and along < side["a"].distance_to(side["b"]):
				var into: Vector2 = ending["dir"] * (1.0 if end == "a" else -1.0)
				_cut(ending, ending[end] - normal * off, normal * signf(normal.dot(into)), end == "b")


static func _cut(segment: Dictionary, at: Vector2, normal: Vector2, at_b: bool) -> void:
	if not segment.has("cuts"):
		segment["cuts"] = []
	segment["cuts"].append([at, normal, at_b])


## One segment through the middles of `run` (cells in a line along `dir`). A
## railing is moved against the steps beside it and, where its line runs into a
## wall, reaches that wall.
static func _run_segment(world: WorldMap, kind: int, run: Array, dir: Vector2) -> Dictionary:
	var size := float(Rules.CELL_SIZE)
	var a := (Vector2(run[0]) + Vector2(0.5, 0.5)) * size
	var b := (Vector2(run[-1]) + Vector2(0.5, 0.5)) * size
	var thickness := WallKind.thickness(kind)
	if kind == WallKind.RAILING:
		var normal := Vector2(-dir.y, dir.x)
		var shift := Vector2.ZERO
		for cell: Vector2i in run:
			shift += world.rail_offset(cell)
		var across := signf(shift.dot(normal)) * (size - thickness) / 2.0
		a += normal * across
		b += normal * across
		var reach := size / 2.0 - thickness / 2.0 # from an end cell's middle to the wall's face
		if world.is_wall_for_rail(run[0] - Vector2i(dir.round())):
			a -= dir * reach
		if world.is_wall_for_rail(run[-1] + Vector2i(dir.round())):
			b += dir * reach
	else: # up to the cell's edge where something stands beyond it
		var step := Vector2i((dir * 1.5).round())
		var reach := size * (0.5 if step.x == 0 or step.y == 0 else 0.7071) - thickness / 2.0
		if _runs_into(world, run[0] - step):
			a -= dir * reach
		if _runs_into(world, run[-1] + step):
			b += dir * reach
		if step.x != 0 and step.y != 0: # a diagonal one begins in the middle of the wall it comes from: join() cuts the two to fit
			for end: Array in [[run[0] - step, true], [run[-1] + step, false]]:
				var next: Vector2i = end[0]
				if not MapGenerator.is_inside(next) or world.kind_at(next) != kind or world.is_diagonal(next) or MapGenerator.free_wall_cells.has(next):
					continue
				if end[1]:
					a = (Vector2(next) + Vector2(0.5, 0.5)) * size
				else:
					b = (Vector2(next) + Vector2(0.5, 0.5)) * size
	return {"kind": kind, "a": a, "b": b, "dir": dir, "thickness": thickness, "cells": run}


## A free wall from `a` to `b` (pixels): its segment, and the cells whose middle it
## covers (its kind is painted there for path finding and the sight data).
static func free_wall(kind: int, a: Vector2, b: Vector2) -> Dictionary:
	var thickness := WallKind.thickness(kind)
	var dir := (b - a).normalized() if a != b else Vector2.RIGHT
	var cells: Array[Vector2i] = []
	var size := float(Rules.CELL_SIZE)
	var wide := maxf(thickness, size) / 2.0
	var near := wide + 0.01 # (a cell right at its edge counts, the same whenever it is worked out)
	var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(wide * 2.0)
	for y in range(floori(bounds.position.y / size), ceili(bounds.end.y / size)):
		for x in range(floori(bounds.position.x / size), ceili(bounds.end.x / size)):
			var cell := Vector2i(x, y)
			var center := (Vector2(cell) + Vector2(0.5, 0.5)) * size
			var t := (center - a).dot(dir)
			var off := absf((center - a).dot(Vector2(-dir.y, dir.x)))
			if MapGenerator.is_inside(cell) and t >= -near and t <= a.distance_to(b) + near and off <= near:
				cells.append(cell)
	return {"kind": kind, "a": a, "b": b, "dir": dir, "thickness": thickness, "cells": cells}


## Terrain inside `outline` (pixels): the cells whose middle it covers get its kind.
static func free_area(kind: int, outline: PackedVector2Array) -> Dictionary:
	var size := float(Rules.CELL_SIZE)
	var given := outline
	var blocks := {}
	if kind in MapBlocks.KINDS:
		blocks = MapBlocks.fill(kind, outline)
		outline = MapBlocks.outline(blocks)
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	var cells: Array[Vector2i] = []
	for y in range(floori(bounds.position.y / size), ceili(bounds.end.y / size)):
		for x in range(floori(bounds.position.x / size), ceili(bounds.end.x / size)):
			var cell := Vector2i(x, y)
			if MapGenerator.is_inside(cell) and Geometry2D.is_point_in_polygon((Vector2(cell) + Vector2(0.5, 0.5)) * size, outline):
				cells.append(cell)
	if not blocks.is_empty():
		return {"kind": kind, "outline": outline, "given": given, "blocks": blocks, "cells": cells}
	return {"kind": kind, "outline": outline, "convex": Geometry2D.decompose_polygon_in_convex(outline), "cells": cells}


## The strip of a segment, grown by `grow` pixels all round; `drawn`: as it is drawn, see _miter().
static func polygon(segment: Dictionary, grow := 0.0, drawn := false) -> PackedVector2Array:
	if segment.has("outline"):
		if grow > 0.0:
			var grown := Geometry2D.offset_polygon(segment["outline"], grow)
			if not grown.is_empty():
				return grown[0]
		return segment["outline"]
	var dir: Vector2 = segment["dir"]
	var normal := Vector2(-dir.y, dir.x)
	var half: float = segment["thickness"] / 2.0 + grow
	var past := [half, half] # how far it reaches past a and b
	for cut: Array in segment.get("cuts", []):
		past[1 if cut[2] else 0] = half * 2.5 # (cut off again below)
	var a: Vector2 = segment["a"] - dir * past[0]
	var b: Vector2 = segment["b"] + dir * past[1]
	var strip := PackedVector2Array([a - normal * half, b - normal * half, b + normal * half, a + normal * half])
	for cut: Array in segment.get("cuts", []):
		strip = clip(strip, cut[0] - cut[1] * grow, cut[1])
	if drawn:
		for cut: Array in segment.get("miters", []):
			strip = clip(strip, cut[0] - cut[1] * grow, cut[1])
	return strip


## The part of the convex `points` on the side of the line through `at` that `normal` points to.
static func clip(points: PackedVector2Array, at: Vector2, normal: Vector2) -> PackedVector2Array:
	var kept := PackedVector2Array()
	for i in points.size():
		var p := points[i]
		var q := points[(i + 1) % points.size()]
		var p_off := (p - at).dot(normal)
		var q_off := (q - at).dot(normal)
		if p_off >= 0.0:
			kept.append(p)
		if p_off * q_off < 0.0:
			kept.append(p.lerp(q, p_off / (p_off - q_off)))
	return kept


## Texture coordinates for `points` on a segment's strip: its pattern runs along
## it (one repeat per cell, or as many cells as the picture is long).
static func uvs(segment: Dictionary, points: PackedVector2Array) -> PackedVector2Array:
	if segment.has("outline"): # terrain: the pattern lies still on the map
		var still := PackedVector2Array()
		if segment["kind"] == WallKind.LOG_PILE: # but logs lie along the pile
			var turned := _along_longest(segment["outline"])
			for point in points:
				still.append(turned * point / Rules.CELL_SIZE)
			return still
		for point in points:
			still.append(point / Rules.CELL_SIZE)
		return still
	var dir: Vector2 = segment["dir"]
	var normal := Vector2(-dir.y, dir.x)
	var half: float = segment["thickness"] / 2.0
	var fill: Texture2D = segment.get("fill")
	var cells := fill.get_width() / Rules.CELL_SIZE if fill and fill.get_height() == Rules.CELL_SIZE else 1
	# (a long pattern begins elsewhere on every wall)
	var start := posmod(floori(segment["a"].x / Rules.CELL_SIZE) * 3 + floori(segment["a"].y / Rules.CELL_SIZE) * 5, cells) * Rules.CELL_SIZE
	var result := PackedVector2Array()
	for point in points:
		var offset: Vector2 = point - segment["a"]
		result.append(Vector2((offset.dot(dir) + half + start) / cells, offset.dot(normal) + half) / Rules.CELL_SIZE)
	return result


## Turns points so that the longest edge of `outline` lies along x, from (0, 0).
static func _along_longest(outline: PackedVector2Array) -> Transform2D:
	var start := Vector2.ZERO
	var longest := Vector2.ZERO
	for i in outline.size():
		var edge := outline[(i + 1) % outline.size()] - outline[i]
		if edge.length() > longest.length():
			longest = edge
			start = outline[i]
	return Transform2D(longest.angle(), start).affine_inverse()


## The part of a segment's strip (or outline) inside `square` (a cell's outline),
## for drawing it above the fog bit by bit: several polygons, or none.
static func part_in(segment: Dictionary, square: PackedVector2Array) -> Array[PackedVector2Array]:
	if not segment.has("outline") and not segment.has("cuts") and not segment.has("miters"):
		var dir: Vector2 = segment["dir"]
		if is_zero_approx(dir.x) or is_zero_approx(dir.y): # straight: a rectangle
			var strip := polygon(segment)
			var rect := Rect2(strip[0], Vector2.ZERO).expand(strip[1]).expand(strip[2]).expand(strip[3]) \
				.intersection(Rect2(square[0], square[2] - square[0]))
			return [PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
				Vector2(rect.position.x, rect.end.y)])] if rect.has_area() else []
	return Geometry2D.intersect_polygons(polygon(segment, 0.0, true), square)


## The collision boxes of a segment (see WorldMap.cell_boxes()): one for a line, a
## polygon [points] per convex part of an outline.
static func boxes(segment: Dictionary) -> Array:
	if segment.has("cuts"):
		return [[polygon(segment)]]
	if not segment.has("outline"):
		return [_box(segment)]
	if segment.has("blocks"):
		return MapBlocks.rects(segment["blocks"]).map(func(rect: Rect2) -> Array:
			return [rect.get_center(), Vector2.RIGHT, rect.size / 2.0])
	return segment["convex"].map(func(part: PackedVector2Array) -> Array: return [part])


## The box of a line: [centre, axis, half size]; one running down is given as a
## box along x, so it merges with its neighbours.
static func _box(segment: Dictionary) -> Array:
	var length: float = segment["a"].distance_to(segment["b"])
	var half: float = segment["thickness"] / 2.0
	var dir: Vector2 = segment["dir"]
	var center: Vector2 = (segment["a"] + segment["b"]) / 2.0
	if is_zero_approx(dir.x):
		return [center, Vector2.RIGHT, Vector2(half, length / 2.0 + half)]
	if is_zero_approx(dir.y):
		return [center, Vector2.RIGHT, Vector2(length / 2.0 + half, half)]
	return [center, dir, Vector2(length / 2.0 + half, half)]
