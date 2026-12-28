extends SceneTree
## The warehouse (WarehouseTheme), the preset and random ones of every size: two floors with their
## blocks, both gates on the upper one in rooms of their own that jut out, most of the roller doors shut,
## each beside a generator, and without them everything can be reached, over the stairs; no gap too narrow.
## Run: godot --headless --path . --script tests/warehouse_test.gd [-- layout:seed:size ...]

var _failed := 0


func _init() -> void:
	var maps := Array(OS.get_cmdline_user_args())
	if maps.is_empty():
		maps = ["3:1:1", "3:2:1", "-20:1:0", "-20:2:1", "-20:3:1", "-20:4:2"]
	for map: String in maps:
		_map(int(map.get_slice(":", 0)), int(map.get_slice(":", 1)), int(map.get_slice(":", 2)))
	print("warehouse_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _map(layout: int, map_seed: int, size: int) -> void:
	var begun := Time.get_ticks_msec()
	var grid := MapGenerator.generate(map_seed, 0, layout, {"size": size})
	var took := Time.get_ticks_msec() - begun
	var name := "%s, seed %d, size %d" % [MapGenerator.layout_name, map_seed, size]
	var counts: Array = [] # of each level: kind -> cells
	for level: Dictionary in MapGenerator.levels:
		var here := {}
		for cell in MapPieces.rect_cells(level["area"]):
			var kind := MapGenerator.kind_in(grid, cell)
			here[kind] = here.get(kind, 0) + 1
		counts.append(here)
	_check("%s: made in %d ms, %d x %d cells, levels %s, %d things, %d staircases" % [name, took, MapGenerator.width, MapGenerator.height,
		MapGenerator.levels.map(func(level: Dictionary) -> String: return level["name"]), MapGenerator.free_pieces.size(), MapGenerator.staircases.size()],
		counts.size() == 3 and MapGenerator.staircases.size() >= 4)
	var generators := counts.map(func(here: Dictionary) -> int: return here.get(WallKind.GENERATOR, 0) / 4)
	_check("%s: generators %s" % [name, generators], generators[0] + generators[1] == Rules.GENERATOR_COUNT and mini(generators[0], generators[1]) >= 3)
	_check("%s: gates %d on the upper floor" % [name, counts[1].get(WallKind.GATE_SWITCH, 0)], counts[1].get(WallKind.GATE_SWITCH, 0) == 2 and counts[1].get(WallKind.GATE, 0) == 2 * Rules.GATE_WIDTH)
	_check("%s: hatch %d, chests %s, hooks %s, lockers %s" % [name, counts[0].get(WallKind.HATCH, 0), _of(counts, WallKind.CHEST), _of(counts, WallKind.HOOK), _of(counts, WallKind.LOCKER)],
		counts[0].get(WallKind.HATCH, 0) == 1 and counts[0].get(WallKind.CHEST, 0) + counts[1].get(WallKind.CHEST, 0) == Rules.CHEST_COUNT
		and [0, 1].all(func(k: int) -> bool: return counts[k].get(WallKind.HOOK, 0) >= 4 and counts[k].get(WallKind.LOCKER, 0) >= 6))
	_check("%s: pallets %s, vaults %s, open air %d" % [name, _of(counts, WallKind.PALLET, 3), _of(counts, WallKind.WINDOW, 2), counts[1].get(WallKind.AIR, 0)],
		[0, 1].all(func(k: int) -> bool: return counts[k].get(WallKind.PALLET, 0) / 3.0 >= counts[k].get(WallKind.WINDOW, 0) / 2.0 and counts[k].get(WallKind.PALLET, 0) >= (18 if size == 0 else 24))
		and counts[1].get(WallKind.AIR, 0) >= (20 if size == 0 else 80))
	var shut := MapGenerator.rollers.filter(func(door: Dictionary) -> bool: return door["generator"].x >= 0)
	_check("%s: %d of %d roller doors shut" % [name, shut.size(), MapGenerator.rollers.size()], shut.size() >= 5 and shut.size() <= ceili(MapGenerator.rollers.size() * WarehouseTheme.SHUT))
	var of_each := {}
	for door: Dictionary in shut:
		of_each[door["generator"]] = of_each.get(door["generator"], 0) + 1
	_check("%s: of the generators' doors %s" % [name, of_each.values()], of_each.values().all(func(count: int) -> bool: return count <= WarehouseTheme.DOORS_A_GENERATOR))
	var beside := shut.filter(func(door: Dictionary) -> bool:
		return MapGenerator.kind_in(grid, door["generator"]) == WallKind.GENERATOR and Vector2(door["generator"]).distance_to(Vector2(door["cells"][0])) < 95.0)
	_check("%s: %d of them beside their generator" % [name, beside.size()], beside.size() == shut.size())
	var whole := shut.filter(func(door: Dictionary) -> bool:
		return door["cells"].all(func(cell: Vector2i) -> bool: return MapGenerator.kind_in(grid, cell) == WallKind.ROLLER))
	_check("%s: %d of them whole" % [name, whole.size()], whole.size() == shut.size())
	_reachable(name, grid)
	_reachable(name, grid, false)
	var near: Array = []
	for i in grid.size():
		var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
		if MapGenerator.kind_in(grid, cell) == WallKind.PALLET and MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool:
				return MapGenerator.kind_in(grid, cell + way * 2) == WallKind.LOCKER and MapGenerator.kind_in(grid, cell + way) != WallKind.LOCKER):
			near.append(cell)
	_check("%s: pallets with a locker right behind who drops them: %s" % [name, near], near.is_empty())
	var low := 0
	var high := 0
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece.get("look", "").get_slice("_", 0) in ["load", "crate", "drums", "ibc", "gun", "archive", "packets"]:
			low += int(piece["kind"] == WallKind.CAR)
			high += int(piece["kind"] == WallKind.SHED)
	_check("%s: of the goods %d low, %d high" % [name, low, high], low > high * 6)
	var world := WorldMap.new()
	root.add_child(world)
	world.build(grid)
	var gaps := TightGaps.find(world).map(func(gap: Dictionary) -> String: return "%s - %s at %s, %.1f px" % [gap["a"], gap["b"], (gap["at"] / Rules.CELL_SIZE).round(), gap["wide"]])
	_check("%s: %d gaps too narrow %s" % [name, gaps.size(), gaps.slice(0, 6)], gaps.is_empty())
	var vaults := world._objects.filter(func(piece: Dictionary) -> bool: return piece["kind"] in MapPieces.VAULT_KINDS)
	_check("%s: every vault has its picture: %s" % [name, vaults.map(func(piece: Dictionary) -> String: return piece["sprite"])],
		vaults.all(func(piece: Dictionary) -> bool: return SpriteBank.skinned("objects/%s.png" % piece["sprite"]) != null))
	world.free()


static func _of(counts: Array, kind: int, wide := 1) -> Array:
	return counts.map(func(here: Dictionary) -> int: return here.get(kind, 0) / wide)


## From one floor to the other, by the stairs, every free cell but those behind nothing.
## With `by_stairs` false every floor by itself, from its first free cell.
func _reachable(name: String, grid: PackedByteArray, by_stairs := true) -> void:
	var over := {} # a step in the middle of a staircase -> the same on the other floor
	for stairs: Dictionary in MapGenerator.staircases:
		for cell: Vector2i in stairs["shape"]["cells"]:
			over[cell] = cell + stairs["offset"]
			over[cell + stairs["offset"]] = cell
	var free := 0
	var starts := {} # level -> cell
	for i in grid.size():
		if _walkable(grid[i] & WallKind.KIND_MASK):
			free += 1
			var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
			var level: int = 0 if by_stairs else MapGenerator.level_at(cell)["level"]
			if not starts.has(level):
				starts[level] = cell
	var seen := {}
	var queue: Array[Vector2i] = []
	for level: int in starts:
		seen[starts[level]] = true
		queue.append(starts[level])
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var next: Array = MapCanvas.DIRECTIONS.map(func(way: Vector2i) -> Vector2i: return cell + way)
		if by_stairs and over.has(cell):
			next.append(over[cell])
		for other: Vector2i in next:
			if not seen.has(other) and _walkable(MapGenerator.kind_in(grid, other)):
				seen[other] = true
				queue.append(other)
	var missed: Array = []
	for i in grid.size():
		var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
		if missed.size() < 4 and not seen.has(cell) and _walkable(grid[i] & WallKind.KIND_MASK):
			missed.append(cell)
	_check("%s: %d of %d cells reached with the doors shut%s %s" % [name, seen.size(), free, "" if by_stairs else " without the stairs", missed], seen.size() == free)


static func _walkable(kind: int) -> bool:
	return WallKind.is_passable(kind) and kind != WallKind.AIR


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
