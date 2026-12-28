class_name StartSpots
extends RefCounted
## Where the characters of a match begin: every mouse outside the terror radius of every cat
## if the map has room for that (else as far as it goes). Mice may begin together, in sight
## of each other: often two, sometimes three, hardly ever four. In a building with a whole second
## floor they begin on both.

const SAMPLE := 500 ## Open cells looked at.
const TOGETHER := 0.3 ## Chance of a mouse to begin with one that has its place already ...
const FOURTH := 0.1 ## ... and of a fourth one (or more) to join three.
const NEAR := [2.0, 5.0] ## Cells between the first of a group and the others.
const SEEN := 7.0 ## No two of a group are further apart.
const APART := 30.0 ## Cells between those who do not begin together.


## {"cats": Array[Vector2i], "mice": Array[Vector2i], "groups": sizes, "radius": cells kept from the cats}
static func pick(grid: PackedByteArray, cats: int, mice: int, rng: RandomNumberGenerator) -> Dictionary:
	var open := _open_cells(grid, rng)
	var cat_cells: Array[Vector2i] = []
	var radius := Rules.TERROR_RADIUS + 1.0
	var far: Array[Vector2i] = []
	var need := maxi(mice * 3, open.size() / 8)
	while true:
		cat_cells.clear()
		far = open
		for c in cats:
			var best: Array[Vector2i] = []
			var best_cell := open[0]
			for attempt in 40:
				var cell: Vector2i = open[rng.randi() % open.size()]
				if cat_cells.any(func(other: Vector2i) -> bool: return _distance(other, cell) < Rules.MIN_SPAWN_DISTANCE):
					continue
				var left := far.filter(func(at: Vector2i) -> bool: return _distance(at, cell) > radius)
				if left.size() > best.size() or best.is_empty():
					best = left
					best_cell = cell
				if left.size() >= need:
					break
			cat_cells.append(best_cell)
			far = best
		if far.size() >= need or mice == 0 or radius < Rules.MIN_SPAWN_DISTANCE:
			break
		radius *= 0.85 # a small map: as far as it goes
	if far.is_empty():
		far = open
		radius = 0.0
	var groups := _groups(grid, far, cat_cells, radius, mice, rng)
	var mouse_cells: Array[Vector2i] = []
	for group: Array in groups:
		mouse_cells.append_array(group)
	return {"cats": cat_cells, "mice": mouse_cells, "groups": groups.map(func(group: Array) -> int: return group.size()), "radius": radius}


## How far two cells are from each other, seen from above: one floor lies over the other.
static func _distance(a: Vector2i, b: Vector2i) -> float:
	return MapGenerator.logical_position(Vector2(a) * Rules.CELL_SIZE).distance_to(MapGenerator.logical_position(Vector2(b) * Rules.CELL_SIZE)) / Rules.CELL_SIZE


static func _open_cells(grid: PackedByteArray, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var ground := MapGenerator.ground_size if MapGenerator.ground_size != Vector2i.ZERO else Vector2i(MapGenerator.width, MapGenerator.height)
	var floors: Array[Rect2i] = [Rect2i(Vector2i.ZERO, ground)]
	for level: Dictionary in MapGenerator.levels:
		if level["level"] == 1 and level["area"].size == ground:
			floors.append(level["area"])
	var open: Array[Vector2i] = []
	for attempt in SAMPLE * 20:
		var area := floors[attempt % floors.size()]
		var cell := area.position + Vector2i(rng.randi_range(1, ground.x - 2), rng.randi_range(1, ground.y - 2))
		if MapGenerator._is_open_area(grid, cell):
			open.append(cell)
			if open.size() >= SAMPLE:
				break
	return open


static func _groups(grid: PackedByteArray, far: Array[Vector2i], cats: Array[Vector2i], radius: float, mice: int, rng: RandomNumberGenerator) -> Array:
	var groups: Array = []
	for m in mice:
		if not groups.is_empty() and rng.randf() < TOGETHER:
			var group: Array = groups[rng.randi() % groups.size()]
			if group.size() < 3 or rng.randf() < FOURTH:
				var beside := _beside(grid, group, cats, radius, rng)
				if beside != Vector2i(-1, -1):
					group.append(beside)
					continue
		groups.append([_alone(far, groups, rng)])
	return groups


## An open cell in plain sight of all of `group`, (-1, -1) if none was found.
static func _beside(grid: PackedByteArray, group: Array, cats: Array[Vector2i], radius: float, rng: RandomNumberGenerator) -> Vector2i:
	for attempt in 60:
		var cell: Vector2i = group[0] + Vector2i((Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(NEAR[0], NEAR[1])).round())
		if MapGenerator.is_inside(cell) and MapGenerator._is_open_area(grid, cell) \
				and cats.all(func(cat: Vector2i) -> bool: return _distance(cat, cell) > radius) \
				and group.all(func(other: Vector2i) -> bool:
					var distance := Vector2(other).distance_to(cell)
					return distance >= NEAR[0] and distance <= SEEN and _in_sight(grid, other, cell)):
			return cell
	return Vector2i(-1, -1)


static func _alone(far: Array[Vector2i], groups: Array, rng: RandomNumberGenerator) -> Vector2i:
	var apart := APART
	while true:
		for attempt in 60:
			var cell: Vector2i = far[rng.randi() % far.size()]
			if groups.all(func(group: Array) -> bool:
					return group.all(func(other: Vector2i) -> bool: return _distance(other, cell) >= apart)):
				return cell
		apart *= 0.7 if apart > 1.0 else 0.0
	return far[0]


static func _in_sight(grid: PackedByteArray, a: Vector2i, b: Vector2i) -> bool:
	var steps := ceili(Vector2(a).distance_to(b) * 2.0)
	for k in steps + 1:
		if not MapGenerator.is_free(grid, Vector2i(Vector2(a).lerp(b, float(k) / steps).round())):
			return false
	return true
