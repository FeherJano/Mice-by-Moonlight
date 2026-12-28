class_name EdgeBuilt
extends EdgeWoods
## What people built beyond the edge of a map (EdgeStreet, EdgeFarm), as EdgeWoods is the forest beyond the edge
## of a forest map: here and there a building, right at the edge or further off, fences between them, ways that go
## on into the dark.
##
## All of it is built of faces: four corners (_corner()), each moved out by the
## shader as far as it is high. So a house is a real box: walking past, one sees its one side, then its other.

## Cells from the edge to a fence, and to the walls that stand right at the edge: in one plane, so that a fence
## ends at the corner of a house from wherever one looks, and never slides under it.
const FENCE_AT := 0.45
const LIGHTS := {Vector2i.UP: 1.0, Vector2i.DOWN: 0.72, Vector2i.LEFT: 0.85, Vector2i.RIGHT: 0.78} ## On what faces the map, by the side it is on.

const BEND := 8.0 ## Cells from a corner of the map from which on things lean towards it (see the shader).

enum Way { OPEN, ROAD, PAVED, GATE }

var _built: Array = [] # [cells from the edge, the pictures] of each thing
var _ends: Array = [0.0, 0.0, 1, 1] # of the side being built: where its fences end, and what is there (see _runs())
var _corner_before := false # Whether the stretch being built (_gardens()) begins in a corner of the map, and
var _corner_after := false # ends in one.
var _columns := 1.0 # of the picture, 48 pixels each


func _plant(world: WorldMap, data: PackedByteArray, size: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(MapGenerator.layout_name) + MapGenerator.ground_size.x
	_built = []
	_columns = texture.get_width() / PICTURE.x
	for out: Vector2i in MapCanvas.DIRECTIONS:
		LoadTick.tick()
		for run: Array in _runs(data, size, out):
			_line(world, run[0], run[1], out, run[2], run[3], rng)
	_built.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var all: Array = []
	for thing: Array in _built:
		all.append_array(thing[1])
	return all


## The straight parts of the edge on the side `out`: [first ground cell, cells, room (1: the map ends there, too, and
## what stands beyond meets in a corner; -1: the edge turns away) before it, after it].
static func _runs(data: PackedByteArray, size: Vector2i, out: Vector2i) -> Array:
	var along := Vector2i(absi(out.y), absi(out.x))
	var ground := MapGenerator.ground_size
	var is_ground := func(cell: Vector2i) -> bool:
		var at := cell + Vector2i.ONE * MapEdge.MARGIN
		return Rect2i(Vector2i.ZERO, ground).has_point(cell) and data[at.y * size.x + at.x] == 0
	var runs: Array = []
	for line in (ground.y if along.x == 1 else ground.x):
		var begun := -1
		var long := ground.x if along.x == 1 else ground.y
		for k in long + 1:
			var cell := along * k + Vector2i(along.y, along.x) * line
			var here: bool = is_ground.call(cell) and not is_ground.call(cell + out)
			if here and begun < 0:
				begun = k
			elif not here and begun >= 0:
				var first := along * begun + Vector2i(along.y, along.x) * line
				if k - begun > 1:
					runs.append([first, k - begun, -1 if is_ground.call(first - along + out) else 1, -1 if is_ground.call(cell + out) else 1])
				begun = -1
	return runs


## What is on the ground at a cell of the edge.
func _way_at(world: WorldMap, cell: Vector2i) -> Way:
	return Way.GATE if world.kind_at(cell) == WallKind.GATE else Way.OPEN


## What stands from `from` to `to` where no way goes out; buildings only between `free_from` and `free_to`.
func _gardens(_at: Callable, _out: Vector2i, _from: float, _to: float, _free_from: float, _free_to: float, _rng: RandomNumberGenerator) -> void:
	pass


## A way that goes out there.
func _street(_at: Callable, _out: Vector2i, _from: int, _to: int, _ways: Array[Way]) -> void:
	pass


## Builds up one straight part of the edge.
func _line(world: WorldMap, first: Vector2i, cells: int, out: Vector2i, before: int, after: int, rng: RandomNumberGenerator) -> void:
	var along := Vector2i(absi(out.y), absi(out.x))
	# The line where the ground ends, in pixels: a point on it, k cells on, `off` cells beyond it.
	var origin := Vector2(first) + Vector2(maxi(out.x, 0), maxi(out.y, 0))
	var at := func(k: float, off: float) -> Vector2: return (origin + Vector2(along) * k + Vector2(out) * off) * Rules.CELL_SIZE
	_ends = [-before * FENCE_AT, cells + after * FENCE_AT, before, after]
	var ways: Array[Way] = []
	for k in cells:
		ways.append(_way_at(world, first + along * k))
	var k := 0
	while k < cells:
		var kind := ways[k]
		var end := k
		if kind == Way.OPEN:
			while end < cells and ways[end] == kind:
				end += 1
			# (in a corner the two fences meet; where the edge turns away they stop short)
			_corner_before = k == 0 and before == 1
			_corner_after = end == cells and after == 1
			_gardens(at, out, k - (before * FENCE_AT if k == 0 else 0.0), end + (after * FENCE_AT if end == cells else 0.0),
				k + (6 if k == 0 else 1), end - (6 if end == cells else 1), rng)
		else: # a way, perhaps with a gate in it
			while end < cells and ways[end] != Way.OPEN:
				end += 1
			_street(at, out, k, end, ways)
		k = end


## A strip of ground that goes on into the dark, from `near` cells off the edge.
func _ground(at: Callable, out: Vector2i, from: float, to: float, piece: int, near := 0.0) -> void:
	var faces: Array = []
	var k := from
	while k < to - 0.01:
		var end := minf(floorf(k + 1.001), to)
		faces.append_array(_ground_strip(at, out, k, end, piece + fposmod(k, 3.0) / 3.0, near))
		k = end
	_built.append([100.0, faces])


func _ground_strip(at: Callable, out: Vector2i, k: float, end: float, column: float, near := 0.0) -> Array:
	var faces: Array = []
	for part in 2: # (a picture is six cells long)
		faces.append(_face(at, out, [k, end], [near + part * 4.5, near + part * 4.5 + 4.5], [0.0, 0.0], [column, column + (end - k) / 3.0], [0.0, 0.75], 0.9))
	return faces


## An upright thing along the edge, `off` cells from it: a fence, a road block.
func _stand(at: Callable, out: Vector2i, from: float, to: float, off: float, piece: int, tiled := true) -> void:
	var faces: Array = []
	var k := from
	while k < to - 0.01:
		var end := minf(floorf(k + 1.001), to) if tiled else minf(k + (to - from) / 3.0, to)
		var u := fposmod(k, 3.0) / 3.0 if tiled else (k - from) / (to - from)
		var wide := (end - k) / (3.0 if tiled else to - from)
		faces.append(_face(at, out, [k, end], [off, off], [0.0, 1.0], [piece + u, piece + minf(u + wide, 1.0)], [0.0, 1.0], LIGHTS[out]))
		k = end
	_built.append([off, faces])


## One face: along the edge from k[0] to k[1], from off[0] cells beyond it at the height high[0] to off[1] at
## high[1]; `columns` (left, right) and `rows` (below, above) say which part of the picture is on it.
func _face(at: Callable, out: Vector2i, k: Array, off: Array, high: Array, columns: Array, rows: Array, light: float) -> Array:
	var left: float = (columns[0] + 0.004) / _columns
	var right: float = (columns[1] - 0.004) / _columns
	var low: float = rows[0] + 0.004
	var top: float = rows[1] - 0.004
	return [[_corner(at, k[0], off[0], high[0]), _corner(at, k[1], off[0], high[0]), _corner(at, k[1], off[1], high[1]), _corner(at, k[0], off[1], high[1])],
		[Vector2(left, low), Vector2(right, low), Vector2(right, top), Vector2(left, top)], out, light]


## A building from `from` on, `off` cells from the edge: its walls, then its roof. `kind`: {front, side, roof: where
## they begin in the picture, wide, deep: cells, eaves, ridge: how high}. With its `gable` to the map, or its eaves.
func _house(at: Callable, out: Vector2i, from: float, off: float, kind: Dictionary, gable: bool) -> void:
	var wide: int = kind["wide"]
	var deep: int = kind["deep"]
	var eaves: float = kind["eaves"]
	var ridge: float = kind["ridge"]
	var faces: Array = []
	var light: float = LIGHTS[out]
	var to := from + wide
	var back := off + deep
	var middle := from + wide / 2.0
	var face: int = kind["front"]
	var side: int = kind["side"]
	var roof: int = kind["roof"]
	for wall: Array in [[from, 0.62], [to, 0.5]]: # the two narrow sides
		for n in deep:
			faces.append(_side_face(at, out, wall[0], off + n, off + n + 1, 0.0, eaves, eaves, side + n / 3.0, wall[1] * light))
			if not gable: # the roof's end
				var up := func(k: float) -> float: return lerpf(eaves, ridge, 1.0 - absf(k - deep / 2.0) / (deep / 2.0))
				faces.append(_side_face(at, out, wall[0], off + n, off + n + 1, eaves, up.call(n), up.call(n + 1), side + n / 3.0, wall[1] * light))
	for n in wide:
		faces.append(_face(at, out, [from + n, from + n + 1], [off, off], [0.0, eaves], [face + n / 3.0, face + (n + 1) / 3.0], [0.0, eaves], light))
	if gable:
		for n in wide: # the triangle over it
			var tops: Array = [n, n + 1].map(func(k: int) -> float: return lerpf(eaves, ridge, 1.0 - absf(k - wide / 2.0) / (wide / 2.0)))
			var one := _face(at, out, [from + n, from + n + 1], [off, off], [eaves, ridge], [face + n / 3.0, face + (n + 1) / 3.0], [eaves, ridge], light)
			for corner: int in [2, 3]:
				one[0][corner].z = tops[1 if corner == 2 else 0]
				one[1][corner].y = tops[1 if corner == 2 else 0]
			faces.append(one)
		for slope: Array in [[from - 0.35, middle, 0.8], [to + 0.35, middle, 0.62]]:
			for n in deep:
				for part in 2: # (in two, so that it bends as the walls do)
					var a := lerpf(slope[0], slope[1], part / 2.0)
					var b := lerpf(slope[0], slope[1], (part + 1) / 2.0)
					var low := lerpf(eaves - 0.03, ridge, part / 2.0)
					var high := lerpf(eaves - 0.03, ridge, (part + 1) / 2.0)
					var near := off + n - (0.35 if n == 0 else 0.0)
					var u := roof + n % 3 / 3.0
					faces.append([[_corner(at, a, near, low), _corner(at, a, off + n + 1, low), _corner(at, b, off + n + 1, high), _corner(at, b, near, high)],
						_part(u, u + 1 / 3.0, part * 0.4, part * 0.4 + 0.4), out, slope[2] * light])
	else:
		for n in range(-1, wide + 1):
			var a := maxf(from + n, from - 0.35)
			var b := minf(from + n + 1, to + 0.35)
			var u := roof + posmod(n, 3) / 3.0
			faces.append(_face(at, out, [a, b], [back + 0.3, off + deep / 2.0], [eaves, ridge], [u, u + (b - a) / 3.0], [0.0, 0.7], 0.4 * light))
			faces.append(_face(at, out, [a, b], [off - 0.35, off + deep / 2.0], [eaves - 0.03, ridge], [u, u + (b - a) / 3.0], [0.0, 0.7], 0.85 * light))
	_built.append([off, faces])


## A corner of a face: [x, y, height, how near the corner of the map is (1: there; negative: it lies back along the edge)].
func _corner(at: Callable, k: float, off: float, high: float) -> Vector4:
	var foot: Vector2 = at.call(k, off)
	var before := clampf(1.0 - (k - _ends[0]) / BEND, 0.0, 1.0)
	var after := clampf(1.0 - (_ends[1] - k) / BEND, 0.0, 1.0)
	return Vector4(foot.x, foot.y, high, -before * _ends[2] if before > after else after * _ends[3])


func _part(left: float, right: float, low: float, top: float) -> Array:
	left = (left + 0.004) / _columns
	right = (right - 0.004) / _columns
	return [Vector2(left, low + 0.004), Vector2(right, low + 0.004), Vector2(right, top - 0.004), Vector2(left, top - 0.004)]


## A piece of a narrow side, `k` cells along the edge, from off_a to off_b beyond it.
func _side_face(at: Callable, out: Vector2i, k: float, off_a: float, off_b: float, low: float, high_a: float, high_b: float, column: float, light: float) -> Array:
	var place := _part(column, column + 1 / 3.0, low, 1.0)
	place[2].y = high_b
	place[3].y = high_a
	return [[_corner(at, k, off_a, low), _corner(at, k, off_b, low), _corner(at, k, off_b, high_b), _corner(at, k, off_a, high_a)], place, out, light]


## Adds a tree of a garden or a pasture to `row`.
static func _tree(row: Array, foot: Vector2, out: Vector2i, rng: RandomNumberGenerator) -> void:
	var kind: int = [Kind.BIRCH, Kind.OAK, Kind.PINE_THIN][rng.randi_range(0, 2)]
	var size := rng.randf_range(0.65, 0.95)
	var light := rng.randf()
	row.append([foot, kind, out, size, light, rng.randf() < 0.5, size, false])
	_pile(row, "tuft", foot, out, size, light, rng)
	_pile(row, "leaves", foot, out, size, light, rng)
