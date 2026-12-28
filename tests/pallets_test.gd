extends SceneTree
## No pallet stands alone: on every map there is something at both ends of it (one could just run round
## it otherwise), and nothing in its gap.
## Run: godot --headless --path . --script tests/pallets_test.gd [-- layout:seed ...]

var _failed := 0


func _init() -> void:
	var maps := Array(OS.get_cmdline_user_args())
	if maps.is_empty():
		maps = ["0:1", "1:1", "2:1", "2:2", "3:1", "3:2", "-1:3", "-1:5", "-20:1", "-20:2", "-20:5", "-21:1", "-22:1", "-23:1", "-24:1", "-25:1", "-30:1", "-32:1", "-34:1", "-35:1"]
	for map: String in maps:
		var grid := MapGenerator.generate(int(map.get_slice(":", 1)), 0, int(map.get_slice(":", 0)))
		_pallets("%s, seed %s" % [MapGenerator.layout_name, map.get_slice(":", 1)], grid)
	print("pallets_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


## Something at both ends of every pallet, and nothing that stands in its gap.
func _pallets(name: String, grid: PackedByteArray) -> void:
	var wrong: Array = []
	for i in grid.size():
		var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
		if MapGenerator.kind_in(grid, cell) != WallKind.PALLET or MapGenerator.free_piece_cells.has(cell):
			continue
		var held := [Vector2i.RIGHT, Vector2i.DOWN].any(func(way: Vector2i) -> bool:
			var ends: Array = [cell, cell]
			while MapGenerator.kind_in(grid, ends[0]) == WallKind.PALLET:
				ends[0] -= way
			while MapGenerator.kind_in(grid, ends[1]) == WallKind.PALLET:
				ends[1] += way
			return MapGenerator.holds_pallet(grid, ends[0]) and MapGenerator.holds_pallet(grid, ends[1]))
		var corner := Vector2(cell) * Rules.CELL_SIZE + Vector2(1.5, 1.5) # (that much may reach in: outlines)
		var gap := PackedVector2Array([corner, corner + Vector2(13, 0), corner + Vector2(13, 13), corner + Vector2(0, 13)])
		if not held or MapGenerator.free_pieces.any(func(piece: Dictionary) -> bool:
				var half: Vector2 = piece["half"]
				if corner.distance_to(piece["position"]) > half.length() + 24.0:
					return false
				var body := Transform2D(piece["rotation"], piece["position"]) * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
				return not Geometry2D.intersect_polygons(gap, body).is_empty()):
			wrong.append(cell)
	_check("%s: pallets with nothing beside or in their gap: %s" % [name, wrong], wrong.is_empty())


func _check(what: String, passed: bool) -> void:
	print("%s %s" % ["ok  " if passed else "FAIL", what])
	_failed += int(not passed)
