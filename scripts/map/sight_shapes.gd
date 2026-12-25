class_name SightShapes
extends RefCounted
## What stands on the map and hides things, as its real shapes: walls at any angle,
## pieces, terrain with a free outline, terrain cells, closed gates, dropped
## pallets. Each shape is made of boxes ([centre, axis, half size], or [convex
## polygon]; see WorldMap.cell_boxes()) and has a height. For finding them quickly
## the map is divided into squares (a cell each), and every square lists the shapes
## reaching into it, however little: the squares decide nothing by themselves.

const NONE := 255
## A shape reaching less than this into a square (pixels) is not listed there.
const LEAST := 0.25

var width := 0
var height := 0
## The highest shape reaching into each square (0: none), and the lowest (NONE).
var highest := PackedByteArray()
var _lowest := PackedByteArray()
var _shapes: Array = [] # id -> [height, boxes, squares], or null once removed
var _in_square := {} # square -> Array of shape ids
## The same by blocks of BLOCK x BLOCK squares, for lower_around().
const BLOCK := 8
var _in_block := {} # Vector2i -> {shape id: true}
var _around := {} # shape id -> per box [polygon, middle, radius], made when first needed


func _init(squares_wide: int, squares_high: int) -> void:
	width = squares_wide
	height = squares_high
	highest.resize(width * height)
	_lowest.resize(width * height)
	_lowest.fill(NONE)


## Adds a shape `tall` high; `squares`: those it reaches into, if known. Returns its id.
func add(boxes: Array, tall: int, squares := PackedInt32Array()) -> int:
	if squares.is_empty():
		squares = squares_under(boxes)
	var id := _shapes.size()
	_shapes.append([tall, boxes, squares])
	for i in squares:
		if not _in_square.has(i):
			_in_square[i] = []
		_in_square[i].append(id)
		highest[i] = maxi(highest[i], tall)
		_lowest[i] = mini(_lowest[i], tall)
		var block := Vector2i(i % width / BLOCK, i / width / BLOCK)
		if not _in_block.has(block):
			_in_block[block] = {}
		_in_block[block][id] = true
	return id


func remove(id: int) -> void:
	for i: int in _shapes[id][2]:
		_in_square[i].erase(id)
		highest[i] = 0
		_lowest[i] = NONE
		for other: int in _in_square[i]:
			highest[i] = maxi(highest[i], _shapes[other][0])
			_lowest[i] = mini(_lowest[i], _shapes[other][0])
		_in_block[Vector2i(i % width / BLOCK, i / width / BLOCK)].erase(id)
	_around.erase(id)
	_shapes[id] = null


## The squares `boxes` reach into.
func squares_under(boxes: Array) -> PackedInt32Array:
	var size := float(Rules.CELL_SIZE)
	var found := {}
	for box: Array in boxes:
		var polygon := WorldMap.box_polygon(box)
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			bounds = bounds.expand(point)
		bounds = bounds.grow(-LEAST)
		var straight: bool = box.size() > 1 and box[1] == Vector2.RIGHT
		for y in range(maxi(floori(bounds.position.y / size), 0), mini(ceili(bounds.end.y / size), height)):
			for x in range(maxi(floori(bounds.position.x / size), 0), mini(ceili(bounds.end.x / size), width)):
				if straight or not found.has(y * width + x) and not Geometry2D.intersect_polygons(polygon,
						square_outline(x, y, -LEAST)).is_empty():
					found[y * width + x] = true
	return PackedInt32Array(found.keys())


static func square_outline(x: int, y: int, grow := 0.0) -> PackedVector2Array:
	var rect := Rect2(Vector2(x, y) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE).grow(grow)
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## The shapes lower than `below` that the line `from` -> `to` crosses, nearest
## first, as [entry distance, exit distance, height] in pixels from `from`; those of
## one height that touch along the line count as one. `without`: shapes left out.
func lower_than(below: int, from: Vector2, to: Vector2, without: Array[int] = []) -> Array:
	var length := from.distance_to(to)
	if length < 0.01 or below <= 1:
		return []
	var direction := (to - from) / length
	var size := float(Rules.CELL_SIZE)
	var spans: Array = []
	var tested: Array[int] = []
	var cell := Vector2i((from / size).floor())
	var step := Vector2i(1 if direction.x > 0.0 else -1, 1 if direction.y > 0.0 else -1)
	var next_x := INF if is_zero_approx(direction.x) else \
		((cell.x + (1 if step.x > 0 else 0)) * size - from.x) / direction.x
	var next_y := INF if is_zero_approx(direction.y) else \
		((cell.y + (1 if step.y > 0 else 0)) * size - from.y) / direction.y
	var delta_x := INF if is_zero_approx(direction.x) else size / absf(direction.x)
	var delta_y := INF if is_zero_approx(direction.y) else size / absf(direction.y)
	var travelled := 0.0
	while travelled <= length:
		if cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height:
			var i := cell.y * width + cell.x
			if _lowest[i] < below:
				for id: int in _in_square[i]:
					var shape: Array = _shapes[id]
					if shape[0] >= below or id in tested or id in without:
						continue
					tested.append(id)
					for box: Array in shape[1]:
						var hit := through(from, direction, box)
						if hit.y >= 0.0 and hit.x <= length:
							spans.append([maxf(hit.x, 0.0), minf(hit.y, length), shape[0]])
		if next_x < next_y:
			travelled = next_x
			next_x += delta_x
			cell.x += step.x
		else:
			travelled = next_y
			next_y += delta_y
			cell.y += step.y
	return _joined(spans)


## What lower_than() finds, for `rays` rays all around `from`, `reach` long (ray i
## at the angle TAU * i / rays): one Array each. Much quicker than ray by ray, as
## each shape is only tried with the rays that point at it.
func lower_around(below: int, from: Vector2, reach: float, rays: int, without: Array[int] = []) -> Array:
	var found: Array = []
	found.resize(rays)
	for i in rays:
		found[i] = []
	if below <= 1:
		return found
	var block_size := float(BLOCK * Rules.CELL_SIZE)
	var first := Vector2i(((from - Vector2.ONE * reach) / block_size).floor())
	var last := Vector2i(((from + Vector2.ONE * reach) / block_size).floor())
	var ids := {}
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for id: int in _in_block.get(Vector2i(x, y), {}):
				if _shapes[id][0] < below and id not in without:
					ids[id] = true
	var per_ray := TAU / rays
	for id: int in ids:
		var shape: Array = _shapes[id]
		if not _around.has(id):
			_around[id] = _measured(shape[1])
		for k in shape[1].size():
			var measured: Array = _around[id][k]
			var middle: Vector2 = measured[1]
			if from.distance_to(middle) > reach + measured[2]:
				continue
			# The rays between its outermost corners, as seen from here.
			var toward := (middle - from).angle()
			var least := 0.0
			var most := 0.0
			if from.distance_to(middle) <= measured[2] and Geometry2D.is_point_in_polygon(from, measured[0]):
				least = -PI
				most = PI - per_ray
			else:
				for corner: Vector2 in measured[0]:
					var turn := angle_difference(toward, (corner - from).angle())
					least = minf(least, turn)
					most = maxf(most, turn)
			for i in range(ceili((toward + least) / per_ray - 0.001), floori((toward + most) / per_ray + 0.001) + 1):
				var hit := through(from, Vector2.from_angle(per_ray * i), shape[1][k])
				if hit.y >= 0.0 and hit.x <= reach:
					found[posmod(i, rays)].append([maxf(hit.x, 0.0), minf(hit.y, reach), shape[0]])
	for i in rays:
		if found[i].size() > 1:
			found[i] = _joined(found[i])
	return found


static func _measured(boxes: Array) -> Array:
	var measured: Array = []
	for box: Array in boxes:
		var polygon := WorldMap.box_polygon(box)
		var middle := Vector2.ZERO
		for point in polygon:
			middle += point / polygon.size()
		var radius := 0.0
		for point in polygon:
			radius = maxf(radius, middle.distance_to(point))
		measured.append([polygon, middle, radius])
	return measured


## Spans [from, to, height] nearest first, those of one height that touch as one.
static func _joined(spans: Array) -> Array:
	if spans.size() < 2:
		return spans
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var walls: Array = [spans[0]]
	for k in range(1, spans.size()):
		if walls[-1][2] == spans[k][2] and spans[k][0] - walls[-1][1] < 1.0:
			walls[-1][1] = maxf(walls[-1][1], spans[k][1])
		else:
			walls.append(spans[k])
	return walls


## Where a ray enters and leaves `box`, as distances along it; Vector2(-1, -1) if it misses.
static func through(origin: Vector2, direction: Vector2, box: Array) -> Vector2:
	if box.size() == 1:
		return _through_polygon(origin, direction, box[0])
	var axis: Vector2 = box[1]
	var normal := Vector2(-axis.y, axis.x)
	var offset: Vector2 = origin - box[0]
	var half: Vector2 = box[2]
	return _through_rect(Vector2(offset.dot(axis), offset.dot(normal)),
		Vector2(direction.dot(axis), direction.dot(normal)), half)


static func _through_polygon(origin: Vector2, direction: Vector2, points: PackedVector2Array) -> Vector2:
	var enter := INF
	var leave := -INF
	for i in points.size():
		var a := points[i]
		var edge := points[(i + 1) % points.size()] - a
		var across := direction.cross(edge)
		if is_zero_approx(across):
			continue
		var along := (a - origin).cross(direction) / across # where on the edge
		if along >= 0.0 and along <= 1.0:
			var distance := (a - origin).cross(edge) / across
			enter = minf(enter, distance)
			leave = maxf(leave, distance)
	return Vector2(enter, leave) if leave >= maxf(enter, 0.0) else Vector2(-1, -1)


## The same for the rectangle of half size `half` around zero.
static func _through_rect(origin: Vector2, direction: Vector2, half: Vector2) -> Vector2:
	var enter := -INF
	var leave := INF
	for axis in 2:
		if is_zero_approx(direction[axis]):
			if absf(origin[axis]) > half[axis]:
				return Vector2(-1, -1)
			continue
		var a := (-half[axis] - origin[axis]) / direction[axis]
		var b := (half[axis] - origin[axis]) / direction[axis]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return Vector2(enter, leave) if leave >= maxf(enter, 0.0) else Vector2(-1, -1)
