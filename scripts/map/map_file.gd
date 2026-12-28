class_name MapFile
extends RefCounted
## A whole map as data: what the map editor changes, Save writes, and a play test
## is built from (Network.custom_map). It keeps things as they were made, not as
## cells: walls as lines, things at their spot and angle, terrain as outlines, the
## levels and the staircases between them; the grid holds only what was painted
## into cells.
##
## A Dictionary:
##   version, name; size: Vector2i, the ground floor in cells;
##   width, height: the grid with the other levels beside the ground floor;
##   grid: PackedByteArray, the painted cells (nothing of the free things);
##   walls: [{kind, a, b} or {kind, outline}] (pixels); a wall is whole,
##     the openings in it are cut when the map is built;
##   pieces: [{kind, position, rotation, size}] (as MapGenerator.add_free_piece());
##   levels: as MapGenerator.levels;
##   stairs: [{level (index into levels), shape} or, free ones, {level, at, turn,
##     length}] (MapCanvas.straight_stairs(), free_stairs());
##   tile_shades, ground_colors, surfaces: the painted ground (may be missing).

const VERSION := 2


## An empty map of `size` cells.
static func empty(size: Vector2i, name := "Custom map") -> Dictionary:
	var grid := PackedByteArray()
	grid.resize(size.x * size.y)
	return from_grid(grid, size, name)


## A map that is only cells (as the editor saved them before version 2).
static func from_grid(grid: PackedByteArray, size: Vector2i, name: String) -> Dictionary:
	return {"version": VERSION, "name": name, "size": size, "width": size.x, "height": size.y, "grid": grid,
		"walls": [], "pieces": [], "stairs": [],
		"levels": [{"name": "Ground floor", "level": 0, "area": Rect2i(Vector2i.ZERO, size), "anchor": Vector2i.ZERO}]}


## The map in play (the last one MapGenerator built, `grid` its cells) as data.
static func capture(grid: PackedByteArray) -> Dictionary:
	var painted := grid.duplicate()
	for cells: Dictionary in [MapGenerator.free_wall_cells, MapGenerator.free_piece_cells, MapGenerator.free_stairs_cells]:
		for cell: Vector2i in cells:
			var i := MapGenerator.index(cell.x, cell.y)
			painted[i] = painted[i] & WallKind.INDOOR
	var walls: Array = []
	var wholes := {}
	for wall: Dictionary in MapGenerator.free_walls:
		if wall.has("stairs"):
			continue # (a staircase's railing comes with it)
		if wall.has("outline"):
			walls.append({"kind": wall["kind"], "outline": wall.get("given", wall["outline"])})
			continue
		var whole: Array = wall.get("whole", [wall["a"], wall["b"]])
		var id := [wall["kind"], whole[0], whole[1]]
		if not wholes.has(id): # (the parts beside an opening are one wall)
			wholes[id] = true
			walls.append({"kind": wall["kind"], "a": whole[0], "b": whole[1]})
	var pieces: Array = MapGenerator.free_pieces.map(func(piece: Dictionary) -> Dictionary:
		return {"kind": piece["kind"], "position": piece["position"], "rotation": piece["rotation"], "size": piece["size"]} \
			.merged({"ramps": piece["ramps"]} if piece.has("ramps") else {}).merged({"look": piece["look"]} if piece.has("look") else {}))
	var stairs: Array = []
	for staircase: Dictionary in MapGenerator.staircases:
		var level := MapGenerator.levels.find_custom(func(other: Dictionary) -> bool: return other["area"] == staircase["b_area"])
		var shape: Dictionary = staircase["shape"]
		if shape.has("at"):
			stairs.append({"level": level, "at": shape["at"], "turn": shape["turn"], "length": shape["length"]})
		else:
			stairs.append({"level": level, "shape": shape.duplicate(true)})
	return {"version": VERSION, "name": MapGenerator.layout_name, "size": MapGenerator.ground_size,
		"width": MapGenerator.width, "height": MapGenerator.height, "grid": painted, "walls": walls, "pieces": pieces,
		"stairs": stairs, "levels": MapGenerator.levels.duplicate(true), "tile_shades": MapGenerator.tile_shades.duplicate(),
		"ground_colors": MapGenerator.ground_colors.duplicate(), "surfaces": MapGenerator.surfaces.duplicate(true),
		"building": MapGenerator.building, "floors": MapGenerator.floors.duplicate(true), "floor_marks": MapGenerator.floor_marks.duplicate(true),
		"style": MapGenerator.style, "theme_type": MapGenerator.theme_type, "decor": MapGenerator.decor.duplicate(true),
		"flats": MapGenerator.flats.duplicate(true), "coats": MapGenerator.coats.duplicate(true),
		"wall_looks": MapGenerator.wall_looks.duplicate(true)}


## Makes `data` the current map (MapGenerator's) and returns its grid, with the
## same last touches as a generated map.
static func build(data: Dictionary) -> PackedByteArray:
	use(data)
	var canvas := MapCanvas.new(0)
	canvas.grid = (data["grid"] as PackedByteArray).duplicate()
	for stairs: Dictionary in data["stairs"]:
		var shape := stairs_shape(stairs)
		var level: Dictionary = data["levels"][stairs["level"]]
		if not shape.has("at"): # (its cells are in the grid)
			canvas.draw_stair_rails(shape, Vector2i.ZERO, false)
			canvas.draw_stair_rails(shape, level["area"].position - level["anchor"], true)
		else:
			canvas.draw_stairs(shape, Vector2i.ZERO, false)
			canvas.draw_stairs(shape, level["area"].position - level["anchor"], true)
		MapGenerator.staircases.append(MapGenerator.staircase(shape, data["levels"][stairs["level"]]))
	for piece: Dictionary in data["pieces"]:
		MapGenerator.add_free_piece(canvas, piece["kind"], piece["position"], piece["rotation"], piece["size"], piece.get("ramps", 1), piece.get("look", ""))
	var openings := openings_of(data["pieces"])
	for wall: Dictionary in data["walls"]:
		if wall.has("outline"):
			MapGenerator.add_free_area(canvas, wall["kind"], wall["outline"])
		else:
			canvas.add_cut_wall(wall["kind"], wall["a"], wall["b"], openings)
	return MapGenerator.finish_grid(canvas.grid)


## Sets MapGenerator's size, levels and ground to those of `data` (the editor needs
## no more), with nothing on it yet.
static func use(data: Dictionary) -> void:
	MapGenerator.use_grid(data["grid"], data["size"], data["name"])
	MapGenerator.width = data["width"]
	MapGenerator.height = data["height"]
	MapGenerator.levels = data["levels"].duplicate(true)
	if data.has("tile_shades"):
		MapGenerator.tile_shades = data["tile_shades"].duplicate()
		MapGenerator.ground_colors = data["ground_colors"].duplicate()
		MapGenerator.surfaces = data["surfaces"].duplicate(true)
	if data.has("building"):
		MapGenerator.building = data["building"]
		MapGenerator.floors = data["floors"].duplicate(true)
		MapGenerator.floor_marks = data["floor_marks"].duplicate(true)
	MapGenerator.style = data.get("style", "")
	MapGenerator.theme_type = data.get("theme_type", -1)
	MapGenerator.decor = data.get("decor", []).duplicate(true)
	MapGenerator.flats = data.get("flats", []).duplicate(true)
	MapGenerator.coats = data.get("coats", []).duplicate(true)
	MapGenerator.wall_looks = data.get("wall_looks", []).duplicate(true)


static func stairs_shape(stairs: Dictionary) -> Dictionary:
	return stairs["shape"] if stairs.has("shape") else MapCanvas.free_stairs(stairs["at"], stairs["turn"], stairs["length"])


## What cuts the walls: the windows, fence gaps and pallets among `pieces`
## (MapCanvas._around_openings()).
static func openings_of(pieces: Array) -> Array:
	var openings: Array = []
	for piece: Dictionary in pieces:
		if piece["kind"] in [WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]:
			openings.append([piece["position"], Vector2.RIGHT.rotated(piece["rotation"]), MapPieces.HALF[piece["kind"]].x])
	return openings


## Adds an upper floor or a basement (`kind`: "upper", "basement") over or under
## `footprint` (cells of the ground floor), beside the levels there are: a walled
## room, around an upper floor the open air. Returns its index in levels.
static func add_level(data: Dictionary, kind: String, footprint: Rect2i) -> int:
	var ground := Rect2i(Vector2i.ZERO, data["size"])
	footprint = footprint.intersection(ground)
	var mirrored := footprint.grow(MapGenerator.VIEW_MARGIN).intersection(ground) if kind == "upper" else footprint
	var at := Vector2i(int(data["width"]) + MapGenerator.LEVEL_GAP, 0)
	use(data)
	var canvas := MapCanvas.new(0)
	canvas.grid = (data["grid"] as PackedByteArray).duplicate()
	canvas.extend(Vector2i(at.x + mirrored.size.x + 1, maxi(data["height"], mirrored.size.y + 1)))
	var area := Rect2i(at, mirrored.size)
	var room := Rect2i(footprint.position - mirrored.position + at, footprint.size)
	if kind == "upper":
		canvas.fill(area, WallKind.AIR)
	canvas.fill(room, WallKind.EMPTY)
	canvas.outline(room, WallKind.BRICK)
	canvas.mark_indoor(room.grow(-1))
	data["grid"] = canvas.grid
	data["width"] = MapGenerator.width
	data["height"] = MapGenerator.height
	data["levels"].append({"name": "Upper floor" if kind == "upper" else "Basement", "level": 1 if kind == "upper" else -1,
		"area": area, "anchor": mirrored.position})
	MapGenerator.levels = data["levels"].duplicate(true)
	return data["levels"].size() - 1


## Takes level `index` away with the stairs to it and all that stands on it.
static func remove_level(data: Dictionary, index: int) -> void:
	var area: Rect2i = data["levels"][index]["area"]
	var pixels := Rect2(area.position * Rules.CELL_SIZE, area.size * Rules.CELL_SIZE)
	var grid: PackedByteArray = data["grid"]
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			grid[y * int(data["width"]) + x] = WallKind.BORDER
	var kept: Array = []
	for stairs: Dictionary in data["stairs"]:
		if stairs["level"] == index:
			if stairs.has("shape"): # (painted into the ground's cells)
				for cell: Vector2i in stairs["shape"]["cells"] + stairs["shape"]["rails"]:
					var i := cell.y * int(data["width"]) + cell.x
					if grid[i] & WallKind.KIND_MASK in [WallKind.STAIRS, WallKind.RAILING]:
						grid[i] = grid[i] & WallKind.INDOOR
			continue
		if stairs["level"] > index:
			stairs["level"] -= 1
		kept.append(stairs)
	data["grid"] = grid
	data["stairs"] = kept
	data["pieces"] = data["pieces"].filter(func(piece: Dictionary) -> bool: return not pixels.has_point(piece["position"]))
	data["walls"] = data["walls"].filter(func(wall: Dictionary) -> bool:
		return not pixels.has_point(wall["outline"][0] if wall.has("outline") else wall["a"]))
	data["levels"].remove_at(index)
	MapGenerator.levels = data["levels"].duplicate(true)


# --- Files --------------------------------------------------------------------------

static func to_text(data: Dictionary) -> String:
	return JSON.stringify(JSON.from_native(data), "", true, true)


## The map in `text`, or {} if it holds none.
static func from_text(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var parsed: Dictionary = json.data
	if parsed.has("grid"): # before version 2: the ground floor's cells
		var size := Vector2i(int(parsed.get("width", 0)), int(parsed.get("height", 0)))
		var grid := Marshalls.base64_to_raw(str(parsed["grid"]))
		return from_grid(grid, size, str(parsed.get("name", ""))) if grid.size() == size.x * size.y and size.x > 0 else {}
	var data: Variant = JSON.to_native(parsed) if parsed.has("type") else null
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	for key: String in ["name", "size", "width", "height", "grid", "walls", "pieces", "stairs", "levels"]:
		if not data.has(key):
			return {}
	return data if data["grid"] is PackedByteArray and data["grid"].size() == data["width"] * data["height"] else {}
