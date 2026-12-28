extends SceneTree
## The hospital (HospitalTheme), the preset and random ones of every size: all one can want in a match,
## each exit gate in a yard of its own under the sky, everything within reach, no gap too narrow, and the
## outer wall of the building is the edge of the map.
## Run: godot --headless --path . --script tests/hospital_test.gd [-- layout:seed:size ...]

var _failed := 0


func _init() -> void:
	var maps := Array(OS.get_cmdline_user_args())
	if maps.is_empty():
		maps = ["4:1:1", "4:2:1", "4:3:1", "-26:1:0", "-26:2:1", "-26:3:1", "-26:4:2", "-26:5:2", "-26:6:0"]
	for map: String in maps:
		_map(int(map.get_slice(":", 0)), int(map.get_slice(":", 1)), int(map.get_slice(":", 2)))
	print("hospital_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _map(layout: int, map_seed: int, size: int) -> void:
	var begun := Time.get_ticks_msec()
	var grid := MapGenerator.generate(map_seed, 0, layout, {"size": size})
	var took := Time.get_ticks_msec() - begun
	var name := "%s, seed %d, size %d" % [MapGenerator.layout_name, map_seed, size]
	var ground := Rect2i(Vector2i.ZERO, MapGenerator.ground_size)
	var here := {}
	var sky := 0
	var bare: Array = [] # outer walls that are none
	for cell in MapPieces.rect_cells(ground):
		var kind := MapGenerator.kind_in(grid, cell)
		here[kind] = here.get(kind, 0) + 1
		if kind == WallKind.EMPTY and grid[MapGenerator.index(cell.x, cell.y)] & WallKind.INDOOR == 0:
			sky += 1
		if kind == WallKind.BRICK and MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return not ground.has_point(cell + way)) \
				and not MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return MapGenerator.kind_in(grid, cell + way) == WallKind.GATE_SWITCH):
			bare.append(cell)
	_check("%s: made in %d ms, %s cells, %d things, levels %d" % [name, took, ground.size, MapGenerator.free_pieces.size(), MapGenerator.levels.size()], MapGenerator.levels.size() == 2 and MapGenerator.staircases.size() == 1)
	_check("%s: generators %d" % [name, MapGenerator.count_generators(grid)], MapGenerator.count_generators(grid) == Rules.GENERATOR_COUNT)
	_check("%s: gates %d" % [name, here.get(WallKind.GATE_SWITCH, 0)], here.get(WallKind.GATE_SWITCH, 0) == 2 and here.get(WallKind.GATE, 0) == 2 * Rules.GATE_WIDTH)
	var hooks: int = here.get(WallKind.HOOK, 0) + MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == WallKind.HOOK and piece["on"].is_empty()).size()
	_check("%s: hatch %d, chests %d, hooks %d, lockers %d" % [name, here.get(WallKind.HATCH, 0), here.get(WallKind.CHEST, 0), hooks, here.get(WallKind.LOCKER, 0)],
		here.get(WallKind.HATCH, 0) == 1 and here.get(WallKind.CHEST, 0) == Rules.CHEST_COUNT and hooks >= 6 and here.get(WallKind.LOCKER, 0) >= 12)
	var pallets: int = here.get(WallKind.PALLET, 0) / 3
	var vaults: int = here.get(WallKind.WINDOW, 0) / 2
	_check("%s: pallets %d, vaults %d" % [name, pallets, vaults], pallets >= [15, 24, 34][size] and vaults >= 3 and vaults * 2 <= pallets)
	_check("%s: %d cells under the sky" % [name, sky], sky > 150 and sky <= 2 * HospitalTheme.YARD.x * HospitalTheme.YARD.y)
	for cell in MapPieces.rect_cells(ground):
		if MapGenerator.kind_in(grid, cell) == WallKind.GATE and grid[MapGenerator.index(cell.x, cell.y)] & WallKind.INDOOR != 0:
			bare.append(cell)
	_check("%s: the gates are outside, the outer wall is the edge %s" % [name, bare.slice(0, 5)], bare.is_empty())
	var canvas := MapCanvas.new(0)
	canvas.grid = grid
	var labels: PackedInt32Array = canvas._label_regions()[0]
	var apart := {}
	for cell in MapPieces.rect_cells(ground):
		var label := labels[MapGenerator.index(cell.x, cell.y)]
		if label >= 0:
			apart[label] = apart.get(label, 0) + 1
	_check("%s: one gets everywhere %s" % [name, apart], apart.size() == 1)
	var world := WorldMap.new()
	root.add_child(world)
	world.build(grid)
	var gaps := TightGaps.find(world).map(func(gap: Dictionary) -> String:
		return "%s - %s at %s, %.1f px" % [gap["a"], gap["b"], (gap["at"] / Rules.CELL_SIZE).round(), gap["wide"]])
	_check("%s: no gap too narrow %s" % [name, gaps.slice(0, 8)], gaps.is_empty())
	world.free()


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
