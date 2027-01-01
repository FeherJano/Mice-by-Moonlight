extends Node
## Random maps with the options of the lobby (MatchSetup): each does what it says, and
## every map can be played (enough generators and hooks, gates, the hatch).

var _failed := 0


func _ready() -> void:
	if name == "MapStylesTest": # (map_styles_test.tscn: a test of its own, so that the two run side by side)
		_buildings()
		_styles()
		print("%d checks failed" % _failed)
		get_tree().quit(1 if _failed > 0 else 0)
		return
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
	_check("indoor floor: %.2f outdoors, nearly all of it (%.2f) indoors, but for a yard" % [outdoor["indoor"], indoor["indoor"]],
		outdoor["indoor"] > 0.02 and outdoor["indoor"] < 0.3 and indoor["indoor"] > 0.8 and indoor["indoor"] < 0.99)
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


## Every style of the outdoor maps: the option brings it, it has a look of its own, a part under a
## roof, enough to run around, and is the same from the same seed.
func _styles() -> void:
	var asked := MatchSetup.OPTIONS["outdoor_style"]["names"].size() - 1 # (without "Any")
	_check("a style for each choice of the lobby (%d)" % asked, asked == MapGenerator.OUTDOOR_STYLES.size() and MapGenerator.OUTDOOR_STYLES.all(
		func(style: String) -> bool: return style == MapGenerator.SUBURB_STYLE or StyleTheme.STYLES.has(style)))
	var looks := {}
	var suburb := 0.0 # pallets a tile
	for choice in range(1, asked + 1):
		var indoor := INF
		var pallets := 0.0
		var things := INF
		for map_seed in 3:
			var grid := MapGenerator.generate(map_seed, MapGenerator.MapType.SUBURB, -1, {"setting": 1, "outdoor_style": MatchSetup.OPTIONS["outdoor_style"]["values"][choice]})
			looks[MapGenerator.style] = true
			var ground := MapGenerator.ground_size
			var roofed := 0
			var here := 0 # (without what is outside the map's shape)
			for y in range(0, ground.y, 2):
				for x in range(0, ground.x, 2):
					roofed += 4 if grid[MapGenerator.index(x, y)] & WallKind.INDOOR else 0
					here += 4 if MapGenerator.kind_in(grid, Vector2i(x, y)) != WallKind.BORDER else 0
			indoor = minf(indoor, roofed / float(here))
			pallets += _pallets(grid) / (here / 1600.0) / 3.0
			things = minf(things, MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == WallKind.CAR).size())
			if map_seed == 0:
				_check("%s: the same from the same seed" % MapGenerator.layout_name,
					grid == MapGenerator.generate(0, MapGenerator.MapType.SUBURB, -1, {"setting": 1, "outdoor_style": MatchSetup.OPTIONS["outdoor_style"]["values"][choice]}))
		if choice == 1:
			suburb = pallets
		_check("%s: at least %.2f of it under a roof, %.2f pallets a tile, %d big things" % [MapGenerator.layout_name, indoor, pallets, things],
			indoor > 0.01 and pallets >= minf(suburb * 0.75, NeighborhoodTheme.PALLETS_A_TILE) and things >= (4 if choice > 1 else 0))
	_check("each looks like nothing else %s" % [looks.keys()], looks.size() == asked)
	var building := {}
	for choice in range(1, MapGenerator.INDOOR_STYLES.size() + 1):
		MapGenerator.generate(1, MapGenerator.MapType.SUBURB, -1, {"setting": 2, "indoor_style": MatchSetup.OPTIONS["indoor_style"]["values"][choice]})
		building[MapGenerator.building] = true
	_check("and the building one asks for %s" % [building.keys()], building.size() == MapGenerator.INDOOR_STYLES.size() and not building.has(""))
	var names: Array = MatchSetup.layouts(MatchSetup.Mode.MATCH).map(func(choice: Array) -> String: return choice[0])
	_check("the maps on offer are the random one and the presets %s" % [names], names.size() == 1 + MapLayouts.LAYOUTS.size())


## Every kind of building: a floor everywhere, nothing that grows but in the yard, enough to run around,
## the same from the same seed; and outdoors nothing of it is left.
func _buildings() -> void:
	const OUTDOORS := [WallKind.TREE, WallKind.HEDGE, WallKind.TALL_HEDGE, WallKind.BUSH, WallKind.WHEAT, WallKind.HILL, WallKind.LOG_WALL,
		WallKind.WOOD_FENCE, WallKind.PICKET_FENCE]
	for k in IndoorTheme.BUILDINGS.size():
		var fewest := INF
		var windows := INF
		var grown := 0
		var yard := 0
		var bare := 0
		var same := true
		for map_seed in 3:
			var grid := MapGenerator.generate(map_seed, MapGenerator.MapType.SUBURB, MapLayouts.INDOOR - k)
			var tiles := MapGenerator.ground_size.x * MapGenerator.ground_size.y / 1600.0
			fewest = minf(fewest, _pallets(grid) / tiles)
			windows = minf(windows, _kinds(grid, WallKind.WINDOW) / 2.0 / tiles)
			for i in grid.size():
				if grid[i] & WallKind.KIND_MASK in OUTDOORS:
					var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
					if not MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return _in_yard(cell + way)):
						grown += 1
				elif i % 5 == 0 and _in_yard(Vector2i(i % MapGenerator.width, i / MapGenerator.width)):
					yard += 5
			for y in range(0, MapGenerator.height, 7):
				for x in range(0, MapGenerator.width, 7):
					if MapGenerator.kind_in(grid, Vector2i(x, y)) not in [WallKind.BORDER, WallKind.AIR] and MapGenerator.floor_at(Vector2i(x, y)) == "":
						bare += 1
			if map_seed == 0:
				same = grid == MapGenerator.generate(0, MapGenerator.MapType.SUBURB, MapLayouts.INDOOR - k)
		_check("%s: at least %.1f pallets and %.2f windows a tile, %d cells of yard, %d of things that grow elsewhere, %d without a floor" % [
			MapGenerator.layout_name, fewest, windows, yard, grown, bare], (yard > (600 if MapGenerator.building == "hospital" else 1000) or MapGenerator.building in ["warehouse", "laboratory"]) and fewest >= 1.0 and windows > 0.0 and windows < fewest and grown == 0 and bare == 0 and same)
	MapGenerator.generate(1, MapGenerator.MapType.SUBURB, 0)
	_check("outdoors no building is left", MapGenerator.building == "" and MapGenerator.floor_marks.is_empty())


## True if `cell` has the ground of a yard.
func _in_yard(cell: Vector2i) -> bool:
	return MapGenerator.floor_at(cell) in ["lawn", "gravel", "paving", "mud", "school_yard"]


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
		seen["fewest generators"] = mini(seen["fewest generators"], MapGenerator.count_generators(grid))
		seen["fewest hooks"] = mini(seen["fewest hooks"], _kinds(grid, WallKind.HOOK) + _kinds(grid, WallKind.HOOK_QUAD))
		if _kinds(grid, WallKind.GATE_SWITCH) < 2 or _kinds(grid, WallKind.HATCH) < 1:
			seen["gates"] = false
	return seen


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
