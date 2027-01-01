extends SceneTree
## The laboratory (LaboratoryTheme), the preset and random ones of every size: all of it under the ground, three
## metal stairs, the basement, edges one can drop from onto free ground, both gates, everything within reach
## over the stairs (above, the gallery is a floor of its own), no gap too narrow.
## Run: godot --headless --path . --script tests/laboratory_test.gd [-- layout:seed:size ...]

var _failed := 0


func _init() -> void:
	var maps := Array(OS.get_cmdline_user_args())
	if maps.is_empty():
		maps = ["6:1:1", "6:2:1", "-22:1:0", "-22:2:1", "-22:3:1", "-22:4:2", "-22:5:0", "-22:6:2"]
	for map: String in maps:
		_map(int(map.get_slice(":", 0)), int(map.get_slice(":", 1)), int(map.get_slice(":", 2)))
	print("laboratory_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _map(layout: int, map_seed: int, size: int) -> void:
	var begun := Time.get_ticks_msec()
	var grid := MapGenerator.generate(map_seed, 0, layout, {"size": size})
	var took := Time.get_ticks_msec() - begun
	var name := "%s, layout %d, seed %d, size %d" % [MapGenerator.layout_name, layout, map_seed, size]
	var counts: Array = [] # of each level: kind -> cells
	var sky := 0
	for level: Dictionary in MapGenerator.levels:
		var here := {}
		for cell in MapPieces.rect_cells(level["area"]):
			var kind := MapGenerator.kind_in(grid, cell)
			here[kind] = here.get(kind, 0) + 1
			if level["level"] == 0 and kind == WallKind.EMPTY and grid[MapGenerator.index(cell.x, cell.y)] & WallKind.INDOOR == 0:
				sky += 1
		counts.append(here)
	var names := MapGenerator.levels.map(func(level: Dictionary) -> String: return level["name"])
	_check("%s: made in %d ms, %s cells, levels %s, %d things, %d staircases" % [name, took, MapGenerator.ground_size, names, MapGenerator.free_pieces.size(), MapGenerator.staircases.size()],
		names == ["Ground floor", "Upper floor", "Basement"] and MapGenerator.staircases.size() == 4)
	var generators := counts.map(func(here: Dictionary) -> int: return here.get(WallKind.GENERATOR, 0) / 4)
	_check("%s: generators %s" % [name, generators], generators[0] == Rules.GENERATOR_COUNT - 2 and generators[1] == 2)
	_check("%s: gates %d, %d cells under the sky" % [name, counts[0].get(WallKind.GATE_SWITCH, 0), sky],
		counts[0].get(WallKind.GATE_SWITCH, 0) == 2 and counts[0].get(WallKind.GATE, 0) == 2 * Rules.GATE_WIDTH and sky == 0)
	_check("%s: hatch %d, chests %s, hooks %s, lockers %s" % [name, counts[0].get(WallKind.HATCH, 0), _of(counts, WallKind.CHEST), _of(counts, WallKind.HOOK), _of(counts, WallKind.LOCKER)],
		counts[0].get(WallKind.HATCH, 0) == 1 and counts[0].get(WallKind.CHEST, 0) + counts[1].get(WallKind.CHEST, 0) == Rules.CHEST_COUNT
		and counts[0].get(WallKind.HOOK, 0) >= 7 and counts[1].get(WallKind.HOOK, 0) >= 3 and counts[0].get(WallKind.LOCKER, 0) >= 24 and counts[1].get(WallKind.LOCKER, 0) >= 4)
	_check("%s: pallets %s, vaults %s" % [name, _of(counts, WallKind.PALLET, 3), _of(counts, WallKind.WINDOW, 2)],
		counts[0].get(WallKind.PALLET, 0) / 3 >= [24, 36, 44][size] and counts[1].get(WallKind.PALLET, 0) / 3 >= 4 and counts[0].get(WallKind.WINDOW, 0) / 2 <= 2 and counts[1].get(WallKind.WINDOW, 0) / 2 == 1)
	_holes(name, grid)
	_reachable(name, grid)
	var world := WorldMap.new()
	root.add_child(world)
	world.build(grid)
	var gaps := TightGaps.find(world).map(func(gap: Dictionary) -> String: return "%s - %s at %s, %.1f px" % [gap["a"], gap["b"], (gap["at"] / Rules.CELL_SIZE).round(), gap["wide"]])
	_check("%s: %d gaps too narrow %s" % [name, gaps.size(), gaps.slice(0, 8)], gaps.is_empty())
	world.free()


## Where the floor above ends one can walk out into the air: at four gaps in the railings, and there the ground
## below is free.
func _holes(name: String, grid: PackedByteArray) -> void:
	var upper: Dictionary = MapGenerator.levels[1]
	var down: Vector2i = upper["anchor"] - upper["area"].position
	var out := 0
	var blocked: Array = []
	for cell in MapPieces.rect_cells(upper["area"]):
		if MapGenerator.kind_in(grid, cell) != WallKind.AIR:
			continue
		if MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return MapGenerator.kind_in(grid, cell + way) == WallKind.EMPTY):
			out += 1
			if MapGenerator.kind_in(grid, cell + down) not in [WallKind.EMPTY, WallKind.HATCH]:
				blocked.append(cell + down)
	_check("%s: %d cells where one walks out, not free below: %s" % [name, out, blocked.slice(0, 6)], out == 16 and blocked.is_empty())


## One gets everywhere on foot and over the stairs, on each floor also without leaving it.
func _reachable(name: String, grid: PackedByteArray) -> void:
	var canvas := MapCanvas.new(0)
	canvas.grid = grid
	var labels: PackedInt32Array = canvas._label_regions()[0]
	for level: Dictionary in MapGenerator.levels:
		var apart := {}
		for cell in MapPieces.rect_cells(level["area"]):
			var label := labels[MapGenerator.index(cell.x, cell.y)]
			if label >= 0 and MapGenerator.kind_in(grid, cell) != WallKind.AIR:
				apart[label] = apart.get(label, 0) + 1
		_check("%s: %s in %s pieces" % [name, level["name"], apart], apart.size() == (2 if level["level"] == 1 else 1))


static func _of(counts: Array, kind: int, by := 1) -> Array:
	return counts.map(func(here: Dictionary) -> int: return here.get(kind, 0) / by)


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
