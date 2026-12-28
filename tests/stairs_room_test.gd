extends SceneTree
## On every map: before both ends of every staircase, on the level one steps off
## onto, MapCanvas.LANDING cells of open floor as wide as the stairs.
## Run: godot --headless --path . --script tests/stairs_room_test.gd [-- layout seed ...]

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var maps: Array = [[0, 1], [0, 2], [1, 1], [1, 2], [2, 1], [2, 2], [3, 1], [5, 1], [5, 2], [1, 3], [1, 4], [MapLayouts.TEST, 1], [MapLayouts.TUTORIAL, 1], [-1, 4], [-1, 5], [-1, 9], [-1, 24], [-1, 126], [-20, 1], [-21, 1], [-22, 1], [-23, 1], [-24, 1], [-24, 2], [-24, 3], [-25, 1], [-30, 1], [-31, 1], [-32, 1], [-33, 1], [-34, 1]]
	if args.size() >= 2:
		maps = Array(args.slice(1)).map(func(text: String) -> Array: return [int(args[0]), int(text)])
	for pair: Array in maps:
		var grid := MapGenerator.generate(pair[1], 0, pair[0])
		var below := MapGenerator.staircases.filter(func(stairs: Dictionary) -> bool: return not stairs["up"]).size()
		_check("%s, seed %d: a way down and %d staircases" % [MapGenerator.layout_name, pair[1], MapGenerator.staircases.size()], below >= 1)
		for stairs: Dictionary in MapGenerator.staircases:
			for on_b in [false, true]:
				var room := _room(grid, stairs, on_b)
				_check("%s, seed %d: stairs %s, %s end at %s: %d cells before it" % [MapGenerator.layout_name, pair[1],
					"up" if stairs["up"] else "down", "far" if on_b else "near", stairs["shape"]["open_b" if on_b else "open_a"][0], room],
					room >= MapCanvas.LANDING)
	print("stairs_room_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


## How many rows of open floor there are before an end.
func _room(grid: PackedByteArray, stairs: Dictionary, on_b: bool) -> int:
	var shape: Dictionary = stairs["shape"]
	var cells := MapCanvas.landing(shape, on_b)
	var offset: Vector2i = stairs["offset"] if on_b else Vector2i.ZERO
	var rows := 0
	var wide: int = shape.get("width", MapCanvas.STAIRS_WIDTH)
	for k in range(0, cells.size(), wide):
		for cell: Vector2i in cells.slice(k, k + wide):
			var kind := MapGenerator.kind_in(grid, cell + offset)
			if not WallKind.is_passable(kind) or kind in [WallKind.AIR, WallKind.STAIRS]:
				return rows
		rows += 1
	return rows


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
