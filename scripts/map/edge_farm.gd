class_name EdgeFarm
extends EdgeBuilt
## The farm beyond the edge of its maps: here and there a barn, a shed or a silo, nearer or further off, between
## them fences and behind those fields of maize, sunflowers and wheat, and pastures. The tracks go on behind a gate.
##
## A field is rows of a crop, each a face along the edge at its own distance: so they slide past each other.

## Where the pieces are in sprites/edges/farm.png (tools/edge_sprites.py, FARM), in columns.
const BARNS := 12
const BARN_SIDES := BARNS + 8
const SHED := BARN_SIDES + 4
const ROOFS := SHED + 3
const TIN := ROOFS + 2
const SILO := ROOFS + 3
const RAILS := ROOFS + 4 ## And tall boards after it.
const GATE_PIECE := ROOFS + 6
const CROPS := ROOFS + 7 ## Maize, sunflowers, wheat,
const PASTURE := 3 ## or nothing sown.
const SOIL := CROPS + 3
const TRACK := CROPS + 4
const HAY := CROPS + 5

const ROW := [0.85, 0.85, 0.6] ## Cells between two rows of each crop.
const FIELD_AT := 1.1 ## Cells from the edge to the first row,
const FIELD_DEEP := 7.0 ## and to the last.
const FACETS := 14 ## Of a silo.
const BEHIND := 2.0 ## (What is round has no corner a fence could end at: that goes on before it.)


func _picture() -> String:
	return "farm"


func _way_at(world: WorldMap, cell: Vector2i) -> Way:
	if world.kind_at(cell) == WallKind.GATE:
		return Way.GATE
	for one: Dictionary in MapGenerator.floors:
		if one["kind"] == "trail" and (one["rect"] as Rect2i).has_point(cell):
			return Way.ROAD
	return Way.OPEN


func _street(at: Callable, out: Vector2i, from: int, to: int, ways: Array[Way]) -> void:
	_ground(at, out, from, to, TRACK)
	var k := from
	while k < to:
		var end := k
		while end < to and ways[end] == ways[k]:
			end += 1
		if ways[k] != Way.GATE and end - k >= 2:
			var gates := maxi(roundi((end - k) / 4.0), 1)
			for n in gates:
				_stand(at, out, lerpf(k, end, n / float(gates)) + 0.05, lerpf(k, end, (n + 1) / float(gates)) - 0.05, FENCE_AT, GATE_PIECE, false)
		k = end


func _gardens(at: Callable, out: Vector2i, from: float, to: float, free_from: float, free_to: float, rng: RandomNumberGenerator) -> void:
	var taken: Array = [] # [from, to, cells from the edge] of the buildings
	var k := free_from + rng.randf_range(1.0, 9.0)
	while k + 13.0 <= free_to:
		var off: float = [FENCE_AT, FENCE_AT, 2.4, 3.6][rng.randi_range(0, 3)]
		var begun := k
		if rng.randf() < 0.62:
			var red := rng.randi_range(0, 1)
			_house(at, out, k, off, {"front": BARNS + red * 4, "side": BARN_SIDES + red * 2, "roof": TIN if rng.randf() < 0.4 else ROOFS + red, "wide": 12, "deep": 6, "eaves": 0.62, "ridge": 0.98}, rng.randf() < 0.6)
			k += 12.0
			taken.append([begun, k, off])
			if rng.randf() < 0.45 and k + 6.0 <= free_to: # a silo beside it
				_silo(at, out, k + 3.0, maxf(off, 1.0) + 2.6, rng.randf_range(1.8, 2.3))
				taken.append([k, k + 5.5, BEHIND])
				k += 5.5
		elif rng.randf() < 0.7:
			_house(at, out, k, off, {"front": SHED, "side": SHED + 1, "roof": TIN, "wide": 9, "deep": 4, "eaves": 0.4, "ridge": 0.55}, false)
			k += 9.0
			taken.append([begun, k, off])
		else: # two silos
			_silo(at, out, k + 2.4, maxf(off, 1.0) + 2.4, 2.1)
			_silo(at, out, k + 7.2, maxf(off, 1.0) + 2.8, 1.8)
			k += 9.4
			taken.append([begun, k, BEHIND])
		k += rng.randf_range(12.0, 24.0)
	# Fences before all that does not stand right at the edge.
	var start := from
	for one: Array in taken + [[to, to, 0.0]]:
		if one[2] < 1.0:
			_stand(at, out, start, one[0], FENCE_AT, RAILS + int(rng.randf() < 0.2))
			start = one[1]
	# Fields between the buildings, never the same twice running.
	start = from
	var last := -1
	for one: Array in taken + [[to + 0.6, to, 0.0]]:
		var fields := maxi(roundi((one[0] - start) / 16.0), 1)
		for n in fields:
			var sown := rng.randi_range(0, 9) % 4 # (a pasture is seldom)
			sown = (sown + 1) % 4 if sown == last else sown
			last = sown
			var begins: bool = _corner_before and start == from and n == 0
			var ends: bool = _corner_after and one[1] == to and n == fields - 1
			_field(at, out, lerpf(start, one[0], n / float(fields)) + (0.0 if begins else 0.4), lerpf(start, one[0], (n + 1) / float(fields)) - 0.6, sown, begins, ends, rng)
		start = one[1]


## `begins`, `ends`: it lies in a corner of the map there, so that its rows go on to those of the next side.
func _field(at: Callable, out: Vector2i, from: float, to: float, sown: int, begins: bool, ends: bool, rng: RandomNumberGenerator) -> void:
	if to - from < 1.0:
		return
	if sown == PASTURE:
		var spot := from + (1.0 if not begins else -4.0)
		to += 4.0 if ends else 0.0
		while spot < to:
			var off := rng.randf_range(1.8, 5.5)
			var row: Array = []
			if rng.randf() < 0.45:
				var size := rng.randf_range(0.75, 1.0)
				for slice: Array in [[0.0, 0.3], [0.07, 0.5], [0.14, 0.7], [0.21, 1.0]]:
					row.append([at.call(spot, off), HAY, out, size, slice[1], false, slice[0], true])
			else:
				_tree(row, at.call(spot, off), out, rng)
			_built.append([off, row])
			spot += rng.randf_range(2.5, 5.0)
		return
	_ground(at, out, from - (FIELD_DEEP if begins else 0.0), to + (FIELD_DEEP if ends else 0.0), SOIL, FIELD_AT - 0.4)
	var off := FIELD_AT
	var number := 0
	while off < FIELD_DEEP:
		var faces: Array = []
		var k := from - (off - FENCE_AT if begins else 0.0)
		var until := to + (off - FENCE_AT if ends else 0.0)
		var shift := number * 0.41 # (no plant right behind another)
		while k < until - 0.01:
			var end := minf(k + 1.0, until)
			var u := fposmod(k - from + shift, 3.0) / 3.0
			if u + (end - k) / 3.0 > 1.0: # (up to where the picture begins again)
				end = k + (1.0 - u) * 3.0
			if end - k > 0.02:
				faces.append(_face(at, out, [k, end], [off, off], [0.0, 1.0], [CROPS + sown + u, CROPS + sown + u + (end - k) / 3.0], [0.0, 1.0], LIGHTS[out] * (1.0 if number % 2 == 0 else 0.86)))
			k = maxf(end, k + 0.02)
		_built.append([off, faces])
		off += ROW[sown]
		number += 1


## A round tower of plates with a cone on it, `radius` cells thick, its middle `off` cells from the edge.
func _silo(at: Callable, out: Vector2i, k: float, off: float, radius: float) -> void:
	var faces: Array = []
	for n in FACETS:
		var turns := [n * TAU / FACETS, (n + 1) * TAU / FACETS]
		var ends: Array = turns.map(func(turn: float) -> Vector2: return Vector2(k + sin(turn) * radius, off + cos(turn) * radius))
		var column := SILO + (0.34 if n == FACETS / 2 else 0.6)
		var light: float = LIGHTS[out] * (0.78 - 0.26 * sin(turns[0] + PI / FACETS))
		faces.append([(ends[0].y + ends[1].y), [[_corner(at, ends[0].x, ends[0].y, 0.0), _corner(at, ends[1].x, ends[1].y, 0.0), _corner(at, ends[1].x, ends[1].y, 0.66), _corner(at, ends[0].x, ends[0].y, 0.66)],
			_part(column, column + 0.32, 0.0, 0.66), out, light]])
	faces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for n in FACETS: # its roof
		var a := n * TAU / FACETS
		var b := (n + 1) * TAU / FACETS
		faces.append([0.0, [[_corner(at, k + sin(a) * radius, off + cos(a) * radius, 0.66), _corner(at, k + sin(b) * radius, off + cos(b) * radius, 0.66), _corner(at, k, off, 0.8), _corner(at, k, off, 0.8)],
			_part(SILO + 0.6, SILO + 0.92, 0.6, 0.72), out, LIGHTS[out] * (0.95 - 0.3 * sin((a + b) / 2.0))]])
	_built.append([off - radius, faces.map(func(one: Array) -> Array: return one[1])])
