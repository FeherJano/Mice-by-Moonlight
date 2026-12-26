extends Node
## Random maps with the options of the lobby (MatchSetup): each does what it says, and
## every map can be played (enough generators and hooks, gates, the hatch).

var _failed := 0


func _ready() -> void:
	var normal := _look({})
	for size in 3:
		for setting in 3:
			var seen := _look({"size": size, "setting": setting}, 2)
			print("size %d setting %d: %s" % [size, setting, seen])
			_check("size %d setting %d can be played" % [size, setting], seen["fewest generators"] >= 5 and seen["fewest hooks"] >= 4 and seen["gates"])
	var small := _look({"size": 0})
	var large := _look({"size": 2})
	_check("small %d, medium %d, large %d cells" % [small["area"], normal["area"], large["area"]],
		small["area"] < normal["area"] and normal["area"] < large["area"])
	var outdoor := _look({"setting": 1})
	var indoor := _look({"setting": 2})
	_check("indoor floor: %.2f outdoors, all of it (%.2f) indoors" % [outdoor["indoor"], indoor["indoor"]],
		outdoor["indoor"] < 0.3 and indoor["indoor"] > 0.99)
	_buildings()
	var few := _look({"pallets": 0})
	var many := _look({"pallets": 2})
	_check("pallets: %.1f, %.1f, %.1f" % [few["pallets"], normal["pallets"], many["pallets"]],
		few["pallets"] < normal["pallets"] and normal["pallets"] < many["pallets"])
	var hills := [_look({"hills": 0})["hills"], normal["hills"], _look({"hills": 2})["hills"]]
	_check("hills: %s" % [hills], hills[0] == 0.0 and hills[1] >= 1.0 and hills[2] > hills[1])
	var chests := [_look({"chests": 0})["chests"], normal["chests"], _look({"chests": 6})["chests"]]
	_check("chests: %s" % [chests], chests[0] < chests[1] * 0.6 and chests[2] > chests[1])
	_check("the same seed, the same map", MapGenerator.generate(7, MapGenerator.MapType.SUBURB, -1, {"size": 2})
		== MapGenerator.generate(7, MapGenerator.MapType.SUBURB, -1, {"size": 2}))
	_check("a random chase map too", MapGenerator.generate(7, MapGenerator.MapType.SUBURB, MapLayouts.CHASE_RANDOM)
		== MapGenerator.generate(7, MapGenerator.MapType.SUBURB, MapLayouts.CHASE_RANDOM))
	for size in 3:
		var fewest := INF
		for map_seed in 6:
			var grid := MapGenerator.generate(map_seed, MapGenerator.MapType.SUBURB, MapLayouts.CHASE_RANDOM, {"size": size})
			fewest = minf(fewest, _pallets(grid) / float(MapGenerator.width * MapGenerator.height) * 1600.0)
		_check("a chase map of size %d: at least %.2f pallets a tile" % [size, fewest], fewest >= 0.5)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


## Every kind of building: a floor everywhere, nothing that grows, enough to run around,
## the same from the same seed; and outdoors nothing of it is left.
func _buildings() -> void:
	const OUTDOORS := [WallKind.TREE, WallKind.HEDGE, WallKind.TALL_HEDGE, WallKind.BUSH, WallKind.WHEAT, WallKind.HILL, WallKind.LOG_WALL,
		WallKind.WOOD_FENCE, WallKind.PICKET_FENCE]
	for k in IndoorTheme.BUILDINGS.size():
		var fewest := INF
		var windows := INF
		var grown := 0
		var bare := 0
		var same := true
		for map_seed in 3:
			var grid := MapGenerator.generate(map_seed, MapGenerator.MapType.SUBURB, MapLayouts.INDOOR - k)
			var tiles := MapGenerator.ground_size.x * MapGenerator.ground_size.y / 1600.0
			fewest = minf(fewest, _pallets(grid) / tiles)
			windows = minf(windows, _kinds(grid, WallKind.WINDOW) / 2.0 / tiles)
			for kind: int in OUTDOORS:
				grown += _kinds(grid, kind)
			for y in range(0, MapGenerator.height, 7):
				for x in range(0, MapGenerator.width, 7):
					if MapGenerator.kind_in(grid, Vector2i(x, y)) != WallKind.BORDER and MapGenerator.floor_at(Vector2i(x, y)) == "":
						bare += 1
			if map_seed == 0:
				same = grid == MapGenerator.generate(0, MapGenerator.MapType.SUBURB, MapLayouts.INDOOR - k)
		_check("%s: at least %.1f pallets and %.1f windows a tile, %d cells of things that grow, %d without a floor" % [
			MapGenerator.layout_name, fewest, windows, grown, bare], fewest >= 1.0 and windows >= 0.5 and grown == 0 and bare == 0 and same)
	MapGenerator.generate(1, MapGenerator.MapType.SUBURB, 0)
	_check("outdoors no building is left", MapGenerator.building == "" and MapGenerator.floors.is_empty() and MapGenerator.floor_marks.is_empty())


func _pallets(grid: PackedByteArray) -> int:
	return _kinds(grid, WallKind.PALLET) / 3


func _kinds(grid: PackedByteArray, kind: int) -> int:
	var found := 0
	for value in grid:
		if value & WallKind.KIND_MASK == kind:
			found += 1
	return found


## What a few random maps with `options` hold on average.
func _look(options: Dictionary, seeds := 5) -> Dictionary:
	var seen := {"area": 0.0, "indoor": 0.0, "pallets": 0.0, "hills": 0.0, "chests": 0.0,
		"fewest generators": 99, "fewest hooks": 99, "gates": true, "ms": 0}
	for map_seed in seeds:
		var start := Time.get_ticks_msec()
		var grid := MapGenerator.generate(100 + map_seed, MapGenerator.MapType.SUBURB, -1, options)
		seen["ms"] = maxi(seen["ms"], Time.get_ticks_msec() - start)
		var ground := MapGenerator.ground_size
		var indoor := 0
		for y in ground.y:
			for x in ground.x:
				if grid[MapGenerator.index(x, y)] & WallKind.INDOOR:
					indoor += 1
		seen["area"] += ground.x * ground.y / float(seeds)
		seen["indoor"] += indoor / float(ground.x * ground.y) / seeds
		seen["pallets"] += _pallets(grid) / float(seeds)
		seen["hills"] += MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == WallKind.HILL).size() / float(seeds)
		seen["chests"] += _kinds(grid, WallKind.CHEST) / float(seeds)
		seen["fewest generators"] = mini(seen["fewest generators"], _kinds(grid, WallKind.GENERATOR) / 4)
		seen["fewest hooks"] = mini(seen["fewest hooks"], _kinds(grid, WallKind.HOOK) + _kinds(grid, WallKind.HOOK_QUAD))
		if _kinds(grid, WallKind.GATE_SWITCH) < 2 or _kinds(grid, WallKind.HATCH) < 1:
			seen["gates"] = false
	return seen


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
