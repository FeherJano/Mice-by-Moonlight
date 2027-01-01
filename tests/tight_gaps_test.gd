extends SceneTree
## On every map: no gap between two walls or things that looks like a way through but is
## too narrow for a character (TightGaps), thin walls reach what they run into, and one
## sees through only short stretches of wall (glass, picket fence).
## Run: godot --headless --path . --script tests/tight_gaps_test.gd [-- layout seed ...]

const LONGEST := 90.0 ## pixels of glass or picket fence in one line
const GLASS_PLACES := 2 ## per level

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var maps: Array = [[0, 1], [0, 2], [1, 1], [1, 2], [2, 1], [2, 2], [3, 1], [3, 2], [4, 1], [4, 2], [5, 1], [5, 2], [6, 1], [6, 2], [MapLayouts.TEST, 1], [MapLayouts.TUTORIAL, 1], [-1, 4], [-1, 5], [-1, 9], [-1, 24], [-1, 126], [-20, 1], [-21, 1], [-22, 1], [-23, 1], [-24, 1], [-25, 1], [-26, 1], [-26, 2], [-30, 1], [-31, 1], [-32, 1], [-33, 1], [-34, 1]]
	if args.size() >= 2:
		maps = Array(args.slice(1)).map(func(text: String) -> Array: return [int(args[0]), int(text)])
	for pair: Array in maps:
		var world := WorldMap.new()
		root.add_child(world)
		world.build(MapGenerator.generate(pair[1], 0, pair[0]))
		var name := "%s, seed %d" % [MapGenerator.layout_name, pair[1]]
		var gaps := TightGaps.find(world).map(func(gap: Dictionary) -> String:
			return "%s - %s at %s, %.1f px" % [gap["a"], gap["b"], (gap["at"] / Rules.CELL_SIZE).round(), gap["wide"]])
		_check("%s: no gap too narrow to walk through %s" % [name, gaps.slice(0, 5)], gaps.is_empty())
		var longest := 0.0
		var glass := {} # level -> places
		for wall: Dictionary in world._walls:
			if wall["kind"] not in [WallKind.GLASS, WallKind.PICKET_FENCE]:
				continue
			longest = maxf(longest, wall["a"].distance_to(wall["b"]) + wall["thickness"])
			if wall["kind"] == WallKind.GLASS:
				var level: Rect2i = MapGenerator.level_at(Vector2i((wall["a"] / Rules.CELL_SIZE).floor()))["area"]
				glass[level] = glass.get(level, 0) + 1
		_check("%s: the longest see-through stretch is %.0f px" % [name, longest], longest <= LONGEST)
		if MapGenerator.building == "prison": # (the bars of its cells: every one short, but many)
			glass.clear()
		_check("%s: glass in %s places a level" % [name, glass.values()], glass.values().all(func(count: int) -> bool: return count <= GLASS_PLACES))
		world.free()
	print("tight_gaps_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
