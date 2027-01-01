class_name MapGenerator
extends RefCounted
## Procedural map generation entry point and grid helpers.
##
## A map is a width x height grid of WallKind ids in a flat PackedByteArray (index
## with index(x, y)). Generation is seeded and deterministic: every peer builds the
## same map from the same seed, so only the seed crosses the network.
##
## The seed picks a layout preset (MapLayouts): the map's shape in tiles and where
## the main building, the shack and the landmarks go. The map type (suburb, later
## hospital, prison, lab, forest, farmland ...) fills those slots and the ordinary
## tiles with its own objects, through MapCanvas; then MapCanvas.finish() repairs
## vaults and makes sure every walkable area is reachable.

enum MapType { SUBURB, TEST, CHASE, TUTORIAL, INDOOR, STYLE, NEIGHBORHOOD, WOODLAND, FARM, WAREHOUSE, HOSPITAL, SCHOOL, LABORATORY }

const THEME_SCRIPTS := {
	MapType.SUBURB: preload("res://scripts/map/themes/suburb_theme.gd"),
	MapType.TEST: preload("res://scripts/map/themes/test_theme.gd"),
	MapType.CHASE: preload("res://scripts/map/themes/chase_theme.gd"),
	MapType.TUTORIAL: preload("res://scripts/map/themes/tutorial_theme.gd"),
	MapType.INDOOR: preload("res://scripts/map/themes/indoor_theme.gd"),
	MapType.STYLE: preload("res://scripts/map/themes/style_theme.gd"),
	MapType.NEIGHBORHOOD: preload("res://scripts/map/themes/neighborhood_theme.gd"),
	MapType.WOODLAND: preload("res://scripts/map/themes/woodland_theme.gd"),
	MapType.FARM: preload("res://scripts/map/themes/farm_theme.gd"),
	MapType.WAREHOUSE: preload("res://scripts/map/themes/warehouse_theme.gd"),
	MapType.HOSPITAL: preload("res://scripts/map/themes/hospital_theme.gd"),
	MapType.SCHOOL: preload("res://scripts/map/themes/school_theme.gd"),
	MapType.LABORATORY: preload("res://scripts/map/themes/laboratory_theme.gd"),
}
const MAX_ATTEMPTS := 200

## Size of the current map in cells; set by generate() from the layout. The default
## is for small maps built by hand (tests).
static var width := Rules.MAP_WIDTH
static var height := Rules.MAP_HEIGHT
## Name of the layout the last generate() used.
static var layout_name := ""
## Outdoor ground shade of each tile of the last map (tile -> index into GROUND_COLORS).
static var tile_shades := {}
## The kind of building an indoor map is (a key of IndoorTheme.BUILDINGS), "" outdoors: it
## decides how everything looks (SpriteBank.skinned()).
static var building := ""
## The style of an outdoor map (a key of StyleTheme.STYLES), "" for the suburb and the presets: it
## decides how everything looks likewise.
static var style := ""
## The theme that built the map (a MapType), -1 for one from the editor: it decides what surrounds it (MapEdge).
static var theme_type := -1
## The floors of an indoor map and what is painted on the ground of a styled one, the later over
## the earlier: {rect: Rect2i (cells), kind: a picture in sprites/ground/, inside: true if it
## lies in a house of an outdoor map}, and lines painted on them: [Rect2 (pixels), Color].
static var floors: Array = []
static var floor_marks: Array = []
## Little things only for show that belong to a place: [what (MapLife), Vector2 (pixels)] each.
static var decor: Array = []
## Pictures that lie on the ground, over the floors (rugs, flower beds): {look: its name
## (SpriteBank.thing()), at: its middle (pixels), turn: radians}.
static var flats: Array = []
## Things with several pictures of the same size ("barrel", "barrel_2" and so on): add_thing()
## picks one of them by the spot, never the same twice running.
const VARIED := ["cartons", "carton", "barrel", "load", "load_tall", "load_drums", "empty_pallets", "crate", "crate_big", "drum", "drums", "rack", "rack_cold",
	"rack_tins", "conveyor", "meat_rail", "meat_table", "meat_blocks", "lab_table", "packets", "gas_bottles", "office_desk", "filing", "clothes_lockers", "electronics",
	"hospital_bed", "gurney", "ward_screen", "instrument_trolley", "medicine_cabinet", "specimen_tank", "mad_bench", "waiting_chairs", "big_plant", "rubble",
	"school_desk", "school_desk_tipped", "school_lockers", "hall_chairs", "library_case", "rubble_spill", "water_stain", "dead_leaves", "chalk_marks", "wall_crumbs",
	"server_bank", "mainframe", "lab_barrel", "lab_barrels", "cooling_crate", "mouse_cages", "scorch", "ash_drift"]
static var _varied := {} # name -> the number of its last picture on this map
## Houses painted in a colour outside: [Rect2i (cells, its walls included), Color].
static var coats: Array = []
## Walls, fences and crops drawn with a picture of their own: [Rect2i (cells), kind of wall, look]; the
## picture is fills/<look>.png, that of a vault in them objects/<window or fence_gap>_<look>.png.
static var wall_looks: Array = []
## Wide doors between the parts of a building: {cells: Array[Vector2i], generator: a cell of the one
## that powers it, or (-1, -1) if it stands open all the time}. See MatchObjects.rollers.
static var rollers: Array = []
static var _floor_grid := PackedByteArray() # cell -> its place in _floor_kinds
static var _floor_kinds: Array[String] = []
static var _floors_known := -1


static func _clear_building() -> void:
	building = ""
	style = ""
	theme_type = -1
	floors = []
	floor_marks = []
	decor = []
	flats = []
	_varied = {}
	coats = []
	wall_looks = []
	rollers = []
	_floors_known = -1


## The look of the walls of `kind` at `cell` (wall_looks), or "".
static func wall_look(kind: int, cell: Vector2i) -> String:
	for look_here: Array in wall_looks:
		if look_here[1] == kind and look_here[0].has_point(cell):
			return look_here[2]
	return ""


## The picture of the floor (or of the painted ground) at `cell`, or "".
static func floor_at(cell: Vector2i) -> String:
	if floors.is_empty() or not is_inside(cell):
		return ""
	if _floors_known != floors.size() or _floor_grid.size() != width * height:
		_floors_known = floors.size()
		_floor_grid = PackedByteArray()
		_floor_grid.resize(width * height)
		_floor_kinds = [""]
		for item: Dictionary in floors:
			if item["kind"] not in _floor_kinds:
				_floor_kinds.append(item["kind"])
			var rect: Rect2i = (item["rect"] as Rect2i).intersection(Rect2i(0, 0, width, height))
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					_floor_grid[index(x, y)] = _floor_kinds.find(item["kind"])
	return _floor_kinds[_floor_grid[index(cell.x, cell.y)]]


## True if this map is a building or has a style: its pictures are of its own.
static func look() -> String:
	return "indoor/" + building if building != "" else "outdoor/" + style if style != "" else ""


## Takes a ready grid (a map from the editor) as the current map: one level, no
## stairs, no painted ground.
static func use_grid(grid: PackedByteArray, size: Vector2i, name := "Custom map") -> PackedByteArray:
	width = size.x
	height = size.y
	ground_size = size
	layout_name = name
	ground_colors = GROUND_COLORS
	surfaces = []
	mazes = []
	meadows = []
	staircases = []
	_clear_free()
	_clear_building()
	levels = [{"name": "Ground floor", "level": 0, "area": Rect2i(Vector2i.ZERO, size), "anchor": Vector2i.ZERO}]
	tile_shades.clear()
	for y in ceili(float(size.y) / MapLayouts.TILE_SIZE):
		for x in ceili(float(size.x) / MapLayouts.TILE_SIZE):
			tile_shades[Vector2i(x, y)] = (x + y) % GROUND_COLORS.size()
	return grid


## A random map's layout: one of the shapes of MapLayouts.STREET_SHAPES, built
## by the suburb map type (NeighborhoodTheme) with nothing fixed: streets, houses and
## what is between them are made up and placed anew.
## `options` (MatchSetup.values_of()): the size picks the shapes, the setting and the style
## whether it is a building (IndoorTheme) and which, or which outdoor style (StyleTheme; with no
## setting at all: the suburb), SuburbTheme reads the rest.
static func random_layout(picker: RandomNumberGenerator, options := {}) -> Dictionary:
	var setting: int = options.get("setting", Setting.OUTDOOR)
	if setting == Setting.INDOOR or setting == Setting.ANY and picker.randf() < INDOOR_SHARE:
		var wanted: String = options.get("indoor_style", "")
		if wanted == "":
			wanted = INDOOR_STYLES[picker.randi_range(0, INDOOR_STYLES.size() - 1)]
		return indoor_layout(picker, IndoorTheme.BUILDINGS.keys().find(wanted), options)
	if options.has("setting"):
		var wanted: String = options.get("outdoor_style", "")
		if wanted == "": # (the suburb is one of them)
			wanted = OUTDOOR_STYLES[picker.randi_range(0, OUTDOOR_STYLES.size() - 1)]
		if wanted != SUBURB_STYLE:
			return style_layout(picker, wanted, options)
	var shapes: Array = MapLayouts.STREET_SHAPES[options.get("size", 1)]
	var shape: Dictionary = shapes[picker.randi_range(0, shapes.size() - 1)]
	var props := {}
	for prop: String in SuburbTheme.PROPS:
		if picker.randf() < 0.6:
			props[prop] = picker.randf_range(0.5, 3.0)
	if props.is_empty():
		props["bench"] = 1.0
	return {"name": "Random (%s)" % shape["name"], "theme": MapType.NEIGHBORHOOD, "random": true, "options": options,
		"rows": _roomy(picker, shape["rows"]), "wanted": _tiles_in(shape["rows"]), "walls": [], "props": props,
		"landmark": ["pool", "flower garden", "playground", "fountain", "kitchen garden"][picker.randi_range(0, 4)]}


## What the host may choose for a random map (MatchSetup.OPTIONS).
enum Setting { ANY, OUTDOOR, INDOOR }
const INDOOR_SHARE := 0.4 ## Of the random maps, if the host has no wish.
const SUBURB_STYLE := "suburb"
## The styles a host may choose, and "Any" chooses from. The others of StyleTheme.STYLES and
## IndoorTheme.BUILDINGS wait on the shelf: only the dev menu has them.
const OUTDOOR_STYLES := [SUBURB_STYLE, "forest", "snow", "farm"]
const INDOOR_STYLES := ["warehouse", "hospital", "laboratory", "school", "prison"]


## A random outdoor map in the style `which` (a key of StyleTheme.STYLES).
static func style_layout(picker: RandomNumberGenerator, which: String, options := {}) -> Dictionary:
	var own: Dictionary = StyleTheme.STYLES[which]
	var shapes: Array = MapLayouts.STREET_SHAPES[options.get("size", 1)] if own.has("theme") else \
		[MapLayouts.SMALL_SHAPES, MapLayouts.SHELVED_LAYOUTS, MapLayouts.LARGE_SHAPES][options.get("size", 1)]
	var shape: Dictionary = shapes[picker.randi_range(0, shapes.size() - 1)]
	var layout := {"name": own["name"], "theme": own.get("theme", MapType.STYLE), "random": true, "options": options, "walls": [], "ground": own["ground"], "style": which}
	if own.has("theme"):
		layout["rows"] = _roomy(picker, shape["rows"])
		layout["wanted"] = _tiles_in(shape["rows"])
	else:
		layout["rows"] = MapShape.dressed(picker, MapShape.rows(picker, _tiles_in(shape["rows"]), 2), Vector2i(2, 1), true)
	return layout


static func _tiles_in(rows: Array) -> int:
	return rows.reduce(func(sum: int, row: String) -> int: return sum + row.length() - row.count("."), 0)


## Rows for a map with as many tiles as `rows` have, but with room for another shape: the map type cuts
## it out of them once it knows what it puts where (MapTheme.cut_out()).
static func _roomy(picker: RandomNumberGenerator, rows: Array) -> Array:
	if picker.randf() < MapShape.PLAIN:
		return rows
	var size := MapShape.box(picker, _tiles_in(rows))
	var made: Array = []
	for y in size.y:
		made.append("t".repeat(size.x))
	return made


## A random map inside one building: the `which`-th kind of IndoorTheme.BUILDINGS.
static func indoor_layout(picker: RandomNumberGenerator, which: int, options := {}) -> Dictionary:
	var shapes: Array = MapLayouts.INDOOR_SHAPES[options.get("size", 1)]
	var kind: String = IndoorTheme.BUILDINGS.keys()[which]
	if kind == "warehouse":
		var sizes: Array = WarehouseTheme.SHAPES[options.get("size", 1)]
		var tiles: Vector2i = sizes[picker.randi_range(0, sizes.size() - 1)]
		var rows := MapShape.rows(picker, tiles.x * tiles.y, 2)
		return {"name": IndoorTheme.BUILDINGS[kind]["name"], "theme": MapType.WAREHOUSE, "side": WarehouseTheme.SIDE, "random": true, "options": options, "rows": rows, "building": kind}
	if kind == "hospital":
		return {"name": IndoorTheme.BUILDINGS[kind]["name"], "theme": MapType.HOSPITAL, "side": HospitalTheme.PITCH, "random": true, "options": options,
			"rows": MapShape.rows(picker, HospitalTheme.SHAPES[options.get("size", 1)], 2), "building": kind}
	if kind == "school": # (it finds its own size: SchoolTheme._frame_it())
		return {"name": IndoorTheme.BUILDINGS[kind]["name"], "theme": MapType.SCHOOL, "side": 24, "random": true, "options": options, "rows": SchoolTheme.ROWS, "building": kind}
	if kind == "laboratory": # (likewise: LaboratoryTheme._frame_it())
		return {"name": IndoorTheme.BUILDINGS[kind]["name"], "theme": MapType.LABORATORY, "side": 24, "random": true, "options": options, "rows": SchoolTheme.ROWS, "building": kind}
	return {"name": IndoorTheme.BUILDINGS[kind]["name"], "theme": MapType.INDOOR, "random": true, "options": options,
		"rows": MapShape.dressed(picker, MapShape.rows(picker, _tiles_in(shapes[picker.randi_range(0, shapes.size() - 1)]), 2), Vector2i(2, 2), false), "building": kind}


## A random chase map: a different loop on every tile.
static func random_chase_layout(picker: RandomNumberGenerator, options := {}) -> Dictionary:
	var size: Vector2i = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(3, 3)][options.get("size", 1)]
	var pool: Array = MapLayouts.CHASE_PIECES.duplicate()
	var pieces: Array = []
	for y in size.y:
		for x in size.x:
			var scene: String = pool.pop_at(picker.randi_range(0, pool.size() - 1))
			pieces.append([Vector2i(x, y), scene, picker.randi_range(0, 3), picker.randf() < 0.5])
	var rows: Array = []
	for y in size.y:
		rows.append("c".repeat(size.x))
	return {"name": "Random chase", "seed": picker.randi(), "theme": MapType.CHASE, "rows": rows, "pieces": pieces, "walls": [],
		"ground": MapLayouts.CHASE_LAYOUTS[picker.randi_range(0, MapLayouts.CHASE_LAYOUTS.size() - 1)]["ground"]}


## The ground floor's size; extra levels (basements, upper floors) lie to its right,
## LEVEL_GAP cells apart, in the same grid, and stairs connect them.
static var ground_size := Vector2i.ZERO
## {name: String, level: int (-1 below, 0 ground, 1 above), area: Rect2i, anchor:
## Vector2i (the ground cell under the area's corner)}; the ground floor first.
static var levels: Array = []
## The staircases: {shape (see MapCanvas, cells as on level A), offset: Vector2i
## (level B = level A + offset), a_area, b_area: Rect2i, up: bool (B is above),
## box_a, box_b: the halves as boxes [centre, way up, half size] in pixels on level
## A, mouth_a, mouth_b: where one steps on them on level A / B}. See staircase().
static var staircases: Array = []
## Walls placed freely, at any angle (MapWalls segments), and the
## cells they cross (painted with their kind for path finding and the sight data):
## cell -> true. Set by a map type while it builds (add_free_wall()).
## Terrain with a free outline is kept among them (MapWalls.free_area()).
static var free_walls: Array = []
static var free_wall_cells := {}
## Things placed freely, at any spot and angle (MapPieces pieces), and the cells
## they stand on (painted with their kind likewise). Set by add_free_piece().
static var free_pieces: Array = []
static var free_piece_cells := {}
## The cells under staircases placed freely (MapCanvas.free_stairs()), on both levels.
static var free_stairs_cells := {}


## What is missing of the rectangle the current map lies in (MapShape), in cells: solid, and nothing gets there.
static var outside: Array[Rect2i] = []


static func _clear_free() -> void:
	outside = []
	free_stairs_cells = {}
	free_walls = []
	free_wall_cells = {}
	free_pieces = []
	free_piece_cells = {}
const LEVEL_GAP := 30
## Close, muted outdoor ground shades, so the ground is not one flat colour (a
## preset may bring its own: "ground").
const GROUND_COLORS := [Color(0.15, 0.17, 0.15), Color(0.17, 0.17, 0.15), Color(0.15, 0.16, 0.17)]
## The shades of the current map.
static var ground_colors: Array = GROUND_COLORS
## Painted ground of the current map, drawn over the shades: {rect: Rect2i (cells),
## kind: "road" / "sidewalk" / "bend" (a quarter ring of road and pavement in a square) / "lawn" / "path",
## axis: Vector2i (a road's direction; the corner a bend goes round, -1 or 1 each)}.
static var surfaces: Array = []
## The big loops of the current map: names of MazeTiles.TILES.
static var mazes: Array = []
## The open spaces of the current map (Rect2i, NeighborhoodTheme.meadow_cells()): nothing stands there.
static var meadows: Array[Rect2i] = []
const SURFACE_COLORS := {"road": Color(0.2, 0.2, 0.22), "sidewalk": Color(0.32, 0.31, 0.29),
	"lawn": Color(0.16, 0.22, 0.15), "path": Color(0.27, 0.23, 0.17)}

## True if there is a road or a pavement at `cell`.
static func is_paved(cell: Vector2i) -> bool:
	return surfaces.any(func(surface: Dictionary) -> bool:
		var rect: Rect2i = surface["rect"]
		return surface["kind"] in ["road", "sidewalk", "bend"] and rect.has_point(cell) \
			and (surface["kind"] != "bend" or bend_middle(surface).distance_to(Vector2(cell) + Vector2(0.5, 0.5)) < rect.size.x))


## How many generators stand in `grid`: 2 x 2 cells each, one at an angle fewer or more.
static func count_generators(grid: PackedByteArray) -> int:
	var cells := 0
	for value in grid:
		if value & WallKind.KIND_MASK == WallKind.GENERATOR:
			cells += 1
	var slanted := free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == WallKind.GENERATOR)
	for piece: Dictionary in slanted:
		cells -= piece["on"].size()
	return cells / 4 + slanted.size()


## The corner (cells) a bend goes round.
static func bend_middle(surface: Dictionary) -> Vector2:
	return Vector2(surface["rect"].position) + Vector2(surface["rect"].size) * (Vector2(surface["axis"]) + Vector2.ONE) / 2.0


## Upper floors reach this many cells beyond their building: the open air around
## it, where the ground below is seen through the windows, as far as anyone sees (Rules.view_range()).
const VIEW_MARGIN := 25


## Builds the map for `map_seed`. `layout` is a preset (index into
## MapLayouts.LAYOUTS: always the same map); -1 (the default) a random map: a
## random shape, and everything on it made up anew (random_layout()), or for
## MapLayouts.CHASE_RANDOM a random chase map. `options`: see random_layout().
static func generate(map_seed: int, map_type := MapType.SUBURB, layout := -1, options := {}) -> PackedByteArray:
	var picker := RandomNumberGenerator.new()
	picker.seed = map_seed
	var preset := MapLayouts.by_index(layout)
	if MapLayouts.is_indoor(layout):
		preset = indoor_layout(picker, MapLayouts.INDOOR - layout, options)
	elif MapLayouts.is_styled(layout):
		preset = style_layout(picker, StyleTheme.STYLES.keys()[MapLayouts.STYLED - layout], options)
	elif preset.is_empty():
		preset = random_chase_layout(picker, options) if layout == MapLayouts.CHASE_RANDOM else random_layout(picker, options)
	layout_name = preset["name"]
	map_type = preset.get("theme", map_type)
	ground_colors = preset.get("ground", GROUND_COLORS)
	surfaces = []
	mazes = []
	meadows = []
	_clear_building()
	building = preset.get("building", "")
	style = preset.get("style", "")
	theme_type = map_type
	var size := MapLayouts.size_in_tiles(preset) * int(preset.get("side", MapLayouts.TILE_SIZE))
	width = size.x
	height = size.y

	tile_shades.clear()
	var tiles := MapLayouts.tiles_by_kind(preset)
	for kind: String in tiles:
		if kind != ".":
			for tile: Vector2i in tiles[kind]:
				tile_shades[tile] = picker.randi_range(0, ground_colors.size() - 1)
	_clear_free()
	var canvas := MapCanvas.new(map_seed + 1)
	var builder: MapTheme = THEME_SCRIPTS[map_type].new()
	if preset.has("plan"):
		canvas.rng.seed = options.get("plan", preset["plan"])
	builder.build(canvas, preset)
	if preset.has("plan"): # (the rest of the place again, however much luck the match took)
		canvas.rng.seed = preset["plan"] + 1
	canvas.finish(builder.filler_kind())
	ground_size = Vector2i(width, height)
	levels = [{"name": "Ground floor", "level": 0, "area": Rect2i(Vector2i.ZERO, ground_size), "anchor": Vector2i.ZERO}]
	staircases = []
	_add_levels(canvas, builder)
	builder.finish_levels(canvas, options)
	for k in range(1, levels.size()):
		var bare: bool = not floors.any(func(item: Dictionary) -> bool: return levels[k]["area"].intersects(item["rect"]))
		if building != "" and bare:
			floors.append({"rect": levels[k]["area"], "kind": "cell_floor"})
		elif levels[k]["level"] < 0 and floor_at(levels[k]["area"].get_center()) == "":
			floors.append({"rect": levels[k]["area"], "kind": "cellar_floor", "inside": true})
	for node in canvas.scene_nodes:
		node.free()
	_turn_corner_hooks(canvas)
	if building != "":
		_open_outer_walls(canvas)
	var grid := _drop_lone_pallets(finish_grid(canvas.grid))
	if options.has("infection"): # (nobody would ever power them)
		for door: Dictionary in rollers:
			door["generator"] = Vector2i(-1, -1)
		return without(without(grid, WallKind.GENERATOR), WallKind.ROLLER)
	return grid


## A hook in the corner of two walls (or a step from it) stands there at 45 degrees, its arm out into
## the room, not along one of them.
static func _turn_corner_hooks(canvas: MapCanvas) -> void:
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if canvas.get_kind(cell) != WallKind.HOOK or free_piece_cells.has(cell):
				continue
			for way in MapCanvas.DIAGONALS: # (out of the corner)
				var corner := cell
				for back: Vector2i in [Vector2i(-way.x, 0), Vector2i(0, -way.y)]:
					if canvas.get_kind(corner + back) == WallKind.EMPTY and _is_wall(corner + back * 2, canvas):
						corner += back
				var walls: Array = [corner + Vector2i(-way.x, 0), corner + Vector2i(0, -way.y)]
				if not walls.all(_is_wall.bind(canvas)) or not _is_wall(corner - way, canvas):
					continue
				if not MapPieces.rect_cells(Rect2i(corner, Vector2i.ONE).merge(Rect2i(corner + way * 2, Vector2i.ONE))).all(func(other: Vector2i) -> bool:
						return other == cell or canvas.is_free(other)):
					continue
				var at := (Vector2(corner) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
				at -= Vector2(way) * Vector2(16.0 - WallKind.thickness(canvas.get_kind(walls[0])), 16.0 - WallKind.thickness(canvas.get_kind(walls[1]))) / 2.0
				canvas.set_kind(cell, WallKind.EMPTY)
				add_free_piece(canvas, WallKind.HOOK, at, Vector2.DOWN.angle_to(Vector2(way)))
				break


## The outer walls of a building are its edge (MapEdge draws them, seen from inside), not a wall with
## nothing behind it.
static func _open_outer_walls(canvas: MapCanvas) -> void:
	var outer: Array[Vector2i] = []
	for level: Dictionary in levels:
		if level["level"] < 0:
			continue
		for cell: Vector2i in MapPieces.rect_cells(level["area"]):
			if canvas.get_kind(cell) == WallKind.BRICK and not free_wall_cells.has(cell) and MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return canvas.get_kind(cell + way) == WallKind.BORDER) \
					and not MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return canvas.get_kind(cell + way) == WallKind.GATE_SWITCH): # (a post for it)
				outer.append(cell)
	for cell in outer:
		canvas.set_kind(cell, WallKind.BORDER)


static func _is_wall(cell: Vector2i, canvas: MapCanvas) -> bool:
	return canvas.get_kind(cell) in [WallKind.BRICK, WallKind.INTERIOR, WallKind.LOG_WALL] and not is_diagonal_in(canvas.grid, cell) and not free_wall_cells.has(cell)


## The map with nothing of `kind` (a piece) on it.
static func without(grid: PackedByteArray, kind: int) -> PackedByteArray:
	free_pieces = free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] != kind)
	for i in grid.size():
		if grid[i] & WallKind.KIND_MASK == kind:
			grid[i] = WallKind.EMPTY | (grid[i] & WallKind.INDOOR)
			free_piece_cells.erase(Vector2i(i % width, i / width))
	return grid


## The last touches on a built map (generated or from the editor): even pallet
## gaps, two cells wide vaults, lockers in pairs.
static func finish_grid(grid: PackedByteArray) -> PackedByteArray:
	return pair_lockers(widen_vaults(normalize_pallets(_open_pinches(grid))))


## Where the end of an inner wall only meets another at a corner (cut off by a
## staircase's room), the slit between them is too narrow to walk through: that end goes.
static func _open_pinches(grid: PackedByteArray) -> PackedByteArray:
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if kind_in(grid, cell) != WallKind.INTERIOR or is_diagonal_in(grid, cell):
				continue
			for step in MapCanvas.DIAGONALS:
				var other := cell + step
				if kind_in(grid, other) != WallKind.INTERIOR or not is_free(grid, Vector2i(other.x, cell.y)) or not is_free(grid, Vector2i(cell.x, other.y)):
					continue
				for end: Vector2i in [cell, other]:
					if MapCanvas.DIRECTIONS.filter(func(way: Vector2i) -> bool: return WallKind.blocks_movement(kind_in(grid, end + way))).size() <= 1:
						grid[index(end.x, end.y)] = WallKind.EMPTY | (grid[index(end.x, end.y)] & WallKind.INDOOR)
						break
				break
	return grid


## Builds the levels the map type asked for to the right of the ground floor, in
## columns no taller than the ground floor, and links their stairs.
static func _add_levels(canvas: MapCanvas, builder: MapTheme) -> void:
	if canvas.level_requests.is_empty():
		return
	var placed: Array = [] # [request, area]
	var x := ground_size.x + LEVEL_GAP
	var y := 0
	var column := 0
	var bottom := ground_size.y
	for request: Dictionary in canvas.level_requests:
		var size: Vector2i = request["footprint"].size
		if y > 0 and y + size.y > ground_size.y:
			x += column + LEVEL_GAP
			y = 0
			column = 0
		placed.append([request, Rect2i(Vector2i(x, y), size)])
		y += size.y + LEVEL_GAP
		column = maxi(column, size.x)
		bottom = maxi(bottom, y)
	canvas.extend(Vector2i(x + column + 1, bottom))
	for pair: Array in placed:
		var request: Dictionary = pair[0]
		var area: Rect2i = pair[1]
		var footprint: Rect2i = request["footprint"]
		var offset := area.position - footprint.position
		builder.build_level(canvas, request, area, offset)
		var below: bool = request["kind"] != "upper"
		levels.append({"name": {"basement": "Basement", "upper": "Upper floor", "cellar": "Cellar"}[request["kind"]],
			"level": -1 if below else 1, "area": area, "anchor": footprint.position})
		for shape: Dictionary in [request["stairs"]] + request.get("more_stairs", []):
			staircases.append(staircase(shape, levels[-1]))


## The staircase of `shape` between the ground floor and `level` (see staircases).
static func staircase(shape: Dictionary, level: Dictionary) -> Dictionary:
	var size := float(Rules.CELL_SIZE)
	var result := {"shape": shape, "offset": level["area"].position - level["anchor"], "a_area": levels[0]["area"],
		"b_area": level["area"], "up": level["level"] > 0}
	result["steps"] = StairShapes.steps(shape)
	result["edges"] = StairShapes.edges(shape, result["steps"])
	result["bands"] = StairShapes.bands(result["steps"], result["up"])
	var bounds_all := Rect2(result["steps"][0]["outline"][0], Vector2.ZERO)
	for step: Dictionary in result["steps"]:
		for point: Vector2 in step["outline"]:
			bounds_all = bounds_all.expand(point)
	result["bounds"] = bounds_all.grow(0.1)
	for half: String in ["a", "b"]:
		result["areas_" + half] = StairShapes.areas(shape, half)
	for half: String in ["a", "b"]:
		var way := Vector2(shape["dir_" + half])
		if shape.has("at"): # placed freely
			var long: float = shape["length"] * size
			result["box_" + half] = [shape["at"] + way * long * (0.25 if half == "a" else 0.75), way,
				Vector2(long / 4.0, MapCanvas.STAIRS_WIDTH * size / 2.0)]
			result["mouth_" + half] = shape["at"] + way * (-size / 2.0 if half == "a" else long + size / 2.0)
			continue
		var bounds := MapCanvas._bounds(shape["half_" + half]) # (each half is a straight strip)
		var extent := Vector2(bounds.size) * size / 2.0
		result["box_" + half] = [Vector2(bounds.position) * size + extent, way, extent if way.x != 0.0 else Vector2(extent.y, extent.x)]
		var mouth := Vector2.ZERO
		for cell: Vector2i in shape["open_" + half]:
			mouth += (Vector2(cell) + Vector2(0.5, 0.5)) * size / shape["open_" + half].size()
		result["mouth_" + half] = mouth
	return result


## True if `point` is in `box` ([centre, way, half size]), not just on its rim.
## A box may be a convex polygon instead: [polygon].
static func in_box(point: Vector2, box: Array, rim := 0.01) -> bool:
	if box.size() == 1:
		return Geometry2D.is_point_in_polygon(point, box[0])
	var from: Vector2 = point - box[0]
	return absf(from.dot(box[1])) < box[2].x - rim and absf(from.cross(box[1])) < box[2].y - rim


## Adds a free wall of `kind` from `a` to `b` (pixels, any angle) to the map
## being built on `canvas`: kept as it is for drawing, collision and sight, and
## painted into the free cells it crosses.
static func add_free_wall(canvas: MapCanvas, kind: int, a: Vector2, b: Vector2) -> void:
	_add_free(canvas, MapWalls.free_wall(kind, a, b))


## Adds terrain of `kind` with a free outline (`outline`: a simple polygon in
## pixels) to the map being built.
static func add_free_area(canvas: MapCanvas, kind: int, outline: PackedVector2Array) -> void:
	_add_free(canvas, MapWalls.free_area(kind, outline))


static func _add_free(canvas: MapCanvas, wall: Dictionary) -> void:
	var own: Array[Vector2i] = [] # (not the cells something else stands on)
	for cell: Vector2i in wall["cells"]:
		if canvas.is_free(cell) or _is_top(canvas, cell, wall["kind"]):
			canvas.set_kind(cell, wall["kind"])
			free_wall_cells[cell] = true
			own.append(cell)
		elif free_wall_cells.has(cell):
			own.append(cell)
	wall["cells"] = own
	free_walls.append(wall)
	if wall.has("outline") and (WallKind.blocks_movement(wall["kind"]) or not WallKind.is_soft(wall["kind"])) and not _is_straight(wall):
		canvas.keep_ring(MapWalls.polygon(wall))
	var strip := MapWalls.polygon(wall)
	var bounds := Rect2(strip[0], Vector2.ZERO)
	for point in strip:
		bounds = bounds.expand(point)
	var size := float(Rules.CELL_SIZE)
	for y in range(floori(bounds.position.y / size), ceili(bounds.end.y / size)):
		for x in range(floori(bounds.position.x / size), ceili(bounds.end.x / size)):
			var cell := Vector2i(x, y)
			if canvas.is_free(cell) and not Geometry2D.intersect_polygons(strip, SightShapes.square_outline(x, y, -1.0)).is_empty():
				canvas.touched[cell] = true


## Terrain whose edges fill its cells: another such thing beside it leaves no slit.
static func _is_straight(wall: Dictionary) -> bool:
	var outline: PackedVector2Array = wall["outline"]
	return not wall.has("blocks") and range(outline.size()).all(func(i: int) -> bool:
		return MapWalls._is_square(outline[i].direction_to(outline[(i + 1) % outline.size()])))


## Adds a thing of `kind` at `position` (pixels), turned `rotation` (0 = facing
## south), to the map being built. `size`: a car's or a tree's size in cells.
## `ramps`: a hill's ways up. What is added after a hill may stand on top of it.
static func add_free_piece(canvas: MapCanvas, kind: int, position: Vector2, rotation: float, size := Vector2i.ONE, ramps := 1, look := "") -> void:
	var piece := MapPieces.free_piece(kind, position, rotation, size, ramps, look)
	var own: Array[Vector2i] = []
	var tops := {}
	if kind == WallKind.HILL:
		for cell: Vector2i in MapHill.cells(piece)[1]:
			tops[cell] = true
	for cell: Vector2i in piece["on"]:
		var soft := free_wall_cells.has(cell) and WallKind.is_soft(canvas.get_kind(cell)) and WallKind.is_passable(canvas.get_kind(cell))
		if soft: # (a washing line's post at the end of the washing: the post has the cell)
			free_wall_cells.erase(cell)
			for wall: Dictionary in free_walls:
				wall["cells"].erase(cell)
		if soft or canvas.is_free(cell) or _is_top(canvas, cell, kind):
			canvas.set_kind(cell, WallKind.HILL_TOP if tops.has(cell) else kind)
			free_piece_cells[cell] = true
			own.append(cell)
	piece["on"] = own
	free_pieces.append(piece)
	if WallKind.blocks_movement(kind) and not WallKind.is_vault(kind): # (what comes after leaves room to pass)
		canvas.keep_ring(MapWalls.body_of(piece["position"], piece["rotation"], piece["half"]))
	if kind == WallKind.HILL: # (and the feet of its ramps)
		for ramp: Array in MapHill.shape(piece)["ramps"]:
			var foot: Vector2 = ramp[0].get_center() - ramp[1] * (MapHill.RAMP.y / 2.0 + 2.0) * Rules.CELL_SIZE
			canvas.keep_clear(foot, ramp[1].orthogonal(), MapHill.RAMP.x * Rules.CELL_SIZE / 2.0, 2.0)


## Adds the thing called `look` (assets/sprites/things/) with its middle at `position` (pixels),
## its front turned `rotation` from south. What lies flat only is drawn.
static func add_thing(canvas: MapCanvas, look: String, position: Vector2, rotation := 0.0) -> void:
	if look in VARIED:
		var looks := SpriteBank.things(look + "_").filter(func(name: String) -> bool: return name.trim_prefix(look + "_").is_valid_int())
		looks.append(look)
		var last: int = _varied.get(look, 0)
		_varied[look] = (last + 1 + hash(Vector2i(position)) % (looks.size() - 1)) % looks.size()
		look = looks[_varied[look]]
	var thing := SpriteBank.thing(look)
	if thing.has("flat"):
		flats.append({"look": look, "at": position, "turn": rotation})
		return
	add_free_piece(canvas, WallKind.TREE if thing.has("tree") else WallKind.SHED if thing.has("tall") else WallKind.CAR, position, rotation, SpriteBank.thing_size(look), 1, look)


## True if a thing of `kind` may take `cell` as it is on top of a hill.
static func _is_top(canvas: MapCanvas, cell: Vector2i, kind: int) -> bool:
	return kind != WallKind.HILL and canvas.get_kind(cell) == WallKind.HILL_TOP


## The level the cell is on (the ground floor for anything outside the others).
static func level_at(cell: Vector2i) -> Dictionary:
	for k in range(1, levels.size()):
		if levels[k]["area"].has_point(cell):
			return levels[k]
	return levels[0] if not levels.is_empty() else {"name": "", "level": 0, "area": Rect2i(0, 0, width, height), "anchor": Vector2i.ZERO}


## Where `target` appears to a viewer at `viewer`: itself on the same level; from
## an upper floor, a spot on the ground below its open air (moved onto the upper
## floor's area); Vector2.INF if it can't be seen from there at all. With `world`
## the spot must be open air (not under the building's floor).
static func view_position(target: Vector2, viewer: Vector2, world: WorldMap = null) -> Vector2:
	var from := level_at(_cell_of(viewer))
	var at := level_at(_cell_of(target))
	if from["area"] == at["area"]:
		return target
	if from["level"] != 1 or at["level"] != 0:
		return Vector2.INF
	var seen := target - _level_offset(viewer)
	var cell := _cell_of(seen)
	if not from["area"].has_point(cell) or (world and world.kind_at(cell) != WallKind.AIR):
		return Vector2.INF
	return seen


## Where a position on any level lies over the ground floor (for the terror radius
## and direction arrows across levels).
static func logical_position(position: Vector2) -> Vector2:
	return position + _level_offset(position)


## Where `target` (a position on any level) appears from `viewer`'s level: over
## the ground floor, moved into the viewer's level (for arrows toward it).
static func seen_from(target: Vector2, viewer: Vector2) -> Vector2:
	return logical_position(target) - _level_offset(viewer)


static func same_level(a: Vector2, b: Vector2) -> bool:
	return level_at(_cell_of(a))["area"] == level_at(_cell_of(b))["area"]


static func _level_offset(position: Vector2) -> Vector2:
	var level := level_at(_cell_of(position))
	return Vector2(level["anchor"] - level["area"].position) * Rules.CELL_SIZE


static func _cell_of(position: Vector2) -> Vector2i:
	return Vector2i((position / Rules.CELL_SIZE).floor())


## True if `point` is on `half` ("a" or "b") of `stairs`, as on level A.
static func in_half(point: Vector2, stairs: Dictionary, half: String, rim := 0.01) -> bool:
	return stairs["areas_" + half].any(func(box: Array) -> bool: return in_box(point, box, rim))


## How far (pixels) a character at `point` moves when it has crossed the middle of a
## staircase (into the other half, on the level that half does not belong to), or ZERO.
static func stairs_jump(point: Vector2) -> Vector2:
	for stairs: Dictionary in staircases:
		var offset := Vector2(stairs["offset"]) * Rules.CELL_SIZE
		if in_half(point - offset, stairs, "a"):
			return -offset
		if in_half(point, stairs, "b"):
			return offset
	return Vector2.ZERO


## The same for one that can come from the side, too (a ghost): only if it was on the staircase
## before (at `from`), on the half that belongs to its level.
static func stairs_step(from: Vector2, to: Vector2) -> Vector2:
	for stairs: Dictionary in staircases:
		var offset := Vector2(stairs["offset"]) * Rules.CELL_SIZE
		if in_half(to - offset, stairs, "a") and in_half(from - offset, stairs, "b", -0.1):
			return -offset
		if in_half(to, stairs, "b") and in_half(from, stairs, "a", -0.1):
			return offset
	return Vector2.ZERO


## A wall for the objects against it (never a hedge, a curtain, glass or a window).
static func is_wallish(grid: PackedByteArray, cell: Vector2i) -> bool:
	var kind := kind_in(grid, cell)
	return WallKind.is_support(kind) and not WallKind.is_vault(kind) and kind != WallKind.LOCKER


## A locker is two cells wide, against a wall: the way from `cell` (the first of
## its two in reading order) to the other one, RIGHT or DOWN, if that cell is a
## locker too with the same wall behind; Vector2i.ZERO if there is none.
static func locker_partner(grid: PackedByteArray, cell: Vector2i) -> Vector2i:
	for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var other := cell + along
		if kind_in(grid, other) != WallKind.LOCKER or free_piece_cells.has(other):
			continue
		var across := Vector2i(along.y, along.x)
		for back: Vector2i in [across, -across]:
			if is_wallish(grid, cell + back) and is_wallish(grid, other + back):
				return along
	return Vector2i.ZERO


## Makes every locker two cells wide: a locker cell takes the locker beside it
## along its wall, or the free cell beside it (with the same wall behind and open
## floor in front); one with no room for that is taken away.
static func pair_lockers(grid: PackedByteArray) -> PackedByteArray:
	var paired := {}
	var landings := {} # the floor before the stairs stays free
	for stairs: Dictionary in staircases:
		for on_b in [false, true]:
			for cell in MapCanvas.landing(stairs["shape"], on_b):
				landings[cell + (stairs["offset"] if on_b else Vector2i.ZERO)] = true
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if paired.has(cell) or free_piece_cells.has(cell) or kind_in(grid, cell) != WallKind.LOCKER:
				continue
			var along := locker_partner(grid, cell)
			if along != Vector2i.ZERO and not paired.has(cell + along):
				paired[cell] = true
				paired[cell + along] = true
				continue
			var partner := Vector2i(-1, -1)
			for back in MapCanvas.DIRECTIONS:
				if not is_wallish(grid, cell + back) or partner.x >= 0:
					continue
				for side: Vector2i in [Vector2i(-back.y, back.x), Vector2i(back.y, -back.x)]:
					var other: Vector2i = cell + side
					if is_free(grid, other) and is_wallish(grid, other + back) \
							and WallKind.is_passable(kind_in(grid, other - back)) and not paired.has(other) and not landings.has(other):
						partner = other
						break
			var i := index(cell.x, cell.y)
			if partner.x < 0:
				grid[i] = WallKind.EMPTY | (grid[i] & WallKind.INDOOR)
				continue
			var j := index(partner.x, partner.y)
			grid[j] = WallKind.LOCKER | (grid[j] & WallKind.INDOOR)
			paired[cell] = true
			paired[partner] = true
	_room_before_lockers(grid)
	# Where lockers met in a corner, half of one may be left: that goes too.
	var kept := {}
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if kind_in(grid, cell) != WallKind.LOCKER or free_piece_cells.has(cell) or kept.has(cell):
				continue
			var along := locker_partner(grid, cell)
			if along != Vector2i.ZERO:
				kept[cell + along] = true
			else:
				grid[index(x, y)] = WallKind.EMPTY | (grid[index(x, y)] & WallKind.INDOOR)
	return grid


## A locker is deeper than its cells: a mouse needs two free cells before it.
## Furniture in the second one goes; where anything else stands, the locker does.
static func _room_before_lockers(grid: PackedByteArray) -> void:
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if kind_in(grid, cell) != WallKind.LOCKER or free_piece_cells.has(cell):
				continue
			var along := locker_partner(grid, cell)
			if along == Vector2i.ZERO:
				continue
			var pair: Array[Vector2i] = [cell, cell + along]
			for back: Vector2i in [Vector2i(along.y, along.x), Vector2i(-along.y, -along.x)]:
				var stays := true
				var behind := true
				var open := 0 # cells right before it one can stand on
				for c in pair:
					behind = behind and is_wallish(grid, c + back)
					open += 1 if WallKind.is_passable(kind_in(grid, c - back)) else 0
				if not behind or open == 0:
					continue
				stays = open == 2 # (else a chest or a hook stands right before it)
				for end: Vector2i in [pair[0] - along, pair[1] + along]: # nor squeezes the way past it
					var beside := WallKind.is_passable(kind_in(grid, end - back))
					if beside and WallKind.blocks_movement(kind_in(grid, end - back * 2)) \
							or not beside and WallKind.is_passable(kind_in(grid, end)):
						stays = false
				for c in pair: # nor beside that ground, used from there
					for side: Vector2i in [along, -along]:
						if kind_in(grid, c - back + side) in [WallKind.CHEST, WallKind.HOOK, WallKind.GATE_SWITCH]:
							stays = false
				for c in pair:
					var before := c - back * 2
					var kind := kind_in(grid, before)
					if kind == WallKind.FURNITURE and not free_wall_cells.has(before):
						grid[index(before.x, before.y)] = WallKind.EMPTY | (grid[index(before.x, before.y)] & WallKind.INDOOR)
					elif WallKind.blocks_movement(kind):
						stays = false
				if not stays:
					for c in pair:
						grid[index(c.x, c.y)] = WallKind.EMPTY | (grid[index(c.x, c.y)] & WallKind.INDOOR)
				break


## Makes every one cell vault (window, fence gap) two cells wide where the wall
## beside it allows: a plain wall cell next to it along the wall, with walkable
## ground on both sides and wall beyond it, becomes vault too.
static func widen_vaults(grid: PackedByteArray) -> PackedByteArray:
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			var axis := vault_axis(grid, cell)
			if axis == Vector2i.ZERO or is_diagonal_in(grid, cell):
				continue
			var line := Vector2i(axis.y, axis.x)
			var kind := kind_in(grid, cell)
			if kind_in(grid, cell + line) == kind or kind_in(grid, cell - line) == kind:
				continue # already wider
			var wide := false
			var sides: Array[Vector2i] = [line, -line]
			if _things_beside(grid, cell + line * 2, axis) > _things_beside(grid, cell - line * 2, axis):
				sides.reverse() # (away from a locker, a chest: both are used with the same key or place)
			for side in sides:
				var next: Vector2i = cell + side
				var wall := kind_in(grid, next)
				if not is_inside(next) or is_diagonal_in(grid, next) or not WallKind.blocks_movement(wall) \
						or WallKind.is_vault(wall) or WallKind.is_dynamic(wall) or wall in [WallKind.BORDER, WallKind.RAILING] \
						or wall in WorldMap.OBJECT_KINDS:
					continue
				if [axis, -axis].any(func(way: Vector2i) -> bool: # (open air: only beside a window that looks out on it)
						return not WallKind.is_passable(kind_in(grid, next + way)) \
							or (kind_in(grid, next + way) == WallKind.AIR) != (kind_in(grid, cell + way) == WallKind.AIR)):
					continue
				if not WallKind.blocks_movement(kind_in(grid, next + side)):
					continue
				var i := index(next.x, next.y)
				grid[i] = grid[index(cell.x, cell.y)]
				wide = true
				break
			if not wide: # no room for a whole one: wall instead (every vault is the same size)
				grid[index(x, y)] = grid[index(cell.x + line.x, cell.y + line.y)]
	return grid


## How many of the cells before and behind `cell` of a wall crossed along `axis` hold a thing.
static func _things_beside(grid: PackedByteArray, cell: Vector2i, axis: Vector2i) -> int:
	return int(kind_in(grid, cell + axis) in WorldMap.OBJECT_KINDS) + int(kind_in(grid, cell - axis) in WorldMap.OBJECT_KINDS)


## Walls a pallet gap may be shortened into or widened through.
const PALLET_GAP_WALLS := [WallKind.BRICK, WallKind.INTERIOR, WallKind.WOOD_FENCE, WallKind.PICKET_FENCE,
	WallKind.ROCK, WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.LOG_WALL]


## Makes every pallet gap Rules.PALLET_LENGTH cells long, so all pallets are the
## same: a longer gap gets its ends walled up like the wall beyond them; a shorter
## one is widened through the wall at an end where both sides are open.
static func normalize_pallets(grid: PackedByteArray) -> PackedByteArray:
	var seen := {}
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if seen.has(cell) or free_piece_cells.has(cell) or kind_in(grid, cell) != WallKind.PALLET:
				continue
			var along := Vector2i.RIGHT
			if kind_in(grid, cell + Vector2i.RIGHT) != WallKind.PALLET:
				if kind_in(grid, cell + Vector2i.DOWN) == WallKind.PALLET \
						or not (WallKind.blocks_movement(kind_in(grid, cell + Vector2i.LEFT))
						and WallKind.blocks_movement(kind_in(grid, cell + Vector2i.RIGHT))):
					along = Vector2i.DOWN
			var cells: Array[Vector2i] = [cell]
			while kind_in(grid, cells[-1] + along) == WallKind.PALLET:
				cells.append(cells[-1] + along)
			for c in cells:
				seen[c] = true
			var across := Vector2i(along.y, along.x)
			var pallet_value := grid[index(cell.x, cell.y)]
			var from_back := true
			while cells.size() > Rules.PALLET_LENGTH:
				var end: Vector2i = cells.pop_back() if from_back else cells.pop_front()
				var beyond := end + (along if from_back else -along)
				grid[index(end.x, end.y)] = grid[index(beyond.x, beyond.y)] if is_inside(beyond) else WallKind.ROCK
				from_back = not from_back
			while cells.size() < Rules.PALLET_LENGTH:
				var grown := false
				for back in [true, false]:
					var next: Vector2i = cells[-1] + along if back else cells[0] - along
					if _widen_pallet(grid, next, across, pallet_value):
						seen[next] = true
						if back:
							cells.append(next)
						else:
							cells.push_front(next)
						grown = true
						break
				if not grown:
					break
	return grid


## A pallet needs something at both ends that stops who runs round it: one with an open end, or with
## something standing in its gap, goes.

static func _drop_lone_pallets(grid: PackedByteArray) -> PackedByteArray:
	var seen := {}
	for y in height:
		LoadTick.tick()
		for x in width:
			var cell := Vector2i(x, y)
			if seen.has(cell) or free_piece_cells.has(cell) or kind_in(grid, cell) != WallKind.PALLET:
				continue
			var stands := false
			var run: Array[Vector2i] = []
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var cells: Array[Vector2i] = [cell]
				while kind_in(grid, cells[-1] + along) == WallKind.PALLET:
					cells.append(cells[-1] + along)
				if cells.size() > run.size():
					run = cells
				stands = stands or (cells.size() > 1 or run.size() == 1) and [cells[0] - along, cells[-1] + along].all(func(end: Vector2i) -> bool: return holds_pallet(grid, end))
			for other in run:
				seen[other] = true
				if not stands:
					grid[index(other.x, other.y)] = WallKind.EMPTY | (grid[index(other.x, other.y)] & WallKind.INDOOR)
	return grid


## True if what is in `cell` closes the end of a pallet's gap.
static func holds_pallet(grid: PackedByteArray, cell: Vector2i) -> bool:
	return WallKind.blocks_movement(kind_in(grid, cell)) or free_piece_cells.has(cell) or free_wall_cells.has(cell) or is_diagonal_in(grid, cell)


## Widens a pallet gap through `cell` if it can: it must be a plain wall, with
## open ground on both sides across the gap, at most 2 cells of wall away (that
## wall is cut away so the gap is open on both sides). True if it did.
static func _widen_pallet(grid: PackedByteArray, cell: Vector2i, across: Vector2i, pallet_value: int) -> bool:
	if not is_inside(cell) or is_diagonal_in(grid, cell) or kind_in(grid, cell) not in PALLET_GAP_WALLS:
		return false
	var cut: Array[Vector2i] = []
	for side in [across, -across]:
		var next: Vector2i = cell + side
		var depth := 0
		while depth < 2 and is_inside(next) and not is_diagonal_in(grid, next) and kind_in(grid, next) in PALLET_GAP_WALLS:
			cut.append(next)
			next += side
			depth += 1
		var kind := kind_in(grid, next)
		if not is_inside(next) or WallKind.blocks_movement(kind) or kind == WallKind.AIR:
			return false
	for c in cut:
		grid[index(c.x, c.y)] = WallKind.EMPTY | (grid[index(c.x, c.y)] & WallKind.INDOOR)
	grid[index(cell.x, cell.y)] = pallet_value
	return true


static func index(x: int, y: int) -> int:
	return y * width + x


static func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## The kind of a cell; everything outside the map is BORDER.
static func kind_in(grid: PackedByteArray, cell: Vector2i) -> int:
	return WallKind.kind_of(grid[index(cell.x, cell.y)]) if is_inside(cell) else WallKind.BORDER


## True if the cell holds a diagonal wall.
static func is_diagonal_in(grid: PackedByteArray, cell: Vector2i) -> bool:
	return is_inside(cell) and WallKind.is_diagonal(grid[index(cell.x, cell.y)])


static func is_free(grid: PackedByteArray, cell: Vector2i) -> bool:
	return kind_in(grid, cell) == WallKind.EMPTY


## The direction a vault cell is crossed along: Vector2i(0, 1) or Vector2i(1, 0),
## or for a diagonal vault Vector2i(1, 1) or Vector2i(1, -1). A vault is valid when
## both cells along that direction are walkable and both cells across it block
## movement (it sits in a line of wall). Vector2i.ZERO otherwise.
static func vault_axis(grid: PackedByteArray, cell: Vector2i) -> Vector2i:
	if not WallKind.is_vault(kind_in(grid, cell)) or free_piece_cells.has(cell):
		return Vector2i.ZERO # (one placed freely is crossed its own way: WorldMap.openings)
	var axes: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0)]
	if is_diagonal_in(grid, cell):
		axes = [Vector2i(1, 1), Vector2i(1, -1)]
	for axis in axes:
		var across := Vector2i(-axis.y, axis.x)
		if WallKind.is_passable(kind_in(grid, cell + axis)) and WallKind.is_passable(kind_in(grid, cell - axis)) \
			and WallKind.blocks_movement(kind_in(grid, cell + across)) and WallKind.blocks_movement(kind_in(grid, cell - across)):
			return axis
	return Vector2i.ZERO


## Picks `count` free cells for spawning, spread at least `min_distance` cells apart.
## The distance requirement is relaxed step by step if the map is too crowded.
static func pick_spawn_cells(grid: PackedByteArray, count: int, rng: RandomNumberGenerator, min_distance: float) -> Array[Vector2i]:
	var picked: Array[Vector2i] = []
	var distance := min_distance
	while picked.size() < count:
		var found := false
		for attempt in MAX_ATTEMPTS:
			var ground := ground_size if ground_size != Vector2i.ZERO else Vector2i(width, height)
			var cell := Vector2i(rng.randi_range(1, ground.x - 2), rng.randi_range(1, ground.y - 2))
			if not _is_open_area(grid, cell):
				continue
			if picked.any(func(other: Vector2i) -> bool: return Vector2(other).distance_to(Vector2(cell)) < distance):
				continue
			picked.append(cell)
			found = true
			break
		if not found:
			distance *= 0.5
	return picked


## True if the cell and its 8 neighbours are free, so a player never spawns wedged in a gap.
static func _is_open_area(grid: PackedByteArray, cell: Vector2i) -> bool:
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			if not is_free(grid, Vector2i(x, y)):
				return false
	return true
