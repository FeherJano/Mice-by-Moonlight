extends SceneTree
## The walls one pushes through (hedges, wheat, washing, curtains): close behind
## one scraps show, fewer the further back, and nothing beyond SEE_THROUGH or behind a
## second one. And on every map
## nothing stands against, or is set in, such a wall or glass: no locker, chest,
## hook, window, fence gap, pallet or staircase.
## Run: godot --headless --path . --script tests/soft_walls_test.gd

var _failed := 0


func _init() -> void:
	_rows()
	_in_a_bush()
	for pair in [[0, 1], [0, 2], [1, 3], [2, 1], [3, 1], [1, 4], [MapLayouts.TEST, 1], [MapLayouts.TUTORIAL, 1], [-1, 4], [-1, 5], [-1, 9], [-1, 24], [-1, 25], [-1, 31], [-20, 1], [-22, 1], [-23, 1]]:
		_supports(pair[0], pair[1])
	print("soft_walls_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1


## How much of a mouse shows at several distances behind a row, and behind several.
func _rows() -> void:
	for kind: int in [WallKind.HEDGE, WallKind.TALL_HEDGE, WallKind.WHEAT, WallKind.LAUNDRY, WallKind.CURTAIN]:
		var one := SoftWalls.new()
		var field := SoftWalls.new() # (rows of wheat)
		for soft: SoftWalls in [one, field]:
			for y in [200.0, 232.0, 264.0, 296.0, 328.0] if soft == field else [200.0]:
				soft.add({"kind": kind, "a": Vector2(0, y), "b": Vector2(800, y), "dir": Vector2.RIGHT, "thickness": 16.0}, [], WallKind.height(kind))
		var seen: Array[float] = []
		var most: Array[float] = []
		for behind in [14.0, 50.0, 100.0, 140.0]:
			var got := Vector2.ZERO # (on average: the scraps have fixed places, by which one row may be lucky)
			for shift: float in [0.0, 21.0, 47.0, 66.0, 90.0, 109.0]:
				var row := SoftWalls.new()
				row.add({"kind": kind, "a": Vector2(0, 200 + shift), "b": Vector2(800, 200 + shift), "dir": Vector2.RIGHT, "thickness": 16.0}, [], WallKind.height(kind))
				got += _glimpses(row, 200.0 + shift + behind, shift) / 6.0
			seen.append(got.x)
			most.append(got.y)
		_check("%s: 14, 50, 100, 140 px behind, glimpsed %s of the time, showing %s" % [WallKind.name_of(kind),
			seen.map(func(x: float) -> String: return "%.0f%%" % (x * 100)), most.map(func(x: float) -> String: return "%.0f%%" % (x * 100))],
			seen[0] > 0.7 and most[0] > 0.15 and most[0] < 0.45 and most[1] < most[0] and most[2] < most[1] and seen[2] > 0.1 and seen[3] == 0.0)
		_check("%s: less behind a second one, nothing behind the third" % WallKind.name_of(kind), _glimpses(field, 248.0).y > 0.0
			and _glimpses(field, 248.0).y <= _glimpses(one, 248.0).y and _glimpses(field, 280.0).y <= _glimpses(one, 280.0).y and _glimpses(field, 306.0).x == 0.0)
		_check("%s: before it, and standing in it, all shows" % WallKind.name_of(kind),
			one.open_share(Vector2(300, 80), Vector2(320, 180), 6.4, 2) == 1.0 and one.open_share(Vector2(300, 199), Vector2(320, 260), 6.4, 2) == 1.0)
		# The rays of the fog end where open_share() does.
		var zones := one.look(Vector2(400, 100), 400.0, 2, 360)
		_check("%s: the view ends at it" % WallKind.name_of(kind), zones[90].is_equal_approx(Vector2(100, 100 + SoftWalls.SEE_THROUGH)) and zones[270] == Vector2.INF)


## From the middle of a bush one sees as badly out as in, all around; from its rim one looks out.
func _in_a_bush() -> void:
	var soft := SoftWalls.new()
	soft._add_shape(Rect2(200, 200, 40, 64), 2, 0)
	soft._add_shape(Rect2(240, 200, 40, 64), 2, 0) # (a bush is made of several rectangles)
	var inside := Vector2(238, 230)
	var zones := soft.look(inside, 400.0, 2, 360)
	_check("in a bush: a little shows whichever way one looks", Array(zones).all(func(zone: Vector2) -> bool:
		return zone.x <= SoftWalls.DEEP + 0.01 and zone.y <= SoftWalls.DEEP + SoftWalls.SEE_THROUGH + 0.01))
	_check("in a bush: nothing of who is far off", soft.open_share(inside, Vector2(238, 400), 6.4, 2) == 0.0)
	_check("in a bush: standing at its rim one sees out", soft.open_share(Vector2(238, 263), Vector2(238, 400), 6.4, 2) == 1.0)
	_check("into a bush: clear at its rim, hardly behind", soft.open_share(Vector2(238, 100), Vector2(238, 208), 6.4, 2) > 0.9
		and soft.open_share(Vector2(238, 100), Vector2(238, 245), 6.4, 2) < 0.5)


func _glimpses(soft: SoftWalls, y: float, shift := 0.0) -> Vector2:
	var times := 0
	var sum := 0.0
	for k in range(0, 400, 3):
		var share := soft.open_share(Vector2(200 + k, 80 + shift), Vector2(200 + k * 1.1, y), 6.4, 2)
		times += 1 if share >= SoftWalls.LEAST_SHARE else 0
		sum += share
	return Vector2(times, sum) / 134.0


func _supports(layout: int, seed_: int) -> void:
	var grid := MapGenerator.generate(seed_, 0, layout)
	var kind := func(cell: Vector2i) -> int: return MapGenerator.kind_in(grid, cell) if MapGenerator.is_inside(cell) else WallKind.BORDER
	var weak := func(cell: Vector2i) -> bool: return WallKind.is_soft(kind.call(cell)) and kind.call(cell) not in [WallKind.BUSH, WallKind.THICKET] or kind.call(cell) == WallKind.GLASS
	var wrong: Array = []
	var soft_cells := 0
	var glass_cells := 0
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var here: int = kind.call(cell)
			soft_cells += 1 if WallKind.is_soft(here) else 0
			glass_cells += 1 if here == WallKind.GLASS else 0
			if MapGenerator.free_piece_cells.has(cell):
				continue
			var beside := MapCanvas.DIRECTIONS.filter(func(way: Vector2i) -> bool: return weak.call(cell + way))
			if beside.is_empty():
				continue
			if here in [WallKind.LOCKER, WallKind.CHEST, WallKind.HOOK, WallKind.STAIRS, WallKind.RAILING, WallKind.PALLET,
					WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.GATE_SWITCH]:
				# (Beside it is no support if a solid wall stands on another side: its back.)
				var solid := MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return WallKind.is_support(kind.call(cell + way)) \
					and kind.call(cell + way) not in [WallKind.LOCKER, WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.RAILING])
				if not solid or here in [WallKind.PALLET, WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.STAIRS, WallKind.RAILING]:
					wrong.append([WallKind.name_of(here), cell])
	# Every vault is two cells wide.
	var odd: Array = []
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var axis := MapGenerator.vault_axis(grid, Vector2i(x, y))
			if axis == Vector2i.ZERO:
				continue
			var line := Vector2i(axis.y, axis.x)
			var here: int = kind.call(Vector2i(x, y))
			if int(kind.call(Vector2i(x, y) + line) == here) + int(kind.call(Vector2i(x, y) - line) == here) != 1:
				odd.append(Vector2i(x, y))
	_check("%s, seed %d: every vault is two cells wide %s" % [MapGenerator.layout_name, seed_, odd.slice(0, 6)], odd.is_empty())
	# What stands freely: its back and its sides, just off its body.
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece["kind"] not in [WallKind.LOCKER, WallKind.CHEST, WallKind.HOOK, WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]:
			continue
		var front := MapPieces.front(piece)
		var half: Vector2 = piece["half"]
		var sides: Array = [-front * (half.y + 6.0)]
		if piece["kind"] in [WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]:
			sides = [front.orthogonal() * (half.x + 6.0), -front.orthogonal() * (half.x + 6.0)]
		for side: Vector2 in sides:
			if weak.call(Vector2i(((piece["position"] + side) / Rules.CELL_SIZE).floor())):
				wrong.append([WallKind.name_of(piece["kind"]), piece["position"] / Rules.CELL_SIZE])
	_check("%s, seed %d: nothing leans on soft walls or glass (%d such cells, %d of glass) %s" % [MapGenerator.layout_name, seed_,
		soft_cells, glass_cells, wrong.slice(0, 6)], wrong.is_empty())
