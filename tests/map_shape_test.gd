extends SceneTree
## The outlines of the random maps (MapShape): of every style most are no rectangle, about as large
## as a plain one, in one piece, reaching all sides, with nothing built outside, everything on them
## and no large part of them bare. The presets keep theirs.
## Run: godot --headless --path . --script tests/map_shape_test.gd [-- layout style seed]

const SEEDS := 40
const BARE := 24 ## Cells: no free square of this size anywhere outdoors but on streets.

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3:
		_built(int(args[0]), args[1], int(args[2]))
	else:
		_rows()
		for one: Array in [[-1, "suburb", 1], [-1, "suburb", 11], [-35, "", 4], [-32, "", 1], [-30, "", 2], [-34, "", 1], [-20, "", 2], [-20, "", 6], [-24, "", 2]]:
			_built(one[0], one[1], one[2])
		for layout in MapLayouts.LAYOUTS.size():
			MapGenerator.generate(1, 0, layout)
			_check("preset %s: a rectangle" % MapGenerator.layout_name, MapGenerator.outside.is_empty())
	print("map_shape_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


## The shapes alone, for the map types that are built tile by tile.
func _rows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for wanted: int in [9, 12, 16, 20, 30]:
		var shaped := 0
		var sound := true
		var looks := {}
		for k in SEEDS:
			var rows := MapShape.rows(rng, wanted, 2)
			var gone := {}
			var size := Vector2i(rows[0].length(), rows.size())
			for tile in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, size)):
				if rows[tile.y][tile.x] == ".":
					gone[tile] = true
			shaped += 0 if gone.is_empty() else 1
			looks[rows] = true
			sound = sound and MapShape._in_one_piece(gone, size, 2) and MapShape._reaches_all_sides(gone, size) and absi(size.x * size.y - gone.size() - wanted) <= maxi(roundi(wanted * 0.2), 1)
		_check("%d tiles: %d of %d no rectangle, %d different" % [wanted, shaped, SEEDS, looks.size()], shaped > SEEDS / 2 and looks.size() > SEEDS / 4)
		_check("%d tiles: in one piece, as large as wanted" % wanted, sound)


func _built(layout: int, style: String, map_seed: int) -> void:
	var grid := MapGenerator.generate(map_seed, 0, layout, {"size": 1, "setting": 1, "outdoor_style": style} if style != "" else {"size": 1})
	var name := "%s, seed %d" % [MapGenerator.layout_name, map_seed]
	var solid := {}
	for cell in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, MapGenerator.ground_size)):
		if MapGenerator.kind_in(grid, cell) == WallKind.BORDER:
			solid[cell] = true
	var share := float(solid.size()) / (MapGenerator.ground_size.x * MapGenerator.ground_size.y)
	_check("%s: %.0f%% of its rectangle is outside" % [name, share * 100], share > 0.05 and share < 0.6)
	var stray := MapPieces.rect_cells(Rect2i(Vector2i.ZERO, MapGenerator.ground_size)).filter(func(cell: Vector2i) -> bool: return MapShape.is_outside(cell) and not solid.has(cell) and MapGenerator.kind_in(grid, cell) not in [WallKind.GATE, WallKind.GATE_SWITCH])
	_check("%s: nothing stands outside %s" % [name, stray.slice(0, 4)], stray.is_empty())
	var lost := MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return solid.has(Vector2i((piece["position"] / Rules.CELL_SIZE).floor())))
	_check("%s: no thing in the cliffs (%d)" % [name, lost.size()], lost.is_empty())
	_check("%s: all generators" % name, MapGenerator.count_generators(grid) >= Rules.GENERATOR_COUNT)
	if layout > MapLayouts.INDOOR and layout != -1 or layout <= MapLayouts.INDOOR and layout > MapLayouts.STYLED:
		return
	# How far the next thing is (from the edge, too), by squares growing up and left.
	var taken := {}
	for piece: Dictionary in MapGenerator.free_pieces:
		taken[Vector2i((piece["position"] / Rules.CELL_SIZE).floor())] = true
	var square := {}
	var widest := 0
	var where := Vector2i.ZERO
	for cell in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, MapGenerator.ground_size)):
		if MapGenerator.kind_in(grid, cell) != WallKind.EMPTY or taken.has(cell) or MapGenerator.is_paved(cell):
			continue
		square[cell] = 1 + mini(square.get(cell + Vector2i.LEFT, 0), mini(square.get(cell + Vector2i.UP, 0), square.get(cell - Vector2i.ONE, 0)))
		if square[cell] > widest:
			widest = square[cell]
			where = cell
	_check("%s: the barest place %d cells wide, up to %s" % [name, widest, where], widest < BARE)


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
