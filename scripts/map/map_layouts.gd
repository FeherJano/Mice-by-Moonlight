class_name MapLayouts
extends RefCounted
## Map layout presets: the shape of a map and where its big pieces go, as a grid of
## tiles. Built on the principles of Dead by Daylight's maps: the map is made of
## 16 x 16 m tiles (TILE_SIZE cells at our speed ratio, 4 m/s = 10 cells/s), the
## main building sits near one end, the shack near the other, the middle is open,
## and every other tile gets one structure from the map type's tile pool.
## Maps need not be square: long, L-shaped, cross-shaped and notched maps work.
##
## Tile characters in "rows":
##   .  outside the map (solid)
##   t  an ordinary tile, filled from the map type's pool (loops, walls, filler)
##   o  open middle: a sparse tile with only light filler
##   M  main building: two M tiles side by side (or one above the other) hold it
##   S  the shack: a small square building with one window
##   L  the landmark
## Other keys:
##   "walls": long dividing walls along tile edges, each [from, to] in tile corner
##     coordinates (a horizontal or vertical line).
##   "main_turns", "main_mirror", "shack_turns": how the fixed buildings face.
##   "landmark": which landmark of the map type.
##   "props": weights of the small set pieces (benches, cars, poles ...) that give
##     the preset its look; see the map type.

const TILE_SIZE := 40

## The presets in play: fixed maps. "theme" is the map type (MapGenerator.MapType) that builds
## it; "ground" its ground shades. "plan" is the seed of the place: streets, houses, camps, trees and
## loops are the same in every match, so one gets to know them; only the generators, hooks,
## chests, gates and the hatch move (MapTheme.place_by_match()). To choose another place, look at some
## with `generate(1, 0, layout, {"plan": n})`; tests/map_preview.tscn draws maps.
const LAYOUTS := [
	{
		"name": "Mouser's Dwelling",
		"theme": MapGenerator.MapType.WOODLAND, "style": "forest", "random": true, "plan": 8,
		"rows": ["ttttt", "ttttt", "ttttt", "ttttt", "ttttt"],
		"ground": [Color(0.17, 0.2, 0.135), Color(0.165, 0.2, 0.14), Color(0.175, 0.2, 0.13)],
		"walls": [],
	},
	{
		"name": "Pawdonfield",
		"theme": MapGenerator.MapType.NEIGHBORHOOD, "random": true, "plan": 14, "landmark": "playground",
		"rows": ["ttttt", "ttttt", "ttttt", "ttttt", "ttttt"],
		"walls": [],
	},
	{
		"name": "Coldwhisker Farm",
		"theme": MapGenerator.MapType.FARM, "style": "farm", "random": true, "plan": 3, "farmhouse": "middle", "shack": "corner",
		"rows": ["ttttt", "ttttt", "ttttt", "ttttt", "ttttt"],
		"ground": [Color(0.3, 0.29, 0.15), Color(0.29, 0.29, 0.155), Color(0.31, 0.29, 0.15)],
		"walls": [],
	},
	{ # (see WarehouseTheme: the lower floor and the upper, a letter for each tile)
		"name": "Gideon Mouse Plant",
		"theme": MapGenerator.MapType.WAREHOUSE, "side": 30, "building": "warehouse", "random": true, "plan": 1,
		"rows": ["tttt", "tttt", "tttt", "tttt"],
		"floors": [["cdrf", "eoom", "soof", "hgsw"], ["elkp", "rooE", "Woob", "tsva"]], "drawn": true, # (what is in them: MeatPlant)
	},
	{ # (see HospitalTheme: a tile is a room or a part of one; what is in them: HospitalRooms)
		"name": "Purry's Memorial Institute",
		"theme": MapGenerator.MapType.HOSPITAL, "side": 32, "building": "hospital", "random": true, "plan": 1,
		"rows": ["ttt", "ttt", "ttt", "ttt", "ttt", "ttt"],
		"rooms": [["wash", Vector2i(0, 0), 0], ["surgery", Vector2i(1, 0), 0], ["waiting", Vector2i(2, 0), 0], ["lab", Vector2i(0, 1), 0], ["hall", Vector2i(1, 1), 0], ["xray", Vector2i(2, 1), 0],
			["kitchen", Vector2i(0, 2), 0], ["therapy", Vector2i(1, 2), 0], ["ward", Vector2i(2, 2), 0], ["long", Vector2i(0, 3), 0], ["block", Vector2i(1, 3), 0],
			["waiting", Vector2i(0, 5), 2], ["double", Vector2i(1, 5), 0]],
		"exits": [[Vector2i(2, 0), Vector2i.UP], [Vector2i(0, 5), Vector2i.DOWN]],
	},
	{ # (what is where: SchoolRooms.PRESET)
		"name": "Mousewich Elementary School",
		"theme": MapGenerator.MapType.SCHOOL, "side": 24, "building": "school", "random": true, "plan": 1, "rows": SchoolTheme.ROWS,
	},
	{ # (what is where: LaboratoryRooms.PRESET)
		"name": "Pawkins National Laboratory",
		"theme": MapGenerator.MapType.LABORATORY, "side": 24, "building": "laboratory", "random": true, "plan": 1, "rows": SchoolTheme.ROWS,
	},
]

## The shapes the random maps are drawn from (MapGenerator.random_layout()): how many tiles they
## have; MapShape makes the outline.
const SHELVED_LAYOUTS := [
	{
		"name": "Maple Court",
		"rows": [
			".tMMt",
			"ttoot",
			"tLoot",
			"ttoot",
			".tSt.",
		],
		"main_turns": 0, "main_mirror": false, "shack_turns": 0,
		"landmark": "fountain",
		"props": {"car": 3.0, "bench": 2.0, "mailbox": 2.0, "pole": 1.0},
		"walls": [],
	},
	{
		"name": "Parkside",
		"rows": [
			"tMtt.",
			"tMoot",
			"tooLt",
			"ttoot",
			".Stt.",
		],
		"main_turns": 1, "main_mirror": false, "shack_turns": 1,
		"landmark": "playground",
		"props": {"bench": 3.0, "picnic": 3.0, "bin": 2.0, "pole": 1.0},
		"walls": [],
	},
	{
		"name": "Wheatfield Row",
		"rows": [
			"ttMMt",
			"toooL",
			"toott",
			"ttoot",
			".tSt.",
		],
		"main_turns": 2, "main_mirror": true, "shack_turns": 2,
		"landmark": "wheat field",
		"props": {"logs": 1.0, "bench": 1.5, "dumpster": 1.5, "car": 1.0},
		"walls": [],
	},
	{
		"name": "Poolside Estate",
		"rows": [
			"MMtt.",
			"toott",
			"tLoot",
			"ttoot",
			".ttSt",
		],
		"main_turns": 0, "main_mirror": true, "shack_turns": 3,
		"landmark": "pool",
		"props": {"bench": 2.0, "car": 2.0, "picnic": 1.0, "bus stop": 1.0},
		"walls": [],
	},
	{
		"name": "Mill Lane",
		"rows": [
			"tMtt",
			"tMot",
			"tooL",
			"toot",
			"tSot",
		],
		"main_turns": 3, "main_mirror": false, "shack_turns": 0,
		"landmark": "log yard",
		"props": {"logs": 3.0, "pole": 3.0, "dumpster": 2.0, "car": 1.0},
		"walls": [[Vector2i(0, 3), Vector2i(2, 3)]],
	},
]


## The shapes of small and large random maps (MatchSetup, "size").
const SMALL_SHAPES := [
	{"name": "Small Lots", "rows": ["MMt", "tot", "LtS"]},
	{"name": "Cul-de-sac", "rows": ["tMt", "LMt", "tot", ".S."]},
	{"name": "Corner Block", "rows": ["MMt.", "toLt", "tStt"]},
]
const LARGE_SHAPES := [
	{"name": "Old Town", "rows": ["ttMMtt", "tootLt", "ttoott", "toottt", "ttoSot", ".tttt."]},
	{"name": "Outskirts", "rows": ["ttttt.", "tMoott", "tMotLt", "tootot", "ttoott", ".ttSt."],
		"walls": [[Vector2i(2, 4), Vector2i(4, 4)]]},
	{"name": "Long Road", "rows": ["ttMMttt", "tootoot", "tLoottt", "ttottSt", "ttttt.."]},
]


## The shapes of the maps with streets (NeighborhoodTheme), by size: small, medium, large.
const STREET_SHAPES := [
	[{"name": "Quiet Lane", "rows": ["ttt", "ttt", "ttt"]}, {"name": "Corner Lots", "rows": ["tttt", "tttt", "tttt"]}],
	[{"name": "Elm Avenue", "rows": ["ttttt", "ttttt", "ttttt", "ttttt"]}, {"name": "Garden Row", "rows": ["ttttt", "ttttt", "ttttt", "ttttt", "ttttt"]},
		{"name": "Orchard Close", "rows": ["tttt", "tttt", "tttt", "tttt", "tttt"]}],
	[{"name": "Willow Heights", "rows": ["tttttt", "tttttt", "tttttt", "tttttt", "tttttt", "tttttt"]},
		{"name": "Long Road", "rows": ["ttttttt", "ttttttt", "ttttttt", "ttttttt", "ttttttt"]}],
]


## The shapes of the indoor maps (IndoorTheme), by size: small, medium, large.
const INDOOR_SHAPES := [
	[["MMt", "MMt", "tSt"], ["ttMM", "tSMM", "tttt"], ["tott", "tMMS", "tMMt"]],
	[["ttttt", "tMMot", "tMMtt", "tttS."], ["ttMMt", "toMMt", "ttttS", "tttt."], [".tttt", "ttMMt", "toMMt", "tttSt"],
		["tttt", "tMMt", "tMMS", "tott", "tttt"]],
	[["tttttt", "tMMott", "tMMttt", "ttottt", "ttSttt"], ["ttMMtt", "ttMMot", "tttttt", "totStt", ".tttt."],
		["tttttt.", "ttMMtot", "tSMMttt", "tottttt"]],
]
## An indoor map of one kind of building: INDOOR - k for the k-th of IndoorTheme.BUILDINGS.
const INDOOR := -20


static func is_indoor(layout: int) -> bool:
	return layout <= INDOOR and layout > INDOOR - IndoorTheme.BUILDINGS.size()


## An outdoor map of one style: STYLED - k for the k-th of StyleTheme.STYLES.
const STYLED := -30


static func is_styled(layout: int) -> bool:
	return layout <= STYLED and layout > STYLED - StyleTheme.STYLES.size()


## The Test map (layout index TEST): a small map with one of everything, for
## trying things out quickly. Dev test runs start on it (Network.test_layout).
const TEST := -2
const TEST_LAYOUT := {
	"name": "Test map",
	"theme": MapGenerator.MapType.TEST,
	"rows": ["tt", "tt"],
	"ground": [Color(0.15, 0.17, 0.14), Color(0.16, 0.17, 0.15), Color(0.15, 0.16, 0.16)],
	"walls": [],
}


## The map of the tutorial (layout index TUTORIAL), a yard for every thing to learn.
const TUTORIAL := -3
const TUTORIAL_LAYOUT := {
	"name": "Tutorial",
	"theme": MapGenerator.MapType.TUTORIAL,
	"rows": ["tt", "tt"],
	"ground": [Color(0.14, 0.17, 0.13), Color(0.15, 0.18, 0.14), Color(0.14, 0.16, 0.14)],
	"walls": [],
}


## The maps of the chase mode (ChaseTheme): layout index CHASE, CHASE - 1 and so on. A
## match on one of these is a chase (is_chase()): one mouse, one cat, no objectives.
## It ends when the mouse goes down, and what counts is how long that took.
const CHASE := -10
const CHASE_LAYOUTS := [
	{
		"name": "Lumber Camp",
		"theme": MapGenerator.MapType.CHASE,
		"rows": ["cc", "cc"],
		"pieces": [[Vector2i(0, 0), "pine_hollow/shack", 0, false], [Vector2i(1, 0), "pine_hollow/jungle_a", 0, false],
			[Vector2i(0, 1), "pine_hollow/logs", 1, false], [Vector2i(1, 1), "pine_hollow/hut_a", 2, false]],
		"ground": [Color(0.12, 0.16, 0.11), Color(0.13, 0.17, 0.12), Color(0.11, 0.15, 0.12)],
		"walls": [],
	},
	{
		"name": "Back Yards",
		"theme": MapGenerator.MapType.CHASE,
		"rows": ["cc", "cc"],
		"pieces": [[Vector2i(0, 0), "suburb/fence_l", 0, false], [Vector2i(1, 0), "suburb/log_yard", 0, false],
			[Vector2i(0, 1), "suburb/laundry_yard", 0, false], [Vector2i(1, 1), "suburb/fence_pen", 1, false]],
		"ground": [Color(0.14, 0.17, 0.13), Color(0.15, 0.18, 0.14), Color(0.14, 0.16, 0.14)],
		"walls": [],
	},
]


## A random chase map (MapGenerator.random_chase_layout()): a different one of these on
## every tile, each a loop that is fun to run.
const CHASE_RANDOM := -100
const CHASE_PIECES := ["pine_hollow/shack", "pine_hollow/jungle_a", "pine_hollow/jungle_b", "pine_hollow/logs",
	"pine_hollow/hut_a", "pine_hollow/hut_b", "pine_hollow/rocks", "suburb/fence_l", "suburb/fence_pen", "suburb/fence_t",
	"suburb/log_yard", "suburb/laundry_yard", "suburb/long_wall", "suburb/hedges"]


static func is_chase(layout: int) -> bool:
	return layout <= CHASE and layout > INDOOR or layout == CHASE_RANDOM


## The layout with index `layout`; empty for a random map (-1, CHASE_RANDOM).
static func by_index(layout: int) -> Dictionary:
	if layout == TEST:
		return TEST_LAYOUT
	if layout == TUTORIAL:
		return TUTORIAL_LAYOUT
	if layout == CHASE_RANDOM:
		return {}
	if is_chase(layout):
		return CHASE_LAYOUTS[mini(CHASE - layout, CHASE_LAYOUTS.size() - 1)]
	return LAYOUTS[layout] if layout >= 0 and layout < LAYOUTS.size() else {}


## What one can choose from in the dev menu: [name, layout index] each. (The lobby: MatchSetup.layouts().)
static func choices() -> Array:
	var list: Array = [["Random", -1]]
	for k in LAYOUTS.size():
		list.append([LAYOUTS[k]["name"], k])
	for k in IndoorTheme.BUILDINGS.size():
		list.append(["Random: %s" % IndoorTheme.BUILDINGS.values()[k]["name"], INDOOR - k])
	for k in StyleTheme.STYLES.size():
		list.append(["Random: %s" % StyleTheme.STYLES.values()[k]["name"], STYLED - k])
	for k in CHASE_LAYOUTS.size():
		list.append(["Chase (1v1): %s" % CHASE_LAYOUTS[k]["name"], CHASE - k])
	list.append(["Chase (1v1): Random", CHASE_RANDOM])
	return list


static func size_in_tiles(layout: Dictionary) -> Vector2i:
	var rows: Array = layout["rows"]
	var columns := 0
	for row: String in rows:
		columns = maxi(columns, row.length())
	return Vector2i(columns, rows.size())


## The tiles of a layout grouped by character: {"t": [Vector2i, ...], "M": [...], ...}.
static func tiles_by_kind(layout: Dictionary) -> Dictionary:
	var tiles := {}
	var rows: Array = layout["rows"]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var kind := row[x]
			if not tiles.has(kind):
				tiles[kind] = []
			tiles[kind].append(Vector2i(x, y))
	return tiles


## The cell rectangle of one tile.
static func tile_rect(tile: Vector2i) -> Rect2i:
	return Rect2i(tile * TILE_SIZE, Vector2i.ONE * TILE_SIZE)


## The cell rectangle covering a group of tiles (for buildings over several tiles).
static func region_rect(tiles: Array) -> Rect2i:
	var rect := tile_rect(tiles[0])
	for tile: Vector2i in tiles:
		rect = rect.merge(tile_rect(tile))
	return rect
