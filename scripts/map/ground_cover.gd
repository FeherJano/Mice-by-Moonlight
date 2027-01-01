class_name GroundCover
extends RefCounted
## The little things that cover the bare ground outdoors: tufts, fallen leaves, twigs, flowers,
## pebbles, mushrooms, ferns, the dirt on the floor of a cellar and the rubbish in a warehouse or a hospital (ground/cover.png: a row for each Kind, 8 of it, tools/nature_sprites.py).
## Only drawn; where each lies follows from the map, the same for everyone. They grow in drifts: a kind is
## thick in one place and rare in another. Those in SWAY bend when someone goes through (SoftWalls.material()).

enum Kind { TUFT, TALL, LEAVES, STICKS, DAISIES, WILDFLOWERS, PEBBLES, MUSHROOMS, CLOVER, FERNS, DRY, BRANCH, DUST, DAMP, CRACK, RUBBLE, PRAIRIE, STRAW, SEEDS,
	PAPER, SCRAP, SPLINTERS, CARD, WRAP, CANS, BUTTS, RAG, SHARDS, GRIT, SCUFF }
const SIDE := 16
const VARIANTS := 8
const STEP := 2 ## Cells between two places something may lie.
const SWAY := [Kind.TUFT, Kind.TALL, Kind.DAISIES, Kind.WILDFLOWERS, Kind.FERNS, Kind.DRY, Kind.PRAIRIE, Kind.STRAW, Kind.SEEDS]
## Look -> [how full the ground is (0..1), tint, {kind: how often}]. "": the suburb.
const LOOKS := {
	"": [0.4, Color(0.62, 0.66, 0.6), {Kind.TUFT: 5.0, Kind.TALL: 1.6, Kind.DAISIES: 1.5, Kind.WILDFLOWERS: 0.8, Kind.CLOVER: 2.6, Kind.LEAVES: 1.4, Kind.PEBBLES: 0.8, Kind.STICKS: 0.5}],
	"outdoor/forest": [0.42, Color(0.62, 0.64, 0.6), {Kind.TUFT: 3.0, Kind.TALL: 2.2, Kind.LEAVES: 3.6, Kind.STICKS: 2.6, Kind.BRANCH: 0.8, Kind.FERNS: 2.6, Kind.MUSHROOMS: 0.8, Kind.PEBBLES: 1.0,
		Kind.CLOVER: 1.4, Kind.WILDFLOWERS: 0.7}],
	"outdoor/snow": [0.16, Color(0.8, 0.84, 0.9), {Kind.DRY: 3.0, Kind.STICKS: 1.2, Kind.BRANCH: 0.4, Kind.PEBBLES: 0.8}],
	"outdoor/camp": [0.5, Color(0.62, 0.64, 0.58), {Kind.TUFT: 4.0, Kind.TALL: 1.5, Kind.LEAVES: 2.4, Kind.STICKS: 2.0, Kind.FERNS: 1.0, Kind.DAISIES: 1.0, Kind.PEBBLES: 1.0, Kind.MUSHROOMS: 0.5}],
	"outdoor/farm": [1.5, Color(0.66, 0.64, 0.56), {Kind.PRAIRIE: 5.0, Kind.STRAW: 2.4, Kind.SEEDS: 2.0, Kind.TALL: 0.8, Kind.WILDFLOWERS: 0.5}], # (long grass everywhere)
	"outdoor/fair": [0.3, Color(0.62, 0.62, 0.56), {Kind.TUFT: 4.0, Kind.DRY: 1.5, Kind.CLOVER: 1.5, Kind.PEBBLES: 1.2, Kind.LEAVES: 0.6}],
	"outdoor/junkyard": [0.3, Color(0.56, 0.56, 0.52), {Kind.DRY: 4.0, Kind.TUFT: 1.0, Kind.PEBBLES: 2.4, Kind.STICKS: 0.8}],
}

## What lies about in the warehouse, the hospital and the school: the floor's kind -> {kind: how often}. "": any other floor.
const RUBBISH := {
	"": {Kind.PAPER: 1.4, Kind.SCRAP: 2.4, Kind.SPLINTERS: 2.6, Kind.CARD: 1.2, Kind.WRAP: 1.4, Kind.CANS: 0.7, Kind.BUTTS: 1.6, Kind.RAG: 0.4, Kind.SHARDS: 0.6, Kind.CRACK: 0.6},
	"carpet_blue": {Kind.PAPER: 5.0, Kind.BUTTS: 1.4, Kind.CANS: 1.2, Kind.CARD: 0.6, Kind.WRAP: 0.5},
	"linoleum": {Kind.PAPER: 3.0, Kind.BUTTS: 3.0, Kind.CANS: 1.6, Kind.RAG: 0.8, Kind.SCRAP: 0.6},
	"parking": {Kind.SCRAP: 3.4, Kind.BUTTS: 2.4, Kind.CANS: 1.2, Kind.SPLINTERS: 1.4, Kind.CRACK: 1.8, Kind.RUBBLE: 1.6, Kind.RAG: 0.8, Kind.WRAP: 0.8, Kind.PAPER: 0.6},
	"concrete": {Kind.SPLINTERS: 2.8, Kind.CARD: 1.8, Kind.PAPER: 1.4, Kind.WRAP: 1.8, Kind.CRACK: 1.8, Kind.RUBBLE: 1.2, Kind.BUTTS: 1.4, Kind.SCRAP: 1.4, Kind.CANS: 0.8, Kind.SHARDS: 0.6},
	"epoxy_red": {Kind.SCRAP: 4.0, Kind.SPLINTERS: 2.2, Kind.PAPER: 1.0, Kind.RAG: 1.0, Kind.BUTTS: 1.6, Kind.WRAP: 0.8},
	"epoxy_green": {Kind.WRAP: 2.6, Kind.CARD: 2.0, Kind.PAPER: 2.2, Kind.SPLINTERS: 1.6, Kind.SHARDS: 1.4, Kind.RAG: 0.8, Kind.SCRAP: 0.8},
	"lab_tiles": {Kind.SHARDS: 3.0, Kind.PAPER: 1.8, Kind.WRAP: 2.4, Kind.RAG: 0.8, Kind.BUTTS: 1.2, Kind.CANS: 0.4},
	"meat_tiles": {Kind.WRAP: 2.6, Kind.RAG: 1.6, Kind.SCRAP: 1.0, Kind.CARD: 0.8, Kind.PAPER: 0.8, Kind.BUTTS: 0.6},
	"cold_floor": {Kind.WRAP: 3.0, Kind.CARD: 1.4, Kind.SHARDS: 1.4, Kind.PAPER: 0.8},
	"tread_plate": {Kind.SCRAP: 5.0, Kind.RAG: 1.8, Kind.CANS: 1.0, Kind.BUTTS: 1.8, Kind.SPLINTERS: 0.8},
	"ward_tiles": {Kind.PAPER: 3.0, Kind.RUBBLE: 2.2, Kind.CRACK: 2.6, Kind.SHARDS: 2.0, Kind.RAG: 1.6, Kind.WRAP: 1.4, Kind.SPLINTERS: 1.0, Kind.CANS: 0.4},
	"ward_lino": {Kind.PAPER: 2.6, Kind.RAG: 2.4, Kind.SHARDS: 1.8, Kind.WRAP: 2.0, Kind.CRACK: 1.4, Kind.RUBBLE: 1.4},
	"surgery_tiles": {Kind.SHARDS: 3.0, Kind.RAG: 2.0, Kind.WRAP: 2.4, Kind.CRACK: 2.4, Kind.SCRAP: 1.0, Kind.RUBBLE: 0.8},
	"plush_carpet": {Kind.PAPER: 5.0, Kind.SPLINTERS: 1.6, Kind.RAG: 0.6, Kind.SHARDS: 0.8, Kind.RUBBLE: 0.8},
	"school_boards": {Kind.PAPER: 4.0, Kind.SPLINTERS: 2.6, Kind.RUBBLE: 1.6, Kind.LEAVES: 0.8, Kind.SHARDS: 0.8},
	"school_tiles": {Kind.PAPER: 3.0, Kind.RUBBLE: 2.2, Kind.CRACK: 2.4, Kind.LEAVES: 1.4, Kind.SPLINTERS: 1.0, Kind.SHARDS: 1.0},
	"school_wash": {Kind.PAPER: 2.0, Kind.SHARDS: 1.8, Kind.CRACK: 2.4, Kind.RUBBLE: 1.6, Kind.RAG: 1.4},
	"school_yard": {Kind.DRY: 4.0, Kind.LEAVES: 4.0, Kind.TUFT: 1.6, Kind.PEBBLES: 1.6, Kind.STICKS: 1.6, Kind.PAPER: 0.6},
	"lab_hall": {Kind.PAPER: 2.4, Kind.SHARDS: 1.8, Kind.WRAP: 1.4, Kind.SCRAP: 0.8, Kind.CRACK: 0.8},
	"lab_white": {Kind.PAPER: 2.4, Kind.SHARDS: 1.8, Kind.WRAP: 1.4, Kind.SCRAP: 0.8, Kind.CRACK: 0.8},
	"lab_blue": {Kind.PAPER: 3.0, Kind.SCRAP: 1.8, Kind.CANS: 0.8, Kind.BUTTS: 1.0},
	"lab_concrete": {Kind.RUBBLE: 2.4, Kind.CRACK: 3.0, Kind.SHARDS: 1.4, Kind.SCRAP: 1.6, Kind.PAPER: 0.8},
	"lab_hall_burnt": {Kind.RUBBLE: 2.4, Kind.CRACK: 3.0, Kind.SHARDS: 1.4, Kind.SCRAP: 1.6, Kind.PAPER: 0.8},
	"lab_white_burnt": {Kind.RUBBLE: 2.4, Kind.CRACK: 3.0, Kind.SHARDS: 1.4, Kind.SCRAP: 1.6, Kind.PAPER: 0.8},
	"lab_grate": {Kind.PAPER: 1.6, Kind.SCRAP: 1.4},
	"padded": {Kind.RAG: 2.0, Kind.PAPER: 0.6},
	"checker": {Kind.CANS: 1.6, Kind.SHARDS: 2.4, Kind.PAPER: 1.8, Kind.CRACK: 1.8, Kind.RAG: 1.0, Kind.SPLINTERS: 1.0},
	"gravel": {Kind.DRY: 4.0, Kind.PEBBLES: 2.4, Kind.LEAVES: 2.4, Kind.STICKS: 1.4, Kind.CANS: 0.6, Kind.PAPER: 0.6},
	"bathroom": {Kind.PAPER: 2.2, Kind.SHARDS: 1.0, Kind.BUTTS: 1.6, Kind.RAG: 1.2, Kind.CRACK: 1.6, Kind.CANS: 0.5},
}


## What lies where on `world`: [rect, region of the sheet, colour] each.
static func find(world: WorldMap) -> Array:
	var found: Array = []
	_find_below(world, found)
	if MapGenerator.building in ["warehouse", "hospital", "school", "laboratory"]:
		_find_rubbish(world, found)
	if MapGenerator.building != "":
		return found
	var on_floors := {} # (nothing grows out of a pavilion or a jetty)
	for flat: Dictionary in MapGenerator.flats:
		var reach := Vector2(SpriteBank.thing_size(flat["look"])) * Rules.CELL_SIZE / 2.0
		reach = Vector2(maxf(reach.x, reach.y), maxf(reach.x, reach.y)) + Vector2.ONE * 6.0 if absf(fposmod(flat["turn"], PI / 2.0)) > 0.1 and absf(fposmod(flat["turn"], PI / 2.0)) < 1.4 \
			else (reach if absf(sin(flat["turn"])) < 0.5 else Vector2(reach.y, reach.x)) + Vector2.ONE * 6.0
		var from := Vector2i(((flat["at"] - reach) / Rules.CELL_SIZE).floor())
		for spot in MapPieces.rect_cells(Rect2i(from, Vector2i(((flat["at"] + reach) / Rules.CELL_SIZE).ceil()) - from)):
			on_floors[spot] = true
	var look: Array = LOOKS.get(MapGenerator.look(), LOOKS[""])
	var weights: Dictionary = look[2]
	var salt := MapGenerator.width * 31 + MapGenerator.free_pieces.size()
	for y in range(0, MapGenerator.ground_size.y, STEP):
		LoadTick.tick()
		for x in range(0, MapGenerator.ground_size.x, STEP):
			var luck := _luck(x, y, salt)
			var thick := 0.55 + 0.9 * _drift(x / 13.0, y / 13.0, salt)
			if luck > look[0] * thick:
				continue
			var cell := Vector2i(x + int(_luck(x, y, salt + 1) * STEP), y + int(_luck(x, y, salt + 2) * STEP))
			if not world.is_open_floor(cell) or world.is_indoor(cell) or on_floors.has(cell) or MapGenerator.floor_at(cell) not in ["", "lawn"] \
					or MapGenerator.is_paved(cell):
				continue
			var total := 0.0
			var shares := {}
			for kind: int in weights: # (each kind has its own drifts)
				var here := _drift(x / 17.0 + kind * 7.3, y / 17.0 + kind * 3.1, salt)
				shares[kind] = weights[kind] * here * here * 4.0 + 0.02
				total += shares[kind]
			var pick := _luck(x, y, salt + 3) * total
			for kind: int in shares:
				pick -= shares[kind]
				if pick <= 0.0:
					var at := Vector2(cell) * Rules.CELL_SIZE + Vector2(_luck(x, y, salt + 4), _luck(x, y, salt + 5)) * 6.0 - Vector2(3, 3)
					var light := 0.85 + 0.3 * _luck(x, y, salt + 7)
					found.append([Rect2(at.round(), Vector2.ONE * SIDE), Rect2(int(_luck(x, y, salt + 6) * VARIANTS) * SIDE, kind * SIDE, SIDE, SIDE),
						Color(look[1] * light, SoftWalls.BENDS if kind in SWAY else 1.0)])
					break
	return found


## The dirt of the cellars: dust, damp stains, cracks, crumbs of mortar.
static func _find_below(world: WorldMap, found: Array) -> void:
	for level: Dictionary in MapGenerator.levels:
		if level["level"] >= 0:
			continue
		var area: Rect2i = level["area"]
		for y in range(area.position.y, area.end.y, STEP):
			for x in range(area.position.x, area.end.x, STEP):
				if _luck(x, y, 5) > 0.25 + 0.75 * _drift(x / 7.0, y / 7.0, 11) or world.kind_at(Vector2i(x, y)) in [WallKind.BORDER, WallKind.STAIRS]:
					continue
				var pick := _luck(x, y, 6)
				var kind: int = Kind.DUST if pick < 0.5 else Kind.DAMP if pick < 0.75 else Kind.CRACK if pick < 0.9 else Kind.RUBBLE
				found.append([Rect2(Vector2(x, y) * Rules.CELL_SIZE + Vector2(int(_luck(x, y, 7) * 12), int(_luck(x, y, 8) * 12)), Vector2.ONE * SIDE),
					Rect2(int(_luck(x, y, 9) * VARIANTS) * SIDE, kind * SIDE, SIDE, SIDE), Color.WHITE])


## The rubbish on the floors of the warehouse: dust and scratches nearly everywhere, and in heaps, most
## of it swept against the walls and the goods, what suits the block.
static func _find_rubbish(world: WorldMap, found: Array) -> void:
	for level: Dictionary in MapGenerator.levels:
		if level["level"] < 0:
			continue
		var area: Rect2i = level["area"]
		for y in range(area.position.y, area.end.y, STEP):
			LoadTick.tick()
			for x in range(area.position.x, area.end.x, STEP):
				var cell := Vector2i(x + int(_luck(x, y, 31) * STEP), y + int(_luck(x, y, 32) * STEP))
				if not world.is_open_floor(cell) or world.kind_at(cell) == WallKind.AIR:
					continue
				if _luck(x, y, 33) < 0.42:
					_lay(found, x, y, cell, Kind.GRIT if _luck(x, y, 34) < 0.66 else Kind.SCUFF, 40, 1.0)
				var full := 0.12 + 0.42 * pow(_drift(x / 8.0, y / 8.0, 35), 2.0)
				if MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return not world.is_open_floor(cell + way)):
					full += 0.16
				if _luck(x, y, 36) > full:
					continue
				var weights: Dictionary = RUBBISH.get(MapGenerator.floor_at(cell), RUBBISH[""])
				var pick := _luck(x, y, 37) * float(weights.values().reduce(func(sum: float, weight: float) -> float: return sum + weight, 0.0))
				for kind: int in weights:
					pick -= weights[kind]
					if pick <= 0.0:
						_lay(found, x, y, cell, kind, 50, 0.62 + 0.24 * _luck(x, y, 38))
						break


static func _lay(found: Array, x: int, y: int, cell: Vector2i, kind: int, salt: int, light: float) -> void:
	var at := Vector2(cell) * Rules.CELL_SIZE + Vector2(_luck(x, y, salt), _luck(x, y, salt + 1)) * 6.0 - Vector2(3, 3)
	found.append([Rect2(at.round(), Vector2.ONE * SIDE), Rect2(int(_luck(x, y, salt + 2) * VARIANTS) * SIDE, kind * SIDE, SIDE, SIDE), Color(Color.WHITE * light, 1.0)])


static func _luck(x: int, y: int, salt: int) -> float:
	var n := (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return ((n ^ (n >> 16)) & 0xffff) / 65536.0


## Smooth noise, 0..1.
static func _drift(x: float, y: float, salt: int) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := smoothstep(0.0, 1.0, x - ix)
	var fy := smoothstep(0.0, 1.0, y - iy)
	return lerpf(lerpf(_luck(ix, iy, salt), _luck(ix + 1, iy, salt), fx), lerpf(_luck(ix, iy + 1, salt), _luck(ix + 1, iy + 1, salt), fx), fy)
