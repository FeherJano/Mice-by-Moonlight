extends SceneTree
## The random suburb (NeighborhoodTheme) and the forest (WoodlandTheme), in every size: streets and
## furnished houses; trees of many kinds, a camp, a forester's house; stairs and the basement, everything
## a match needs, all of it reachable, no gap too narrow; the flowers can be trampled down.
## Run: godot --headless --path . --script tests/outdoor_test.gd [-- suburb|forest|farm size seed ...]

const GENERATORS_AT_MOST_BELOW := 2

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_maze_tiles()
	var maps: Array = [["suburb", 0, 1], ["suburb", 1, 3], ["suburb", 2, 5], ["forest", 0, 1], ["forest", 1, 2], ["forest", 1, 3], ["forest", 2, 4], ["farm", 0, 1], ["farm", 1, 2], ["farm", 1, 3], ["farm", 2, 4]]
	if args.size() >= 3:
		maps = Array(args.slice(2)).map(func(text: String) -> Array: return [args[0], int(args[1]), int(text)])
	for map: Array in maps:
		_map(map[0], map[1], map[2])
	if args.is_empty():
		for layout in 3: # (the fourth is a building: warehouse_test)
			_preset(layout)
	print("%d checks failed" % _failed)
	quit(1 if _failed else 0)


func _map(style: String, size: int, map_seed: int) -> void:
	var begun := Time.get_ticks_msec()
	var options := {"size": size, "setting": MapGenerator.Setting.OUTDOOR, "outdoor_style": style}
	var grid := MapGenerator.generate(map_seed, 0, -1, options)
	var took := Time.get_ticks_msec() - begun
	var name := "%s, size %d, seed %d" % [style, size, map_seed]
	var things := {}
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece.has("look"):
			var kind: String = (piece["look"] as String).get_slice("_", 0)
			things[kind] = things.get(kind, 0) + 1
	if style == "suburb":
		var houses := MapGenerator.coats.size()
		var cars := 0
		for make: String in ["sedan", "hatch", "estate", "pickup", "van", "cabrio"]:
			cars += things.get(make, 0)
		_check("%s: %d painted buildings, %d cars, made in %d ms" % [name, houses, cars, took], houses >= 2 and cars >= 2)
		_check("%s: furnished %s" % [name, things], ["counter", "bed", "street"].all(func(kind: String) -> bool: return things.has(kind)) \
			and ["wardrobe", "sofa", "dining", "bathtub", "fireplace"].filter(func(kind: String) -> bool: return things.has(kind)).size() >= 3)
		_check("%s: %d streets" % [name, MapGenerator.surfaces.size()], MapGenerator.surfaces.any(func(surface: Dictionary) -> bool: return surface["kind"] == "road"))
	elif style == "farm":
		var fields: Array = MapGenerator.floors.filter(func(floor_here: Dictionary) -> bool: return floor_here["kind"].begins_with("field_")).map(
			func(floor_here: Dictionary) -> String: return floor_here["kind"])
		var sown := 0
		for i in grid.size():
			sown += 1 if grid[i] & WallKind.KIND_MASK == WallKind.WHEAT else 0
		_check("%s: made in %d ms, fields %s, %d cells of crops" % [name, took, fields, sown], fields.size() >= 4 and fields.any(func(kind: String) -> bool: return kind.begins_with("field_wheat"))
			and sown > MapGenerator.ground_size.x * MapGenerator.ground_size.y * 0.025)
		_check("%s: a farmyard %s" % [name, things], ["silo", "pump", "bed", "strawman", "tractor"].all(func(kind: String) -> bool: return things.has(kind)) and things.has("hay"))
		_check("%s: a floor above the farmhouse" % name, MapGenerator.levels.any(func(level: Dictionary) -> bool: return level["level"] == 1))
	else:
		var trees: Array = things.keys().filter(func(kind: String) -> bool: return kind in ["oak", "maple", "willow", "pine", "birch", "dead"])
		_check("%s: made in %d ms, trees %s" % [name, took, trees], trees.size() >= 3)
		var lilies: Array = MapGenerator.flats.filter(func(flat: Dictionary) -> bool: return flat["look"].begins_with("lily"))
		_check("%s: none of %d lilies on a boat" % [name, lilies.size()], not lilies.any(func(lily: Dictionary) -> bool:
			return WoodlandTheme.on_a_boat(lily["at"] / Rules.CELL_SIZE, 0.9)))
		_check("%s: a camp and a house %s" % [name, things], (things.has("tent") or things.get("bed", 0) >= 3) and things.has("campfire") and things.has("plank") and things.has("gun") and not things.has("counter"))
	var counts := {}
	var below := 0
	for i in grid.size():
		var kind := grid[i] & WallKind.KIND_MASK
		counts[kind] = counts.get(kind, 0) + 1
		if kind == WallKind.GENERATOR and MapGenerator.level_at(Vector2i(i % MapGenerator.width, i / MapGenerator.width)) != MapGenerator.levels[0]:
			below += 1
	_check("%s: %d generators, %d on other floors" % [name, MapGenerator.count_generators(grid), below / 4],
		MapGenerator.count_generators(grid) == Rules.GENERATOR_COUNT and below <= GENERATORS_AT_MOST_BELOW * 4)
	_check("%s: hooks %d, gates %d, hatch %d, chests %d, lockers %d" % [name, counts.get(WallKind.HOOK, 0), counts.get(WallKind.GATE_SWITCH, 0),
		counts.get(WallKind.HATCH, 0), counts.get(WallKind.CHEST, 0), counts.get(WallKind.LOCKER, 0)],
		counts.get(WallKind.HOOK, 0) >= 4 and counts.get(WallKind.GATE_SWITCH, 0) == 2 and counts.get(WallKind.HATCH, 0) == 1 and counts.get(WallKind.CHEST, 0) >= 2 and counts.get(WallKind.LOCKER, 0) >= 4)
	var levels: Array = MapGenerator.levels.map(func(level: Dictionary) -> String: return level["name"])
	_check("%s: one basement %s" % [name, levels], levels.count("Basement") == 1)
	var inside := {}
	for cell in MapPieces.rect_cells(MapGenerator.levels[levels.find("Basement")]["area"]):
		var kind := grid[MapGenerator.index(cell.x, cell.y)] & WallKind.KIND_MASK
		inside[kind] = inside.get(kind, 0) + 1
	_check("%s: in the basement %s" % [name, inside], inside.get(WallKind.LOCKER, 0) == 8 and inside.get(WallKind.CHEST, 0) == 1 and inside.get(WallKind.HOOK_QUAD, 0) == 1)
	var from := _basement_from(grid)
	_check("%s: a shack, the basement under the %s" % [name, from], from in ["shack", "house"])
	_check("%s: the shack is as it should be" % name, _is_a_shack(grid))
	_check("%s: big loops %s" % [name, MapGenerator.mazes], not MapGenerator.mazes.is_empty() or style == "suburb" and size == 0) # (a small suburb is all gardens)
	var blocked := []
	for meadow: Rect2i in MapGenerator.meadows:
		blocked.append_array(NeighborhoodTheme.meadow_cells(meadow).filter(func(cell: Vector2i) -> bool: return grid[MapGenerator.index(cell.x, cell.y)] & WallKind.KIND_MASK != WallKind.EMPTY))
	_check("%s: open spaces %s, nothing in the way there %s" % [name, MapGenerator.meadows, blocked.slice(0, 3)], blocked.is_empty() and (not MapGenerator.meadows.is_empty() or style == "suburb"))
	var stuck := MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: # (a car half in a garage)
		if not ["sedan", "hatch", "estate", "pickup", "van", "cabrio"].has((piece.get("look", "") as String).get_slice("_", 0)):
			return false
		var roofed: int = piece["on"].filter(func(cell: Vector2i) -> bool: return grid[MapGenerator.index(cell.x, cell.y)] & WallKind.INDOOR != 0).size()
		return roofed > 0 and roofed < piece["on"].size()).map(func(piece: Dictionary) -> Vector2: return piece["position"] / Rules.CELL_SIZE)
	_check("%s: no car in a wall %s" % [name, stuck], stuck.is_empty())
	var far := NeighborhoodTheme.emptiness(grid, MapGenerator.ground_size)
	var barest := 0
	for i in far.size():
		if far[i] > far[barest]:
			barest = i
	_check("%s: something near everywhere, at most %.1f cells away (%s)" % [name, far[barest], Vector2i(barest % MapGenerator.ground_size.x, barest / MapGenerator.ground_size.x)], far[barest] <= (14.0 if style == "forest" else 16.5)) # (a crossroads is wider)
	var most := 0 # (NeighborhoodTheme._with_few_vaults())
	for coat: Array in MapGenerator.coats:
		var cells := MapPieces.rect_cells(coat[0]).filter(func(cell: Vector2i) -> bool: return WallKind.is_vault(grid[MapGenerator.index(cell.x, cell.y)] & WallKind.KIND_MASK) and grid[MapGenerator.index(cell.x, cell.y)] & WallKind.KIND_MASK != WallKind.PALLET)
		most = maxi(most, cells.size() / 2)
	var vaults: int = (counts.get(WallKind.WINDOW, 0) + counts.get(WallKind.FENCE_VAULT, 0)) / 2
	_check("%s: %d vaults, at most %d on a floor of a house, %d pallets" % [name, vaults, most, counts.get(WallKind.PALLET, 0) / 3],
		most <= 2 and vaults <= counts.get(WallKind.PALLET, 0) / 3)
	var pallets := 0
	var tiles := MapGenerator.ground_size.x * MapGenerator.ground_size.y / 1600.0
	pallets += counts.get(WallKind.PALLET, 0) / 3
	_check("%s: %.2f pallets a tile" % [name, pallets / tiles], pallets / tiles >= 0.6)
	var world := WorldMap.new()
	root.add_child(world)
	world.build(grid)
	var loose := world._objects.filter(func(piece: Dictionary) -> bool: # (a chest shows its back to a wall)
		return piece["kind"] == WallKind.CHEST and not piece["free"] and not WallKind.is_support(world.kind_at(piece["cells"].position - piece["facing"]))).map(func(piece: Dictionary) -> Rect2i: return piece["cells"])
	_check("%s: the chests' backs to a wall %s" % [name, loose], loose.is_empty())
	var gaps := TightGaps.find(world).map(func(gap: Dictionary) -> String:
		return "%s - %s at %s, %.1f px" % [gap["a"], gap["b"], (gap["at"] / Rules.CELL_SIZE).round(), gap["wide"]])
	_check("%s: no gap too narrow %s" % [name, gaps.slice(0, 4)], gaps.is_empty())
	if style == "suburb":
		_check("%s: %d cells of flowers to trample down" % [name, world._beds.size()], world._beds.size() >= 9 and world.trample(world._beds.keys()[0])
			and not world.trample(world._beds.keys()[0]))
	world.free()
	var canvas := MapCanvas.new(0) # (last: it clears what MapGenerator knows of the map)
	canvas.grid = grid
	var labelled: Array = canvas._label_regions()
	canvas._leave_corners(labelled[0], labelled[1]) # (behind a locker across a corner)
	var regions := []
	var floors := {} # (the air round an upper floor is a region of its own, or joined to it where the wall is broken out)
	for i in grid.size():
		if labelled[0][i] >= 0 and grid[i] & WallKind.KIND_MASK != WallKind.AIR:
			floors[labelled[0][i]] = true
	for region: int in floors:
		regions.append(labelled[1][region])
	_check("%s: everything can be reached %s" % [name, regions], regions.size() == levels.size())


## The rows of the loops are whole: equally long, every pallet's gap three cells, every vault two.
func _maze_tiles() -> void:
	for name: String in MazeTiles.TILES.keys() + ["shack"]:
		var rows: Array = MazeTiles.TILES.get(name, MazeTiles.SHACK)
		var text := "".join(rows)
		_check("%s: whole, a vault or a pallet in it" % name, rows.all(func(row: String) -> bool: return row.length() == rows[0].length())
			and rows[0].length() == (17 if name == "shack" else 22 if name == "western gym" else 21) and text.count("p") in ([0] if name == "shack" else [3] if name not in ["T and L walls", "double window gym"] else [0]) \
			and text.count("v") + text.count("w") in ([4] if name in ["T and L walls", "double window gym", "western gym"] else [0, 2]))


## The shack: a window, a pallet in one of the two ways in, two lockers.
func _is_a_shack(grid: PackedByteArray) -> bool:
	var inside: Rect2i = MapGenerator.floors.filter(func(floor_here: Dictionary) -> bool: return floor_here.has("shack"))[0]["rect"]
	var counts := {}
	var open := 0
	for cell in MapPieces.rect_cells(inside.grow(1)):
		var kind := grid[cell.y * MapGenerator.width + cell.x] & WallKind.KIND_MASK
		if kind == WallKind.EMPTY and not inside.has_point(cell):
			open += 1
		counts[kind] = counts.get(kind, 0) + 1
	return open == 3 and inside.size == Vector2i(15, 15) and counts.get(WallKind.WINDOW, 0) == 2 and counts.get(WallKind.PALLET, 0) == 3 and counts.get(WallKind.LOCKER, 0) >= 3


## What the basement opens from: the map's "shack", a "house", or "" (the open ground, or there is no shack).
func _basement_from(grid: PackedByteArray) -> String:
	var shacks := MapGenerator.floors.filter(func(floor_here: Dictionary) -> bool: return floor_here.has("shack"))
	if shacks.size() != 1:
		return ""
	for stairs: Dictionary in MapGenerator.staircases:
		if not stairs["up"] and MapGenerator.levels.any(func(level: Dictionary) -> bool: return level["name"] == "Basement" and level["area"] == stairs["b_area"]):
			var cell := Vector2i((stairs["mouth_a"] / Rules.CELL_SIZE).floor())
			if shacks[0]["rect"].has_point(cell):
				return "shack"
			return "house" if grid[cell.y * MapGenerator.width + cell.x] & WallKind.INDOOR else ""
	return ""


## The presets: the same place in every match, only the generators and the like move; a dirty
## cellar with no grass in it.
func _preset(layout: int) -> void:
	var places: Array = []
	var generators: Array = []
	for map_seed in [1, 2]:
		var grid := MapGenerator.generate(map_seed, 0, layout)
		var from := _basement_from(grid)
		_check("%s: a shack, the basement under the %s" % [MapGenerator.layout_name, from], from in ["shack", "house"])
		places.append(MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece.has("look")).map(
			func(piece: Dictionary) -> Array: return [piece["look"], piece["position"], piece["rotation"]]) + MapGenerator.levels)
		var found: Array = []
		for i in grid.size():
			if grid[i] & WallKind.KIND_MASK == WallKind.GENERATOR:
				found.append(i)
		generators.append(found)
		_check("%s, seed %d: %d generators" % [MapGenerator.layout_name, map_seed, MapGenerator.count_generators(grid)], MapGenerator.count_generators(grid) == Rules.GENERATOR_COUNT)
		for level: Dictionary in MapGenerator.levels:
			if level["level"] < 0:
				var floor_kind := MapGenerator.floor_at(level["area"].get_center())
				_check("%s: %s in the %s" % [MapGenerator.layout_name, floor_kind, level["name"]], floor_kind == "cellar_floor")
		if MapLayouts.LAYOUTS[layout].get("farmhouse", "") == "middle":
			var size := MapGenerator.ground_size
			var house: Array = MapGenerator.coats.filter(func(coat: Array) -> bool: return (coat[0] as Rect2i).grow(3).has_point(size / 2))
			_check("%s: the farmhouse is in the middle" % MapGenerator.layout_name, not house.is_empty())
			var porch: Array = MapGenerator.floors.filter(func(on: Dictionary) -> bool: return on["kind"] == "deck" and (on["rect"] as Rect2i).grow(30).has_point(size / 2))
			_check("%s: its porch is on the south side" % MapGenerator.layout_name, not porch.is_empty() and porch.all(func(on: Dictionary) -> bool: return on["rect"].position.y > size.y / 2))
			var holes := MapGenerator.flats.filter(func(thing: Dictionary) -> bool: return (thing["look"] as String).begins_with("hole_rim"))
			_check("%s: %d holes in the upper floor" % [MapGenerator.layout_name, holes.size()], holes.size() >= 3)
			var barns := MapGenerator.floors.filter(func(on: Dictionary) -> bool: return on["kind"] == "straw")
			_check("%s: %d barns and stables, none by the house" % [MapGenerator.layout_name, barns.size()], barns.size() >= 4
				and barns.all(func(on: Dictionary) -> bool: return not (on["rect"] as Rect2i).intersects(Rect2i(size / 2, Vector2i.ZERO).grow_individual(31, 22, 31, 22))))
			var shack: Array = MapGenerator.floors.filter(func(on: Dictionary) -> bool: return on.has("shack"))
			var at: Vector2i = shack[0]["rect"].get_center() if shack else size / 2
			_check("%s: the shack is in a corner, over the basement" % MapGenerator.layout_name,
				from == "shack" and mini(at.x, size.x - at.x) < 30 and mini(at.y, size.y - at.y) < 30)
		var world := WorldMap.new()
		root.add_child(world)
		world.build(grid)
		var gaps := TightGaps.find(world)
		_check("%s, seed %d: no gap too narrow (%d)" % [MapGenerator.layout_name, map_seed, gaps.size()], gaps.is_empty())
		world.free()
	_check("%s: the same %d things in each match" % [MapGenerator.layout_name, places[0].size()], places[0] == places[1])
	_check("%s: but the generators move" % MapGenerator.layout_name, generators[0] != generators[1])


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
