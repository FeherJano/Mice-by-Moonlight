class_name StyleTheme
extends SuburbTheme
## The styles of the random outdoor maps besides the suburb (MapGenerator.style_layout()): each in
## STYLES has ground, houses, structures, things and little details (MapLife) of its own. The pictures
## are those of sprites/outdoor/<style>/ (tools/outdoor_sprites.py): the rules see the same wall
## kinds as everywhere, a tent or a stall is a "shed", a tractor a "car".
##
## The slots are filled as in the suburb: a big house, a shack with the basement (so every map has
## a part under a roof), a landmark, ordinary tiles from the style's pool, open tiles. On top of
## that trodden paths join the tiles.
##
## "tiles": kinds of tile -> weight: a map scene (maps/suburb/, maps/pine_hollow/, HILLS), "house",
##   "trees", or one of the functions in _build().
## "landmarks": the same, one of them per map. "open": what may stand on an open tile.
## "parked": things (the sizes of BIG in the tool) that stand in rows; "lanes": those that make up
##   _lanes(), "tall": the high ones among them (kind SHED, in cells); "props": things standing about.
const STYLES := {
	"snow": {"name": "Snowy village", "ground": [Color(0.365, 0.415, 0.505), Color(0.375, 0.425, 0.51), Color(0.36, 0.41, 0.505)],
		"cliff": Color(0.5, 0.55, 0.66), "path": "snow_path", "house": "wood_floor", "main": "wood_floor", "rooms": [12, 22],
		"tiles": {"cabins": 2.5, "house": 1.0, "snow fort": 1.8, "ice pond": 1.2, "igloos": 1.2, "logs": 1.0, "rocks": 1.0, "hut_a": 0.8, "hut_b": 0.8,
			"fence_l": 1.0, "fence_t": 0.8, "trees": 1.6, "parked": 0.8, "hill": 2.0},
		"landmarks": {"big ice pond": 1.0}, "open": {"igloos": 1.0, "ice pond": 1.0, "": 1.0},
		"parked": [Vector2i(3, 6), Vector2i(3, 6), Vector2i(3, 4), Vector2i(4, 8)], "trees": 1.6,
		"props": {Vector2i(2, 2): 3.0, Vector2i(3, 3): 0.8, Vector2i(2, 4): 1.5, Vector2i(3, 4): 1.0, Vector2i(3, 6): 0.7, "bench": 0.5, "logs": 1.0}},
	"camp": {"name": "Summer camp", "ground": [Color(0.15, 0.19, 0.14), Color(0.16, 0.19, 0.14), Color(0.145, 0.185, 0.145)],
		"cliff": Color(0.36, 0.36, 0.34), "path": "mud", "house": "wood_floor", "main": "wood_floor", "rooms": [12, 24],
		"tiles": {"cabins": 3.0, "tents": 2.5, "logs": 1.2, "rocks": 1.0, "jungle_a": 1.0, "jungle_b": 1.0, "hut_a": 0.7, "pond": 1.0,
			"trees": 1.6, "parked": 0.8, "cave": 0.8, "hill": 2.0, "laundry_yard": 0.5},
		"landmarks": {"cave": 1.0}, "open": {"campfire": 1.0, "": 1.5},
		"parked": [Vector2i(3, 6)], "trees": 2.6,
		"props": {Vector2i(2, 2): 2.0, Vector2i(3, 6): 1.0, Vector2i(2, 4): 1.5, Vector2i(4, 5): 1.0, "picnic": 1.5, "logs": 1.5}},
	"farm": {"name": "Farm", "ground": [Color(0.22, 0.22, 0.14), Color(0.21, 0.22, 0.14), Color(0.23, 0.22, 0.145)],
		"cliff": Color(0.38, 0.33, 0.27), "path": "mud", "house": "wood_floor", "main": "straw", "rooms": [16, 30],
		"tiles": {"field": 3.0, "stable": 1.6, "hay": 2.0, "pumpkins": 1.0, "hens": 1.4, "parked": 1.2, "house": 0.8, "fence_l": 1.0, "fence_t": 1.0,
			"fence_pen": 0.6, "trees": 1.2, "hedges": 0.5, "hill": 1.8},
		"landmarks": {"stable": 1.0, "big_wheat_field": 1.0}, "open": {"hay": 1.0, "field": 1.0, "": 1.0},
		"parked": [Vector2i(3, 6), Vector2i(5, 7), Vector2i(3, 4), Vector2i(3, 8)], "trees": 0.8,
		"lanes": [Vector2i(3, 8), Vector2i(2, 3), Vector2i(3, 6)], "tall": Vector2i(4, 3),
		"props": {Vector2i(2, 3): 2.5, Vector2i(2, 2): 1.0, Vector2i(3, 3): 0.8, Vector2i(3, 6): 1.0, Vector2i(3, 4): 0.8, "logs": 1.0}},
	"fair": {"name": "Fair", "ground": [Color(0.26, 0.22, 0.17), Color(0.25, 0.22, 0.18), Color(0.27, 0.22, 0.17)],
		"cliff": Color(0.35, 0.31, 0.37), "path": "sawdust", "house": "deck", "main": "sawdust", "rooms": [16, 30],
		"tiles": {"stalls": 4.0, "stage": 1.0, "carousel": 1.0, "fence_l": 0.8, "fence_t": 0.8, "fence_pen": 0.8, "house": 0.6,
			"parked": 0.6, "laundry_yard": 0.7, "trees": 0.8, "hill": 1.5},
		"landmarks": {"stage": 1.0}, "open": {"carousel": 1.5, "": 1.0},
		"parked": [Vector2i(3, 6)], "trees": 0.7,
		"lanes": [Vector2i(4, 4), Vector2i(5, 5), Vector2i(3, 6), Vector2i(3, 3)], "tall": Vector2i(5, 3),
		"props": {Vector2i(2, 2): 2.0, Vector2i(2, 3): 2.0, Vector2i(3, 3): 1.5, Vector2i(4, 4): 1.0, "bench": 1.0, "picnic": 0.7, "bin": 0.7}},
	"junkyard": {"name": "Junkyard", "ground": [Color(0.21, 0.19, 0.17), Color(0.2, 0.19, 0.18), Color(0.22, 0.19, 0.16)],
		"cliff": Color(0.37, 0.3, 0.27), "path": "oily", "house": "concrete", "main": "concrete", "rooms": [14, 26],
		"tiles": {"wrecks": 4.0, "cubes": 2.0, "garage": 1.2, "crane": 1.0, "fence_l": 1.0, "fence_t": 1.0, "fence_pen": 0.7, "long_wall": 0.6,
			"log_yard": 0.8, "house": 0.5, "parked": 1.0, "hill": 2.2, "trees": 0.4},
		"landmarks": {"crane": 1.0}, "open": {"cubes": 1.0, "wrecks": 0.7, "": 0.7},
		"parked": [Vector2i(3, 6), Vector2i(3, 5), Vector2i(4, 10), Vector2i(3, 4)], "trees": 0.4,
		"lanes": [Vector2i(3, 6), Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 4)], "tall": Vector2i(3, 5),
		"props": {Vector2i(2, 2): 2.5, Vector2i(3, 3): 0.8, Vector2i(2, 3): 1.5, Vector2i(3, 4): 1.0, Vector2i(3, 5): 1.5, "dumpster": 1.0, "logs": 1.0}},
	# (Built by a map type of its own: WoodlandTheme.)
	"forest": {"name": "Forest", "theme": MapGenerator.MapType.WOODLAND, "ground": [Color(0.17, 0.2, 0.135), Color(0.165, 0.2, 0.14), Color(0.175, 0.2, 0.13)],
		"cliff": Color(0.34, 0.35, 0.33)},
}
const PINE_SCENES := "res://maps/pine_hollow/"
const PINE := ["hut_a", "hut_b", "jungle_a", "jungle_b", "logs", "pond", "rocks", "clearing"]
const WAY := 4 ## Cells: how wide the paths are.
const MORE_PALLETS := 1.0 ## Loops added to a tile: as many pallets in all as in the suburb.
const PATH_CHANCE := 0.6 ## Of a path between two neighbouring tiles.

## Structures drawn cell by cell with the letters of MapCanvas.STAMP_KINDS (a space: nothing).
## "inside": every "." lies under a roof, on this floor. "things": [size, middle (cells), quarter
## turns]. "decor": [what, where (cells)].
const PLANS := {
	"cave": {"inside": "cave", "rows": [
		"     rrrrrrrrrrrrrr         ",
		"   rrrrrrrrrrrrrrrrrrrr     ",
		"  rrrrrrrrrrrrrrrrrrrrrrr   ",
		" rrrr.........rrrrrrrrrrrr  ",
		" rrr...........rrr.....rrr  ",
		"rrr.....................rrr ",
		"rrr.....................rrr ",
		"rrr......................rrr",
		"rrrr.....rrrr............rrr",
		" rrr.....rrrrr...........rrr",
		" rrrr....rrrrr..........rrr ",
		"  rrr....rrrrrrrrrr.....rrr ",
		"  rrr....rrrrrrrrrr.....rrr ",
		"  rrrrPPPrrrr   rrr.....rr  ",
		"  rrrr...rr      rr.....rr  "],
		"decor": [["embers", Vector2(12, 6)], ["bats", Vector2(19, 7.5)], ["candle", Vector2(3.4, 6.0)], ["candle", Vector2(24.5, 9.5)]]},
	"stable": {"inside": "straw", "rows": [
		"#########ww###################",
		"#nn...i.....i.....inn...i....#",
		"#.....i.....i.....i.....i....#",
		"#.....i.....i.....i.....i....#",
		"#.....i.....i.....i.....i....#",
		"#............................#",
		"P.............................",
		"P.............................",
		"P.............................",
		"#............................#",
		"#....i.....i.....i.....i.....#",
		"#....i.....i.....i.....i.....#",
		"#....i.....i.....i.....i.....#",
		"#....i.....inn...i.....i...nn#",
		"################ww############"],
		"decor": [["lantern", Vector2(6.5, 5.6)], ["lantern", Vector2(18.5, 5.6)], ["lantern", Vector2(11.5, 9.4)], ["lantern", Vector2(23.5, 9.4)]]},
	"snow fort": {"rows": [
		"ssssssPPPssssss",
		"s.............s",
		"s.............s",
		"s.............s",
		"...............",
		"...............",
		"...............",
		"s.............s",
		"s.............s",
		"s.............s",
		"sssss...sssssss"], "things": [[Vector2i(2, 2), Vector2(4, 5.5), 0]]},
}

var _style: Dictionary
var _fires := 0


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	_style = STYLES[preset["style"]]
	_paths(canvas, MapLayouts.tiles_by_kind(preset))
	super(canvas, preset)


## (The pieces of the forest mark places for hooks: a random map finds its own.)
func place_objectives(c: MapCanvas, tiles: Dictionary) -> void:
	c.markers.clear()
	super(c, tiles)


## Trodden ways from tile to tile, winding a little.
func _paths(c: MapCanvas, tiles: Dictionary) -> void:
	const STEP := 5
	var playable := {}
	for key: String in tiles:
		if key != ".":
			for tile: Vector2i in tiles[key]:
				playable[tile] = true
	for tile: Vector2i in playable:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not playable.has(tile + way) or not c.chance(PATH_CHANCE):
				continue
			var aside := Vector2i(way.y, way.x)
			var at := MapLayouts.tile_rect(tile).get_center()
			var off := 0
			for k in MapLayouts.TILE_SIZE / STEP:
				var from := at + way * k * STEP + aside * off
				_paint(Rect2i(from, way * STEP + aside * WAY).grow_individual(1 if way.x != 0 else 0, 1 if way.y != 0 else 0, 0, 0), _style["path"])
				off = clampi(off + c.rng.randi_range(-1, 1), -2, 2) if k < MapLayouts.TILE_SIZE / STEP - 3 else off - signi(off)


func _paint(rect: Rect2i, kind: String, inside := false) -> void:
	var item := {"rect": rect.intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)), "kind": kind}
	if inside:
		item["inside"] = true
	MapGenerator.floors.append(item)


func _decor(what: String, at: Vector2) -> void:
	MapGenerator.decor.append([what, at * Rules.CELL_SIZE])


# --- Slots -------------------------------------------------------------------------------------

func build_main_building(c: MapCanvas, area: Rect2i) -> void:
	super(c, area)
	MapGenerator.floors.back()["kind"] = _style["main"]


func build_landmark(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	_build(c, c.pick_weighted(_style["landmarks"]), inner)
	_dress(c, inner, 1, 2)


func _tile_weights() -> Dictionary:
	var weights: Dictionary = _style["tiles"].duplicate()
	match option("hills", Amount.NORMAL):
		Amount.FEW:
			weights.erase("hill")
			weights.erase("stage")
		Amount.MANY:
			weights["hill"] = 8.0
	return weights


func build_tile(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	var kind: String = c.pick_weighted(_tile_weights())
	if _hill_tile < 0:
		_hill_tile = c.rng.randi_range(0, 5)
	if _tiles_built == _hill_tile and option("hills", Amount.NORMAL) != Amount.FEW:
		kind = "hill"
	_tiles_built += 1
	_build(c, kind, inner)
	_filler_pallets(c, inner, MORE_PALLETS)
	if c.chance(TILE_LOCKER_CHANCE):
		against_wall(c, inner, WallKind.LOCKER)
	_dress(c, inner, 1, 2)


func build_open_tile(c: MapCanvas, area: Rect2i) -> void:
	var inner := area.grow(-TILE_MARGIN)
	var kind: String = c.pick_weighted(_style["open"])
	if _fires == 0 and _style["open"].has("campfire"): # (one on every camp)
		kind = "campfire"
	_build(c, kind, inner)
	_filler_pallets(c, inner, MORE_PALLETS * 0.7)
	_dress(c, inner, 1, 1)


func _build(c: MapCanvas, kind: String, area: Rect2i) -> void:
	match kind:
		"":
			pass
		"hill":
			_structure(c, c.pick(HILLS), area)
		"house":
			_house(c, area)
		"trees":
			_trees(c, area, c.rng.randi_range(6, 10))
		"parked":
			_car_park(c, area)
		"cabins":
			_cabins(c, area)
		"cave", "stable", "snow fort":
			_plan(c, PLANS[kind], area)
		"ice pond":
			_ice_pond(c, area, Vector2i(c.rng.randi_range(12, 16), c.rng.randi_range(9, 12)))
		"big ice pond":
			_ice_pond(c, area, Vector2i(20, 15))
			_thing(c, Vector2i(5, 5), area)
			_cabins(c, area, 1)
		"igloos":
			for k in 2:
				_thing(c, Vector2i(5, 5), area, 3)
			_thing(c, Vector2i(3, 3), area, 2)
			_filler_pallets(c, area, 1.0)
		"tents":
			_tents(c, area)
		"campfire":
			_campfire(c, area)
		"field":
			_field(c, area)
		"pumpkins":
			_pumpkins(c, area)
		"hens":
			if _structure(c, "fence_pen", area):
				_paint(_last_spot.grow(-3), "straw")
				_decor("hens", Vector2(_last_spot.get_center()))
		"hay", "stalls", "wrecks":
			_lanes(c, area)
		"cubes":
			_cubes(c, area)
		"stage":
			_stage(c, area)
		"carousel":
			_carousel(c, area)
		"crane":
			_thing(c, Vector2i(5, 7), area, 3)
			_lanes(c, area, 1)
			_cubes(c, area)
		_:
			_structure(c, kind, area)


func _path_of(name: String) -> String:
	return PINE_SCENES + name + ".tscn" if name in PINE else super(name)


func _structure(c: MapCanvas, name: String, area: Rect2i, margin := 2) -> bool:
	var before := c.scene_nodes.size()
	if not super(c, name, area, margin):
		return false
	var scene: MapScene = c.scene_nodes[-1] if c.scene_nodes.size() > before else null
	if scene and scene.indoor.has_area():
		_paint(Rect2i(_last_spot.position + scene.indoor.position, scene.indoor.size), _style["house"], true)
	return true


func _building(c: MapCanvas, rect: Rect2i, doors: int, door_width: int, windows: int, room_min: int, room_max: int, lockers := 0) -> void:
	if room_min == 12: # (the big one)
		room_min = _style["rooms"][0]
		room_max = _style["rooms"][1]
	super(c, rect, doors, door_width, windows, room_min, room_max, lockers)
	_paint(rect.grow(-1), _style["house"], true)


func _trees(c: MapCanvas, area: Rect2i, count: int) -> void:
	super(c, area, roundi(count * _style["trees"]))


func _prop(c: MapCanvas, area: Rect2i) -> void:
	var what: Variant = c.pick_weighted(_style["props"])
	if what is Vector2i:
		_thing(c, what, area)
	else:
		_structure(c, "props/" + what, area, 1)


# --- Pieces --------------------------------------------------------------------------------------

## One big thing (sprites/outdoor/<style>/cars/), `size` cells across and along, somewhere free in
## `area`, turned any of the 8 ways, or `turn` quarters. Its cells, or an empty rectangle.
func _thing(c: MapCanvas, size: Vector2i, area: Rect2i, margin := 1, turn := -1) -> Rect2i:
	var slant := turn < 0 and c.chance(0.3)
	var quarters := c.rng.randi_range(0, 3) if turn < 0 else turn
	var taken := Vector2i.ONE * ceili((size.x + size.y) * 0.7072) if slant else size if quarters % 2 == 0 else Vector2i(size.y, size.x)
	var spot := c.find_spot(taken, area, margin)
	if spot.has_area():
		_put(c, size, Vector2(spot.position) + Vector2(taken) / 2.0, quarters * PI / 2.0 + (PI / 4.0 if slant else 0.0))
	return spot


func _put(c: MapCanvas, size: Vector2i, middle: Vector2, rotation: float) -> void:
	MapGenerator.add_free_piece(c, WallKind.CAR, middle * Rules.CELL_SIZE, rotation, size)


## A few things of the style's "parked" side by side.
func _car_park(c: MapCanvas, area: Rect2i) -> void:
	var sizes: Array = []
	for k in c.rng.randi_range(3, 4):
		sizes.append(c.pick(_style["parked"]))
	var wide := 0
	var long := 0
	for size: Vector2i in sizes:
		wide += size.x + 3
		long = maxi(long, size.y)
	var lying := c.chance(0.5)
	var spot := c.find_spot(Vector2i(long, wide - 3) if lying else Vector2i(wide - 3, long), area, 2)
	if not spot.has_area():
		return
	var at := 0.0
	for size: Vector2i in sizes:
		var middle := Vector2(at + size.x / 2.0, long - size.y / 2.0)
		at += size.x + 3
		_put(c, size, Vector2(spot.position) + (Vector2(middle.y, middle.x) if lying else middle), (PI * 1.5 if lying else 0.0) + (PI if c.chance(0.3) else 0.0))


## A structure of PLANS, turned and mirrored at random. False if it does not fit.
func _plan(c: MapCanvas, plan: Dictionary, area: Rect2i) -> bool:
	var rows: Array = plan["rows"]
	var size := Vector2i(rows[0].length(), rows.size())
	var mirror := c.chance(0.5)
	for turns: int in [c.rng.randi_range(0, 3), 0, 1]:
		var taken := size if turns % 2 == 0 else Vector2i(size.y, size.x)
		var spot := c.find_spot(taken, area, 2)
		if not spot.has_area():
			continue
		c.stamp(rows, spot.position, turns, mirror)
		if plan.has("inside"):
			for y in size.y:
				for x in size.x:
					if rows[y][x] in ".PnC":
						var cell := Vector2i(_turned(Vector2(x, y) + Vector2(0.5, 0.5), size, turns, mirror).floor()) + spot.position
						c.mark_indoor(Rect2i(cell, Vector2i.ONE))
			_paint(spot.grow(-1), plan["inside"], true) if plan["inside"] == "straw" else _paint_rows(rows, size, turns, mirror, spot.position, plan["inside"])
		for y in size.y: # (nothing before the pallets and the windows)
			for x in size.x:
				if rows[y][x] in "Pw":
					var middle := (Vector2(spot.position) + _turned(Vector2(x, y) + Vector2(0.5, 0.5), size, turns, mirror)) * Rules.CELL_SIZE
					var upright: bool = y > 0 and rows[y - 1][x] == rows[y][x] or y < size.y - 1 and rows[y + 1][x] == rows[y][x]
					c.keep_clear(middle, Vector2.DOWN if upright != (turns % 2 == 1) else Vector2.RIGHT, Rules.CELL_SIZE / 2.0)
		for thing: Array in plan.get("things", []):
			_put(c, thing[0], Vector2(spot.position) + _turned(thing[1], size, turns, mirror), (thing[2] + turns) * PI / 2.0)
		for item: Array in plan.get("decor", []):
			_decor(item[0], Vector2(spot.position) + _turned(item[1], size, turns, mirror))
		return true
	return false


## The floor under a plan whose outline is uneven: row by row, only what lies inside.
func _paint_rows(rows: Array, size: Vector2i, turns: int, mirror: bool, origin: Vector2i, kind: String) -> void:
	for y in size.y:
		var row: String = rows[y]
		var from := row.find(".")
		var pallet := row.find("P")
		if pallet >= 0:
			from = pallet if from < 0 else mini(from, pallet)
		var to := maxi(row.rfind("."), row.rfind("P")) + 1
		if from < 0:
			continue
		var a := _turned(Vector2(from, y), size, turns, mirror)
		var b := _turned(Vector2(to, y + 1), size, turns, mirror)
		_paint(Rect2i(Vector2i(a.min(b)) + origin, Vector2i((b - a).abs())), kind, true)


## Where the point `at` of a plan (cells) lies when it is mirrored and then turned, as MapCanvas.stamp().
static func _turned(at: Vector2, size: Vector2i, turns: int, mirror: bool) -> Vector2:
	if mirror:
		at.x = size.x - at.x
	for turn in turns % 4:
		at = Vector2(size.y - at.y, at.x)
		size = Vector2i(size.y, size.x)
	return at


## Two or three little houses of one room, each with a door, a window and a locker.
func _cabins(c: MapCanvas, area: Rect2i, count := 0) -> void:
	for k in count if count > 0 else c.rng.randi_range(2, 3):
		var spot := c.find_spot(Vector2i(c.rng.randi_range(9, 11), c.rng.randi_range(8, 10)), area, 3)
		if spot.has_area():
			_building(c, spot, 2 if c.chance(0.5) else 1, 3, 1, 99, 99, 1)


func _ice_pond(c: MapCanvas, area: Rect2i, size: Vector2i) -> void:
	var spot := c.find_spot(size if c.chance(0.5) else Vector2i(size.y, size.x), area, 2)
	if spot.has_area():
		MapGenerator.add_free_area(c, WallKind.WATER, _uneven(c, Rect2(spot)))
	_thing(c, Vector2i(2, 2), area)
	_thing(c, Vector2i(2, 4), area)


## A fire with logs to sit on around it; on every camp there is one for sure, on the open tiles.
func _campfire(c: MapCanvas, area: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(15, 15), area, 1)
	if not spot.has_area():
		return
	var middle := Vector2(spot.position) + Vector2(7.5, 7.5)
	_paint(spot.grow(-2), "mud")
	_put(c, Vector2i(3, 3), middle, 0.0)
	_fires += 1
	for k in 4:
		if k == 0 or c.chance(0.8):
			_put(c, Vector2i(2, 4), middle + Vector2.from_angle(k * PI / 2.0) * 5.5, k * PI / 2.0)


## Tents around a fire, some of them high.
func _tents(c: MapCanvas, area: Rect2i) -> void:
	_campfire(c, area)
	for k in 3:
		_thing(c, c.pick([Vector2i(4, 5), Vector2i(4, 6)]), area, 2)
	for k in 2:
		c.place_rect(c.pick([Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]), area, WallKind.SHED, 2)


## Ploughed land with rows of maize, a scarecrow and what works there.
func _field(c: MapCanvas, area: Rect2i) -> void:
	var lying := c.chance(0.5)
	var spot := c.find_spot(Vector2i(28, 21) if lying else Vector2i(21, 28), area, 1)
	if not spot.has_area():
		return
	_paint(spot, "plough")
	var along := Vector2i.RIGHT if lying else Vector2i.DOWN
	var way := Vector2i(along.y, along.x)
	for row: int in [1, 2, 6, 7, 13, 14, 18, 19]:
		var from := 0
		while from < 26:
			var length := c.rng.randi_range(6, 11)
			for k in range(from, mini(from + length, 28)):
				c.set_kind(spot.position + along * k + way * row, WallKind.WHEAT)
			from += length + 3
	var inner := Rect2i(spot.position + way * 8, along * 28 + way * 5)
	_thing(c, c.pick([Vector2i(3, 6), Vector2i(3, 4)]), inner, 1, 3 if lying else 0)
	_thing(c, Vector2i(2, 2), inner, 1, 0)
	_decor("crows", Vector2(spot.get_center()))


## Pumpkins in rows on ploughed land.
func _pumpkins(c: MapCanvas, area: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(22, 17), area, 1)
	if not spot.has_area():
		return
	_paint(spot, "plough")
	for y in 3:
		for x in 4:
			if c.chance(0.75):
				var size := Vector2i(3, 2) if c.chance(0.5) else Vector2i(2, 2)
				c.fill(Rect2i(spot.position + Vector2i(1 + x * 6, 1 + y * 6), size), WallKind.LOW_ROCK)
	_filler_pallets(c, area, 0.8)


## Things in rows with lanes between them, a pallet here and there between two high ones: hay
## and wagons, stalls, wrecks.
func _lanes(c: MapCanvas, area: Rect2i, count := 2) -> void:
	const LANE := 5
	var tall: Vector2i = _style["tall"]
	var lying := c.chance(0.5)
	var long := 30
	var deep := 0
	var rows: Array = [] # [things: [size, high], how deep]
	for k in count:
		var row: Array = []
		var at := 0
		while true:
			var high := c.chance(0.5)
			var size: Vector2i = tall if high else c.pick(_style["lanes"])
			if at + size.x > long:
				break
			row.append([size, high, at])
			at += size.x + 3
		var most: int = row.map(func(thing: Array) -> int: return thing[0].y).max()
		rows.append([row, most])
		deep += most + (LANE if k > 0 else 0)
	var spot := c.find_spot(Vector2i(long, deep) if not lying else Vector2i(deep, long), area, 2)
	if not spot.has_area():
		if count > 1:
			_lanes(c, area, count - 1)
		return
	var down := 0
	for k in rows.size():
		var row: Array = rows[k][0]
		for i in row.size():
			var size: Vector2i = row[i][0]
			# (They face the lane: the first row down, the last one up.)
			var top: int = down + (rows[k][1] - size.y if k == 0 else 0)
			var rect := Rect2i(row[i][2], top, size.x, size.y)
			if row[i][1]:
				c.fill(_laid(rect, lying, spot.position), WallKind.SHED)
				if i > 0 and row[i - 1][1] and c.chance(minf(0.55 * [0.4, 1.0, 1.7][option("pallets", Amount.NORMAL)], 0.95)):
					var gap := _laid(Rect2i(rect.position.x - 3, top + size.y / 2, 3, 1), lying, spot.position)
					c.fill(gap, WallKind.PALLET)
					c.keep_clear(Vector2(gap.position * 2 + gap.size) / 2.0 * Rules.CELL_SIZE, Vector2.DOWN if lying else Vector2.RIGHT, 1.5 * Rules.CELL_SIZE)
			else:
				var laid := _laid(rect, lying, spot.position)
				_put(c, size, Vector2(laid.position) + Vector2(laid.size) / 2.0, (0.0 if k == 0 else PI) + (-PI / 2.0 if lying else 0.0))
		down += rows[k][1] + LANE


static func _laid(rect: Rect2i, lying: bool, origin: Vector2i) -> Rect2i:
	return Rect2i(origin + Vector2i(rect.position.y, rect.position.x), Vector2i(rect.size.y, rect.size.x)) if lying \
		else Rect2i(origin + rect.position, rect.size)


## Stacks of pressed cars, tyres and scrap, with room to run around them.
func _cubes(c: MapCanvas, area: Rect2i) -> void:
	for k in c.rng.randi_range(3, 5):
		c.place_rect(c.pick([Vector2i(3, 3), Vector2i(2, 5), Vector2i(5, 2), Vector2i(4, 2)]), area, WallKind.SHED, 2)
	for k in 2:
		_rock(c, c.pick([Vector2i(5, 4), Vector2i(4, 5)]), area, WallKind.ROCK)
	c.place_rect(Vector2i(4, 2), area, WallKind.LOW_ROCK, 2)
	_thing(c, Vector2i(3, 4), area)
	_thing(c, Vector2i(3, 3), area, 2)


## A stage (a hill of boards) with a generator on it, loudspeakers and benches before it.
func _stage(c: MapCanvas, area: Rect2i) -> void:
	if option("hills", Amount.NORMAL) == Amount.FEW:
		_lanes(c, area)
		return
	var lying := c.chance(0.5)
	var spot := c.find_spot(Vector2i(20, 25) if not lying else Vector2i(25, 20), area, 1)
	if not spot.has_area():
		_structure(c, c.pick(HILLS), area)
		return
	var flip := c.chance(0.5) # the stage at the other end
	var at := func(point: Vector2) -> Vector2:
		var place := Vector2(point.x, 25.0 - point.y) if flip else point
		return Vector2(spot.position) + (Vector2(place.y, place.x) if lying else place)
	# The way up is behind it.
	var turn := (2 if not flip else 0) if not lying else (1 if not flip else 3)
	MapGenerator.add_free_piece(c, WallKind.HILL, at.call(Vector2(10, 5)) * Rules.CELL_SIZE, turn * PI / 2.0, Vector2i(14, 10))
	MapGenerator.add_free_piece(c, WallKind.GENERATOR, at.call(Vector2(10, 6)) * Rules.CELL_SIZE, 0.0)
	_decor("spotlights", at.call(Vector2(10, 8.5)))
	for k in 3:
		for side: float in [-1.0, 1.0]:
			var middle: Vector2 = at.call(Vector2(10.0 + side * 4.5, 14.5 + k * 4.0))
			var half := Vector2(3.0, 0.5) if not lying else Vector2(0.5, 3.0)
			c.fill(Rect2i(Vector2i((middle - half).round()), Vector2i(half * 2.0)), WallKind.LOG_PILE)


func _carousel(c: MapCanvas, area: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(13, 13), area, 1)
	if spot.has_area():
		var middle := Vector2(spot.position) + Vector2(6.5, 6.5)
		_paint(spot, "sawdust")
		_put(c, Vector2i(7, 7), middle, 0.0)
	for k in 2:
		_thing(c, c.pick([Vector2i(4, 4), Vector2i(3, 3)]), area, 2)
	c.place_rect(_style["tall"], area, WallKind.SHED, 2)
