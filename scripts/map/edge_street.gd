class_name EdgeStreet
extends EdgeBuilt
## The suburb beyond the edge of its maps: here and there the side of a house, right at the edge or behind its
## garden, between them fences and hedges with trees behind. The streets go on into the dark behind a road block.

## Where the pieces are in sprites/edges/street.png (tools/edge_sprites.py, PIECES), in columns.
const FACES := 12
const SIDES := FACES + 16
const ROOFS := SIDES + 8
const BOARDS := ROOFS + 4 ## And the pickets after it.
const BARRIER := BOARDS + 2
const ASPHALT := BOARDS + 3
const ASPHALT_LINE := BOARDS + 4
const PAVEMENT := BOARDS + 5

const LOOKS := 4 ## Kinds of houses.
const HOUSE := 12 ## Cells a house is wide.
const HEDGE := 0.6 ## Half as wide as a hedge, less half the way between two of its bushes.


func _picture() -> String:
	return "street"


## What is on the ground at a cell of the edge.
func _way_at(world: WorldMap, cell: Vector2i) -> Way:
	if world.kind_at(cell) == WallKind.GATE:
		return Way.GATE
	var found := Way.OPEN
	for surface: Dictionary in MapGenerator.surfaces:
		if surface["kind"] in ["road", "sidewalk", "bend"] and (surface["rect"] as Rect2i).has_point(cell):
			if surface["kind"] == "road":
				return Way.ROAD
			found = Way.PAVED
	return found


## A stretch of gardens from `from` to `to`; houses only between `free_from` and `free_to`.
func _gardens(at: Callable, out: Vector2i, from: float, to: float, free_from: float, free_to: float, rng: RandomNumberGenerator) -> void:
	var houses: Array = [] # [where it begins, cells from the edge]
	var k := free_from + rng.randf_range(0.0, 5.0)
	while k + HOUSE <= free_to:
		var off: float = [FENCE_AT, FENCE_AT, 2.2, 3.4][rng.randi_range(0, 3)]
		houses.append([k, off])
		var look := rng.randi_range(0, LOOKS - 1)
		_house(at, out, k, off, {"front": FACES + look * 4, "side": SIDES + look * 2, "roof": ROOFS + look, "wide": HOUSE, "deep": 6, "eaves": 0.6, "ridge": 0.96}, rng.randf() < 0.45)
		k += HOUSE + rng.randf_range(5.0, 13.0)
	# Fences and hedges in the gaps, and before the houses that stand further back.
	var start := from
	for house: Array in houses + [[to, 0.0]]:
		if house[1] < 1.0:
			_fence(at, out, start, house[0], start != from, house[0] < to - 0.01, rng)
			start = house[0] + HOUSE
	# What grows behind them.
	var spot := from + (1.0 if not _corner_before else -5.0)
	while spot < to + (-1.0 if not _corner_after else 5.0):
		var off := rng.randf_range(1.7, 6.0)
		if absf(spot - from) < 1.0 or absf(spot - to) < 1.0:
			pass # (in a corner: there the fence of the next side is)
		elif not houses.any(func(house: Array) -> bool: return spot > house[0] - 1.6 and spot < house[0] + HOUSE + 1.6):
			_grow(at.call(spot, off), out, off, rng)
		elif houses.any(func(house: Array) -> bool: return house[1] > 2.0 and spot > house[0] and spot < house[0] + HOUSE) and rng.randf() < 0.4:
			var row: Array = [] # a bush in the front garden
			_pile(row, "bush", at.call(spot, 1.45), out, rng.randf_range(0.5, 0.75), rng.randf(), rng)
			_built.append([1.45, row])
		spot += rng.randf_range(0.8, 2.0)


func _grow(foot: Vector2, out: Vector2i, off: float, rng: RandomNumberGenerator) -> void:
	var row: Array = []
	var light := rng.randf()
	var roll := rng.randf()
	if roll < 0.5:
		_tree(row, foot, out, rng)
	else:
		_pile(row, "bush" if roll < 0.8 else "sapling", foot, out, rng.randf_range(0.8, 1.3), light, rng)
	_built.append([off, row])


## Closes the edge from `from` to `to`: boards, pickets or a hedge. `wall_before`, `wall_after`: a house is there.
func _fence(at: Callable, out: Vector2i, from: float, to: float, wall_before: bool, wall_after: bool, rng: RandomNumberGenerator) -> void:
	if to - from < 0.3:
		return
	var parts := 2 if to - from > 22.0 else 1
	var last := -1
	for n in parts:
		var a := lerpf(from, to, n / float(parts))
		var b := lerpf(from, to, (n + 1) / float(parts))
		var kind := rng.randi_range(0, 2)
		if kind == last:
			kind = (kind + 1) % 3
		last = kind
		if kind < 2:
			_stand(at, out, a, b, FENCE_AT, BOARDS + kind)
			continue
		var row: Array = []
		# (as wide as they are, the last ones stand beside the house, not in it)
		a += HEDGE if wall_before and n == 0 else 0.0
		b -= HEDGE if wall_after and n == parts - 1 else 0.0
		var bushes := maxi(roundi((b - a) / 0.8), 1)
		for bush in bushes:
			_pile(row, "hedge", at.call(a + (bush + 0.5) * (b - a) / bushes, FENCE_AT + 0.35), out, 1.0, 0.6 + 0.2 * (bush % 2), rng)
		_built.append([FENCE_AT, row])


func _street(at: Callable, out: Vector2i, from: int, to: int, ways: Array[Way]) -> void:
	# (a gate stands on one or the other: what is beside it says which; without either, on a paved way)
	var road_from := to
	var road_to := from
	for k in range(from, to):
		if ways[k] == Way.ROAD:
			road_from = mini(road_from, k)
			road_to = maxi(road_to, k + 1)
	if road_from >= road_to:
		_ground(at, out, from, to, PAVEMENT)
	else:
		_ground(at, out, from, road_from, PAVEMENT)
		_ground(at, out, road_to, to, PAVEMENT)
		_road(at, out, road_from, road_to)
	var k := from
	while k < to: # road blocks, but not behind a gate
		var end := k
		while end < to and (ways[end] == Way.GATE) == (ways[k] == Way.GATE):
			end += 1
		if ways[k] != Way.GATE and end - k >= 2:
			var blocks := maxi(roundi((end - k) / 3.0), 1)
			var wide := (end - k) / float(blocks)
			for n in blocks:
				_stand(at, out, k + n * wide + 0.1, k + (n + 1) * wide - 0.1, 0.5, BARRIER, false)
		k = end


## The road itself, a line along its middle.
func _road(at: Callable, out: Vector2i, from: int, to: int) -> void:
	var middle := (from + to) / 2.0
	_ground(at, out, from, middle - 0.5, ASPHALT)
	_ground(at, out, middle + 0.5, to, ASPHALT)
	_built.append([100.0, _ground_strip(at, out, middle - 0.5, middle + 0.5, ASPHALT_LINE + 1 / 3.0)])
